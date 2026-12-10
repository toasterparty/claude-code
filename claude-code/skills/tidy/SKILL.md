---
name: tidy
description: Tidy the current repository's .agent/ directory into the standard inbox/outbox/scripts/doc layout - scaffold the dirs, migrate legacy ones including the old .claude/ layout and CLAUDE.md project memory, archive finished work, purge regenerable junk, repair the indexes, and point the tracked AGENTS.md at docs such as governance that other developers' agents must read.
disable-model-invocation: true
---

Bring `<repo>/.agent/` into the layout `practices/agent-dir.md` defines, running the passes below in order. The agenda is not this skill's: `/groom` reconciles its items and brings them to the item format.

Survey with one recursive listing carrying sizes and dates, and open a file only when its name, size, and location leave its fate open. Batch moves and deletes into as few shell calls as possible rather than one tool call per file.

## Scope
Touch only the four layout dirs under `.agent/` and, in a dashboard project, its `git/` scratch dir, the decisions and items steps 2 and 3 add through `agent-dashboard`, the project instruction files, and the legacy locations step 2 names. Never edit, move, or delete a file under `inbox/`, finished or not, because archiving the inbox is the user's, as `Inbox independence` in `practices/agenda.md` describes. Leave `reports/` alone: in a dashboard project it holds the drafts of runs that may still be going, and in a project not yet added it holds, with the local agenda files, what `agent-dashboard add` will import, as `practices/agent-dir.md` describes.

## 1. Create the layout
Run `bash practices/agent-dir/ensure-layout.sh --repo <repo>`. It creates whichever of `.agent/`, its `.gitignore`, and the four layout dirs (`inbox/`, `outbox/`, `scripts/`, `doc/`) are missing. Never create them with your own `mkdir`: the deny rule that keeps agents out of `inbox/` also blocks any shell command that names `inbox/` as its target, while the script's `mkdir` passes. Keep the dirs even when empty. Subdirectories, `_archive/` and `scripts/data/` included, appear only on first use.

## 2. Migrate legacy layouts
Where the survey finds a legacy location, read `migrate.md` beside this file and migrate as it describes. The legacy locations are `<repo>/.claude/{inbox,outbox,scripts,doc}/`, `plans/`, `reference/`, `agent/`, `scripts/data/tidy-claude/`, a `CLAUDE.md` at the repo root, in `.agent/`, or in `.claude/`, and skill reports under `outbox/` written before `practices/reports.md`. Otherwise skip this step.

## 3. Raise what is unclear
A file is archived once its work is finished. Ambiguous means neither the file, the repo, nor git history settles that: a plan with unchecked boxes, a report on an unmerged branch, a script whose target still exists. Never archive or delete on a guess: an ambiguous file stays where it is.

Collect the ambiguous files during the survey and, once step 9 is done, raise them as one veto list, as `Veto lists` in `practices/agenda.md` describes: one option per file or related group, proposing to archive it, with what makes its work look finished and what leaves that open. The root-file proposals of step 2 and step 9 join the same list. Add the work item that applies what the user leaves unvetoed, blocked by the list. Ask nothing in chat: the user answers the list on the dashboard when they choose, so no answer holds up the pass. In a project not yet added, where `agent-dashboard` exits 4, give the proposals in the closing lines instead.

## 4. Purge and archive
Delete regenerable artifacts outright: caches, `__pycache__`, virtualenvs, build outputs, logs, re-downloadable binaries, and every clone under `git/` except the persistent ones `practices/scratch-clones.md` describes and every `.agent/git/dashboard-*` clone, which the dashboard owns and deletes once its prepared change is applied or rejected. `scripts/data/` collects them fastest.

Everything else keeps its bytes. Never delete non-regenerable data (captured baselines, recorded measurements, one-off datasets), whatever its size. Files tied to a resolved issue move into an `_archive/` inside their current directory, except in `inbox/`, which stays as it is.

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

Add each missing line and leave the rest of the file as it is. Where the repo tracks neither file but has a governance doc, create nothing and put creating a root `AGENTS.md` with the governance line into step 3's veto list, because whether a repo tracks one is the user's call alone.

## Report
Report in a couple of lines. Give the files moved, deleted, and generalized in counts, and the agenda in counts as `Chat reports` in `practices/agenda.md` describes. Name each new step 5 script, leaving when to use it to `scripts/index.md`, and each reference step 9 added. Suggest `/triage` where `inbox/` holds an asset no triage report lists, found with `agent-dashboard report list --skill triage`.
