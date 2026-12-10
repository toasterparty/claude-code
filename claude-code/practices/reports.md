# Reports
A report is the record a skill run leaves on the agent-dashboard server, for two readers: the user reviewing a run they did not watch, and a later session searching for what an earlier run covered or decided. A deliverable the user asks for by hand, such as a PR draft, an image, or a one-off write-up, is not a report and goes to `outbox/`.

A run writes its report as a local draft and submits it through `agent-dashboard`, under the exit codes and the rule on adding a project in `The command` in `practices/agenda.md`. A run of `/orchestrate`, `/refine`, or `/consult` in a project with no dashboard writes a file under `.agent/outbox/` instead, as `Without the dashboard` in `practices/agenda.md` describes. Of this file it needs `Front matter`, `Body`, and `Closing a run`, taking each step of the last as the record verb it performs.

## Creating
Start the report before the run's first edit, so its commit names the tree the run inherited:

```
agent-dashboard report start --skill <skill> [--subject <slug>] [--goal G3]
```

The server claims the next name, `YYYYMMDD<seq>-<skill>[-<subject>]` such as `20261120a-consult-agenda-ids`, and the command writes the draft `<project root>/.agent/reports/<name>.md` holding the front matter fields it can supply, then prints the draft's path. `<seq>` is the day's run sequence across every report of the project, so names sort in run order. Pass `--subject` only where the run has a natural subject, a few lowercase hyphenated words: a `/consult` subject, or the component a scoped `/refine` covers. A run over a diff or the whole agenda has none. `--goal` names the goal the run works in, which a dashboard session already has set, as `practices/agenda.md` describes.

Then `Read` the draft and complete it in one `Write`, unless the skill says to fill it as the run goes. `.agent/reports/` holds drafts only: submitting one uploads and deletes it.

## Front matter
```
---
skill: refine
date: 2026-11-20
branch: main
commit: 8464ba4-dirty
subject: hud-blending
config: 8bc3aaa
goal: G3
scope: [src/hud/, src/pause.rs]
result: ae17b34c530b39545cd61b5362599b5bacbe12c5
mode: autonomous
model: claude-opus-5-5
opened: [14, 15]
closed: [9]
---
```

The command writes `skill`, `date`, `branch`, `commit` (suffixed `-dirty` when tracked files had uncommitted changes), `subject`, `config`, the short commit of the deployed Claude configuration, so an outcome can be tied to the rules that produced it, and `goal`, each where it is known. The run adds the rest:
- `scope` - what the run covered, as paths or a diff spec such as `git diff main`, where the skill has a scope
- `result` - where `scope` is a list of paths, the output of `bash practices/reports/scope-hash.sh --repo <repo> <path>...` for those paths, taken after the run's last edit. A later run reruns it on the report's `scope` paths, and output equal to `result` means the scope is unchanged since that run, which `commit` cannot show: it names the tree the run inherited, before the run's own edits. A report with no `result`, or whose `scope` names a path that no longer exists, counts as changed. A diff-spec scope gets no `result`
- `mode` - the mode the run used, in the skill's own word for it, such as `guided` or `autonomous`, where the skill has modes
- `model` - the exact model ID your environment states, never a guess

A field that does not apply is left out. The server writes `opened`, the IDs of the items the run added, and `closed`, those it resolved or dropped, at submit, from every item linked to the report with `--report` and every ID the draft lists under either name, so a run need not write them. Every value stays on one line, so a search of the stored text matches one field.

## Body
The title is `# <Skill> <subject, scope, or branch>`. The skill gives the sections. An open item opens with the ID the command printed for it, as in `1. **#14 Drop the legacy parser**`, and carries no status marker: the agenda is the only tracker of what is still open, so a report never records an item's later fate.

The body holds only what no record does, such as a deviation, why the run stopped, a consult's decisions and facts, or a refine's findings. The server renders four sections after it from the records linked to the report, on the report's page and in `report show`, so a body never writes them:
- `Done` - each item the run closed with `--report`, with its evidence
- `Decided without asking` - each call recorded with `call add --report`
- `Blocked` - each decision the run raised with `--report`, with the items it holds
- `Untested` - each item the run added with `--untested --report`, which marks it as work the run left untested

Without the dashboard, the report file in `.agent/outbox/` has no records behind it, so it writes these sections itself, as the skill's report contract lists them.

## Closing a run
Close a run in this order, because the report names the items the run opened. The skill names which items it opens and closes, and which sections its body has.
1. Add the items the run leaves open, one per point, grouping points that would be resolved together, each with `--report <name>` and added as `practices/agenda.md` directs. An item for work the run left untested also takes `--untested`.
2. Close the items the run settled with `item resolve` or `item drop`, each with `--report <name>`, as `Updating` in `practices/agenda.md` describes.
3. Complete the draft in one `Write`, after the run's last edit: each open item in the body opens with its ID.
4. Submit it with `agent-dashboard report submit <name>`. It prints `submitted <name>.md: opened [14, 15] closed [9]`. A refused submit, such as one whose `opened` names no item of the project, changes nothing and keeps the draft: fix the draft and submit again.

A subagent closes its own run the same way and names the submitted report in its result.

## Earlier reports
A submitted report never changes. The server counts it archived once every item it opened is closed, and open until then, so no report moves anywhere. Read earlier ones with:
- `agent-dashboard report list [--skill <skill>] [--grep <text>] [--open]` - submitted reports, newest first, one line each, as `20261206a-next-hud.md G3 opened [14, 15] closed [9] open` (or `archived`). `--grep` keeps reports whose stored text holds the text, case-insensitively, and `--open` keeps reports with an item still open
- `agent-dashboard report show <name>` - one report's stored text, followed by the sections `Body` says the server renders, each where the stored body has none of that name
