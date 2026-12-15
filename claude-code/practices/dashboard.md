# Dashboard
What only some sessions need in a project on the agent-dashboard. `practices/agenda.md` comes first and says when to read each section, which stands alone, so read only the one your task names. The sections named for a skill layer over it: where one differs from the skill, the section holds. A new rule about the dashboard goes in one of these two files, never into a skill that also runs without it.

## Run steps
A skill's plain-worded steps mean these here, in place of `Steps` in `practices/reports.md`. Pass `--report <name>` on every record a run makes, as it makes it, where the command takes it.
- **Start the report** - before the run's first edit, with `agent-dashboard report start --skill <skill> [--subject <slug>] [--goal G3]`. It claims the next name, such as `20261120a-consult-agenda-ids`, writes the draft `.agent/reports/<name>.md` with the front matter it can supply, and prints the draft's path. A run over a diff or the whole agenda gets no `--subject`. `Read` the draft, add the fields of `Front matter` in `practices/reports.md` it left for the run, and complete it in one `Write`, unless the skill fills it as the run goes
- **Record a call** - `call add`, as `Calls` in `practices/agenda.md` describes
- **Raise a question** - `decision add`, as `Decisions` in `practices/agenda.md` describes, blocking the items that wait on it. It also says which questions still go in chat
- **Leave work open** - `item add`. Work the run left untested takes `--untested`, one item per group that would be exercised together, stating what no check exercised and what would exercise it, a user task where only the user can
- **Close the run** - as `Closing a run` below describes

The server renders four sections after the body, from the records linked to the report, so never write them, even where the skill's template has them: `Done` from the items closed, `Decided without asking` from the calls, `Blocked` from the decisions, and `Untested`. The body holds only what no record does, such as a deviation, why the run stopped, a consult's decisions and facts, or a refine's findings. An open item in it opens with its ID, as in `1. **#14 Drop the legacy parser**`, and carries no status, because the agenda alone tracks what is still open.

## Closing a run
Close in this order, because the report names the items the run opened:
1. Add the items the run leaves open, and raise its open questions, each with `--report <name>`.
2. Close the items the run settled with `item resolve` or `item drop`, each with `--report <name>`, its evidence naming the validation that passed.
3. Where the run left a goal's done criteria met and nothing else in it open, ask the user to close it, as `Goals` below describes.
4. Complete the draft in one `Write`, after the run's last edit.
5. Submit it with `agent-dashboard report submit <name>`, which prints `submitted <name>.md: opened [14, 15] closed [9]`. The server fills `opened` and `closed`. A refused submit changes nothing and keeps the draft: fix the draft and submit again.

A subagent closes its own run the same way and names the submitted report in its result. The chat close names the report, not a path or counts, and follows `Chat reports` in `practices/agenda.md`.

## Earlier reports
A submitted report never changes. It counts as archived once every item it opened is closed.
- `agent-dashboard report list [--skill <skill>] [--grep <text>] [--open]` - newest first, one line each, as `20261206a-next-hud.md G3 opened [14, 15] closed [9] open`. `--grep` searches the stored text, and `--open` keeps reports with an item still open
- `agent-dashboard report show <name>` - one report's text, with the sections the server renders

Whether a report's scope changed since is the `result` comparison in `practices/reports.md`. A report with no `result`, or whose `scope` names a path that no longer exists, counts as changed.

## /orchestrate
**Objective** - without one, the objective is all the agenda work the run can do without the user, from `agent-dashboard items --all`, goal by goal in dependency order. One that names a goal, as `the open work of G3 "Hook refactor"`, followed by any words the user added, is that goal's open items, from `goal show G3` and `items --goal G3`, aimed at the goal's own objective and steered by the added words. One that names items is those items. A named objective may also be new work no item covers. Title the report `# Orchestrate <objective, or agenda>`, with the goal title's slug as its subject for a named goal and none for the whole agenda.

**Items** - before delegating an item, check that item alone, as `Reconciling` below describes.
- An item blocked only by items the run will finish joins once they land, and one blocked by a decision joins once the answer lands. Any other blocked item stays out, with the items it blocks
- Research goes first, since its answers may raise decisions the building would otherwise guess at. It runs read-only, as does the check of a user task marked `verifying`
- A research item a decision waits on is answered by a subagent in the item's linked doc, or a new one under `.agent/doc/`, and you then raise the decision. Where that subagent runs a cheaper model than yours, its plan has it draft the question, as `Question drafting` below describes
- Where only part of an item waits on a decision, narrow the item to what remains once the rest is done

**Pre-flight** - read the items the objective covers too. `/consult` puts the non-trivial decisions in chat. Raise each plain one on the dashboard and block the items it holds, asking none of them in chat. An answer to a decision already open also goes in `decision answer`.

