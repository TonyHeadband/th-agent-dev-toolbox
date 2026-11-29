---
name: orca-env
description: >-
  Conventions for working inside Orca. Load it when the session
  context says it runs inside Orca (a SessionStart note, or `ORCA_CLI_COMMAND` /
  `ORCA_PANE_KEY` set) and the task involves worktrees, worker agents,
  parallel or phased work, hand-offs, or choosing a model for a helper. Skip
  it outside Orca. It routes to `orca-cli` and `orchestration`; it does not
  replace them.
---

# Orca environment

Applies only inside Orca. Confirm with `[ -n "$ORCA_CLI_COMMAND" ]` if unsure. If it is unset, stop reading and use plain git and subagents.

## CLI

- Use `$ORCA_CLI_COMMAND` as the executable. Never run bare `orca` on Linux: outside Orca's terminals it is the GNOME screen reader.
- Orca's own skills (`orca-cli`, `orchestration`) are auto-generated stubs. Load them for command details; their guide comes from `ORCA skills get <name>`.

## Which skill

| Need | Load |
|---|---|
| Worktrees, terminals, hand-off with nothing expected back, Orca browser | `orca-cli` |
| Workers whose results come back to you, supervision, task DAGs, fan-out | `orchestration` |
| Searches, reads, research | Your own subagents, no Orca worker |
| Big work the user hands to the crew: Claude plans and reviews, OpenCode GLM builds (opt-in only) | `crew` |

## Worktrees

- Create them with `orca worktree create`, never raw `git worktree`, so Orca tracks and cleans them up.
- Propose a worktree up front when work is big or spans phases. A branch in the shared tree is fine for small work.
- Never push. Commit only when asked. Stage explicit paths when the tree is not clean.

## Model routing

Anything launched without an explicit model inherits this chat's model and effort, which can burn the usage window quickly. Always pass one.

| Work | Model |
|---|---|
| Planning, coordination (this chat) | Your own |
| Building well-specified code | `sonnet` |
| Review of a task or lane | `opus` |
| Final whole-branch review | `opus`, once, after all tasks |
| Research, exploration | `opus` |
| Plain string or file searches | `haiku` |

- Orca launches: pass `--model <m>` on `orchestration worker-start`, `agent launch`, and `worktree create --agent claude`.
- In-session subagents: set `model` on every Agent call.
- Do not guess a model on the user's behalf for non-Claude agents; ask.

## Workers vs subagents

- Orca workers: parallel or phased code changes, a different agent (such as Codex), or work that needs its own workspace.
- Subagents: short, read-only or self-contained jobs in this workspace.
