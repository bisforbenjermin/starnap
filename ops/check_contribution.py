#!/usr/bin/env python3
"""Verify a pull request the same way no matter who or what wrote it (any LLM, agent or person).

Run by .github/workflows/contribution-check.yml from a checkout of the BASE branch, so a PR cannot
change the rules it is checked against. The PR's own files are read from a second checkout.

  python3 ops/check_contribution.py --pr-root pr/ --files files.json --title "T-005: ..." \
      --branch task/T-005-x --body-file body.md [--summary $GITHUB_STEP_SUMMARY]

files.json is the GitHub "list pull request files" response ([{filename, status, previous_filename}]).
Exit 0 = all checks pass. Checks:
  1. scope      task PRs change only the task's `touches` (+ its own task file); cheap-tier tasks
                never touch guarded paths; nobody commits tasks/TASKS.md
  2. tests      no @Test removed; task PRs (non-design) add no `.disabled(` and delete no test file
  3. log        the PR body's Decision log names the agent/tool, the model, and what was verified
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import autopilot  # noqa: E402
import check_tasks  # noqa: E402

BASE = check_tasks.ROOT
TASK_RE = re.compile(r"^(T-\d+|P\d[a-z])\b")
BRANCH_RE = re.compile(r"^task/(T-\d+|P\d[a-z])(?:-|$)")
def _field(label: str) -> re.Pattern:
    # "- Label (hint): value", optionally bold, value may continue on indented lines below.
    return re.compile(r"^[ \t]*[-*][ \t]*\**" + label + r"[^:\n]*:\**(.*(?:\n[ \t]+\S.*)*)", re.I | re.M)


LOG_FIELDS = {
    "agent": _field(r"Agent\s*/\s*tool"),
    "model": _field(r"Model and effort"),
    "verified": _field(r"What I verified"),
}


def arg(argv, name, default=""):
    return argv[argv.index(name) + 1] if name in argv else default


def task_id_of(title: str, branch: str) -> str:
    m = TASK_RE.match(title.strip()) or BRANCH_RE.match(branch)
    return m.group(1) if m else ""


def count(root: pathlib.Path, needle: str) -> int:
    tests = root / "Tests"
    if not tests.exists():
        return 0
    return sum(p.read_text(encoding="utf-8", errors="replace").count(needle) for p in tests.rglob("*.swift"))


def filled(value: str) -> bool:
    v = re.sub(r"<!--.*?-->", "", value).strip()
    return bool(v) and v not in ("-", "n/a", "N/A", "TODO", "tbd", "TBD")


def check(pr_root: pathlib.Path, files: list[dict], title: str, branch: str, body: str) -> list[tuple[str, bool, str]]:
    results: list[tuple[str, bool, str]] = []
    changed = [f["filename"] for f in files] + [f["previous_filename"] for f in files if f.get("previous_filename")]
    tid = task_id_of(title, branch)
    task = None
    if tid:
        path = check_tasks.TASKS / f"{tid}.md"
        if path.exists():
            task = check_tasks.parse_frontmatter(path)
        else:
            results.append(("scope", False, f"PR names task {tid}, but tasks/{tid}.md does not exist on main"))

    # 1. scope
    if task:
        allowed = list(task.get("touches", [])) + [f"tasks/{tid}.md"]
        outside = sorted({c for c in changed if not any(autopilot.matches(c, g) for g in allowed)})
        guarded = sorted({c for c in changed for g in autopilot.guarded_globs() if autopilot.matches(c, g)})
        problems = []
        if outside:
            problems.append("outside the task's touches: " + ", ".join(outside[:8]))
        if guarded and task.get("model") in ("haiku", "sonnet"):
            problems.append("guarded paths in a " + task["model"] + "-tier task: " + ", ".join(guarded[:8]))
        if "tasks/TASKS.md" in changed:
            problems.append("tasks/TASKS.md is generated on main; drop it from the PR")
        note = f"task {tid} ({task.get('model')} tier)"
        if guarded and not problems:
            note += "; changes guarded paths, so a maintainer merges it"
        results.append(("scope", not problems, "; ".join(problems) or note))
    elif not tid:
        msg = "no task id in the title (`T-005: ...`) or branch (`task/T-005-...`); a maintainer reviews scope by hand"
        bad = "tasks/TASKS.md" in changed
        results.append(("scope", not bad, "tasks/TASKS.md is generated on main; drop it from the PR" if bad else msg))

    # 2. tests
    base_tests, head_tests = count(BASE, "@Test"), count(pr_root, "@Test")
    base_dis, head_dis = count(BASE, ".disabled("), count(pr_root, ".disabled(")
    deleted = sorted(f["filename"] for f in files if f["status"] == "removed" and f["filename"].startswith("Tests/"))
    design = bool(task and task.get("prompt"))
    problems = []
    if head_tests < base_tests:
        problems.append(f"@Test count fell from {base_tests} to {head_tests}")
    if not design and head_dis > base_dis:
        problems.append(f"disabled tests rose from {base_dis} to {head_dis} (only design tasks may add specs)")
    if not design and deleted:
        problems.append("test files deleted: " + ", ".join(deleted))
    results.append(("tests", not problems, "; ".join(problems)
                    or f"@Test {base_tests}→{head_tests}, disabled {base_dis}→{head_dis}"))

    # 3. decision log
    section = body.split("## Decision log", 1)[1] if "## Decision log" in body else ""
    section = re.split(r"\n## ", section, maxsplit=1)[0]
    missing = [k for k, rx in LOG_FIELDS.items() if not (m := rx.search(section)) or not filled(m.group(1))]
    if not section:
        results.append(("log", False, "PR body has no `## Decision log` section (use the PR template)"))
    else:
        results.append(("log", not missing, "missing or empty: " + ", ".join(missing) if missing
                        else "agent, model and verification recorded"))
    return results


def main(argv: list[str]) -> int:
    pr_root = pathlib.Path(arg(argv, "--pr-root", "."))
    files = json.loads(pathlib.Path(arg(argv, "--files")).read_text())
    body = pathlib.Path(arg(argv, "--body-file")).read_text(encoding="utf-8") if "--body-file" in argv else ""
    results = check(pr_root, files, arg(argv, "--title"), arg(argv, "--branch"), body)
    lines = ["## Contribution check", "", "| Check | Result | Detail |", "|---|---|---|"]
    for name, ok, detail in results:
        lines.append(f"| {name} | {'pass' if ok else '**fail**'} | {detail} |")
    lines += ["", "Rules: AGENTS.md. Every contributor, human or model, is checked the same way."]
    report = "\n".join(lines)
    print(report)
    if "--summary" in argv and arg(argv, "--summary"):
        with open(arg(argv, "--summary"), "a", encoding="utf-8") as fh:
            fh.write(report + "\n")
    return 0 if all(ok for _, ok, _ in results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