Then check whether the objective is ready. Count the open decisions and user tasks that block its work, the ones just raised included, against the work doable now, from `agent-dashboard goals` for a named goal or `items --doable` over the objective's items. Open research and user tasks awaiting a check count apart, as work to do before the building. The user: "If there is too much unresolved for a project/goal, the dashboard's state should somehow convey to me that an orchestrated session is inadvisable as it may head down the wrong direction (e.g. the count of unresolved decisions and user actions far outweighing the doable work is one signal)".
- Where what waits on the user outweighs the doable work, or blocks the work the objective is mainly about, say so with the counts, name the decisions that block the most work, and end the turn on the one-line question whether to start anyway on the doable work
- Otherwise give the counts in one line, naming the decisions that block the most work, so the user can answer them on the dashboard while the run goes, and go unattended

**Between delegations** - read `agent-dashboard answers --since <the run's start date>`. An answer frees the items it blocked, which join the objective. Record it word for word in the doc it governs, and carry it into the plans of the work it frees.

**Plans** - each also states that the project is on the dashboard and that the subagent reads `practices/agenda.md`, which agenda items it adds and closes itself, so two subagents never close the same item, and that it records its calls with `agent-dashboard call add --report <the run's report>`. Its result gives the call IDs and the items it added and closed. Check those items as each result arrives.

**Refining** - make the judgment at the moments `What to record` in `practices/agenda.md` names. A refine item already in the objective is that judgment made: run it in agenda order. An area the close leaves unrefined gets its refine item.

**Stopping** - stop for blocked threads only once `agent-dashboard answers` shows no answer the run has not taken up. Under the default objective, finishing a goal moves the run on to the next.

**Close** - the calls need no item. Above Opus, where the close raises a batch of decisions the size `Question drafting` sets, have them drafted, pointing the brief at the report's lines.

## /refine
- **Scope** - steer away from code a recent refine report covered and that has not changed since: list them with `report list --skill refine`, adding `--grep <path>`, and read only their `scope` and `result`. Recommend the scope of the first open refine item, or else an area the dashboard marks due. Otherwise pass over code that open work will soon rewrite
- **Earlier items** - open items an earlier refine report opened that fall in scope join the raised items at step 6: `report list --skill refine --open`, then `report show <name>`, then `item show <id>`. Check each against the current code first, locating it by its description since line numbers drift. One already addressed, or whose code is gone, closes as resolved. An earlier veto list of taste proposals joins as its proposals, one raised item each, and once they are settled, the work item that applies them closes with it
- **Their answers** - one the user defers stays open in its own report, and one they drop is closed with `item drop`. In autonomous mode, close those found addressed and leave the rest where they are. A subject handed to `/consult` gives each item's ID
- **Dispatched by an orchestrator** - return the IDs of the calls with the raised items, and add items only for what is still open after its answers
- **Close** - open one item for each entry of `Needs your review`, its ID opening the entry: a decision where it offers the user a choice, with the question step 6 would ask, or a user task for a `None` domain. Raise `Taste proposals` as one veto list with the work item that applies it, as `Veto lists` below describes, and open that section with `Veto list #<decision id>, applied by #<work item id>`. Also close any item asking for this scope to be refined

## /consult
- **Report** - it serves later sessions, not the user: never mention it in chat, the close included, or in a question
- **Read-only** - the dashboard runs a consult beside other read-only sessions, so what it settles reaches tracked files only through the items it adds
- **Subject** - one that opens with a goal, as `G3 "Hook refactor"`, is that goal, from `goal show G3` and `items --goal G3`, and any text after the title is what to settle about it. Its objective is part of what the consult may settle: record the agreed text as `Goals` below describes. The subject `agenda`, which also joins the candidates offered, follows `The agenda as subject` below
- **Research** - read earlier consult reports on the subject, from `report list --skill consult --grep <text>`. On conflict the newest wins
- **Nobody to answer** - a session the dashboard started can be answered, by the form its page shows. Only a headless run it did not start raises its questions as decisions and stops
- **Close** - raise each open question as a decision, its ID opening its line under `Open`. Add one work item for capturing the conclusions and one for implementing them. Close any item asking for this subject to be consulted, and, where the user says to implement now, the item opened for that
- **Called by another skill** - submit the report with no item linked to it, and return each decision with the item ID it settles

