# Orchestrate

Read this when the argument is a spec, or two or more tickets. One-ticket mode is in `SKILL.md`.

Preserve the requested stop point on every ticket. Use separate workers when available
and permitted. Otherwise run the same steps serially, one branch per ticket, in dependency
order. At `commit`, review local commits only. Leave dependents blocked if they require
an unpublished branch. Report checks that require an unavailable independent reviewer.
With workers, coordinate only and respect the project's concurrency limit.

1. **Frame.** Read the spec and its items. Build the graph from the blocked-by links.
2. **Frontier.** The frontier is every `ready-for-agent` item that passes the gate in step 3 of
   `SKILL.md` (`references/ticket.md`). List each item that is not ready as a gate.
3. **Start.** For each ready item, use the harness's supported invocation. Give the
   worker the ticket, base, stop point and required checks. Confirm the worker entered
   the workflow. If no worker is available, follow the same gates locally.
4. **Check.** Read the evidence and rerun one check on the actual branch.
5. **Advance.** When a PR merges or a stack base is pushed, recompute the frontier and start its
   new items. Never start an item whose blocker has no pushed branch: it builds on code that is
   not there yet.
6. **Gates.** Collect each `needs-info` item. Bring them to the user in one batch, not one at a
   time.
7. **Report.** Give each item with its PR and verdict, the open gates, and each abandoned item
   with the reason.

When a PR was requested and a worker stops without one: read its branch, not its report. Start one fresh worker with the
remaining work. If that one fails too, abandon the item and add a gate.
