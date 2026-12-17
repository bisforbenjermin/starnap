# One entry point for humans, CI and agent runners. `make verify` must pass before any PR.
.PHONY: build test lint verify xcode fixtures

build:
	swift build

test:
	swift test

lint:
	@command -v swiftlint >/dev/null && swiftlint --strict || echo "swiftlint not installed; skipping (CI runs it)"

verify: build test lint
	@python3 ops/check_tasks.py
	@python3 ops/test_autopilot.py
	@python3 ops/test_task_issues.py

xcode:
	xcodegen generate

fixtures:
	cd Tools/fixtures && python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt && python generate.py
