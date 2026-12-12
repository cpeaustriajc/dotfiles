#!/usr/bin/env python3
"""A command hook that points Claude back at the user's newest steer after a compaction.

Wire it in the project's .claude/settings.json (compact_reinject.settings.json has the block)
for SessionStart with matcher "compact". It adds no facts: in the losses that led to it, the
compaction summary already held the fact and Claude still did not act on it. Only check this session's path.
Searching by filename picked other tasks' stale checkpoints.

A trial: the last hex digit of the session id picks the arm, even gets the text, odd is the
control. Each run appends "time, session id, arm, project dir" to
$COMPACT_TRIAL_LOG, else ~/.claude/compact-trial.log. A cloud session's log stays on its own
machine. End the trial by setting TRIAL = False; every session then gets the text.
"""
import datetime
import json
import os
from pathlib import Path
import re
import sys

TRIAL = True
TEXT = (
    "A compaction just ran. Before your next action:\n"
    "1. Find the user's newest request and steer in the summary, in their words, and act on "
    "that, not on an older plan.\n"
    "2. Re-read the open items, open PRs and what was checked from where the summary says "
    "they are kept."
)


def arm(session_id):
    if not TRIAL:
        return "reinject"
    return "reinject" if session_id[-1:].lower() in "02468ace" else "control"


def log(session_id, which, root):
    path = os.environ.get("COMPACT_TRIAL_LOG") or os.path.expanduser("~/.claude/compact-trial.log")
    when = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    try:
        with open(path, "a", encoding="utf-8") as f:
            f.write(f"{when}\t{session_id}\t{which}\t{root}\n")
    except OSError:
        pass


def run(event):
    """The hook output for one event, or None for no output."""
    session_id = event.get("session_id") or ""
    if not session_id:
        return None
    root = os.environ.get("CLAUDE_PROJECT_DIR") or event.get("cwd") or ""
    which = arm(session_id)
    log(session_id, which, root)
    if which != "reinject":
        return None
    text = TEXT
    if root and re.fullmatch(r"[A-Za-z0-9_-]+", session_id):
        relative = Path(".claude", "work", session_id, "CHECKPOINT.md")
        try:
            path = Path(root).resolve() / relative
            if path.is_file() and path.resolve() == path:
                text += f"\n3. Re-read: {relative}"
        except (OSError, RuntimeError):
            pass
    return {"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": text}}


def main():
    try:
        event = json.load(sys.stdin)
    except ValueError:
        return 0
    out = run(event if isinstance(event, dict) else {})
    if out:
        print(json.dumps(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
