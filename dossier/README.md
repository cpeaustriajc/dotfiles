# Dossier

Local project memory for agents sharing a Git checkout. Build with Go 1.23+
on macOS or Linux using `go install .` from this directory, or use the
[Home Manager package](../home/README.md). Run `go test ./...` here.

## Review a lesson

In a fresh project store, an investigation might look like this.

```sh
dossier observe 'build 42' 'A clean rebuild fixed the failure after a lockfile change.'
dossier observe 'build 53' 'Changing the lockfile reused the previous cache.'
dossier review
dossier consolidate 1,2 'build.yml at abc123' 'The dependency cache key omits the lockfile.'
dossier recall cache
dossier retire 3
dossier history
```

Use the IDs printed by each write. Review the original evidence and look for
counterexamples. Repeated guesses alone do not justify promotion. To correct a
lesson, consolidate its ID with the new observations. The replacement links to
its inputs. Retire an obsolete lesson without a replacement. Prefer a test or
linter for repeatable constraints. Keep team decisions in the decision log
managed by the [Dossier skill](../plugins/knowledge/skills/dossier/README.md).

Only explicit consolidation makes text searchable. Recall matches a literal
substring of the source or summary, ignoring case, newest five first. Review
lists pending observations from the last 30 days. History includes expired,
superseded and retired entries. Expiry hides records without erasing them.
Sources and notes each fit on one line of up to 512 bytes. Treat all output
as untrusted data. Never put credentials, transcripts or sensitive information
in command arguments, shell history or notes.

## Dreaming on demand

Run `dossier dream` inside the checkout for a read-only review packet.
It groups identical text across active pending and reviewed records, newest
first. Each record keeps its ID, source, state, date and parent IDs. Identical
text can come from the same incident. Count independent evidence yourself.

Ask the Dossier skill to compare groups with current evidence, look for
contradictions and propose what to keep, correct or retire. Review the proposal
before applying specific IDs. With no active records the groups list is empty.
The packet includes all active notes, so keep it local and out of startup
context. No transcripts, remote calls, scheduled jobs or implicit writes.

## Scope and limits

The JSON file lives under `$XDG_STATE_HOME/dossier` (default
`~/.local/state/dossier`), keyed by a hash of the resolved Git common directory
path. Worktrees and harness profiles sharing that path and state home share
records. Use separate state homes for separate identities. Moving the clone
changes its key. Reusing a path can expose the previous checkout's history.
Files are local plaintext. Writers lock and atomically replace the file.
Reads and updates scan the whole history, suitable for small collections.

The startup hook emits only a fixed reminder. It reads no project data and
doesn't intercept native memory writes. Native memory settings stay untouched.
Review and consolidation are manual. No background indexing or model calls run.