## The agenda as subject
`/consult agenda` asks whether the agenda captures the project's open work, in an order and at a scope that let sessions working it from the top do what the user wants. Walk every item of every goal, from `agent-dashboard goals` and `agent-dashboard items --all`. The report has no subject. Research looks for these, and each finding becomes a question under step 3's rules:
- **Gaps** - work probably needed that no item captures: open work a report's body names, a TODO left in a doc, code with heavy churn since the last refine report whose `scope` covered it, as `Earlier reports` above compares one, and work the code, docs, or recent history imply that nobody wrote down. An untriaged inbox asset is `/triage`'s to turn into items: name it at the close and suggest `/triage`
- **Order** - whether blockers sit above what they block, work that shares code or verification sits close together, and the priorities respect importance
- **Mismanagement** - a goal that keeps gaining items while none resolve, work drifting from what the project is for, items reworded rather than resolved, and decisions left waiting while work piles up behind them
- **Ambiguity** - an item an autonomous agent could misread: a headline open to two readings, no clear point at which it is done, or a link to a doc that no longer carries what the item needs. A goal whose objective is missing or no longer matches its items is ambiguous the same way
- **Stale goals** - a goal whose date has fallen well behind the rest. Judge "behind" by the other goals' dates and the spacing of recent commits, never by the calendar, since a project can sit idle for months. Ask whether to keep its items or drop them
- **Moves** - items or goals that would serve better elsewhere, each proposed as a question. A goal that is not a milestone, as `Goals` below defines one, is proposed for merging into the milestone its items advance

Apply each round's answers before the next round, with `item move`, `goal move`, `goal merge`, `item edit`, `item add`, and `item drop`.

## Veto lists
A batch of proposed changes only the user can settle is one veto list: a decision with one `picks = "several"` question, "Would you like to veto any of the following?", one option per proposal saying what it changes and where, and a last option `None of the above`. Every proposal the user does not veto gets applied by a later session, so add with it the work item that applies them, blocked by it, which receives the user's answer in its status log.

## Goals
A goal is a large milestone of a project, such as a phase, a release, or a ticket the user names, holding the items against it. A project holds few goals, often one or two, as in `Phase 1` and `Phase 2`. The user: "The goals created so far have been far too granular."
- **Never group by kind** - decisions, user tasks, and follow-ups go in the goal of the work they serve
- **Never group by source or theme** - a feedback round, an audit's findings, a plan's packages, a wishlist, or a theme such as guards is a set of items in the milestone it advances
- **Add a goal only for a new milestone** - one the user names, or one a design doc defines, such as its next phase. Otherwise put an item in the open goal it advances, and leave one that fits none without a goal

`agent-dashboard goal add --title "<title>" --objective "<one paragraph>" [--before G1 | --after G1]` prints `added G7`, and `goal rename G3 --title "<title>"` renames one.

Every goal has an objective: one paragraph on one line saying what the goal achieves and the criteria that make it done, so each session working it knows what the work is for and when to stop.
- **Drafting** - a goal without one ends with ` - no objective` in `goals`. Before other work in it, draft one from its title, its items, and the docs they link, never adding scope its items do not support, and record it with `agent-dashboard goal objective G3 --text "<one paragraph>"`. The same command rewrites one an agent wrote, where the work showed it wrong
- **The user's objective is final** - `goal objective` refuses one the user has written or accepted. Propose a change with `agent-dashboard goal propose G3 --text "<one paragraph>" [--sub "<reason>"]...`, which raises a decision
- **Only the user closes a goal** - once its done criteria are met and nothing else in it is open, ask them to with `agent-dashboard goal confirm G3 [--sub "<line>"]...`, one `--sub` per done criterion with its evidence. It adds a user task that closes the goal once marked done. Adding an item to the goal meanwhile drops that task, printing `dropped #62`, and the goal needs a new `goal confirm` once that work is done. A closed goal takes no new items

## Order
Item order is not sticky. The user, on #116: "1a Item order is not sticky, but user-ordering is given extra considered when e.g. an agent is organizing a project's items." So when you organize a project's items, you may move existing ones with `item move 14 (--before 12 | --after 12 | --goal G4 | --goal none)`. An item the user placed last carries the tag `placed by the user`: move it only for a reason that outweighs their placement.

Goal order stays the user's: never move or merge a goal without their agreement, and propose it instead. With it, `goal move G3 (--before G1 | --after G1)` moves a goal, and `goal merge G3 --into G1` moves everything of G3 into G1, after its items, and deletes G3.

