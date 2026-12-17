#!/usr/bin/env python3
"""Mirror the task queue into GitHub issues so anyone (any LLM agent, tool or person) can find,
claim and discuss a task there. tasks/*.md stays the source of truth; issues are the claim board.

  python3 ops/task_issues.py sync               # create/update/close issues, expire stale claims
  python3 ops/task_issues.py command            # handle /claim or /release (env: ISSUE, LOGIN, ASSOC, BODY)
  python3 ops/task_issues.py claimed            # print ids of tasks currently claimed (for the autopilot)
  python3 ops/task_issues.py claim-for-bot ID   # mark a task claimed by the autopilot runner

Needs `gh` with GH_TOKEN (issues: write) and REPO=owner/name. Planning logic is pure (plan_* functions)
and is unit-tested in ops/test_task_issues.py.
"""
from __future__ import annotations

import datetime as dt
import json
import os
import pathlib
import re
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_tasks  # noqa: E402

MARKER = re.compile(r"<!-- starnap-task: (\S+) -->")
CLAIM_HOURS = 72
OPEN_STATES = {"ready", "in-progress", "needs-escalation"}
LABELS = {
    "task": "1d76db", "available": "0e8a16", "blocked": "bfd4f2", "claimed": "fbca04",
    "tier:haiku": "c5def5", "tier:sonnet": "bfdadc", "tier:opus": "d4c5f9", "effort:max": "b60205",
}


# ---------- pure planning ----------

def render(task: dict, done: set[str], repo: str) -> tuple[str, str, list[str]]:
    tid = task["id"]
    blob = f"https://github.com/{repo}/blob/main"
    deps = task.get("depends_on", [])
    waiting = [d for d in deps if d not in done]
    title = f"[{tid}] {task['title']}"
    reads = "\n".join(f"- [`{r}`]({blob}/{r})" for r in task.get("reads", []))
    touches = ", ".join(f"`{t}`" for t in task.get("touches", []))
    design = bool(task.get("prompt"))
    lines = [
        f"<!-- starnap-task: {tid} -->",
        f"Mirror of [`tasks/{tid}.md`]({blob}/tasks/{tid}.md), which is the source of truth.",
        "",
        "| Tier | Effort | Depends on | Status |",
        "|---|---|---|---|",
        f"| {task['model']} | {task['effort']} | {', '.join(deps) or 'nothing'} | "
        + (f"waiting on {', '.join(waiting)}" if waiting else task["status"]) + " |",
        "",
        f"**May change:** {touches}",
        f"**Verify:** `{task['verify']}`",
        "",
        "**Read first:**",
        reads,
        "",
        "### Pick it up (any agent, model or person)",
        "1. Comment `/claim` to reserve it for 72 hours. `/release` gives it back.",
        "2. Agent with repo access: read `AGENTS.md`, then the task file.",
        f"   Chat-only model: run `python3 ops/task_bundle.py {tid}`, paste the output, apply the diff it returns.",
        f"3. Open a PR titled `{tid}: {task['title']}` from a branch `task/{tid}-<slug>`, with the Decision log filled in.",
        "   CI checks scope, tests and the Decision log the same way for every contributor.",
    ]
    if design or task["model"] == "opus":
        lines += ["", "This is a design task (frontier-model tier). Its PR always gets a maintainer merge."]
    labels = ["task", f"tier:{task['model']}", "blocked" if waiting else "available"]
    if task["effort"] == "max":
        labels.append("effort:max")
    return title, "\n".join(lines), labels


def plan_sync(tasks: list[dict], issues: list[dict], repo: str) -> list[dict]:
    """Return actions: create / update / close, given task files and existing task issues."""
    done = {t["id"] for t in tasks if t.get("status") == "done"}
    by_id = {}
    for i in issues:
        m = MARKER.search(i.get("body") or "")
        if m:
            by_id.setdefault(m.group(1), i)
    actions = []
    for t in sorted(tasks, key=lambda t: t["id"]):
        issue = by_id.get(t["id"])
        if t.get("status") in OPEN_STATES:
            title, body, labels = render(t, done, repo)
            keep = [l["name"] for l in (issue or {}).get("labels", []) if l["name"] == "claimed"]
            want = sorted(set(labels + keep))
            if not issue:
                actions.append({"op": "create", "id": t["id"], "title": title, "body": body, "labels": want})
            elif (issue["state"] != "open" or issue["title"] != title or (issue.get("body") or "") != body
                  or sorted(l["name"] for l in issue.get("labels", [])) != want):
                actions.append({"op": "update", "id": t["id"], "number": issue["number"], "title": title,
                                "body": body, "labels": want, "reopen": issue["state"] != "open"})
        elif issue and issue["state"] == "open":
            actions.append({"op": "close", "id": t["id"], "number": issue["number"], "status": t.get("status")})
    return actions


