#!/usr/bin/env python3
"""Autopilot decisions for the hands-off pipeline. Pure functions over the repo checkout; the
GitHub workflows gather PR/label data with `gh api` and pass it in, so this file needs no network.

  python3 ops/autopilot.py next --open-task-ids T-001,P1a --triage-prs 12,15 [--max-tier opus]
      -> JSON: {"kind": "triage", "pr": 12, "tier": "opus", "effort": "high"}
             | {"kind": "task", "id": "T-002", "tier": "sonnet", "effort": "high"}
             | {"kind": "idle", "reason": "..."}

  python3 ops/autopilot.py gate --task T-002 --files changed.txt
      -> JSON: {"auto": true, "reviewer": "claude-opus-5-5", "reasons": []}
             | {"auto": false, "reviewer": null, "reasons": ["touches guarded path ops/**", ...]}

Policy (ops/EXECUTION.md#autopilot):
  - Escalations are triaged first (Opus, high), then ready tasks in queue order.
  - A task PR merges automatically after CI passes AND an automated review by a stronger model
    approves, unless it touches a guarded path, comes from a max-effort or user-decision prompt,
    or changes files outside its declared `touches`. Those wait for a human merge.
"""
from __future__ import annotations

import fnmatch
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_tasks  # noqa: E402

ROOT = check_tasks.ROOT
REVIEWER = {
    "haiku": "claude-opus-5-5",
    "sonnet": "claude-opus-5-5",
    "opus": "claude-fable-5-2",
}


def matches(path: str, glob: str) -> bool:
    if glob.endswith("/**"):
        base = glob[:-3]
        return path == base or path.startswith(base + "/")
    return fnmatch.fnmatchcase(path, glob)


def guarded_globs() -> list[str]:
    lines = check_tasks.GUARDED.read_text(encoding="utf-8").splitlines()
    return [g.strip() for g in lines if g.strip() and not g.startswith("#")]


def csv(value: str) -> list[str]:
    return [v.strip() for v in value.split(",") if v.strip()]


def arg(argv: list[str], name: str, default: str = "") -> str:
    return argv[argv.index(name) + 1] if name in argv and argv.index(name) + 1 < len(argv) else default


def decide_next(open_task_ids: list[str], triage_prs: list[int], max_tier: str) -> dict:
    if triage_prs:
        return {"kind": "triage", "pr": min(triage_prs), "tier": "opus", "effort": "high"}
    tasks, errors = check_tasks.load()
    check_tasks.validate(tasks, errors)
    if errors:
        return {"kind": "idle", "reason": "task queue invalid: " + "; ".join(errors[:3])}
    candidates = sorted(check_tasks.runnable(tasks, max_tier), key=check_tasks.order_key)
    candidates = [t for t in candidates if t["id"] not in open_task_ids]
    if not candidates:
        return {"kind": "idle", "reason": "no ready task (waiting on merges, escalations or new tasks)"}
    t = candidates[0]
    return {"kind": "task", "id": t["id"], "tier": t["model"], "effort": t["effort"]}


def prompt_meta(task: dict) -> dict:
    prompt = task.get("prompt")
    if not prompt:
        return {}
    path = ROOT / prompt
    return check_tasks.parse_frontmatter(path) if path.exists() else {}


def decide_gate(task_id: str, changed: list[str]) -> dict:
    reasons: list[str] = []
    path = check_tasks.TASKS / f"{task_id}.md"
    if not path.exists():
        return {"auto": False, "reviewer": None, "reasons": [f"no task file tasks/{task_id}.md on main"]}
    task = check_tasks.parse_frontmatter(path)
    model, effort = task.get("model", ""), task.get("effort", "")
    pmeta = prompt_meta(task)

    if model not in REVIEWER:
        reasons.append(f"task model is {model or 'missing'}; only haiku, sonnet and opus PRs can auto-merge")
    if effort == "max" or pmeta.get("effort") == "max":
        reasons.append("max-effort design work always gets a human merge")
    if pmeta.get("needs_user_decision"):
        reasons.append("prompt needs a user decision: " + pmeta["needs_user_decision"])

    for f in changed:
        for g in guarded_globs():
            if matches(f, g):
                reasons.append(f"changes guarded path {f} ({g})")
                break

    if model in ("haiku", "sonnet"):
        allowed = list(task.get("touches", [])) + [f"tasks/{task_id}.md"]
        outside = [f for f in changed if not any(matches(f, g) for g in allowed)]
        if outside:
            reasons.append("changes files outside the task's touches: " + ", ".join(outside[:5]))
    if "tasks/TASKS.md" in changed:
        reasons.append("task PRs must not commit tasks/TASKS.md (it is generated on main)")

    auto = not reasons
    return {"auto": auto, "reviewer": REVIEWER.get(model) if auto else None, "reasons": reasons}


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    if argv[0] == "next":
        triage = [int(p) for p in csv(arg(argv, "--triage-prs"))]
        result = decide_next(csv(arg(argv, "--open-task-ids")), triage, arg(argv, "--max-tier", "opus"))
    elif argv[0] == "gate":
        files_path = arg(argv, "--files")
        changed = [line.strip() for line in pathlib.Path(files_path).read_text().splitlines() if line.strip()]
        result = decide_gate(arg(argv, "--task"), changed)
    else:
        print(__doc__)
        return 2
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
