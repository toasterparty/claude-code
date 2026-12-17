# Reading
- `agent-dashboard status` - the open counts, as `Decisions (4) | User tasks (2) | Agent work (1 research, 1 verifying, 3 doable, 1 blocked)`
- `agent-dashboard goals [--closed]` - one line per goal in order, with its date and open counts
- `agent-dashboard goal show G3` - one goal whole, with its objective and who wrote it
- `agent-dashboard items [--goal G3 | --all] [--kind work|research|decision|user-task] [--doable | --blocked]` - open items in goal order. `--doable` alone means work items; `--kind research --doable` lists the research an agent can take now
- `agent-dashboard item show 12` - one item whole: its blockers, what it blocks, reports, references, sub-bullets, steps, status log, and a decision's question and answer
- `agent-dashboard answers [--goal G3 | --all] [--since YYYY-MM-DD]` - the user's answers to decisions, notes on user tasks, and standing vetoes, newest first, the last 30 days by default
- `agent-dashboard call list [--goal G3 | --all] [--unreviewed | --vetoed | --superseded]` - the calls that stand, each with its review
- `agent-dashboard log [--grep <text>] [--limit <n>]` - closed items with their evidence. No session reads it by default: it traces an item that vanished
- `agent-dashboard search <text>` - open items of every project of the account, under each project's slug

`goals`, `goal show`, `items`, `item show`, and `log` take `--project <slug>` to read another project.
