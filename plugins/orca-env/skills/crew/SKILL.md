---
name: crew
description: >-
  Run big or multi-phase work as a crew inside Orca: Claude plans, keeps
  Windshift, writes briefs and reviews; OpenCode workers on GLM build. Use
  only when the user opts in ("run this with the crew", "use the crew",
  "crew mode"). Small changes and anything the user did not hand to the crew
  stay direct, with normal `orca-env` routing.
---

# Crew

A small team, not one mind doing everything. You are the coordinator: PM,
brief-writer and reviewer. OpenCode workers on GLM implement. Everything you
know reaches a worker only through the brief, so the brief is the job.

Load `orchestration` for command detail; this skill decides who does what.

## When it runs

- Only when the user opts in. Otherwise work as usual.
- Inside a crew run, a small request ("fix this typo") is still the user's
  call: ask whether it joins the crew (a brief, a Task under the same Story)
  or is done directly. Directly means outside the crew: normal `orca-env`
  work, no Windshift Task.
- The repo needs a Windshift workspace. Check `GET /workspaces` first; if none
  matches, ask the user: they create one, or the crew runs untracked (brief
  header `Windshift: none`, Close reports to the user only).

## Roles

| Role | Who | Does |
|---|---|---|
| Coordinator | you, the user's chat | Plans with the user, owns Windshift, writes briefs, dispatches, reviews, reports |
| Implementer | `opencode` worker, `zai-coding-plan/glm-5.3-flash` | Builds one brief in its own worktree, runs the checks, commits, `worker_done` |
| Implementer (heavy) | `opencode` worker, `zai-coding-plan/glm-5.3` | Same, for harder tasks (see escalation) |
| Reviewer | Agent subagent, `model: opus` | Reads brief + diff cold, returns findings; you decide |

Never write the product code yourself, even when it would be faster: fixes go
back to the worker. Only Claude reads or writes Windshift; workers never do.

## Flow per task

1. **Plan.** Agree the work with the user (brainstorm / plan as usual) and cut
   it into tasks that each fit one brief.
2. **Track.** Windshift hierarchy is Initiative → Epic → Story → Task. Use the
   work's Story (existing, or created with the user) and create one Task per
   brief under it, status Open. See Windshift below.
3. **Brief.** Write it to a file with the template below.
4. **Dispatch.** Two commands per task; start independent tasks together
   (≤4). Orca refuses `--model` for OpenCode on `--worktree new-child`, so
   create the worktree first, then start the worker in it:

   ```text
   $ORCA_CLI_COMMAND worktree create --name <short-name> \
     --parent-worktree current --base-branch main --json
   $ORCA_CLI_COMMAND orchestration worker-start --environment local \
     --agent opencode --model zai-coding-plan/glm-5.3-flash \
     --worktree name:<short-name> --spec-file <absolute brief path>
   ```

   Each task gets its own worktree and branch. Run `worktree create` from the
   repo the work is in: its `current` is your shell's worktree, while
   `worker-start --worktree current` would mean your chat's Orca workspace.
   Pass `--base-branch main` (or the branch the work builds on): without it
   Orca bases the worktree on `origin/main`, which can lag local `main`. Move the Task to In
   Progress and comment the dispatch id and branch. End your turn.
5. **Answer.** A worker `ask` is answered from the brief with
   `orchestration reply`. If the brief doesn't settle it, ask the user; never
   invent scope. Add the answer to the brief file and comment it on the Task,
   so the reviewer sees it.
6. **Review.** On `worker_done`, dispatch the reviewer with the prompt below:
   the brief, the worker's report and the diff, not your own opinion of it.
   Re-run one fast Done-when check yourself. Send findings that hold up back,
   all in one message, with `orchestration send --to dispatch:<id>`.
7. **Close.** Clean review: comment on the Task (what changed, commits,
   evidence, follow-ups) and tell the user the branch is ready. Move the Task
   to Done when you merge it or the user says it is merged; the Story goes to
   Done with its last Task. Merge only when the user asks; never push unless
   the user asks.
8. **Clean up.** Once branches are merged and the user asks to clean up:
   `crew-cleanup` (Tasks to Done, follow-ups filed, merged worktrees and
   branches removed).

## Model choice and escalation

