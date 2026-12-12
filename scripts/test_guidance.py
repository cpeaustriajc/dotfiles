"""Exercise the checker, hook protocols and shell integrations without using a live profile."""
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_guidance as g

ROOT = Path(__file__).resolve().parents[1]
SELECT = ROOT / '.claude/skills/verify/select.sh'
DRIVE = SELECT.with_name('drive.sh')


class Guidance(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        env = patch.dict(os.environ, HOME=str(self.root), GIT_CONFIG_GLOBAL=os.devnull,
                         GIT_CONFIG_SYSTEM=os.devnull, GIT_AUTHOR_NAME='Test',
                         GIT_COMMITTER_NAME='Test', GIT_COMMITTER_EMAIL='t@example.org',
                         GIT_AUTHOR_EMAIL='t@example.org')
        env.start()
        self.addCleanup(env.stop)
        self.files = {p: 'short' for p in g.SOURCES}
        self.files[g.DEFAULTS] = 'model = "example"'
        self.event = dict(hook_event_name='Stop', cwd=str(self.root), session_id='a')
        self.write()
        self.enterContext(contextlib.chdir(self.root))

    def write(self):
        for name, text in self.files.items():
            p = self.root / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text)

    def test_budget_and_scope(self):
        self.assertEqual(g.check(self.files), [])
        for name, value in [('AGENTS.md', 'a'*1201), ('home/agents.md', 'b'*3201),
                            ('home/codex/config.toml', ''), ('.claude/rules/test.md', 'unscoped')]:
            self.assertTrue(g.check({**self.files, name: value}), name)

    def test_private_state(self):
        for value in ('[projects."/tmp/example"]', '[hooks.state]', 'projects = {}', 'broken ='):
            self.assertTrue(g.check({**self.files, g.DEFAULTS: value}))

    def test_policy_and_listing(self):
        skill = 'plugins/test/skills/example/'
        text = '---\nname: example\ndescription: Run it.\n'
        self.files[skill+'SKILL.md'] = text+'disable-model-invocation: true\n---\n'
        self.assertTrue(g.check(self.files))
        self.files[skill+'agents/openai.yaml'] = 'policy:\n  allow_implicit_invocation: false\n'
        self.assertEqual(g.check(self.files), [])
        self.files[skill+'SKILL.md'] = self.files[skill+'SKILL.md'].replace('Run it.', 'x'*4100)
        self.assertTrue(g.check(self.files))
        self.files.pop(skill+'agents/openai.yaml')
        self.files[skill+'SKILL.md'] = text.rstrip()+'x'*4100+'\n---\n'
        self.assertTrue(g.check(self.files))

    def test_stop(self):
        self.assertIsNone(g.stop(self.event, self.root))
        (self.root/'AGENTS.md').unlink()
        for params in [dict(stop_hook_active=True), dict(agent_id='child'), dict(cwd='/'),
                       dict(hook_event_name='PreToolUse')]:
            self.assertIsNone(g.stop({**self.event, **params}, self.root))
        self.assertEqual(g.stop(self.event, self.root)['decision'], 'block')
        self.assertIsNone(g.stop(self.event, self.root))

    def test_antigravity(self):
        event = dict(hookEventName='Stop', cwd=str(self.root), conversationId='b')
        (self.root/'AGENTS.md').unlink()
        self.assertIsNone(g.stop(dict(event, terminationReason='USER_CANCELED'), self.root))
        event['terminationReason'] = 'NO_TOOL_CALL'
        self.assertIsNone(g.stop(dict(event, continuationActive=True), self.root))
        self.assertEqual(g.stop(event, self.root)['decision'], 'continue')

    def test_outgoing_commit(self):
        g.git('init', '-q', '-b', 'main')
        g.git('add', '.')
        g.git('commit', '-qm', 'good')
        good = g.git('rev-parse', 'HEAD').decode().strip()
        (self.root/'AGENTS.md').write_text('x'*1201)
        g.git('commit', '-qam', 'bad')
        bad = g.git('rev-parse', 'HEAD').decode().strip()
        self.write()
        self.assertEqual(g.snapshot(good), self.files)
        def row(sha):
            return f'HEAD {sha} refs/heads/test {"0"*40}'
        self.assertEqual(g.pre_push([row(good), row('0'*40)]), 0)
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(g.pre_push([row(good), row(bad)]), 1)

    def test_selection(self):
        g.git('init', '-q', '-b', 'main')
        g.git('add', '.')
        g.git('commit', '-qm', 'base')
        def select(base='HEAD'):
            return subprocess.run(['bash', SELECT, base], capture_output=True, text=True)
        self.assertIn('no changes', select().stdout)
        self.assertEqual(select('missing').returncode, 2)
        for path in ['AGENTS.md', 'home/codex/config.toml', '.claude/rules/home.md']:
            p = Path(path)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text('changed')
            self.assertIn('guidance\t', select().stdout)
            p.unlink()
            self.write()
        result = subprocess.run(['bash', DRIVE], input='', capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)

    def test_tracker_scope(self):
        hook = ROOT/'home/claude/hooks/deny-linear-engineering-text.sh'
        def run(server, **fields):
            data = dict(tool_name=f'mcp__{server}__save_issue', tool_input=fields)
            return subprocess.run(['bash', hook], input=json.dumps(data), capture_output=True,
                                  text=True, check=True).stdout
        self.assertFalse(run('other', description='Before the PR'))
        self.assertFalse(run('linear', id='self-verify', title='Product title'))
        self.assertFalse(run('linear', description='A normal description'))
        for server in ('linear', 'codex_apps__linear'):
            decision = json.loads(run(server, description='Before the PR'))
            self.assertEqual(decision['hookSpecificOutput']['permissionDecision'], 'deny')

    def test_link_destination(self):
        (self.root/'.claude').mkdir()
        (self.root/'alias').symlink_to(self.root/'.claude')
        def link(path):
            return subprocess.run(['bash', ROOT/'scripts/link-skills.sh', path], capture_output=True)
        self.assertNotEqual(link('alias/skills').returncode, 0)
        self.assertFalse((self.root/'.claude/skills').exists())
        self.assertEqual(link('normal').returncode, 0)
        self.assertEqual(link('normal').returncode, 0)
        self.assertTrue(Path('normal/commit/SKILL.md').is_file())


if __name__ == "__main__":
    unittest.main()
