# /orchestrate
**Objective** - without one, the objective is all the agenda work the run can do without the user, from `agent-dashboard items --all`, goal by goal in dependency order. One that names a goal, as `the open work of G3 "Hook refactor"`, followed by any words the user added, is that goal's open items, from `goal show G3` and `items --goal G3`, aimed at the goal's own objective and steered by the added words. One that names items is those items. A named objective may also be new work no item covers. Title the report `# Orchestrate <objective, or agenda>`, with the goal title's slug as its subject for a named goal and none for the whole agenda.

**Items** - before delegating an item, check that item alone, as `practices/dashboard/reconciling.md` describes.
- An item blocked only by items the run will finish joins once they land, and one blocked by a decision joins once the answer lands. Any other blocked item stays out, with the items it blocks
- Research goes first, since its answers may raise decisions the building would otherwise guess at. It runs read-only, as does the check of a user task marked `verifying`
- A research item a decision waits on is answered by a subagent in the item's linked doc, or a new one under `.agent/doc/work/`, and you then raise the decision. Where that subagent runs a cheaper model than yours, its plan has it draft the question, as `practices/dashboard/question-drafting.md` describes
- Where only part of an item waits on a decision, narrow the item to what remains once the rest is done

**Pre-flight** - read the items the objective covers too. A session at a terminal asks every question in chat, as the skill describes, the plain ones included. A session the dashboard started runs no `/consult`: it raises each question as a decision, blocks the items that decision holds, and carries on. Each smaller design question a consult would list as an assumed answer, it builds on that answer and records as a call with `--question`. An answer given in chat to a decision already open also goes in `decision answer`.

Then check whether the objective is ready. Count the open decisions and user tasks that block its work, the ones just raised included, against the work doable now, from `agent-dashboard goals` for a named goal or `items --doable` over the objective's items. Open research and user tasks awaiting a check count apart, as work to do before the building. The user: "If there is too much unresolved for a project/goal, the dashboard's state should somehow convey to me that an orchestrated session is inadvisable as it may head down the wrong direction (e.g. the count of unresolved decisions and user actions far outweighing the doable work is one signal)".
- Where what waits on the user outweighs the doable work, or blocks the work the objective is mainly about, say so with the counts, name the decisions that block the most work, and end the turn on the one-line question whether to start anyway on the doable work
- Otherwise give the counts in one line, naming the decisions that block the most work, so the user can answer them on the dashboard while the run goes, and go unattended

**Between delegations** - read `agent-dashboard answers --since <the run's start date>`. An answer frees the items it blocked, which join the objective. Record it word for word in the doc it governs, and carry it into the plans of the work it frees.

**Plans** - each also states that the project is on the dashboard and that the subagent reads `practices/agenda.md`, which agenda items it adds and closes itself, so two subagents never close the same item, and that it records its calls with `agent-dashboard call add --report <the run's report>`, with `--question` where `Calls` in that file calls for it. Its result gives the call IDs, each with its question, and the items it added and closed. Check those items as each result arrives.

**Refining** - make the judgment at the moments `What to record` in `practices/agenda.md` names. A refine item already in the objective is that judgment made: run it in agenda order. An area the close leaves unrefined gets its refine item.

**Stopping** - stop for blocked threads only once `agent-dashboard answers` shows no answer the run has not taken up. Under the default objective, finishing a goal moves the run on to the next.

**Close** - the calls need no item. Above Opus, where the close raises a batch of decisions the size `practices/dashboard/question-drafting.md` sets, have them drafted, pointing the brief at the report's lines.
