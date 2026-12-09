---
name: tidy
description: Tidy the current repository's .agent/ directory into the standard inbox/outbox/scripts/doc layout - scaffold the dirs, migrate legacy ones including the old .claude/ layout and CLAUDE.md project memory, archive finished work, close agenda items already addressed and bring the rest to the item format, purge regenerable junk, repair the indexes, and point the tracked AGENTS.md at docs such as governance that other developers' agents must read.
disable-model-invocation: true
---

Bring `<repo>/.agent/` into the layout `practices/agent-dir.md` defines, running the passes below in order.

Survey with one recursive listing carrying sizes and dates, and open a file only when its name, size, and location leave its fate open. Batch moves and deletes into as few shell calls as possible rather than one tool call per file.

## Scope
Touch only the four layout dirs under `.agent/` and, in a dashboard project, its `git/` scratch dir, the agenda through `agent-dashboard`, the project instruction files, and the legacy locations step 2 names. Never edit a file under `inbox/`, and archive or delete one only on the user's pick, as step 4 describes. Leave `reports/` alone: in a dashboard project it holds the drafts of runs that may still be going, and in a project not yet added it holds, with the local agenda files, what `agent-dashboard add` will import, as `practices/agent-dir.md` describes.

## 1. Create the layout
Run `bash practices/agent-dir/ensure-layout.sh --repo <repo>`. It creates whichever of `.agent/`, its `.gitignore`, and the four layout dirs (`inbox/`, `outbox/`, `scripts/`, `doc/`) are missing. Never create them with your own `mkdir`: the deny rule that keeps agents out of `inbox/` also blocks any shell command that names `inbox/` as its target, while the script's `mkdir` passes. Keep the dirs even when empty. Subdirectories, `_archive/` and `scripts/data/` included, appear only on first use.

## 2. Migrate legacy layouts
Where the survey finds a legacy location, read `migrate.md` beside this file and migrate as it describes. The legacy locations are `<repo>/.claude/{inbox,outbox,scripts,doc}/`, `plans/`, `reference/`, `agent/`, `scripts/data/tidy-claude/`, a `CLAUDE.md` at the repo root, in `.agent/`, or in `.claude/`, and skill reports under `outbox/` written before `practices/reports.md`. Otherwise skip this step.

## 3. Resolve ambiguity
A file is archived once its work is finished. Ambiguous means neither the file, the repo, nor git history settles that: a plan with unchecked boxes, a report on an unmerged branch, a script whose target still exists.

Collect these during the survey, unclear agenda items (step 4a) among them, and ask them in one questionnaire, under the questionnaire rule in `output-styles/concise-plus.md`, before the first destructive move: one question per file or related group, each option stating the action it triggers. Whatever the user leaves unresolved stays where it is. Where nobody can answer, as in a headless run, ask nothing and leave everything ambiguous in place. Never archive or delete on a guess.

A finished asset in `inbox/` moves only on the user's pick, because `inbox/` is the user's. Offer each finished asset or related group in the same questionnaire, as one question whose options are archive, delete, and leave in place. Recommend archive for an executed plan, since it keeps on file why the code is as it is. Finished means its actions are on the agenda or done, as `Inbox independence` in `practices/agenda.md` describes. An asset whose work no item carries is not finished: it is `/triage`'s, as step 4a says. With nobody to answer, every inbox asset stays.

## 4. Purge and archive
Delete regenerable artifacts outright: caches, `__pycache__`, virtualenvs, build outputs, logs, re-downloadable binaries, and every clone under `git/` except the persistent ones `practices/scratch-clones.md` describes. `scripts/data/` collects them fastest.

