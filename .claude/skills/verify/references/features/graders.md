# Graders and CI

The local `scripts/graders_changed.py` tool identifies changes to verification files.
The repository no longer requires a separate status for those files.
`.github/workflows/checks.yml` runs `smoke.sh validate`, `tests` and `selftest` in CI.

- **Code:** `.github/**`, `scripts/**`, `.claude/skills/verify/**`, `.claude/skills/run-dotfiles/**`,
  `plugins/engineering/skills/review-loop/scripts/**`
- **Tests:** `smoke.sh selftest`: `scripts/canary.py` and its `--self-test`; for `.github/**`, `actionlint`.
- **Check:** the pull request names each changed grader, so the owner knows to read it.
