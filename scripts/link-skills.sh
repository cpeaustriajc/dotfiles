#!/usr/bin/env bash
# Symlinks the shipped skills for agents that read a skills folder (default ~/.agents/skills).
# Never point it at ~/.claude/skills: the plugin already lists them there, and a link lists each twice.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
target="${1:-$HOME/.agents/skills}"
# Resolve parent symlinks even if the final directory has not been created.
python3 -I - "$target" <<'PYTHON'
from pathlib import Path
import sys
target = Path(sys.argv[1]).resolve()
for profile in ('.claude', '.claude.personal', '.claude.work'):
    if target == (Path.home() / profile / 'skills').resolve():
        sys.exit('Claude already lists plugin skills. Choose a different destination.')
PYTHON
mkdir -p "$target"
for dir in "$root"/plugins/*/skills/*/; do
  name="$(basename "$dir")"
  dest="$target/$name"
  if [[ -e "$dest" || -L "$dest" ]]; then
    [[ "$dest" -ef "$dir" ]] && continue
    echo "Keeping existing $dest. Move it before linking." >&2
    exit 1
  fi
  ln -s "${dir%/}" "$dest"
  echo "linked $name -> $target/$name"
done
