# CLAUDE.md

@AGENTS.md

## Claude-specific notes
- The rules above are shared with every other agent and person. Follow them exactly.
- Tiers map to Claude models: `haiku` = Haiku 5.5, `sonnet` = Sonnet 5.5, `opus` = Opus 5.5
  (`fable` = Fable 5.2 for second opinions). Effort is the `--effort` setting.
- Runner sessions use `.claude/skills/run-next-task/SKILL.md` (one task per run, or one
  escalation triage). The autopilot, review gate and merge policy are in `ops/EXECUTION.md`.
- In the Decision log, Agent / tool is "Claude Code" and Model and effort names the model and `--effort`.
