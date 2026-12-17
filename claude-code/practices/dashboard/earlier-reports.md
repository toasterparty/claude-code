# Earlier reports
A submitted report never changes. It counts as archived once every item it opened is closed.
- `agent-dashboard report list [--skill <skill>] [--grep <text>] [--open]` - newest first, one line each, as `20261206a-next-hud.md G3 opened [14, 15] closed [9] open`. `--grep` searches the stored text, and `--open` keeps reports with an item still open
- `agent-dashboard report show <name>` - one report's text, with the sections the server renders

Whether a report's scope changed since is the `result` comparison in `practices/reports.md`. A report with no `result`, or whose `scope` names a path that no longer exists, counts as changed.