def plan_command(text: str, login: str, assoc: str, issue: dict, open_pr_for_task: bool,
                 now: dt.datetime) -> dict:
    """Decide the reply to a /claim or /release comment."""
    cmd = text.strip().split()[0].lower() if text.strip() else ""
    labels = {l["name"] for l in issue.get("labels", [])}
    assignees = [a["login"] for a in issue.get("assignees", [])]
    maintainer = assoc in ("OWNER", "MEMBER", "COLLABORATOR")
    if cmd == "/claim":
        if "blocked" in labels:
            return {"ok": False, "reply": "This task is still waiting on its dependencies. Pick one labeled `available`."}
        if "claimed" in labels and login not in assignees:
            who = ", ".join(assignees) or "the autopilot runner"
            return {"ok": False, "reply": f"Already claimed by {who}. Claims lapse after {CLAIM_HOURS} hours without a PR."}
        if open_pr_for_task:
            return {"ok": False, "reply": "A PR for this task is already open. Review or help there instead."}
        until = (now + dt.timedelta(hours=CLAIM_HOURS)).strftime("%Y-%m-%d %H:%M UTC")
        return {"ok": True, "action": "claim", "reply":
                f"Claimed by @{login} until {until}. Open a PR within {CLAIM_HOURS} hours or the claim lapses; "
                "`/release` gives it back. Read `AGENTS.md` first."}
    if cmd == "/release":
        if login in assignees or maintainer:
            return {"ok": True, "action": "release", "reply": "Released. The task is available again."}
        return {"ok": False, "reply": "Only the claimer or a maintainer can release this task."}
    return {"ok": False, "action": "ignore", "reply": ""}


def claim_expired(claimed_at: dt.datetime | None, now: dt.datetime, has_pr: bool) -> bool:
    return bool(claimed_at) and not has_pr and now - claimed_at > dt.timedelta(hours=CLAIM_HOURS)


# ---------- GitHub I/O ----------

def gh(*args: str, data: dict | None = None) -> object:
    cmd = ["gh", "api", *args]
    if data is not None:
        cmd += ["--input", "-"]
    out = subprocess.run(cmd, input=json.dumps(data) if data is not None else None,
                         capture_output=True, text=True, check=True).stdout
    return json.loads(out) if out.strip() else None


def repo() -> str:
    return os.environ["REPO"]


def task_issues(state: str = "all") -> list[dict]:
    out, page = [], 1
    while True:
        batch = gh(f"repos/{repo()}/issues?state={state}&labels=task&per_page=100&page={page}")
        out += [i for i in batch if "pull_request" not in i]
        if len(batch) < 100:
            return out
        page += 1


def ensure_labels() -> None:
    for name, color in LABELS.items():
        try:
            gh(f"repos/{repo()}/labels", "-X", "POST", "-f", f"name={name}", "-f", f"color={color}")
        except subprocess.CalledProcessError:
            pass


def open_task_prs() -> set[str]:
    prs = gh(f"repos/{repo()}/pulls?state=open&per_page=100")
    ids = set()
    for p in prs:
        m = re.match(r"^(T-\d+|P\d[a-z])\b", p["title"]) or re.match(r"^task/(T-\d+|P\d[a-z])(?:-|$)", p["head"]["ref"])
        if m:
            ids.add(m.group(1))
    return ids


def claimed_at(number: int) -> dt.datetime | None:
    events = gh(f"repos/{repo()}/issues/{number}/events?per_page=100")
    stamps = [e["created_at"] for e in events if e.get("event") == "labeled" and e.get("label", {}).get("name") == "claimed"]
    return dt.datetime.fromisoformat(stamps[-1].replace("Z", "+00:00")) if stamps else None


