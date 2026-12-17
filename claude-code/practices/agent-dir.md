# Agent directory
`<repo>/.agent/` holds the agent's working files. Never put them under `<repo>/.claude/`, where every write is denied and no permission rule clears it.

## Layout
`.agent/` is untracked (its `.gitignore` is the single line `*`). That `.gitignore` makes ripgrep, and so the Grep tool, skip every file under `.agent/` without a warning, even when the search path is `.agent/` itself. Search there by giving the Grep tool a `glob` such as `**/*.md`, which overrides the ignore rules, or with `command grep -r`.
- `doc/` - knowledge that outlives the task that produced it, one doc per subject
- `doc/work/` - plans, and research that feeds a decision, each linked from the open work it serves
- `scripts/` - reusable, argument-driven executables, nothing task-specific. Whatever a script reads or writes goes in `scripts/data/<script-name>/`
- `scratch/` - everything temporary: drafts, and whatever you make to check your own work, such as screenshots, logs, and mockups, unless the project's docs name another place for them
- `git/` - scratch clones, as `practices/scratch-clones.md` describes. Clone here to read another branch or PR without touching the user's checkout, to read a related repository such as the client of the server you are working on, or to build an artifact from a tree other than the working one, such as comparing an object file built at HEAD against the dirty tree's

Where `.agent/` itself is missing, create it with `bash practices/agent-dir/ensure-layout.sh --repo <repo>`, which writes its `.gitignore` too.

**Scratch expires** - a file or folder directly in `scratch/` is deleted, whole, once nothing in it has changed for 14 days, by the dashboard's runner in a project on the agent-dashboard and by `/tidy` elsewhere. Only a git repository with a remote stays, while it holds unapplied work, as `Lifetime` in `practices/scratch-clones.md` defines it. So keep one task's files in one folder, and before the session ends move what a later one needs into `doc/` or `scripts/`.

**Finished work leaves `doc/`** - once the work a doc in `doc/work/` serves is closed, move what still holds into its subject's doc and archive the rest: with `agent-dashboard doc archive <path>` in a project on the agent-dashboard, and by moving it to `doc/_archive/` elsewhere.

**Indexes** - `scripts/` and `doc/` each keep an `index.md`, one bullet per entry: its path relative to the index in inline code, then when an agent would need to read it, never a summary of what it contains. `scripts/data/`, `doc/work/`, and `doc/_archive/` are not indexed. The session-start hook loads `doc/index.md`, and `CLAUDE.md` says when to read `scripts/index.md`.

## Deliverables
A deliverable is a file that the user, a skill, or a guidance file asked for, such as a sample, a PR description, a patch, or a write-up for review. Nothing else is handed over as one, however useful it was to you.

Write it in `scratch/`, or at the path the user gave, then hand it over:
- **In a project on the agent-dashboard** - store it with `agent-dashboard outbox add <path>...`, as `Working files` in `practices/agenda.md` describes, and say in chat what it is. The file in `scratch/` stays, so a `!` command that reads it names that path
- **Elsewhere** - give its path in chat

## The user's files
In a project on the agent-dashboard, the user's notes and files are inbox entries, as `Working files` in `practices/agenda.md` describes. Elsewhere the user names a path. An `inbox/` or `outbox/` directory is left from an older layout: search it, but leave its files as they are. The dashboard's runner takes them in, and elsewhere they are the user's to keep.

`governance.md`, in a project off the dashboard, is the user's personal governance doc, as `practices/governance.md` describes.

## Project instructions
Project instructions are two files, both loaded at session start: `<repo>/AGENTS.md`, tracked and shared with the repo's other developers, and `<repo>/.agent/AGENTS.md`, untracked and yours alone (project memory). Claude Code loads the first natively and a hook loads the second. A root `CLAUDE.md`, which other developers' repos may carry, still loads beside them. Create neither file unasked, since the user decides when a repo gets instructions, and whether a repo tracks a root `AGENTS.md` at all is their call alone. When the user asks for agent instructions in a repo, put them in one of these two files, never in a new `CLAUDE.md`.
