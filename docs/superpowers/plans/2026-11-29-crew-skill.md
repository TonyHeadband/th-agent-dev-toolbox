# Crew Skill Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An opt-in `crew` skill in the `orca-env` plugin that runs big work as Claude (PM, brief-writer, reviewer) + OpenCode/GLM workers, with Windshift as Claude's record.

**Architecture:** One new skill file next to `orca-env`, a one-line pointer from `orca-env`, a worker-side rule in OpenCode's global `AGENTS.md`. No code: Orca's existing `worker-start` / `worker_done` / `send` carry the work. Verification is a live smoke worker plus a cold-read scenario check of the skill, then a pilot.

**Tech Stack:** Claude Code plugin (SKILL.md), Orca CLI (`$ORCA_CLI_COMMAND`), OpenCode 2.4 (`--agent opencode`), Windshift REST/MCP.

**Spec:** `docs/superpowers/specs/2026-11-29-claude-glm-crew-design.md`

## Global Constraints

- Opt-in only: the crew runs when the user asks ("run this with the crew"); `orca-env` routing stays unchanged for everything else.
- Worker agent `opencode`; models `zai-coding-plan/glm-5.3-flash` (default) and `zai-coding-plan/glm-5.3` (heavy).
- Escalate to `glm-5.3` at start when >~3 files, cross-module, or a design call; flash failing review twice → fresh `glm-5.3` worker with brief + findings; `glm-5.3` failing twice → stop, bring to the user.
- Claude is the only Windshift writer. Claude token `CLAUDE_WINDSHIFT_TOKEN`; REST `https://windshift.proxima-station.com/rest/api/v1`.
- Windshift: one Task (`item_type_id` 4) per brief, `parent_id` = the Story; statuses Open(1) → In Progress(2) → Done(3). Task Done on merge; Story Done with its last Task.
- Reviewer: an `opus` subagent given the brief and the diff, not the coordinator's view.
- Never push, commit only when asked, Orca worktrees only, never bare `orca`.

## Review Focus

- Repo with no Windshift workspace → coordinator asks the user before starting (Task 2 scenario check).
- Small fix asked inside a crew session → coordinator may do it directly only if the user says so; default is still a brief (Task 2 scenario check).
- Worker `ask` the brief can't answer → coordinator asks the user, doesn't invent scope (Task 2 scenario check).
- OpenCode run outside Orca → its normal Windshift rules still apply (Task 3 check).
- `worker-start` with `--agent opencode` fails readiness → recovery reference, no blind retry (Task 1 records the real failure mode).

---

### Task 1: Smoke-test an OpenCode worker through Orca

**Files:** none committed; notes go into Task 2's skill.

- [ ] **Step 1:** From this worktree, write a brief file in the scratchpad: "Run `git log --oneline -1` and `ls plugins`, report both with worker_done. Do not edit or commit anything."
- [ ] **Step 2:** Run `$ORCA_CLI_COMMAND orchestration worker-start --environment local --agent opencode --model zai-coding-plan/glm-5.3-flash --worktree current --spec-file <brief>`. End the turn.
- [ ] **Step 3:** On wake, confirm the `worker_done` carries the commit `207c9ce` line and the `orca-env` listing. Record: whether `--model` was honoured (worker-show / worker-read), how long it took, any flag the CLI needed. If it failed, read `failedStage`, load `references/recovery-and-cleanup.md`, and stop the plan with the finding.

### Task 2: Write the `crew` skill and point to it

**Files:**
- Create: `plugins/orca-env/skills/crew/SKILL.md`
- Modify: `plugins/orca-env/skills/orca-env/SKILL.md` (one row in "Which skill")
- Modify: `plugins/orca-env/.claude-plugin/plugin.json` (`version` → `0.2.0`)
- Modify: `README.md` (one sentence on the crew skill)

