#!/bin/sh
# SessionStart: inject Orca guidance only when the session runs inside an Orca terminal.
# Orca sets ORCA_CLI_COMMAND (when it knows its executable) and ORCA_PANE_KEY / ORCA_AGENT_PANE in agent panes.
cat >/dev/null

if [ -z "${ORCA_CLI_COMMAND-}${ORCA_PANE_KEY-}${ORCA_AGENT_PANE-}${ORCA_TERMINAL_HANDLE-}" ]; then
  printf '{}\n'
  exit 0
fi

cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"This session runs inside Orca. Load the `orca-env` skill before any worktree, worker, hand-off or terminal work; it holds Orca conventions and model routing. Use `$ORCA_CLI_COMMAND` as the CLI; never run bare `orca` on Linux."}}
EOF
