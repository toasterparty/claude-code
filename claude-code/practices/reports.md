# Reports
A report is the one file a skill run keeps its record in, for the user reviewing a run they did not watch. A deliverable the user asks for by hand, such as a PR draft, an image, or a one-off write-up, is not a report.

Skills name the steps below in plain words. In a project on the agent-dashboard, `Run steps` in `practices/dashboard.md` replaces `Steps`, and `Front matter` still applies.

## Steps
- **Start the report** - before the run's first edit, so its commit names the tree the run inherited, write the front matter to `.agent/scratch/report-<skill>[-<subject>]-<YYYY-MM-DD>.md`, with `-2`, `-3`, and so on appended where that name is taken. `<subject>` is a few lowercase hyphenated words, only where the run has a natural subject, which a diff is not. Title the body `# <Skill> <subject, scope, or branch>`. The skill gives its sections
- **Record a call** - the moment you make a choice worth a record, as `Decided without asking` in `practices/decisions.md` defines one, add a numbered line under `## Decided without asking`: `1. **<decision>** - <what was chosen, why, and the alternative given up>`. The title is the design question itself where the call settles one, as that section says. Mark an agent-owned decision `(agent-owned)` after its title
- **Raise a question** - while the user is at the keyboard, ask in chat, as `practices/decisions.md` directs. Once nobody is there to answer, write the question whole under the section the skill names, or else `## Unanswered questions`, laid out as the questionnaire rule in `output-styles/concise-plus.md` says. Leave the work that waits on it undone, as open work naming the question
- **Leave work open** - add a bullet under `## Open work`: a headline, then sub-bullets for its background, the steps of a task only the user can do, and what it waits on
- **Close the run** - complete the file after the run's last edit, with `Open work` and `Unanswered questions` last. End in chat with the file's path and the counts of both

The file is for the user alone: no later run reads it, so the work it lists comes back only when the user asks for it.

A subagent writes a report only where it runs a skill that keeps one, and names the file in its result. Any other subagent lists its calls, questions, and open work in its result, and its parent writes them into its own report.

## Front matter
```
---
skill: refine
date: 2026-11-20
branch: main
commit: 8464ba4-dirty
subject: hud-blending
scope: [src/hud/, src/pause.rs]
result: ae17b34c530b39545cd61b5362599b5bacbe12c5
mode: autonomous
model: claude-opus-5-5
---
```

Leave out a field that does not apply, and keep each value on one line.
- `commit` - suffixed `-dirty` when tracked files had uncommitted changes
- `scope` - what the run covered, as paths or a diff spec such as `git diff main`, where the skill has a scope
- `result` - where `scope` is a list of paths, the output of `bash practices/reports/scope-hash.sh --repo <repo> <path>...` for them, taken after the run's last edit. Rerun later on the same paths, equal output means the scope is unchanged since that run, which `commit` cannot show
- `mode` - in the skill's own word for it, such as `guided` or `autonomous`, where the skill has modes
- `model` - the exact model ID your environment states, never a guess
