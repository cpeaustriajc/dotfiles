# dotfiles

- Keep skills concise and vendor-neutral. Prefer built-in capabilities and familiar terms.
- Keep project facts in the project. For project-specific references, copy the skill
  into the project and choose a location there. Avoid shipping a default `references/` tree.
- Check [scope](SCOPE.md) and [model choices](models/README.md) before adding a skill.
  Record evidence for prior art in [sources](SOURCES.md).
- Revisit guidance when frontier models change. Keep instructions that address observed failures.
- Use GitHub flow and verify before pushing. After edits, pick the relevant checks from
  [run-dotfiles](.claude/skills/run-dotfiles/SKILL.md). The repository checks live in `scripts/check_*.py`.
