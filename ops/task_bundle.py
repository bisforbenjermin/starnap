#!/usr/bin/env python3
"""Print one task as a single self-contained prompt that any LLM or person can work from.

For chat-only models (no repo access): paste the output into the chat, ask for a unified diff,
then apply it locally with `git apply` and open a PR. Agents with repo access can read the same
files directly; the bundle just saves them the hunt.

  python3 ops/task_bundle.py T-005               # Markdown to stdout
  python3 ops/task_bundle.py T-005 --max-bytes 200000
  python3 ops/task_bundle.py --list              # ready tasks whose dependencies are done

No third-party dependencies.
"""
from __future__ import annotations

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_tasks  # noqa: E402

ROOT = check_tasks.ROOT
FENCE = {".swift": "swift", ".py": "python", ".md": "markdown", ".json": "json", ".jsonl": "json",
         ".yml": "yaml", ".yaml": "yaml", ".csv": "csv", ".txt": "text"}

RULES = """\
## Rules (from AGENTS.md; they apply to every contributor, human or model)
- Change only the files listed under **May change**. Anything else, including any file under a
  guarded path, means stop and explain instead of editing.
- Enable the named disabled spec tests (remove `.disabled(...)`) and make them pass. Never delete,
  skip, weaken or loosen a test, assertion or tolerance.
- Numerical tests compare against committed fixtures, never against values the new code computes.
- Swift 6, strict concurrency, value types, `Sendable`. Pure Swift + Foundation unless the file name
  ends in `+Apple.swift`. Angles are `SkyAngle`; azimuth from true north, clockwise.
- No GPL/AGPL code or data. No new dependencies or data sources without asking.
- If the spec is ambiguous or seems wrong, say so and stop. Do not guess.
"""

REPLY = """\
## How to reply
1. Return a single unified diff (`git diff` format, paths relative to the repo root) that changes
   only the files under **May change**. Include new files in full.
2. Then a **Decision log**: agent/tool, provider and model; choices the spec did not dictate;
   sources used; what you could and could not verify.
The person applying it runs `git apply`, the verify command, and opens a PR with your Decision log.
"""


def task_by_id(task_id: str) -> dict:
    tasks, errors = check_tasks.load()
    for t in tasks:
        if t.get("id") == task_id:
            return t
    raise SystemExit(f"no task {task_id} in tasks/")


def body_of(task: dict) -> str:
    text = (check_tasks.TASKS / task["_file"]).read_text(encoding="utf-8")
    return text.split("\n---", 1)[1].split("\n", 1)[1] if text.startswith("---") else text


def bundle(task_id: str, max_bytes: int) -> str:
    t = task_by_id(task_id)
    out = [
        f"# Starnap task {t['id']}: {t['title']}",
        "",
        "Starnap is an open-source iOS app (Swift 6, SwiftPM) that labels everything in the sky the",
        "phone points at. Repo: https://github.com/bisforbenjermin/starnap. You are doing one small task.",
        "",
        f"- **Capability tier:** {t['model']} (see AGENTS.md: haiku = small, sonnet = mid, opus = frontier)",
        f"- **Verify with:** `{t['verify']}`",
        "- **May change:** " + ", ".join(f"`{x}`" for x in t.get("touches", [])),
        "- **Depends on (already merged):** " + (", ".join(t.get("depends_on", [])) or "nothing"),
        "",
        RULES,
        "## Task",
        body_of(t).strip(),
        "",
        "## Files you need (current contents on main)",
    ]
    used = sum(len(x) for x in out)
    skipped = []
    for rel in t.get("reads", []):
        path = ROOT / rel
        text = path.read_text(encoding="utf-8", errors="replace")
        block = f"\n### `{rel}`\n```{FENCE.get(path.suffix, '')}\n{text.rstrip()}\n```\n"
        if used + len(block) > max_bytes:
            skipped.append(rel)
            continue
        out.append(block)
        used += len(block)
    if skipped:
        out.append("\nNot included (size limit), read them in the repo: " + ", ".join(f"`{s}`" for s in skipped))
    out += ["", REPLY]
    return "\n".join(out)


def main(argv: list[str]) -> int:
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    if argv[0] == "--list":
        tasks, _ = check_tasks.load()
        for t in sorted(check_tasks.runnable(tasks, "fable"), key=check_tasks.order_key):
            print(f"{t['id']}\t{t['model']}\t{t['title']}")
        return 0
    max_bytes = int(argv[argv.index("--max-bytes") + 1]) if "--max-bytes" in argv else 120_000
    print(bundle(argv[0], max_bytes))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
