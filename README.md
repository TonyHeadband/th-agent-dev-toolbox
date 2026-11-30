# th-agent-dev-toolbox

Claude Code plugin marketplace.

```
/plugin marketplace add TonyHeadband/th-agent-dev-toolbox
/plugin install orca-env@th-agent-dev-toolbox
```

## Plugins

- **orca-env**: a SessionStart hook detects an [Orca](https://github.com/stablyai/orca) terminal (`ORCA_CLI_COMMAND`, `ORCA_PANE_KEY`, `ORCA_AGENT_PANE`, `ORCA_TERMINAL_HANDLE`) and points Claude at a skill covering CLI resolution, worktrees, workers vs subagents and per-role model choice. Outside Orca it prints `{}` and nothing loads. A second skill, `crew`, runs big work the user opts into as a team: Claude plans, keeps Windshift and reviews; OpenCode workers on GLM build. A third, `crew-cleanup`, closes a run once its branches are merged: Windshift Tasks to Done and follow-ups filed, then the merged Orca worktrees and branches removed.
