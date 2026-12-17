#!/usr/bin/env python3
"""Validate the task queue and (with --write) regenerate tasks/TASKS.md.

No third-party dependencies: runs anywhere python3 does (CI, Linux containers, macOS).

Usage:
  python3 ops/check_tasks.py               # validate; exit 1 on problems
  python3 ops/check_tasks.py --write       # validate and rewrite tasks/TASKS.md
  python3 ops/check_tasks.py --check-index # also fail if tasks/TASKS.md is stale
  python3 ops/check_tasks.py --next sonnet   # print the id of the next task a sonnet runner may take
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TASKS = ROOT / "tasks"
INDEX = TASKS / "TASKS.md"
GUARDED = ROOT / "ops" / "guarded-paths.txt"

TIERS = ["haiku", "sonnet", "opus", "fable"]
EFFORTS = ["low", "medium", "high", "xhigh", "max"]
STATUSES = ["ready", "in-progress", "done", "needs-escalation", "cancelled"]
REQUIRED = ["id", "title", "status", "model", "effort", "depends_on", "reads", "verify", "touches"]


def parse_frontmatter(path: pathlib.Path) -> dict:
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---\n"):
        raise ValueError("missing frontmatter")
    end = text.index("\n---", 4)
    meta: dict = {}
    for raw in text[4:end].splitlines():
        if not raw.strip() or raw.lstrip().startswith("#") or raw.startswith(" "):
            continue
        key, _, value = raw.partition(":")
        value = value.strip()
        if value.startswith("[") and value.endswith("]"):
            meta[key.strip()] = [v.strip() for v in value[1:-1].split(",") if v.strip()]
        else:
            meta[key.strip()] = value
    return meta


def prefix(glob: str) -> str:
    return glob.split("*", 1)[0].rstrip("/")


def overlaps(a: str, b: str) -> bool:
    pa, pb = prefix(a), prefix(b)
    return pa == pb or pa.startswith(pb + "/") or pb.startswith(pa + "/") or not pa or not pb


def load() -> tuple[list[dict], list[str]]:
    tasks, errors = [], []
    for path in sorted(TASKS.glob("*.md")):
        if path.name in ("TASKS.md", "_TEMPLATE.md", "README.md"):
            continue
        try:
            meta = parse_frontmatter(path)
        except ValueError as exc:
            errors.append(f"{path.name}: {exc}")
            continue
        meta["_file"] = path.name
        tasks.append(meta)
    return tasks, errors


def validate(tasks: list[dict], errors: list[str]) -> None:
    guarded = [g.strip() for g in GUARDED.read_text().splitlines() if g.strip() and not g.startswith("#")]
    ids = {t.get("id") for t in tasks}
    for t in tasks:
        name = t["_file"]
        for key in REQUIRED:
            if key not in t:
                errors.append(f"{name}: missing '{key}'")
        if t.get("id") and name != f"{t['id']}.md":
            errors.append(f"{name}: file name must be {t['id']}.md")
        if t.get("status") not in STATUSES:
            errors.append(f"{name}: status must be one of {STATUSES}")
        if t.get("model") not in TIERS:
            errors.append(f"{name}: model must be one of {TIERS}")
        if t.get("effort") not in EFFORTS:
            errors.append(f"{name}: effort must be one of {EFFORTS}")
        for dep in t.get("depends_on", []):
            if dep not in ids:
                errors.append(f"{name}: unknown dependency {dep}")
        if t.get("model") in ("haiku", "sonnet"):
            for touched in t.get("touches", []):
                for g in guarded:
                    if overlaps(touched, g):
                        errors.append(f"{name}: {t['model']} task touches guarded path {g}; use model: opus")
        if "reads" in t and not isinstance(t["reads"], list):
            errors.append(f"{name}: reads must be a [list] of files")
        for r in t.get("reads", []) if isinstance(t.get("reads"), list) else []:
            if not (ROOT / r).is_file():
                errors.append(f"{name}: reads file {r} not found")
        if "verify" in t and not t["verify"]:
            errors.append(f"{name}: verify must be a shell command")
        if t.get("prompt") and not (ROOT / t["prompt"]).exists():
            errors.append(f"{name}: prompt file {t['prompt']} not found")
    # cycle check
    graph = {t["id"]: t.get("depends_on", []) for t in tasks if "id" in t}
    seen, stack = set(), set()

    def visit(node: str) -> None:
        if node in stack:
            errors.append(f"dependency cycle through {node}")
            return
        if node in seen:
            return
        stack.add(node)
        for dep in graph.get(node, []):
            visit(dep)
        stack.discard(node)
        seen.add(node)

    for node in graph:
        visit(node)


def runnable(tasks: list[dict], tier: str) -> list[dict]:
    done = {t["id"] for t in tasks if t.get("status") == "done"}
    limit = TIERS.index(tier)
    return [
        t for t in tasks
        if t.get("status") == "ready"
        and all(d in done for d in t.get("depends_on", []))
        and TIERS.index(t.get("model", "fable")) <= limit
    ]


def order_key(t: dict) -> tuple:
    # Lower priority number first; then P-tasks (design) before T-tasks; then id.
    return (int(t.get("priority", 50) or 50), 0 if t["id"].startswith("P") else 1, t["id"])


def render(tasks: list[dict]) -> str:
    lines = [
        "# Task queue",
        "",
        "Generated by `python3 ops/check_tasks.py --write` from the files in this folder. Do not edit by hand:",
        "edit the task file, then regenerate. Runners take the first **Next up** row their tier allows.",
        "",
        "## Next up",
        "",
    ]
    for tier in ("haiku", "sonnet", "opus"):
        nxt = sorted(runnable(tasks, tier), key=order_key)
        nxt = [t for t in nxt if t["model"] == tier] or []
        lines.append(f"- **{tier}**: " + (", ".join(f"[{t['id']}]({t['_file']})" for t in nxt[:5]) or "nothing ready"))
    lines += ["", "## All tasks", "", "| ID | Title | Status | Model | Effort | Depends on |", "|---|---|---|---|---|---|"]
    for t in sorted(tasks, key=lambda t: t["id"]):
        deps = ", ".join(t.get("depends_on", [])) or "–"
        lines.append(f"| [{t['id']}]({t['_file']}) | {t['title']} | {t['status']} | {t['model']} | {t['effort']} | {deps} |")
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    tasks, errors = load()
    validate(tasks, errors)
    if "--next" in argv:
        tier = argv[argv.index("--next") + 1]
        nxt = sorted(runnable(tasks, tier), key=order_key)
        print(nxt[0]["id"] if nxt else "")
        return 0
    if errors:
        print("Task queue problems:\n  " + "\n  ".join(errors))
        return 1
    rendered = render(tasks)
    if "--write" in argv:
        INDEX.write_text(rendered, encoding="utf-8")
        print(f"wrote {INDEX.relative_to(ROOT)} ({len(tasks)} tasks)")
        return 0
    # TASKS.md is regenerated on main by .github/workflows/tasks-index.yml, so task PRs never
    # touch it (that would make every pair of open task PRs conflict). Staleness is opt-in.
    if "--check-index" in argv and (not INDEX.exists() or INDEX.read_text(encoding="utf-8") != rendered):
        print("tasks/TASKS.md is stale: run python3 ops/check_tasks.py --write")
        return 1
    print(f"task queue OK ({len(tasks)} tasks)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
