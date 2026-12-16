---
name: tidy
description: Tidy the current repository's .agent/ directory into the standard doc/scripts/scratch layout - scaffold the dirs, migrate legacy ones including the old .claude/ layout and CLAUDE.md project memory, archive finished docs, purge regenerable junk, repair the indexes, and point the tracked AGENTS.md at docs such as governance that other developers' agents must read.
disable-model-invocation: true
---

Bring `<repo>/.agent/` into the layout `practices/agent-dir.md` defines, running the passes below in order. The agenda is not this skill's: `/groom` reconciles its items and brings them to the item format.

Survey with one recursive listing carrying sizes and dates, and open a file only when its name, size, and location leave its fate open. Batch moves and deletes into as few shell calls as possible rather than one tool call per file.

## Scope
Touch only `doc/`, `scripts/`, `scratch/`, and `git/` under `.agent/`, the decisions and items steps 2 and 3 add through `agent-dashboard`, the project instruction files, and the legacy locations step 2 names. In a project on the agent-dashboard, leave `scratch/` and `git/` alone too, since the dashboard's runner expires them. Leave `inbox/`, `outbox/`, and `reports/` alone wherever they exist: the runner takes in the first two, the third holds reports still being written, and off the dashboard all three are the user's to keep.

## 1. Create the layout
Run `bash practices/agent-dir/ensure-layout.sh --repo <repo>`. It creates whichever of `.agent/`, its `.gitignore`, `doc/`, `scripts/`, and `scratch/` are missing. Every other directory appears only on first use.

## 2. Migrate legacy layouts
Where the survey finds a legacy location, read `migrate.md` beside this file and migrate as it describes. The legacy locations are `.agent/tmp/`, `<repo>/.claude/{inbox,outbox,scripts,doc}/`, `plans/`, `reference/`, `agent/`, `scripts/data/tidy-claude/`, and a `CLAUDE.md` at the repo root, in `.agent/`, or in `.claude/`. Otherwise skip this step.

## 3. Raise what is unclear
A file is archived once its work is finished. Ambiguous means neither the file, the repo, the agenda, nor git history settles that: a plan with unchecked boxes, research no decision cites, a script whose target still exists. Never archive or delete on a guess: an ambiguous file stays where it is.

Collect the ambiguous files during the survey and, once step 9 is done, raise them as one veto list, as `Veto lists` in `practices/dashboard.md` describes: one option per file or related group, proposing to archive it, with what makes its work look finished and what leaves that open. The root-file proposals of step 2 and step 9 join the same list. Leave out every path `.agent/scripts/data/tidy/kept.txt` lists, because the user already chose to keep it. Add the work item that applies what the user leaves unvetoed and appends each vetoed path to that file, one a line, blocked by the list. A dashboard session asks nothing in chat: the user answers the list on the dashboard when they choose, so no answer holds up the pass. A session at a terminal ends its closing report on the list instead, and applies the answer itself. In a project with no dashboard, where `agent-dashboard` is missing or exits 4, list these proposals in the closing report instead and apply none, as `migrate.md` does for its own open questions.

## 4. Purge and archive
- **Docs** - sort `doc/` as `practices/agent-dir.md` divides it. A plan, or research that feeds a decision, whose work is still open belongs in `doc/work/`: move it there and repoint the items that link it. For one whose work is finished, move what still holds into its subject's doc and archive the rest, as `Finished work leaves` there describes. In a dashboard project, `agent-dashboard findings` names the docs in `doc/work/` that serve no open item, and the files of an older `doc/_archive/` are archived too
- **Scripts** - delete regenerable artifacts outright: caches, `__pycache__`, virtualenvs, build outputs, logs, and re-downloadable binaries. `scripts/data/` collects them fastest. Move a script whose one task is finished, with its data, into `scripts/_archive/`
- **Scratch, off the dashboard only** - delete each entry directly in `scratch/`, whole, where nothing in it was modified in the last 7 days. Delete a clone in `git/` by the same test. A clone there, or an entry of `scratch/` that is a git repository with a remote, stays while it holds unapplied work, as `Lifetime` in `practices/scratch-clones.md` defines it

Outside `scratch/` and `git/`, never delete non-regenerable data (captured baselines, recorded measurements, one-off datasets), whatever its size.

## 5. Generalize
Rewrite surviving scripts and docs so an agent on another task can use them: strip one-off paths, task-specific names, and hardcoded inputs in favor of arguments. Leave files that are already general unedited, and everything in `doc/work/`.

Move stray data files out of `scripts/` into `scripts/data/<script-name>/` and repoint the scripts that read them.

### 5a. Mine the session history
Read `mine.md` beside this file and script the work past sessions did by hand, as it describes.

## 6. Index
Create or repair `scripts/index.md` and `doc/index.md` in the format `practices/agent-dir.md` gives. Add the step 5 scripts and drop lines whose file is gone or is no longer indexed.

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
Report in a couple of lines. Give the files moved, archived, deleted, and generalized in counts. Name each new step 5 script, leaving when to use it to `scripts/index.md`, and each reference step 9 added. In a dashboard project, suggest `/triage` where `agent-dashboard inbox list` prints an entry.
