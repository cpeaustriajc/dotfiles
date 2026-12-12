"""Run offline behavior checks. Leave judgment about prose to manual review."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def expect(condition, message):
    if not condition:
        raise SystemExit(message)


def check_cases(root):
    cases = sorted(root.glob("plugins/*/skills/*/evals/*"))
    count = 0
    for case in cases:
        if not case.is_dir() or case.name.startswith(".") or case.name == "results":
            continue
        for name in ("prompt.md", "review.md"):
            path = case / name
            expect(path.is_file() and path.read_text().strip(), f"missing or empty {path}")
        for grader in (case / "graders").glob("*.md"):
            expect("type: llm" not in grader.read_text(), f"model grader in {case}")
        count += 1
    expect(count, "no review cases found")
    print(f"{count} manual cases present (unscored)")


def check_memory(tmp):
    binary = tmp / "dossier"
    subprocess.run(["go", "build", "-mod=readonly", "-o", binary, "."],
                   cwd=ROOT / "dossier", check=True, env=dict(os.environ, GOPROXY="off", GOTOOLCHAIN="local"))
    env = {"PATH": os.environ["PATH"], "HOME": str(tmp), "XDG_STATE_HOME": str(tmp / "state")}
    a, b = tmp / "first", tmp / "second"
    for repo in (a, b):
        subprocess.run(["git", "init", "-q", repo], check=True, env=env)

    def run(*args, cwd=a):
        return subprocess.check_output([binary, *args], cwd=cwd, env=env, text=True)

    first = run("observe", "build 42", "cache eviction helped").strip()
    expect(not run("recall", "cache"), "pending note leaked into recall")
    reviewed = run("consolidate", first, "test 1", "cache key omits lockfile").strip()
    expect(str(json.loads(run("recall", "lockfile"))["id"]) == reviewed, "lost reviewed note")
    expect(not run("history", cwd=b), "memory leaked between repositories")
    run("observe", "test 2", "cache key includes lockfile")
    before = run("history")
    packet = json.loads(run("dream"))
    expect(len(packet["groups"]) == 2, "dream dropped opposing evidence")
    expect(run("history") == before, "dream changed records")
    for client in ("claude", "codex", "agy"):
        reminder = run("hook", client)
        expect("dossier recall" in reminder and "lockfile" not in reminder, f"bad {client} reminder")
    run("retire", reviewed)
    expect(not run("recall", "cache"), "stale note remained searchable")
    print("memory lifecycle, isolation and reminders passed")


if __name__ == "__main__":
    check_cases(ROOT)
    with tempfile.TemporaryDirectory() as directory:
        check_memory(Path(directory))