- Default `glm-5.3-flash`.
- Start on `glm-5.3` when the task touches more than ~3 files, crosses
  modules, or needs a design call the brief can't fully pin down.
- A failure is a review whose findings you send back. Flash gets one fix
  round; if the fix fails review too (two failures), start a fresh `glm-5.3`
  worker in a new worktree from the same base with the brief plus all findings. Leave the flash
  branch for comparison, and comment the escalation on the Task.
- `glm-5.3` fails review twice: stop and bring it to the user. Do not take
  over the implementation.

## Brief template

GLM follows short, literal briefs best and drops asks buried in prose: keep
each required output a checklist line.

```text
Windshift: <task key> — <title>
Goal: <one or two sentences: the outcome, and why>
Context: <what exists today; files and docs to read first>
Setup: <what a fresh worktree lacks before checks pass: git-ignored links or
  assets, imports, env; from the repo's docs. "none" if nothing>
Change: <what to build, concretely; fixed names and interfaces>
May edit: <paths>
Must not touch: <paths>
Constraints: <project rules that bite here: naming, patterns, no new deps>
Done when:
- <command> → <what passing looks like>
Deliver (all of these, in worker_done):
- [ ] commits on this branch, message says why
- [ ] commit hashes
- [ ] output of each Done-when command
Rules: do not push; do not touch Windshift; if the brief is ambiguous, `ask`
instead of guessing.
```

The worker sees the brief and the repo, nothing else. Name the project's own
test commands and skills, from its README, CLAUDE.md or `.claude/skills`.

## Reviewer prompt

Write the diff to a file (`git -C <worktree> diff <base>...HEAD > <file>`) and
dispatch an Agent subagent with `model: opus`:

```text
You are the reviewer on a small team. An implementer was given a brief and
produced commits. Review cold; read-only, do not edit or commit.
Brief: <path>   Diff: <path>   Worktree: <path> (branch <b>, base <sha>)
Implementer's report: <worker_done text>
You may run the brief's fast Done-when commands from the worktree, and the
reproduce command (if any) against the base to confirm a new test would fail.
Check:
- correctness, and behaviour unchanged outside the brief's goal
- brief compliance: only May-edit paths, Must-not-touch untouched
- style matches the surrounding files
- tests: would they catch the regression; no false pass on a crash
- the report's claims match the diff
Report Critical / Important / Minor, each with file:line and a one-line fix,
then a verdict: ACCEPT or SEND BACK. Under 350 words.
```

Grade findings by what a user of the change would get, not by the reviewer's
label. Critical or Important means send back. Send back Minors that are cheap
and real in the same round; drop the rest with a one-line reason on the Task.

## Windshift

REST base `https://windshift.proxima-station.com/rest/api/v1` with
`Authorization: Bearer $CLAUDE_WINDSHIFT_TOKEN`, or the `windshift` MCP tools.
Field names are in `GET /openapi.json` (no auth).

| Step | Call |
|---|---|
| Find the workspace | `GET /workspaces`; match the repo by name or description |
| Find the Story | `GET /search/items?q=<words>` or `GET /items?workspace_id=<id>` |
| Item type ids | `GET /item-types`; use the Task type's id |
| Create a Task | `POST /items` `{"workspace_id":<id>,"item_type_id":<task type>,"parent_id":<story id>,"status_id":<open>,"title":"…","description":"<brief summary>"}` |
| Status | `POST /items/{id}/transition` `{"to_status_id":<n>}`; ids from `GET /workspaces/{id}/statuses` (Open, In Progress, Done) |
| Comment | `POST /items/{id}/comments` `{"content":"…"}` |

## Troubleshooting

- Worker ends without `worker_done` and its output shows an auth error (Z.AI
  answers 身份验证失败): Orca runs OpenCode under its own managed account
  (`~/.config/orca/managed-data-accounts/opencode/`) with its own credentials.
  Tell the user its Z.AI key is stale. After it is fixed, check
  `worker-show`: a live worker gets a retry by `send`; an exited one follows
  `orchestration`'s recovery reference.
- Windshift answers 401: the token the MCP or curl sends is stale. The MCP
  header should read `${CLAUDE_WINDSHIFT_TOKEN}`, and a chat started before a
  token change keeps the old one until it restarts; use REST meanwhile.
- `worker-start` failed: don't rerun it; follow `orchestration`'s recovery
  reference.