**Interfaces:**
- Produces: skill name `crew`; trigger phrase "run this with the crew" / "use the crew"; brief template headings `Windshift, Goal, Context, Change, May edit, Must not touch, Constraints, Done when, Deliver`.

- [ ] **Step 1: Write SKILL.md.** Frontmatter `name: crew`, description that triggers only on explicit opt-in and says small work stays direct. Body sections, from the spec: When it runs; Roles (table); Flow per task (7 steps, with the exact `worker-start` line and the Windshift calls: create Task with `item_type_id` 4 + `parent_id`, `POST /items/{id}/transition` to status 2/3, `POST /items/{id}/comments`); Model choice and escalation; Brief template (verbatim from spec); Review step (dispatch `opus` subagent with brief + `git diff <base>...<branch>`); Never (anti-goals). Fold in Task 1's findings. Keep under ~150 lines; reference `orchestration` for command detail instead of copying it.
- [ ] **Step 2:** Verify the Windshift calls against `GET /rest/api/v1/openapi.json` (transition path and body field names) and fix the skill if they differ.
- [ ] **Step 3: Add the pointer row** to `orca-env`'s "Which skill" table: `| Big work run by the crew: Claude plans/reviews, OpenCode GLM builds (only when the user opts in) | crew |`.
- [ ] **Step 4: Scenario check.** Dispatch a fresh `opus` subagent with only `crew/SKILL.md` and ask what it would do for: (a) "run this with the crew" on guild-idle story GID-507; (b) the same in a repo with no Windshift workspace; (c) "fix this typo" mid-crew; (d) a worker `ask` the brief doesn't answer; (e) flash fails review a second time. Expected: (a) Task under GID-507 + brief + flash worker; (b) ask the user; (c) ask whether to do it directly or brief it; (d) ask the user; (e) fresh `glm-5.3` worker with findings. Fix the skill where an answer differs.
- [ ] **Step 5: Commit** `plugins/orca-env/skills/crew/SKILL.md plugins/orca-env/skills/orca-env/SKILL.md plugins/orca-env/.claude-plugin/plugin.json README.md docs/superpowers` — message: why the crew exists (opt-in multi-AI team for big work).

### Task 3: Worker-side rule in OpenCode's AGENTS.md

**Files:**
- Modify: `~/.config/opencode/AGENTS.md` (user config, not in this repo; not committed)

- [ ] **Step 1:** Add a top section "When you are an Orca worker": if your prompt has an Orca dispatch preamble (Task and Dispatch IDs), the brief is your whole scope; do not read or write Windshift; ask through `ask` when the brief is ambiguous; commit on your branch, never push; finish with `worker_done` including commit hashes and check output. Outside Orca, the Windshift rules below apply as before.
- [ ] **Step 2:** Fix the existing MCP note: point at `opencode.json` (not SETUP.md) and note the token comes from `{env:WINDSHIFT_TOKEN}`.
- [ ] **Step 3:** Verify with `opencode run -m zai-coding-plan/glm-5.3-flash "You have no Orca dispatch preamble. May you comment on Windshift items? One line."` → answers yes (outside-Orca rules intact).

### Task 4: Make the plugin live (user gate)

- [ ] **Step 1:** Ask the user: push `TonyHeadband/crew-skill` and update the marketplace, or point the `th-agent-dev-toolbox` marketplace at the local clone for the trial. Do whichever they choose; never push unasked.
- [ ] **Step 2:** In a new Claude session inside Orca, confirm the `crew` skill is listed.

### Task 5: Pilot on a real GID Story

- [ ] **Step 1:** Coordinator proposes one small open GID Story to the user (prefer a docs/test-sized one); user confirms.
- [ ] **Step 2:** Run it through the skill end to end: Task item, brief, flash worker, opus review, Windshift comments.
- [ ] **Step 3:** Report against the spec's success line: finished from the brief alone, ≤1 review round, no Claude code in the diff, Windshift shows the Task trail. Record what to change in the skill; apply it as a follow-up commit if the user agrees.
