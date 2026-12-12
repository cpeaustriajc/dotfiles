#!/usr/bin/env bash
# Maps the diff against a base (default origin/main) to features, one line each: feature<TAB>command.
set -uo pipefail
base="${1:-origin/main}"
root="$(git rev-parse --show-toplevel)" && cd "$root" || exit 2
files="$(git diff --name-only "$base"...HEAD && git diff --name-only && git diff --name-only --cached && git ls-files --others --exclude-standard)" || {
  printf 'selection\techo "BLOCKED: cannot read diff or base"; exit 2\n'
  exit 2
}
files="$(printf '%s\n' "$files" | sort -u | sed '/^$/d')"
[[ -z "$files" ]] && { echo "no changes against $base"; exit 0; }
# Check the guidance even when no specialized feature matches. The base may predate it.
printf 'guidance\tpython3 -I scripts/check_guidance.py\n'
grep -qE '^plugins/|^\.claude/skills/|^scripts/' <<< "$files" && printf 'skills\t.claude/skills/run-dotfiles/smoke.sh tests\n'
grep -qE '^home/claude/hooks/' <<< "$files" && printf 'home hooks\tfor t in home/claude/hooks/tests/*.test.sh; do bash "$t" || exit 1; done\n'
grep -qE '\.claude-plugin/|README\.md$|^scripts/(test_)?check_readmes\.py$' <<< "$files" && printf 'manifests\tclaude plugin validate .\n'
# Graders: the files that judge a change (scripts/graders_changed.py). Prove they still go red.
# A changed test file alone still runs the canary: a forged result line fools results.py, not the canary.
grep -qE '^\.github/|^scripts/|^\.claude/skills/(verify|run-dotfiles)/|^plugins/engineering/skills/review-loop/scripts/' <<< "$files" \
  && printf 'graders\t.claude/skills/run-dotfiles/smoke.sh selftest\n' \
  || { grep -qE '(^|/)test_[^/]*\.(py|sh)$|\.test\.(sh|ts)$' <<< "$files" && printf 'canary\tpython3 -I scripts/canary.py\n'; }
grep -qE '^\.github/' <<< "$files" && printf 'ci\tcommand -v actionlint >/dev/null || { echo "BLOCKED: actionlint is not installed (brew install actionlint)"; exit 2; }; actionlint .github/workflows/*.yml && echo "actionlint ok" && python3 -m json.tool .github/rulesets/main.json >/dev/null && echo "ruleset ok"\n'
exit 0
