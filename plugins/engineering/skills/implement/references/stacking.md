# Stacked PRs

Use one chain per dependency path. Keep unrelated work on the trunk. Record
the expected branch names bottom to top before publishing. Start each change
from its predecessor and target that branch. Land bottom up, then recheck
bases, revisions and checks after each restack.

Discover the host's stacking capabilities and the project's preferred tool.
When publishing to a host with explicit stacks, link existing PRs in order.
Check current help first. A chain of correct bases can still have no membership.
For read-only reviews, report gaps without changing anything.

Read back each PR's head and base from the host. Where stacks are supported,
read the entire ordered membership independently. Pass the planned trunk and
heads to `python3 -I scripts/check_stack.py main first second`. Supply the
observed state on stdin as JSON, for example:

```json
{"bases":{"first":"main","second":"first"},"members":["first","second"]}
```

Use `"members":null` only when the host lacks stacks. An empty list means
no members. Missing permissions or an incomplete response leave verification
blocked. Never substitute the plan for observed data.
