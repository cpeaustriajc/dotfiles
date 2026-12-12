# Which instructions can a coding agent skip?

Audit of the December 12, 2026 working tree. Assume the agent may skip any prose,
including text returned by a hook. This is a design assumption, not a measured failure rate.

## Applied changes

[Home Manager](../home/home.nix) installs the same [guidance check](../scripts/check_guidance.py)
for Claude personal and work, Codex and Antigravity. The Stop check runs only in the
dotfiles checkout. It uses local files, makes no model call, and requests at most one
continuation per turn. It skips cancellations reported by Antigravity. Codex requires
review of the new command in `/hooks`. No trust grant is part of the installer.

The Git pre-push hook reads the actual outgoing branch tips, even with unstaged changes.
It checks guidance only. CI still owns full test coverage. A temporary bare repository
accepted a valid branch and rejected an oversized AGENTS.md with a clean working copy.
The verification selector now includes guidance on every nonempty diff. Missing bases
or missing rows are reported as blocked. The driver keeps full logs and prints summaries.

I installed all five plugins in separate temporary Claude configurations from
the previous revision and from the working tree. The sum of the CLI's projected always-on
costs fell from 1,609 to 875 tokens (46%). Reproduce with
`.claude/skills/run-dotfiles/smoke.sh details` in each checkout. This measures the
source packages. A Claude marketplace installation can still use older cached versions.

The repository estimate for 18 automatically discoverable skills fell from 1,331 to 726.
Including all three typed skills gives 835. The Git check uses this broader count
(four characters per unit, rounded up per skill) against the existing 1,000 target.
It also bounds combined profile guidance at 800 units, project guidance at 300,
and local skill listings at 250. These local budgets leave room over the current
files. They are not vendor limits. Revisit them if evidence warrants a change.

All 21 skill bodies and invocation settings stayed identical. The description changes
can still affect skill selection. Actual billing and task success need real workload data.
A synthetic verification run produced a 355-byte summary and retained the full
48,976-byte log. These figures describe that test only.

Personal and work profiles no longer reject explicit context size or maximum effort,
or require both fields on every new thread. The local model-based fact reviewer was
removed from automatic dispatch. Its script remains available. The tracker check now
inspects published text fields only on Linear save operations. The skill linker rejects
Claude plugin directories and refuses collisions. Prior findings below record the
starting point. Proposed PR and tracker controls are not enabled.

