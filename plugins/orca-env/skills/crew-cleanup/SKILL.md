---
name: crew-cleanup
description: >-
  Use when a crew run's branches have been merged (or the user says so) and the
  user asks to clean up, wrap up or close the crew: "clean up the crew",
  "remove the worktrees", "delete the merged branches", "file the follow-ups
  and clean up". Inside Orca, with the crew's Windshift Story and Tasks.
---

# Crew cleanup

Close a crew run: Windshift first, then the merge check, then the removal.

**Removing an Orca workspace ends every chat in it.** Nothing written in chat
survives the cleanup, so the record lives in Windshift and nowhere else: there
is no closing report to the user. Everything worth keeping is on a ticket
before the first `worktree rm`.

Load `orchestration` for command detail. `ORCA` below is `$ORCA_CLI_COMMAND`;
never run bare `orca`.

## 1. Inventory

Run from the main checkout of the repo the crew worked in.

| What | Command |
|---|---|
| Worktrees and branches | `ORCA worktree list --json`, `git worktree list` |
| Live workers | `ORCA orchestration worker-list --json` |
| Story and Tasks | `GET /items/{story id}`, `GET /items?workspace_id=<id>` filtered by `parent_id` |
| Follow-ups | the Tasks' comments, workers' `worker_done` text, review findings marked follow-up or out of scope |

## 2. Merge check, per branch

```bash
git merge-base --is-ancestor <branch> main && echo merged
git log --oneline main..<branch>     # must print nothing
```

Check against **local** `main`; `origin/main` can lag. A stacked branch is
merged only if its own tip is on `main`, not just its base. Stacked branches
are separate refs: removing the base's worktree never touches the one on top,
and two stacked Tasks may cite the same merge commit.

| State | Becomes |
|---|---|
| Tip on `main`, worktree clean | **remove** |
| Tip on `main`, worktree has uncommitted or untracked changes (`git -C <wt> status --short`; git-ignored links such as an `assets` symlink don't count) | **keep**: save `git -C <wt> diff` to the Task as a comment, ask the user |
| Commits not on `main` | **keep**: never merge, never force |
| Worker still live | **keep** until it settles; never stop a worker whose branch is unmerged |

## 3. Windshift (before any removal)

REST base and auth as in `crew` (`Authorization: Bearer $CLAUDE_WINDSHIFT_TOKEN`;
field names in `GET /openapi.json`). Every ticket goes to Windshift: never
Forgejo or GitHub issues.

- **Merged Task:** comment the commit that brought it in (`git log
  --ancestry-path --merges --format=%h <branch>..main | tail -1`; empty means a
  fast-forward, so use the branch tip), then `POST /items/{id}/transition` to
  Done.
- **Story:** Done when every Task under it is Done; otherwise comment which
  Tasks stay open and why.
- **Kept branch:** comment on its Task: the state from step 2, the branch, the
  worktree path, what the user has to decide. A Task whose commits are on
  `main` is still Done; only its worktree is kept for the leftover edit.
- **Follow-ups:** one ticket each.
  1. Search first: `GET /search/items?q=<two or three key words>`.
  2. Found: comment on the existing ticket (what this run learned, the branch).
  3. Not found: `POST /items` as a **Story** (`item_type_id` from
     `GET /item-types`) under the Epic that fits the work (`GET /items?
     workspace_id=<id>&item_type_id=<epic type>`), status Open; the
     description says what is missing, where in the code, and the options if
     there is a decision.
  4. Comment the new or touched keys on the crew Story.

## 4. Remove, merged branches only

Order: worker workspaces first, the coordinator's own workspace last (only when
the user asked for it too; it ends this chat).

```text
ORCA orchestration worker-list --json     # none active for this worktree
ORCA worktree rm --worktree name:<worktree> --delete-branch --json
git branch --list <branch>                              # must print nothing
```

- `--delete-branch` deletes only a branch Orca can prove is merged; a branch it
  keeps is listed in the result. If the branch survives but step 2 showed it
  merged, `git branch -d <branch>` (never `-D`).
- No `--force`. A refused removal is a kept branch: back to step 3's kept
  comment.
- Remote branches stay: deleting one is a push. Only when the user asks:
  `git push origin --delete <branch>`.
- `git worktree prune` at the end.

## 5. If this chat survives

The coordinator's workspace stays unless the user asked to remove it. Then the
only chat message is the decisions still owed, one line each, naming the Task
key that holds the detail (`feat-b: commit or drop the test edit? (GID-602)`).
Nothing owed: no message.

## Common mistakes

| Mistake | Instead |
|---|---|
| Ending with a summary in chat | The chat is gone with the workspace; the summary is the Task and Story comments |
| Asking "mark the Tasks Done?" | Merged on `main` means Done; that is this skill's job |
| Follow-ups as loose Tasks linked "relates" | A Story under the right Epic, after a duplicate search |
| `orca worktree remove`, `git worktree remove --force` | `ORCA worktree rm --worktree name:<x> --delete-branch` |
| `git branch -D` on a "merged" branch | `-d`: it refuses an unmerged one, which is the check you want |
| Checking merges against `origin/main` | Local `main`; nothing was pushed |
| Removing the coordinator's workspace first | Last, and only when asked |
