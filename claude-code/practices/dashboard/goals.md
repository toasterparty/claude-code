# Goals
A goal is a large milestone of a project, such as a phase, a release, or a ticket the user names, holding the items against it. A project holds few goals, often one or two, as in `Phase 1` and `Phase 2`. The user: "The goals created so far have been far too granular."
- **Never group by kind** - decisions, user tasks, and follow-ups go in the goal of the work they serve
- **Never group by source or theme** - a feedback round, an audit's findings, a plan's packages, a wishlist, or a theme such as guards is a set of items in the milestone it advances
- **Add a goal only for a new milestone** - one the user names, or one a design doc defines, such as its next phase. Otherwise put an item in the open goal it advances, and leave one that fits none without a goal

`agent-dashboard goal add --title "<title>" --objective "<one paragraph>" [--before G1 | --after G1]` prints `added G7`, and `goal rename G3 --title "<title>"` renames one.

Every goal has an objective: one paragraph on one line saying what the goal achieves and the criteria that make it done, so each session working it knows what the work is for and when to stop.
- **Drafting** - a goal without one ends with ` - no objective` in `goals`. Before other work in it, draft one from its title, its items, and the docs they link, never adding scope its items do not support, and record it with `agent-dashboard goal objective G3 --text "<one paragraph>"`. The same command rewrites one an agent wrote, where the work showed it wrong
- **The user's objective is final** - `goal objective` refuses one the user has written or accepted. Propose a change with `agent-dashboard goal propose G3 --text "<one paragraph>" [--sub "<reason>"]...`, which raises a decision
- **Only the user closes a goal** - once its done criteria are met and nothing else in it is open, ask them to with `agent-dashboard goal confirm G3 [--sub "<line>"]...`, one `--sub` per done criterion with its evidence. It adds a user task that closes the goal once marked done. Adding an item to the goal meanwhile drops that task, printing `dropped #62`, and the goal needs a new `goal confirm` once that work is done. A closed goal takes no new items