Everything else keeps its bytes. Never delete non-regenerable data (captured baselines, recorded measurements, one-off datasets), whatever its size. Files tied to a resolved issue move into an `_archive/` inside their current directory, except in `inbox/`, whose deny rule blocks a move you make yourself. There, run the script matching the user's step 3 pick, each name relative to the inbox, and leave the rest: `bash practices/agent-dir/archive-inbox.sh --repo <repo> <name>...` moves each asset under `.agent/doc/_archive/`, and `bash practices/agent-dir/clear-inbox.sh --repo <repo> <name>...` deletes it.

## 4a. Reconcile the agenda
Read `practices/agenda.md` first. In a project not yet added, where `agent-dashboard` exits 4, skip this pass and name `agent-dashboard add [<name>]` in the closing lines as the user's step. Otherwise reconcile every item, from `agent-dashboard items --all`, against `inbox/`, `outbox/`, `doc/`, earlier reports (`agent-dashboard report list`), the repo, and git history, as its `Reconciling` section describes. An unclear item goes to step 3, and is closed on the user's confirmation.

Bring every item to the agenda's item format with `agent-dashboard item edit`. Turn a dependency or user task stated in prose into its flag, such as "after the redesign" into `--add-blocked-by` the redesign's ID, or "have the user confirm in game" into `--kind user-task`. Cut a headline that carries more than its one point to that point, moving its context into sub-bullets with `--add-sub`, or into the linked doc where it is longer than a few short lines. Move a source named in parentheses at a headline's end into a reference with `--add-ref`, a user task's instructions into `--step`, and a sub-bullet saying where the work stands now into `agent-dashboard item status`, dropping the sub-bullets that one replaces, or that have gone stale, with `--sub`.

This pass stays mechanical: it adds no items and judges no goal. Turning inbox assets into items is `/triage`'s work, and finding other gaps, stale goals, and a better order is `/consult agenda`'s. Where `inbox/` holds an asset no triage report lists, suggest `/triage` in the closing lines.

## 5. Generalize
Rewrite surviving scripts and docs so an agent on another task can use them: strip one-off paths, task-specific names, and hardcoded inputs in favor of arguments. Leave files that are already general unedited.

Move stray data files out of `scripts/` into `scripts/data/<script-name>/` and repoint the scripts that read them.

### 5a. Mine the session history
Read `mine.md` beside this file and script the work past sessions did by hand, as it describes.

## 6. Index
Create or repair `scripts/index.md` and `doc/index.md` in the format `practices/agent-dir.md` gives. Add the step 5 scripts and drop lines whose file is gone.

## 7. Ignore rules
Make `.agent/.gitignore` the single line `*`.

Files already committed stay tracked until the user untracks them. Never touch the git index.

## 8. Project memory
Update project memory to match the tidied directory and cut its bloat: stale paths, rules the user CLAUDE.md already carries, prose that restates itself.

## 9. Shared instructions
Other developers' agents load only the repo's tracked instruction files, never this configuration or its hooks, so a tracked doc that sets rules for working here reaches them only through a reference there. Check the tracked root `AGENTS.md`, or a tracked root `CLAUDE.md` that step 2 kept, for a line naming each such doc and when to read it, in the form `Docs` in `practices/repo-structure.md` gives:
- `doc/maintainer/governance.md`, always where it exists, with the exact line `practices/governance.md` gives under `Writing the doc`. Read that file first
- Any other tracked doc an outside agent must follow to work correctly, such as `doc/maintainer/references.md` or a contributing guide

Add each missing line and leave the rest of the file as it is. Where the repo tracks neither file but has a governance doc, note that during the survey and put creating a root `AGENTS.md` with the governance line into step 3's questionnaire, recommended, because whether a repo tracks one is the user's call alone. With nobody to answer, create nothing and name the gap in the report.

## Report
Report in a couple of lines. Give the files moved, deleted, and generalized in counts, and the agenda in counts as `Chat reports` in `practices/agenda.md` describes. Name each new step 5 script, leaving when to use it to `scripts/index.md`, each file left in place because its fate was unclear, and each reference step 9 added or could not add. Suggest `/triage` where step 4a found an untriaged inbox asset.
