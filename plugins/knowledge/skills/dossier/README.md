# dossier

A skill for recalling local project lessons and keeping decision and research pages where your team already writes.

## When to use it

Use `recall` for "What changed since last week?" Ask Dossier "Which rollout
decision still stands?" It traces approvals, corrections and superseded decisions.
This works without the CLI or a configured decision log.

Installing the skill does not install the optional Dossier CLI. Without it, the
agent checks project files, tests and Git history. If you ask to save a lesson,
you get a proposed note to keep. Team decisions and research still work.

With the CLI installed, ask "What worked last time the cache went stale?" or
"Review pending lessons about the cache." A new note stays pending until someone
checks the evidence and consolidates it. Local notes never publish to the team log.

Ask Dossier to dream on local observations for a read-only review. It compares
claims and proposes corrections. Apply changes only after reviewing the IDs.

Use the team log when a decision or a finding must outlive the chat.

- You say "note that down as a decision" or "supersede that decision".
- You ask "what did we decide about X".
- You ask Claude to record research or a finding.
- A decision made in conversation will matter to others.
- You say "set up this project", so a long session stays on track after compaction.

Do not use it for other instructions to an agent. Those belong in `CLAUDE.md`. It starts no log in your code repository, but follows an existing `docs/adr/`.

## Example

You say: "Note that down as a decision: we move from REST to tRPC for the internal API."

1. Claude finds your decision log, or asks you once where it lives.
2. Claude writes a `Decision NNN: <Topic>` page with Context, Decision and Consequences.
3. Claude adds the page to the top of the decisions index.

You get one new page and one new index row. In a shared space, Claude shows you the first write before it publishes.

## Install

The `knowledge` plugin ships this skill. Add the marketplace, then install the plugin:

```
/plugin marketplace add cpeaustriajc/dotfiles
/plugin install knowledge@dotfiles
```

To turn the plugin off, run `claude plugin disable knowledge@dotfiles`. This also turns off every other skill in `knowledge`.

A GitHub wiki needs the `gh` CLI signed in. Notion and Linear need their MCP server connected.

## What it does

- It finds the log in this order: a pointer line in your project `CLAUDE.md`, `${XDG_CONFIG_HOME:-~/.config}/dossier/dossier.json`, GitHub wiki detection, then a question to you.
- It saves your answer to `${XDG_CONFIG_HOME:-~/.config}/dossier/dossier.json`, so it asks once.
- It works with any backend that has tools to read and write pages, such as a wiki, Notion, Obsidian or Confluence.
- Claude writes a project copy of the skill that records how your backend lays out the log.
- Before its first write, Claude reads your log's newest pages and copies their template, numbering and status words.
- Claude offers a decision page unasked only for a choice that is hard to undo, surprising, and a real trade-off.
- A decision page is never rewritten. To supersede it, Claude changes only the Status line and adds a new page.
- When it answers "what did we decide", it follows each "Superseded by" link to the current decision.
- Research pages carry a date, and Claude marks unconfirmed facts UNVERIFIED. Replaced findings move under a `## History` heading.
- A decision date comes from a commit, an issue or your word. If none exists, Claude writes the month only.
- Claude does not invent a reason. If the record does not say why, the page says so and Claude asks you.
- For a log held as files, `scripts/check_pages.py` checks names, Status, sections, links and index order.
- Before it publishes, Claude reads each page for AI-sounding prose, such as arrows and metaphor nouns, and rewrites it.
- For a GitHub wiki, `scripts/ghwiki.sh` keeps one managed clone under `~/.cache/dossier/github/<owner>/<repo>`.
- Setup commits three long-session pieces: a hook before compaction, a rule in `.claude/rules/`, and a hook after compaction.
- The hook before compaction tells the summary to keep every decision and intent. It replaces the `# Compact instructions` section, which Claude Code does not apply.
- The hook after compaction is a trial: half the sessions get its text, and `~/.claude/compact-trial.log` records which half.
- Cloud project threads load the rule, but run no repository hooks.

## Limits

- It does not write agent instructions.
- It does not fake a write. If a backend has no create tool, Claude gives you the page text to paste.
- It never force-pushes a wiki.
- A GitHub wiki that was never initialised needs a first page, which you create in the web UI.
- It has no settings.

## More

- [SKILL.md](SKILL.md): the method Claude follows.
- [references/locate.md](references/locate.md): the order in which Claude looks for your decision log.
- [references/publish.md](references/publish.md): the review and the checks before a page is published.
- [references/shape.md](references/shape.md): the page layout, the decision template and where dates come from.
- [references/operations.md](references/operations.md): record or supersede a decision, file research, move rationale out of a repo.
- [references/plain-prose.md](references/plain-prose.md): the prose patterns to rewrite before a page is published.
- [scripts/ghwiki.sh](scripts/ghwiki.sh) and [scripts/test_ghwiki.sh](scripts/test_ghwiki.sh): the GitHub wiki helper and its test.
- [scripts/check_pages.py](scripts/check_pages.py) and [scripts/test_check_pages.py](scripts/test_check_pages.py): the page-shape check and its test.
- Source: Matt Pocock's `domain-modeling` and `chief-of-staff` skills, from `mattpocock/skills` on `main`. Their rules: offer an ADR only when it passes three tests, and follow an existing wiki's conventions. They give no measured result.
