#!/usr/bin/env python3
"""Unit tests for the pure planning logic in ops/task_issues.py (no network)."""
import datetime as dt
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_tasks  # noqa: E402
import task_issues as ti  # noqa: E402

failures = []


def check(name, cond):
    if not cond:
        failures.append(name)


tasks, errors = check_tasks.load()
check("queue valid", not errors)
actions = ti.plan_sync(tasks, [], "o/r")
open_ids = {t["id"] for t in tasks if t["status"] in ti.OPEN_STATES}
check("creates one issue per open task", {a["id"] for a in actions if a["op"] == "create"} == open_ids)

# Keep the example states independent of progress in the live queue.
defaults = dict(status="ready", model="sonnet", effort="high", verify="make verify")
tasks = [
    dict(defaults, id="P1a", title="Contracts", status="done", model="opus"),
    dict(defaults, id="P1b", title="Coordinates", model="opus", effort="max", depends_on=["P1a"]),
    dict(defaults, id="T-005", title="Extrapolation", depends_on=["P1a"]),
    dict(defaults, id="T-006", title="Merge", depends_on=["T-005"]),
]
actions = ti.plan_sync(tasks, [], "o/r")
check("no issue for done tasks", not any(a["id"] == "P1a" for a in actions))
t005 = next(a for a in actions if a["id"] == "T-005")
check("marker in body", "<!-- starnap-task: T-005 -->" in t005["body"])
check("available when deps done", "available" in t005["labels"])
t006 = next(a for a in actions if a["id"] == "T-006")
check("blocked when deps open", "blocked" in t006["labels"])
# Synthetic task, so the check does not depend on which tasks are still open in the live queue.
synthetic = {"id": "T-999", "title": "Synthetic", "status": "ready", "model": "opus", "effort": "max",
             "depends_on": [], "reads": [], "verify": "make verify", "touches": ["docs/**"]}
check("max effort label", "effort:max" in ti.plan_sync([synthetic], [], "o/r")[0]["labels"])

# idempotent: existing issues identical -> no actions for them
existing = [{"number": n, "state": "open", "title": a["title"], "body": a["body"],
             "labels": [{"name": l} for l in a["labels"]]} for n, a in enumerate(actions, 1)]
check("sync is idempotent", ti.plan_sync(tasks, existing, "o/r") == [])
# claimed label survives a sync
existing[0]["labels"].append({"name": "claimed"})
check("claimed label kept", ti.plan_sync(tasks, existing, "o/r") == [])
# A single sync closes the completed prerequisite and releases the dependent task.
completed = [dict(t, status="done") if t["id"] == "T-005" else t for t in tasks]
changes = {a["id"]: a for a in ti.plan_sync(completed, existing, "o/r")}
check("completed prerequisite closes", changes.get("T-005", {}).get("op") == "close")
released = changes.get("T-006", {})
check("dependent becomes available", released.get("op") == "update"
      and "available" in released["labels"] and "blocked" not in released["labels"])

# done task with open issue -> close
done_issue = [{"number": 99, "state": "open", "title": "x", "body": "<!-- starnap-task: P1a -->", "labels": []}]
check("closes issue of done task", any(a["op"] == "close" and a["id"] == "P1a"
                                       for a in ti.plan_sync(tasks, done_issue, "o/r")))

now = dt.datetime(2026, 12, 17, tzinfo=dt.timezone.utc)
free = {"labels": [{"name": "task"}, {"name": "available"}], "assignees": []}
check("claim free task", ti.plan_command("/claim", "ana", "NONE", free, False, now)["ok"])
check("claim blocked task refused", not ti.plan_command("/claim", "ana", "NONE",
      {"labels": [{"name": "blocked"}], "assignees": []}, False, now)["ok"])
taken = {"labels": [{"name": "claimed"}], "assignees": [{"login": "bo"}]}
check("claim taken task refused", not ti.plan_command("/claim please", "ana", "NONE", taken, False, now)["ok"])
check("claim with open PR refused", not ti.plan_command("/claim", "ana", "NONE", free, True, now)["ok"])
check("release by claimer", ti.plan_command("/release", "bo", "NONE", taken, False, now)["ok"])
check("release by stranger refused", not ti.plan_command("/release", "ana", "NONE", taken, False, now)["ok"])
check("release by maintainer", ti.plan_command("/release", "owner", "OWNER", taken, False, now)["ok"])
check("other comments ignored", ti.plan_command("nice work", "ana", "NONE", free, False, now).get("action") == "ignore")
check("claim expires", ti.claim_expired(now - dt.timedelta(hours=73), now, False))
check("claim with PR never expires", not ti.claim_expired(now - dt.timedelta(hours=500), now, True))
check("fresh claim kept", not ti.claim_expired(now - dt.timedelta(hours=5), now, False))

if failures:
    print("task_issues self-test FAILED: " + ", ".join(failures))
    sys.exit(1)
print("task_issues self-test OK")