Sources checked for the rollout include [OpenAI's Astra guidance](https://developers.openai.com/blog/rethinking-skills-and-prompts-for-gpt-6-astra),
[Claude costs](https://code.claude.com/docs/en/costs), [Claude subagents](https://code.claude.com/docs/en/sub-agents),
[Antigravity hooks](https://antigravity.google/docs/hooks/) and [skill discovery](https://antigravity.google/docs/skills/).

## Configuration at audit start

| Surface | Observed coverage | Gap |
|---|---|---|
| [Home Manager](../home/home.nix) | Builds shared guidance into three profiles and links individual Claude hook scripts. | A linked script needs a registered event. [Shared settings](../home/claude/settings.shared.json) omit hook registrations. Personal registrations can differ on another machine. |
| [Claude work](../home/claude/settings.work.json) | PreToolUse checks migration Write calls, oversized agent contexts, max effort and missing thread parameters. | Edit, shell and alternate tools have different inputs. A Write matcher cannot establish that a generator created a file. |
| Claude personal | Local settings also register [question](../home/claude/hooks/deny-go-ahead-questions.sh), [tracker](../home/claude/hooks/deny-linear-engineering-text.sh) and [drift](../home/claude/hooks/settings-drift.sh) checks. | The tracker matcher covers multiple services and scans every string. Restrict it to a known destination and body fields before reuse. Phrase matches miss paraphrases and can reject quotations. |
| This checkout | Local Claude settings call [check-facts](../home/claude/hooks/check-facts.sh) on questions and Stop. | A model judges evidence, can miss errors, and allows progress on failure. Treat its verdict as review. |
| [Codex](../home/codex/config.toml) | Hooks enabled. Local hooks.json has session and tool integrations. No registration for the repo's test guard or implementation gate found. | The tracked config contains machine-specific trust state. Do not copy hashes or replace unrelated registrations. |
| [CI](../.github/workflows/checks.yml) | Manifest validation, tests, test preservation and canaries run independently of skill selection. [Grader workflow](../.github/workflows/graders.yml) handles changes to the checks. | Workflow files alone do not prove the remote requires a passing result. |

Settings inspected locally were ~/.claude/settings.json, ~/.claude.work/settings.json,
.claude/settings.local.json and ~/.codex/hooks.json. Registration is evidence of configuration.
Direct JSON probes of [deny-migrations](../home/claude/hooks/deny-migrations.sh)
and [deny-max-effort](../home/claude/hooks/deny-max-effort.sh) returned deny for
db/migrate/001.rb and max, and no decision for src/example.rb and high. All four
exited zero. Inspect the decision field when testing an adapter. These probes did
not exercise client dispatch. The optional [context check](../home/claude/hooks/deny-1m-subagent.sh)
only inspects explicit overrides. The [thread check](../home/claude/hooks/thread-needs-model-and-effort.sh)
depends on the thread tool's fields. The question hook deliberately permits a retry.

## Initial priorities and remaining gaps

1. **Verify the exact revision.** In a scratch Git repository with an empty base commit,
   [select.sh](../.claude/skills/verify/select.sh) with HEAD selected zero rows for each
   of AGENTS.md, home/codex/codex.md and .claude/rules/home.md in isolation. A plugin
   SKILL.md selected the skills suite. [drive.sh](../.claude/skills/verify/drive.sh)
   exits successfully on zero rows. Map guidance changes explicitly. Check relative links
   and build the Home Manager output for profile changes. Compare generated text with
   shared plus profile source. Distinguish no diff, unclassified diff and passed checks.
   Run against the outgoing commit in a Git pre-push hook, with CI as backstop.
   Keep dirty working tree checks separate. Test each path alone, a mixed diff, missing
   base, deleted files and a second commit after a pass. Never activate a profile in a hook.
2. **Validate the submitted PR.** For a structured create or edit call, run
   [check_pr_body.py](../plugins/engineering/skills/create-pr/scripts/check_pr_body.py)
   on the actual body and [check-video.sh](../plugins/engineering/skills/create-pr/scripts/check-video.sh)
   on available evidence before submission. Respect template mode. Recheck the hosted
   body and head SHA after upload. A shell command can read stdin or an arbitrary file,
   so cover that route at the host too. Test a valid template, malformed body, missing
   upload and an existing PR. Never retry a create blindly.
3. **Protect tests across edit routes.** Reuse [tests_kept.py](../plugins/engineering/skills/review-loop/scripts/tests_kept.py)
   on the base-to-head diff. The [guard](../plugins/engineering/skills/review-loop/scripts/guard_tests.py)
   defaults off without a valid project mode. Its [template](../plugins/engineering/skills/review-loop/scripts/guard_tests.settings.json)
   handles named editors and depends on approval events. Replay editor, patch, shell,
   rename, approved change and unrelated pre-existing diff cases before enabling a
   second adapter. Tie exceptions to the reviewed diff. Preserve the existing owner
   review path. A changed assertion is evidence for review, not proof of weaker coverage.

## Checks that belong inside commands

- [link-skills.sh](../scripts/link-skills.sh) warns against targeting ~/.claude/skills
  only in a comment. In an isolated temporary HOME the command succeeded and created
  21 links there. Reject the resolved destination before creating links, including
  aliases through symlinks. Test the default directory and an unrelated destination too.
- [ghwiki.sh](../plugins/knowledge/skills/dossier/scripts/ghwiki.sh) shares a clone and
  saves all changes. Validate the specific changed page set and serialize writes or
  isolate worktrees before saving. Test concurrent edits from two sessions. A Stop
  hook runs too late to prevent publishing the other session's draft.
- [Zed settings](../home/config/zed/settings.json) enable the agent UI. The tracked
  settings show no equivalent registration for these checks. Command-level validation
  also covers agents using these scripts from a terminal.

## Shared guidance and local authoring

| Source | What can run without model cooperation | What stays guidance |
|---|---|---|
| [Global](../home/agents.md) | SessionStart can run OptMem wake once per primary session if available. Deduplicate by session, skip children, bound output and keep it local. Check whether the shared log is safe for the profile before injecting anything. | Which decisions to retain, consent, weighing evidence and reversibility. Avoid automatic transcript writes or merges. |
| [Global access](../home/agents.md) | Use credential-provider access controls and secret scanning on outgoing changes. Never log tool payloads to prove a secret came from 1Password. | Recognizing sensitive business context and deciding what to disclose. |
| [Codex](../home/codex/codex.md), [Claude](../home/claude/claude-code.md), [models](../models/README.md) | Validate explicit model and effort fields where exposed. Pin defaults in settings. Check repository state before declaring a revision verified. | Agent count, caller relevance, research quality, risk, progress updates and report length. |
| [Prompting](../home/claude/prompting.md), [style](../home/claude/output-styles/lucid.md), [prompts](../PROMPTS.md) | Use scoped output schemas where another program consumes the result. | Taste, phrasing, reasoning methods and pasted search prompts. |
| [Repository](../AGENTS.md), [scope](../SCOPE.md), [sources](../SOURCES.md), [home](../.claude/rules/home.md) | Check paths, manifest integrity, branch protections and generated profile drift. | Prior art quality, feature scope and whether a new abstraction is worthwhile. |
| [Authoring](../.claude/rules/claude-code-authoring.md), [packaging](../.claude/rules/skill-packaging.md), [skills](../.claude/rules/skills.md), [wiki](../.claude/rules/wiki.md) | Reuse [repository checks](../scripts) for links, budgets, typed invocation policy, tracker terms and README style. Run manifest validation on relevant changes. | Readability, omissions, author intent and whether a skill deserves to exist. |

## Skill audit

Rows include each skill's references and setup instructions. Paths under plugins follow
the category and skill name. Proposed restrictions apply only to a task explicitly
started in that mode. Natural language trigger matching is too uncertain to grant
permissions or impose a lasting restriction.

| Skill | Candidate action and boundary |
|---|---|
| [run-dotfiles](../.claude/skills/run-dotfiles) and [verify](../.claude/skills/verify) | Reuse the driver at pre-push after fixing selection. Keep expensive canaries in CI. Report missing tools separately from failing tests. |
| [commit](../plugins/engineering/skills/commit) | Git pre-commit can check the default branch. Pre-push can check outgoing refs. A local-only session needs isolated credentials or a scoped no-push mode. Never infer permission to push from invocation text. |
| [create-pr](../plugins/engineering/skills/create-pr) | Validate body and evidence above. Read current PR state before creation. Keep comment usefulness and commit boundaries in review. |
| [implement](../plugins/engineering/skills/implement) | [Existing template](../plugins/engineering/skills/implement/scripts/stop_gate.settings.json) records explicit commands, checks operations and limits Stop retries. Test natural-language starts, cancellation and new sessions. Its command parser cannot cover every remote client. |
| [review-loop](../plugins/engineering/skills/review-loop) | Use the test checks above and host-side required checks. Verify review identity and head revision where available. A review comment alone cannot prove review quality. |
| [cleanup](../plugins/engineering/skills/cleanup) | Capture resource IDs at creation. Before removal recheck ownership, worktree dirt, PR state and head ID. Unknown provenance or a changed target should prevent automatic deletion. A closed PR alone does not prove safe disposal. |
| [blast-radius](../plugins/engineering/skills/blast-radius) | Give the investigation a read-only checkout and writable scratch space. Capture command exits and validate cited paths. Reasoning about consequences stays with the reviewer. |
| [break-it](../plugins/engineering/skills/break-it) | Use an isolated test account and allowlisted destinations including redirects. Check setup health and attach failing test results. Browser URL matching alone cannot isolate production. |
| [dossier](../plugins/knowledge/skills/dossier) | Run [check_pages.py](../plugins/knowledge/skills/dossier/scripts/check_pages.py) on staged page sets and read back remote updates. Verify reciprocal links and index updates. [Compaction hooks](../plugins/knowledge/skills/dossier/scripts/compact_reinject.settings.json) supply prose, with reinjection currently randomized. Persist explicit task state separately if continuity is essential. |
| [hone](../plugins/knowledge/skills/hone) and [recall](../plugins/knowledge/skills/recall) | Restrict transcript access by project, date and session. Exclude the current session and evals in the reader. Verify cited Git objects. Keep inferred lessons, relevance and acceptance with the user. |
| [grill](../plugins/planning/skills/grill) and [refine](../plugins/planning/skills/refine) | Offer read-only access plus scratch drafts. Require a separate approved write action for publishing. A structured ledger can expose unanswered items but cannot prove agreement. |
| [scout](../plugins/planning/skills/scout) | Validate required fields only for structured scorecards. Research quality, personal fit and interview sequence stay guidance. |
| [vision](../plugins/planning/skills/vision), [shape](../plugins/planning/skills/shape), [tickets](../plugins/planning/skills/tickets), [triage](../plugins/planning/skills/triage) | Four byte-identical [tree validators](../plugins/planning/skills/shape/scripts/check_tree.py) accept JSON. Check the proposed tree before a batch and reconstruct it from the tracker afterward. Use launch mode only for Launch. Check permitted transitions and destination IDs separately. Avoid denying intermediate writes for incomplete trees. Product intent and sizing require review. |
| [launch-video](../plugins/design/skills/launch-video) | Probe deliverables for requested formats, duration, dimensions and audio peaks at export. Keep artistic review, voice choice and cleanup permission separate. |
| [microinteraction](../plugins/design/skills/microinteraction) and [ui-polish](../plugins/design/skills/ui-polish) | Use read-only review mode until a selection. Reuse browser tests for contrast, overflow, motion settings and geometry. A screenshot cannot establish user approval. |
| [painting-craft](../plugins/visual/skills/painting-craft) | Render requested sizes and crops as build artifacts. Review composition, anatomy and style by eye. |

## Portability and coverage

Keep policy in a small checker with structured inputs and adapt each harness separately.
[Codex hooks](https://developers.openai.com/codex/hooks/) and
[Claude Code hooks](https://code.claude.com/docs/en/hooks) expose lifecycle events.
Verify event payloads, tool names, error handling and denial semantics against each
installed client. For other clients start with Git, CI and service permissions.
A post-action check can detect a bad write but cannot prevent it.

Start in report-only mode with synthetic fixtures. Include malformed events, timeouts,
concurrent sessions, permission refusals and an unrelated repository. Log only the
check ID, result and revision. Promote a check to blocking only after testing a known
violation and a legitimate operation. Keep checks outside untrusted project control
when they protect credentials or remote resources.

The scan covered 312 tracked files present before this report, including 175 Markdown
files and 23 skill entry points. It included agent metadata, settings, hook messages,
embedded prompts and workflow definitions. README and migration examples are explanatory.
Eval prompts, graders, nested AGENTS.md fixtures, trigger examples, test strings and
sample assets belong to their test or example contexts. They confer no live permissions.
The already deleted Explore.md was absent. No private transcripts were needed.
