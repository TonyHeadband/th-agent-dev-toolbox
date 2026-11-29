# Claude + GLM crew in Orca — design

Date: 2026-11-29 · Status: approved

## Intent

Test a multi-AI crew that works like a small real team: no single model or
mindset does everything. Claude is the PM, brief-writer and reviewer; GLM
(through OpenCode) is the implementer. All communication between them goes
through written hand-offs, so the quality of Claude's briefs is what the crew
lives or dies on.

## When it runs

Opt-in. The crew is for big or multi-phase design work, started when the user
asks for it ("run this with the crew"). Small changes stay quick: the
coordinator does them as today, and the existing `orca-env` routing is
unchanged. Repos without a Windshift workspace: the coordinator asks the user
before starting.

## Goals

- Claude (the Orca chat the user talks to) plans, splits work, owns Windshift
  and reviews every result. It does not write product code.
- OpenCode workers on GLM implement each task from a self-contained brief and
  report back through Orca.
- Every task is traceable: one Windshift item ↔ one Orca Task/Dispatch ↔ one
  branch/commit set.
- The user stays the integration gate: nothing merges or pushes without them.

## Non-goals

- Workers reading or writing Windshift. Claude is the only Windshift voice.
- Autonomous merging, pushing, or closing work the user hasn't seen.
- Replacing Claude subagents for read-only research inside the coordinator's
  workspace; those stay as they are.

## Anti-goals (failure even if it "works")

- Claude quietly fixing the code itself because it is faster. Fixes go back to
  the worker as a message.
- Briefs that only make sense with the chat history. A worker sees the brief
  and the repo, nothing else.
- Polling loops. Orca wakes the coordinator; nothing watches a timer.

## Constraints

- Inside Orca only; CLI is `$ORCA_CLI_COMMAND`, never bare `orca`.
- OpenCode is Orca agent id `opencode`; models `zai-coding-plan/glm-5.3-flash`
  (default, now also OpenCode's own default) and `zai-coding-plan/glm-5.3`.
- Windshift: REST `https://windshift.proxima-station.com/rest/api/v1` or the
  `windshift` MCP; Claude authenticates with `CLAUDE_WINDSHIFT_TOKEN`.
  guild-idle is workspace id 2 (key `GID`); statuses Open → In Progress → Done.
- Existing user rules stand: never push, commit only when asked, Orca
  worktrees not raw git worktrees, explicit staging.

## Approaches considered

1. **Orca carries the work, only Claude touches Windshift** — chosen. Orca's
   `worker-start` / `worker_done` / `send` already give dispatch, wake-ups and
   steering; Windshift is the record Claude keeps. Clean roles, one writer,
   no polling.
2. Windshift as the message bus (workers claim and comment items themselves).
   Rejected: Orca can't wake Claude on Windshift changes, so Claude would
   poll; and it asks GLM-flash for more autonomy than it has.
3. Option 1 plus workers commenting progress on Windshift. Rejected: two
   voices on one item blurs the "Claude is PM" role.

## The crew

| Role | Who | Does |
|---|---|---|
| Coordinator / PM | Claude, the Orca chat (user's model) | Talks to the user, plans, creates and updates Windshift items, writes briefs, dispatches, decides on reviews, reports |
| Implementer | OpenCode worker, `glm-5.3-flash` | Builds one task in its own worktree, runs the checks in the brief, commits, reports `worker_done` |
| Implementer (heavy) | OpenCode worker, `glm-5.3` | Same, for tasks that need more power |
| Reviewer | Claude `opus` subagent dispatched by the coordinator | Reads brief + diff cold, returns findings; coordinator decides |

## Flow per task

1. **Plan.** Coordinator agrees the work with the user (brainstorm / plan as
   today) and splits it into tasks small enough for one brief each.
2. **Track.** Windshift's hierarchy is Initiative → Epic → Story → Task. The
   work's Story (existing, or created with the user) is the parent; the
   coordinator creates one **Task** item per brief under it
   (`item_type_id` 4, `parent_id` = the Story), status Open.
3. **Brief.** Coordinator writes the brief to a file (template below).
4. **Dispatch.** `worker-start --environment local --agent opencode
   --model <glm> --worktree new-child --name <short> --spec-file <brief>`.
   Independent tasks start together (≤4). Coordinator moves the item to
   In Progress and comments the dispatch id and branch.
5. **Report.** Worker ends with `worker_done`: what changed, commits, check
   output. Questions mid-task go through `ask`; the coordinator answers from
   the brief or asks the user.
6. **Review.** Coordinator dispatches an `opus` reviewer subagent with the
   brief and the worker's diff (not the coordinator's opinion). Findings that
   hold up go back to the worker with `send`.
7. **Close.** On a clean review the coordinator comments on the Windshift item
   (what changed, commits, evidence, follow-ups) and tells the user the branch
   is ready. The coordinator moves the Task to Done when it does the merge or
   the user says it is merged, and the Story to Done when its last Task is.

## Model choice and escalation

- Default `glm-5.3-flash`.
- Start on `glm-5.3` when the task touches more than ~3 files, crosses
  modules, or needs a design call the brief can't fully pin down.
- A flash task that fails review twice is re-dispatched on `glm-5.3` with the
  brief plus the review findings (a fresh worker, not a third round).
- If `glm-5.3` also fails twice, the coordinator stops and brings it to the
  user rather than escalating to Claude implementing.

## Brief template

```
Windshift: GID-<n> — <title>
Goal: <one or two sentences: the outcome, and why>
Context: <what exists today, files to read first, relevant docs/specs>
Change: <what to build, concretely; interfaces and names if fixed>
May edit: <paths>   Must not touch: <paths>
Constraints: <project rules that bite here: naming, patterns, no new deps…>
Done when: <commands to run and what passing looks like, e.g.
  tools/run_gut.sh --quick green; new test X covers Y>
Deliver: commits on this branch (message says why), then worker_done with
  the summary, commit hashes and the check output. Do not push. Do not touch
  Windshift. Ask via `ask` if the brief is ambiguous; don't guess on scope.
```

## What changes, and where

- **New `crew` skill in the `orca-env` plugin (th-agent-dev-toolbox):**
  roles, flow, escalation, brief template, Windshift calls. `orca-env` gets one
  line pointing to it; its routing table stays as is.
- **OpenCode `~/.config/opencode/AGENTS.md`:** when running as an Orca worker
  (dispatch preamble present), follow the brief, don't use Windshift, report
  with `worker_done`. Outside Orca its current Windshift rules stay.
- **Done already:** OpenCode default model → `glm-5.3-flash`; Windshift
  tokens in both Claude's and OpenCode's MCP config now come from env vars.

## Left to the builder

- Exact wording and placement inside the skill files.
- Windshift item fields beyond title/description/status (type, labels).

## Pilot

End the build with one real run: pick a small open GID Story, run it through
the crew. Success: the GLM worker finishes from the brief alone, at most one
review round, no Claude code in the diff, and Windshift shows the Task trail.

## Tokens

Claude uses `CLAUDE_WINDSHIFT_TOKEN`, OpenCode `WINDSHIFT_TOKEN`: one token per
agent, on purpose. Both MCP configs read them from the environment.
