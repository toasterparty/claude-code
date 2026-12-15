# Agent directory
`<repo>/.agent/` holds the agent's working files. Never put them under `<repo>/.claude/`, where every write is denied and no permission rule clears it.

## Layout
`.agent/` is untracked (its `.gitignore` is the single line `*`). That `.gitignore` makes ripgrep, and so the Grep tool, skip every file under `.agent/` without a warning, even when the search path is `.agent/` itself. Search there by giving the Grep tool a `glob` such as `**/*.md`, which overrides the ignore rules, or with `command grep -r`. Every project has these four. In a project on the agent-dashboard, `Working files` in `practices/agenda.md` adds to what they hold:
- `inbox/`: the user's - plans, raw data, design docs, reference implementations. Read-only to you, except that you delete or archive an asset the user names in a request; search it, its `triaged/` and `archived/` folders included, before researching externally. The deny rule that makes it read-only also blocks a shell command that names a path in it as a target, so create a missing one with `bash practices/agent-dir/ensure-layout.sh --repo <repo>`, delete with `bash practices/agent-dir/clear-inbox.sh --repo <repo> <name>...`, and archive to `doc/_archive/` with `bash practices/agent-dir/archive-inbox.sh --repo <repo> <name>...`, both taking names relative to the inbox and finding a bare file name in any of its three folders
- `outbox/`: yours - deliverables such as samples, PR drafts, and write-ups for review. A deliverable goes to a file only when the user, a skill, or a guidance file asks for one, and lands here unless they give a path. So does a skill's report, as `practices/reports.md` describes
- `scripts/`: yours - reusable, argument-driven executables, nothing task-specific. Whatever a script reads or writes goes in `scripts/data/<script-name>/`
- `doc/`: yours - knowledge that outlives the task that produced it

One more appears on first use:
- `git/`: yours - scratch clones, as `practices/scratch-clones.md` describes. Clone here to read another branch or PR without touching the user's checkout, to read a related repository such as the client of the server you are working on, or to build an artifact from a tree other than the working one, such as comparing an object file built at HEAD against the dirty tree's

`governance.md`, where it exists, is the user's - their personal governance doc, which overrides rows of the tracked one, as `practices/governance.md` describes.

`scripts/` and `doc/` each keep an `index.md`, one bullet per entry: its path relative to the index in inline code, then when an agent would need to read it, never a summary of what it contains. `scripts/data/` is not indexed. The session-start hook loads `doc/index.md`, and `CLAUDE.md` says when to read `scripts/index.md`.

## Project instructions
Project instructions are two files, both loaded at session start: `<repo>/AGENTS.md`, tracked and shared with the repo's other developers, and `<repo>/.agent/AGENTS.md`, untracked and yours alone (project memory). Claude Code loads the first natively and a hook loads the second. A root `CLAUDE.md`, which other developers' repos may carry, still loads beside them. Create neither file unasked, since the user decides when a repo gets instructions, and whether a repo tracks a root `AGENTS.md` at all is their call alone. When the user asks for agent instructions in a repo, put them in one of these two files, never in a new `CLAUDE.md`.