def comment(number: int, text: str) -> None:
    gh(f"repos/{repo()}/issues/{number}/comments", data={"body": text})


def task_id(issue: dict) -> str:
    m = MARKER.search(issue.get("body") or "")
    return m.group(1) if m else ""


def cmd_sync() -> int:
    ensure_labels()
    tasks, errors = check_tasks.load()
    check_tasks.validate(tasks, errors)
    if errors:
        print("task queue invalid; not syncing:\n  " + "\n  ".join(errors))
        return 1
    issues = task_issues()
    for a in plan_sync(tasks, issues, repo()):
        if a["op"] == "create":
            gh(f"repos/{repo()}/issues", data={"title": a["title"], "body": a["body"], "labels": a["labels"]})
        elif a["op"] == "update":
            payload = {"title": a["title"], "body": a["body"], "labels": a["labels"]}
            if a["reopen"]:
                payload["state"] = "open"
            gh(f"repos/{repo()}/issues/{a['number']}", "-X", "PATCH", data=payload)
        else:
            comment(a["number"], f"Task {a['id']} is now `{a['status']}` on main. Closing the mirror issue.")
            gh(f"repos/{repo()}/issues/{a['number']}", "-X", "PATCH", data={"state": "closed"})
        print(a["op"], a["id"])
    now = dt.datetime.now(dt.timezone.utc)
    with_pr = open_task_prs()
    for i in task_issues("open"):
        if "claimed" in {l["name"] for l in i["labels"]} and claim_expired(claimed_at(i["number"]), now, task_id(i) in with_pr):
            release(i, f"Claim lapsed after {CLAIM_HOURS} hours without a PR. The task is available again.")
            print("expired claim", task_id(i))
    return 0


def release(issue: dict, text: str) -> None:
    n = issue["number"]
    gh(f"repos/{repo()}/issues/{n}/labels/claimed", "-X", "DELETE")
    if issue.get("assignees"):
        gh(f"repos/{repo()}/issues/{n}/assignees", "-X", "DELETE",
           data={"assignees": [a["login"] for a in issue["assignees"]]})
    comment(n, text)


def cmd_command() -> int:
    n = int(os.environ["ISSUE"])
    issue = gh(f"repos/{repo()}/issues/{n}")
    if "task" not in {l["name"] for l in issue["labels"]}:
        return 0
    decision = plan_command(os.environ.get("BODY", ""), os.environ["LOGIN"], os.environ.get("ASSOC", ""),
                            issue, task_id(issue) in open_task_prs(), dt.datetime.now(dt.timezone.utc))
    if decision.get("action") == "ignore":
        return 0
    if decision["ok"] and decision["action"] == "claim":
        gh(f"repos/{repo()}/issues/{n}/labels", data={"labels": ["claimed"]})
        try:
            gh(f"repos/{repo()}/issues/{n}/assignees", data={"assignees": [os.environ["LOGIN"]]})
        except subprocess.CalledProcessError:
            pass  # GitHub may refuse to assign some accounts; the label and comment still record the claim
        comment(n, decision["reply"])
    elif decision["ok"] and decision["action"] == "release":
        release(issue, decision["reply"])
    else:
        comment(n, decision["reply"])
    return 0


def cmd_claimed() -> int:
    ids = [task_id(i) for i in task_issues("open") if "claimed" in {l["name"] for l in i["labels"]}]
    print(",".join(x for x in ids if x))
    return 0


def cmd_claim_for_bot(tid: str) -> int:
    for i in task_issues("open"):
        if task_id(i) == tid and "claimed" not in {l["name"] for l in i["labels"]}:
            gh(f"repos/{repo()}/issues/{i['number']}/labels", data={"labels": ["claimed"]})
            comment(i["number"], "Claimed by the Starnap autopilot runner. Its PR will link here.")
    return 0


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    if argv[0] == "sync":
        return cmd_sync()
    if argv[0] == "command":
        return cmd_command()
    if argv[0] == "claimed":
        return cmd_claimed()
    if argv[0] == "claim-for-bot":
        return cmd_claim_for_bot(argv[1])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
