#!/usr/bin/env python3
"""Check the instructions loaded by default. Also a Stop hook and Git pre-push hook."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tomllib

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_skills import MAX_SKILL_TOKENS, TARGET_ALWAYS_ON, description, tokens
from check_typed_skills import POLICY, TYPED, frontmatter

# Local regression budgets, in the same four-character units as check_skills.py.
COMMON = ('home/agents.md',)
CLAUDE = COMMON + ('home/claude/claude-code.md', 'home/claude/output-styles/lucid.md')
CODEX = COMMON
PROFILES = {'Claude': CLAUDE, 'Codex': CODEX}
PROJECT = 'AGENTS.md'
PATTERNS = ('plugins/*/skills/*/SKILL.md', 'plugins/*/skills/*/agents/openai.yaml',
            '.claude/rules/*.md', '.claude/skills/*/SKILL.md')
DEFAULTS = 'home/codex/config.toml'
SOURCES = set(CLAUDE + CODEX + (PROJECT, DEFAULTS))


def check(files):
    errors = []
    for name in sorted(SOURCES):
        if not files.get(name, '').strip():
            errors.append(f'{name}: missing or empty guidance')
    try:
        config = tomllib.loads(files.get(DEFAULTS, ''))
        if 'projects' in config or 'state' in config.get('hooks', {}):
            errors.append('Keep project trust and hook approvals in the local Codex config')
    except (tomllib.TOMLDecodeError, TypeError):
        errors.append('Invalid Codex defaults')
    for profile, paths in PROFILES.items():
        text = '\n'.join(files.get(p, '') for p in paths)
        if tokens(text) > 800:
            errors.append(f'{profile}: move optional guidance out of the 800-unit startup budget')
        if 'dossier hook ' in text:
            errors.append(f'{profile}: register memory startup in Home Manager')
    if tokens(files.get(PROJECT, '')) > 300:
        errors.append('AGENTS.md: move task detail to scoped guidance (300 units)')
    names = set()
    total = local = 0
    for path, text in sorted(files.items()):
        front = frontmatter(text)
        if path.startswith('.claude/rules/'):
            if not re.search(r'^paths:\s*\n\s*-\s+\S', front, re.M):
                errors.append(f'{path}: missing path scope')
        if not path.endswith('/SKILL.md'):
            continue
        name = Path(path).parent.name
        if name in names:
            errors.append(f'{path}: duplicate skill name')
        names.add(name)
        if (not re.search(r'^name:[ \t]*' + re.escape(name) + r'[ \t]*$', front, re.M)
                or not description(text).partition(': ')[2].strip()):
            errors.append(f'{path}: check name and description')
        if tokens(text) > MAX_SKILL_TOKENS:
            errors.append(f'{path}: move optional detail out of SKILL.md')
        typed = bool(TYPED.search(front))
        if path.startswith('plugins/'):
            policy = files.get(str(Path(path).parent / 'agents/openai.yaml'), '')
            if typed != bool(POLICY.search(policy)):
                errors.append(f'{path}: inconsistent invocation policy')
            # The plugin inventory includes typed entries even when discovery skips them.
            total += tokens(description(text))
        elif not typed:
            local += tokens(description(text))
    if total > TARGET_ALWAYS_ON:
        errors.append(f'Shipped skill descriptions: {total} units exceeds {TARGET_ALWAYS_ON}')
    if local > 250:
        errors.append('Local skill descriptions exceed 250 units')
    return errors


def working(root):
    paths = {root / name for name in SOURCES}
    for pattern in PATTERNS:
        paths.update(root.glob(pattern))
    return {str(p.relative_to(root)): p.read_text() for p in paths if p.is_file()}


def git(*args, data=None):
    return subprocess.run(['git', *args], input=data, stdout=subprocess.PIPE,
                          check=True, timeout=15).stdout


def snapshot(oid):
    # Read only blobs. Never execute scripts from an outgoing commit or extract its paths.
    entries = git('ls-tree', '-rz', oid + '^{commit}').split(b'\0')
    blobs = {}
    for entry in filter(None, entries):
        info, raw = entry.split(b'\t', 1)
        path = os.fsdecode(raw)
        if path not in SOURCES and not any(Path(path).match(p) and len(Path(path).parts) == len(Path(p).parts)
                                           for p in PATTERNS):
            continue
        mode, kind, sha = info.split()
        if kind != b'blob' or mode == b'120000':
            raise ValueError('expected a regular guidance file')
        blobs[path] = sha
    raw = git('cat-file', '--batch', data=b''.join(sha + b'\n' for sha in blobs.values()))
    files = {}
    pos = 0
    for path in blobs:
        end = raw.index(b'\n', pos)
        size = int(raw[pos:end].split()[-1])
        files[path] = raw[end+1:end+1+size].decode()
        pos = end + size + 2
    return files


def pre_push(lines):
    seen = set()
    for line in lines:
        _, oid, remote, _ = line.split()
        if not remote.startswith('refs/heads/') or not oid.strip('0') or oid in seen:
            continue
        if not re.fullmatch(r'[0-9a-f]{40,64}', oid):
            raise ValueError('invalid outgoing object')
        seen.add(oid)
        errors = check(snapshot(oid))
        if errors:
            print('Guidance check failed for', oid[:12], *errors[:5], sep='\n', file=sys.stderr)
            return 1
    return 0


def stop(event, root):
    agy = event.get('hookEventName') == 'Stop'
    if not agy and event.get('hook_event_name') != 'Stop':
        return
    if event.get('stop_hook_active') or event.get('continuationActive') or event.get('agent_id'):
        return
    if agy and event.get('terminationReason') != 'NO_TOOL_CALL':
        return
    cwd = event.get('cwd')
    if not cwd or not Path(cwd).resolve().is_relative_to(root):
        return
    errors = check(working(root))
    if not errors:
        return
    # One continuation per session and finding. No transcript or tool arguments on disk.
    session = event.get('session_id') or event.get('conversationId')
    if not session:
        return
    cache = Path.home() / '.cache/dotfiles'
    cache.mkdir(parents=True, exist_ok=True, mode=0o700)
    key = hashlib.sha256(json.dumps([session, errors]).encode()).hexdigest()
    marker = cache / 'guidance-failures'
    recent = marker.read_text().splitlines() if marker.is_file() else []
    if key in recent:
        return
    marker.write_text('\n'.join(recent[-31:] + [key]))
    # A continuation is model input. Do not include text or paths supplied by the checkout.
    return {'decision': 'continue' if agy else 'block',
            'reason': 'Dotfiles guidance check failed. Run python3 -I scripts/check_guidance.py from the dotfiles root. Fix only your changes or report existing findings.'}


if __name__ == '__main__':
    if '--stop' in sys.argv:
        try:
            event = json.load(sys.stdin)
            result = stop(event, (Path.home() / 'Projects/dotfiles').resolve())
            if result:
                print(json.dumps(result))
            elif event.get('hookEventName') == 'Stop':
                print('{"decision":"stop"}')
        except (OSError, ValueError, TypeError, AttributeError):
            pass  # Optional feedback. Git and CI still check the revision.
    elif '--pre-push' in sys.argv:
        sys.exit(pre_push(sys.stdin))
    else:
        issues = check(working(Path(__file__).resolve().parents[1]))
        print('\n'.join(issues) if issues else 'guidance ok')
        sys.exit(bool(issues))
