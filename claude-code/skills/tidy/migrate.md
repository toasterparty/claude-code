# Migrate legacy layouts
Older layouts kept agent files in `.agent/tmp/`, in `<repo>/.claude/{inbox,outbox,scripts,doc}/`, in `plans/`, `reference/`, and `agent/`, and project memory in a `CLAUDE.md` at the repo root, in `.agent/`, or in `.claude/`. These are the legacy locations `/tidy` may touch besides the current layout. Leave everything else in `<repo>/.claude/` alone, and remove a legacy dir from `.claude/` only once its contents are safely moved. Moving a whole file out of a legacy location is the one change allowed against user content.

Move, with every destination under `.agent/` unless it says otherwise:
- `.claude/scripts/*` and `.claude/doc/*` -> `scripts/` and `doc/`, subdirectories intact
- `.claude/inbox/` and `.claude/outbox/` -> the same name, each whole, as in `mv .claude/inbox .agent/`. In a project on the agent-dashboard, its runner takes the files in from there. Where the destination already exists, leave the source in place and flag it in the report, because a permission rule denies any command that names `.agent/inbox/` as its target
- `.agent/tmp/*` -> by hand: what a later session needs into `doc/` or `scripts/data/`, and the rest into `scratch/`, which expires it
- `reference/*` -> `doc/`
- `plans/*` -> `doc/work/` where the plan is not yet carried out. A finished one, and everything in `archive/` or `_archive/` there, is moved into `doc/work/` and then archived as step 4 describes
- `agent/` scripts -> `scripts/` if worth reusing, otherwise delete
- `agent/` notes that still teach something -> `doc/`, and reports there -> archived as finished docs
- `scripts/data/tidy-claude/` -> `scripts/data/tidy/`, merging into it where it exists
- `.agent/CLAUDE.md`, `.claude/CLAUDE.md`, and an untracked root `CLAUDE.md` -> `.agent/AGENTS.md`, appending to it where it already exists
- a tracked root `CLAUDE.md` -> `AGENTS.md` at the repo root, only once the user leaves it unvetoed in step 3's veto list, appending to a tracked `AGENTS.md` where one exists. Move it with plain `mv`, leaving the rename for the user to stage

A tracked root `CLAUDE.md` always goes into step 3's veto list, its option saying the rename suits only a repo the user owns, because only the user can say whether they own it, since a work repo's remote names an org rather than an owner. Other developers' repos keep their `CLAUDE.md`.

In step 7, once an untracked root `CLAUDE.md` has moved, the line an older layout added to `.git/info/exclude` to keep it out of git is stale. Claude Code refuses an agent's write under `.git/`, so ask the user to delete that line, quoted exactly as it appears in the file, as in ``Delete the line `CLAUDE.md` from `.git/info/exclude` ``: through `agent-dashboard item add --kind user-task` in a dashboard project, and in the report otherwise. Never edit the file through a script that slips past the check.
