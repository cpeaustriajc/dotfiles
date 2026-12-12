---
name: commit
description: >
  This skill should be used to commit, split edits into atomic commits, save to Git or push a
  branch. Branches as needed. Use local to skip push. Excludes message drafts and history
  rewrites.
argument-hint: "[local]"
---

Arguments: the text after the skill name (`$ARGUMENTS` where the harness fills it in). `local` skips the push.

1. On the default branch: branch first, by the project's rule, else the tracker's branch name
   for the issue, else a short topic. Add no prefix: the harness and the tracker set their own.
2. Make atomic commits of the uncommitted changes.
3. Push and set the upstream, unless `local`. If the remote moved, rebase only when it applies
   cleanly; on a conflict, stop and tell me.

Report the output of `git log --oneline --no-decorate <first new commit>~1..HEAD` and
`git status -sb`.
