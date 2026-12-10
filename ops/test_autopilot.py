#!/usr/bin/env python3
"""Self-test for ops/autopilot.py policy. Runs in CI (tasks job) and `make verify`."""
import pathlib
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import autopilot  # noqa: E402

failures = []


def check(name, cond):
    if not cond:
        failures.append(name)


check("glob ** matches nested", autopilot.matches("ops/x/y.py", "ops/**"))
check("glob ** matches dir itself", autopilot.matches("ops", "ops/**"))
check("glob ** no prefix confusion", not autopilot.matches("opsfoo/x", "ops/**"))
check("plain glob", autopilot.matches("docs/PRIVACY.md", "docs/PRIVACY.md"))

nxt = autopilot.decide_next([], [7, 3], "opus")
check("triage first, lowest PR", nxt == {"kind": "triage", "pr": 3, "tier": "opus", "effort": "high"})

nxt = autopilot.decide_next([], [], "haiku")
check("tier cap respected", nxt["kind"] == "idle" or nxt.get("tier") == "haiku")

with tempfile.NamedTemporaryFile("w", delete=False) as f:
    f.write("")
gate = autopilot.decide_gate("NOPE-1", [])
check("unknown task goes to human", gate["auto"] is False)

guarded = autopilot.guarded_globs()
check("workflows are guarded", any(autopilot.matches(".github/workflows/ci.yml", g) for g in guarded))
check("gate script itself is guarded", any(autopilot.matches("ops/autopilot.py", g) for g in guarded))

if failures:
    print("autopilot self-test FAILED: " + ", ".join(failures))
    sys.exit(1)
print("autopilot self-test OK")