## Reconciling
An agenda falls behind its repo: a commit resolves an item, or its linked document goes. A session working items checks only the item it is about to start, against `inbox/`, `agent-dashboard report list`, and recent git history. Walking the whole agenda is `/groom`'s, which the user starts from the dashboard. Classify the item:
- **Resolved** - evidence proves it done: a commit containing its change, the described behavior or file present in the repo, a deliverable that finished it, a plan whose boxes are all checked and whose changes landed, the user's decision recorded in a doc or plan, or a linked document gone with the work it named finished. A commit resolves a work item but never a decision. Close it with `item resolve`
- **Unclear** - only partial or circumstantial evidence that it is done. Never close one on a guess. Leave it in place, for `/groom` to raise
- **Blocked** - it needs something only the user can give: a decision, a task outside the agent's reach, validation that needs their hardware or credentials, or a `/consult` in unattended mode. Or it waits on another item still open. Record a blocker it did not yet name with `item edit <id> --add-blocked-by <n>`, first adding the blocking item where none exists, as `Kinds and blockers` in `practices/agenda.md` describes
- **Open** - doable now

Trust the kind and blockers before re-deriving anything: `items --doable` leaves out every user task, decision, blocked item, and research item before its date.

An answered decision closes and frees the items it blocked. Read the answer with `item show` before working such an item, because it is the user's word on how.

## Reading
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

## Other projects
Only a project's own sessions write its agenda. The user: "they own their own agendas, but they drop each other information into each others' inbox to triage at their discretion." Before deciding that no work exists, a session whose work touches another project of the account searches there too, with `search` or `--project`. Work it implies there goes to that project as a note: `agent-dashboard note --project <slug> --text "<markdown>"`, or `--text -` for stdin. The note stands alone: it states the work and the facts behind it, never only your item IDs, which name nothing there.

## Governance
These add to `practices/governance.md`.
- **Levels** - a domain the docs leave blank takes the default the user set for it on the dashboard's Settings, where only they can set one, and is Supervised where they set none. `agent-dashboard governance` prints the level each domain holds and what sets it. The session start loads that table after the docs, and it binds where the two differ. Where the dashboard is unreachable, the docs alone hold
- **Dispatch** - one row per class of session the dashboard may start without the user's click: `Dispatch: Task check`, `Dispatch: Inbox triage`, `Dispatch: Research`, and `Dispatch: Clone work`. Its levels are the account's, each starting Supervised, and only a row of the personal doc overrides one for a project. The tracked doc stays silent on it, since it is the user's trust in their own dashboard
- **None** - work left for the user is a user task, and the items that need it are blocked by it
- **Supervised** - an item the user wrote, approved, or picked by name, such as "do 14", is an approved intent. An unattended run raises a decision asking whether to carry out any other item in the domain, with the item blocked by it
- **Delegated** - name the domain with `call add --domain <domain>`, or afterwards with `agent-dashboard call edit C<n> --domain <domain>`. The command takes the authority from the doc and refuses a domain it does not list. Tuning and markup the user never reads, such as a breakpoint, a spacing, or a markup structure, is `Implementation`. Wording the user reads keeps its own domain
- **Autonomous** - still record each call worth one with its domain: the dashboard shows it only under a filter and leaves it off the report

## Question drafting
A session on Opus or above can have a cheaper model write out the question files it raises. The session settles each question's premises, options, and recommendation, and the drafter only words them.
- **A subagent already doing the work** drafts the questions it leads to, at any size, where it runs a cheaper model than the session and the question is sure to be raised, such as the decision a research item waits on. Its plan asks for the draft
- **A new Sonnet subagent drafts a batch** only in a session above Opus, for about ten questions or more, and only where the brief can point to facts already on file. In an Opus session, a batch would have to run to dozens
- **A questionnaire in chat is never handed off**, since the session would write it again in its reply

Spawn a new drafter with `model: sonnet`, in the foreground. The brief, or the plan of a subagent already at work, gives per question:
- The file to write, in a directory from `mktemp -d`, since `.agent/outbox/` would publish it to the dashboard
- The decision's ID, where the question goes on an existing one, and its history: an earlier answer, quoted, and why the question is back
- The facts it rests on, each premise already checked, as pointers where they are on file: a `path:line`, an item, or a report
- The options, what each leads to, and the recommendation with its reason, or that there is none. A subagent drafting from its own research proposes these, and the session decides them in the check

And once for the batch:
- The layout: one TOML file per decision, as `agent-dashboard decision add --help` shows, under the questionnaire rule in `output-styles/concise-plus.md`, for a reader who has not seen the code, plus any rules the calling skill sets
- The boundary: it adds no option, premise, fact, or recommendation the brief lacks, and drops none it has. Where something is missing, it writes a line `GAP: <what is missing>` in that file instead
- The result: the paths written and the gaps, never the question text

Read every draft before raising it, since the user takes its words as the session's own. Check that options, premises, recommendation, and `picks` match what the session decided, that nothing was added, and that every `GAP:` is resolved. Fix a draft with `Edit`, then raise it with `--question <file>`. Where most drafts need more than a fix to their wording, write the rest yourself.
