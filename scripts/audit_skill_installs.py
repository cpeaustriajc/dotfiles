"""Compare user-level skill payloads with this checkout. No network or writes."""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home()


def payload(folder):
    return {p.relative_to(folder): p.read_bytes() for p in folder.rglob("*")
            if p.is_file() and "evals" not in p.parts and p.name != "README.md"
            and not any(s.startswith(".") or s == "__pycache__"
                        for s in p.relative_to(folder).parts)}


def read(path):
    return json.loads(path.read_text()) if path.exists() else {}


def main():
    catalog = read(ROOT / ".claude-plugin/marketplace.json")["plugins"]
    failed = False
    for profile in (".agents/skills", ".gemini/config/skills", ".claude", ".claude.work"):
        root = HOME / profile
        installed = read(root / "plugins/installed_plugins.json").get("plugins", {})
        enabled = read(root / "settings.json").get("enabledPlugins", {})
        for plugin in catalog:
            name = plugin["name"]
            version = "linked"
            dest = root
            if profile.startswith(".claude"):
                key = name + "@dotfiles"
                rows = [r for r in installed.get(key, []) if r["scope"] == "user"]
                if len(rows) != 1 or not enabled.get(key):
                    print(profile, name, "missing, ambiguous or disabled")
                    failed = True
                    continue
                version = rows[0]["version"]
                dest = Path(rows[0]["installPath"]) / "skills"
            skills = sorted((ROOT / plugin["source"] / "skills").glob("*/SKILL.md"))
            stale = [s.parent.name for s in skills if
                     payload(s.parent) != payload(dest / s.parent.name)]
            print(profile, name, version, "differs: " + ", ".join(stale) if stale else "matches")
            failed |= bool(stale) or version not in ("linked", plugin["version"])
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
