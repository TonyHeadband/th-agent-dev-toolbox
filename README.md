# headband-plugins

Claude Code plugin marketplace.

```
/plugin marketplace add TonyHeadband/headband-plugins
/plugin install orca-env@headband-plugins
```

## Plugins

- **orca-env**: a SessionStart hook detects an [Orca](https://github.com/stablyai/orca) terminal (`ORCA_CLI_COMMAND`, `ORCA_PANE_KEY`, `ORCA_AGENT_PANE`, `ORCA_TERMINAL_HANDLE`) and points Claude at a skill covering CLI resolution, worktrees, workers vs subagents and per-role model choice. Outside Orca it prints `{}` and nothing loads.
