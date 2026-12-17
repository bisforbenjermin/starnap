# Contributing

Humans and AI agents of any provider follow the same rules: read [AGENTS.md](AGENTS.md) first.

1. Pick an issue labeled `task` and `available` and comment `/claim`, or list ready tasks with
   `python3 ops/task_bundle.py --list`.
2. Read the task file and only the files in its `reads`. Working with a chat-only model? Run
   `python3 ops/task_bundle.py <ID>` and paste the output; apply the diff it returns with `git apply`.
3. Branch `task/<ID>-<slug>` (forks are fine), enable the spec tests first, run the task's `verify`
   command (`make verify` runs everything).
4. Open a PR titled `<ID>: <title>`, set `status: done` in the task file, and fill in the Decision
   log, even for human work. The Contribution check fails PRs that change files outside the task,
   weaken tests, or lack the log.
5. No GPL/AGPL code. New data sources need a row in `docs/DATA_SOURCES.md` with their license.

Ideas for new work: open an issue with the **Propose a task** form. A maintainer (or the design
tier) turns it into `tasks/<ID>.md`.

By contributing you agree your work is licensed under Apache-2.0.
