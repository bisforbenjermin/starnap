# Optional: githubclip adapter

githubclip runs a "heartbeat" that picks GitHub issues and routes them to personas by label, each
with its own model and effort. It fits Starnap's tiers directly. Use it only if you want GitHub
Issues + a Project v2 board as the queue; `tasks/` stays the source of truth for acceptance.

Setup:
1. Install githubclip and the GitHub plugin, then run `/githubclip-init` in this repo.
2. Copy `ops/githubclip/personas/*` into `.githubclip/personas/` and add them to
   `.githubclip/config.yaml` under `personas:` with labels `architect`, `implementer`, `chore`.
3. Create one issue per task file (title `<ID>: <title>`, body = link to `tasks/<ID>.md`), labeled by
   tier: opus → `architect`, sonnet → `implementer`, haiku → `chore`.
4. Schedule: `/schedule 4h /heartbeat`.

Each persona's SOUL.md points back to `CLAUDE.md` and the run-next-task skill so behavior is the
same whichever scheduler fires it.
