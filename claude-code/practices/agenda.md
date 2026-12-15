# Agenda
The agenda lists what is still open in a project, for two readers: a fresh session asked "What's next on the agenda?", and every session closing out its work. A good session closes more items than it adds.

The agenda lives on the agent-dashboard server, which the user reads and answers from its pages. Sessions read and write it only through the `agent-dashboard` command, run from the project's directory or any directory under it. Read it when the user asks about it or what's next. Before reporting a task done, record what the session resolved and left open, because the next prompt usually lands in a fresh session that knows only what the agenda says. A hook reminds you of this once per session, after your first edit outside `.agent/`.

Any number of sessions may record at once, since the server serializes every write and hands out every ID. A subagent records its own work as the brief its parent wrote directs: it adds the items its work leaves open and closes the ones it settled, linking its report where it writes one, and lists both in its result. It never raises a decision, though: it returns each question to its parent session in its result, because the parent decides what reaches the user, and an orchestrator stands in for the user on what its subagents raise.

The sections up to `Chat reports` hold what every session needs. Those after it are reference for the skills and questions that name them.

## The command
`agent-dashboard help` lists the subcommands, and `agent-dashboard <subcommand> --help` gives each one's flags. Item IDs are accepted as `12` or `#12`, and goals as `3` or `G3`. Output is plain text, sized to read whole.

A non-zero exit means the command did nothing, and its error text says what to do:
- `1` - the server refused the request, as `error: <reason>`. Fix the request and run it again
- `2` - the arguments are malformed, and the usage text says how. Fix them and run it again
- `3` - the dashboard is unreachable, because the runner on this host is not running or cannot reach the server. Say so in your final message and stop, since no record of the work can be kept
- `4` - the directory is in no dashboard project. Only the user adds a project, by running `agent-dashboard add [<name>]` in its root, because which repos the dashboard tracks is theirs to decide: never run it yourself. Tell them so and stop any work that needs the agenda, except that `/orchestrate`, `/refine`, and `/consult` go on as `Without the dashboard` describes

A dashboard session, one the dashboard started, runs with its goal set, so `items`, `item add`, `decision add`, `call add`, `call group`, `call list`, `report start`, and `answers` act on that goal unless `--goal` names another. Elsewhere, `item add`, `decision add`, `call group`, and `report start` record in no goal unless `--goal` names one, which `agent-dashboard goals` lists, `call add` takes the goal of the group or item it names, else none, and `items`, `call list`, and `answers` cover every goal and the work in no goal. `--goal none` names no goal on any of these, overriding the session's goal, and on `items`, `call list`, and `answers` lists only the work in no goal.

## What to record
Open work the agenda tracks includes:
- design not yet created
- functionality not yet implemented
- changes only the user can settle, as `Veto lists` describes
- decisions not yet made
- questions not yet researched, under the rule below
- verification or validation not yet done
- tasks outside the project's scope or beyond an agent's capabilities, for the user to carry out
- plans not yet executed
- releases not yet made
- data not yet gathered
- feature-complete code not yet `/refine`d
- incomplete plans not yet `/consult`ed

Feature-complete code passes through `/refine` at least once, though not after every change. When to refine is a judgment call, weighing the risk of building on unrefined code, what the refine would gain, and how soon queued work will rewrite the code, because a refine of code that changes again soon is paid for twice. A session makes that judgment at each of these moments, and where a refine is worth it, adds a refine item naming the area, or widens a refine item already open, since one item per module reads better than a trail of small ones:
- **A feature finished on an area** - the session that finishes a feature, a rewrite, or a large fix, such as the last screen of a menu port
- **Risky work about to lean on the area** - before work that is costly to get wrong builds on it, such as a save-format migration on an unrefined serializer. Block the risky item by the refine item, so the refine lands first
- **The goal whose work touched the area about to close** - before `goal confirm`, such as a `Phase 1` goal whose items rewrote the importer, add the refine item to that goal, since once the goal closes no open work brings a session back to that code
- **An area the dashboard marks due** - where the dashboard marks an area due, because the lines changed since its last refine passed a threshold, the session that sees the mark adds the item

Where open items will still reshape that code, such as decisions waiting on the user and the work they gate, the refine item is blocked by them. A small fix gets no refine item. The refine item carries the judgment: sessions take it in agenda order like any work, and the user drops one they judge not worth it, so no session asks whether to refine.

A session that meets an unknown outside its task records it as an item rather than researching it on the spot, because the detour grows the session past its scope. The item states the question and what its answer would change. Such an item is a research item, `--kind research`: work whose output is a change to the agenda and `.agent/doc/`, never to a tracked file, such as a question to look into, a check or test to run, or feedback to read. The dashboard lists research ahead of building and runs it read-only, so research never waits behind a build. Where the answer feeds a decision only the user can make, whoever completes the research raises the decision then, with its whole question, as `Decisions` below describes, because the user can only weigh a question whose options the research has worked out. Research worth doing only on one answer of a pending decision gets its own item, blocked by that decision.

Never add an item for committing or pushing a session's own diff, such as "commit and push the staged changes", because the user owns staging, committing, and pushing. A release not yet made is open work, and the commits leading up to it are not. Work that waits on a pull request merging, or on another git event such as a release tag, is open work blocked by that event, as `Kinds and blockers` describes.

Skip work that is minor and cannot be forgotten, especially when something else already forces it: a check that gates the merge of a PR, a build error the next build reports, a step the running plan already lists. Every such item pushes a real one further down.

## Items
An item is one piece of open work in a goal: a work item or a research item for an agent, a user task, or a decision. It has a permanent ID and a one-line headline stating what is open, and nothing else: never its source in parentheses, such as `` (`hud-blending.md`) ``. The documents that carry the detail, where one exists, are its references instead: a report, a doc, a URL. Never an `inbox/` asset, under the rule below. Sub-bullets under the headline may carry short background a later session would otherwise rediscover: a finding, a constraint, an approach already ruled out. Where the work stands now, such as "half the screens ported" or "waiting on the user's hardware check", goes in the item's status log under `Status` below, never in a sub-bullet, because a dated note in a sub-bullet stays after it goes stale and nothing marks which one is current. Anything longer goes in a referenced doc, and an item never holds reports, code snippets, proposals, plans, or data. `items` prints them like this:

```
## G3 Hook refactor - 2026-11-19
- #12 Decide whether the pause screen draws premultiplied like the HUD `Decision`
- #14 Port the premultiplied draw path to the pause screen `blocked by #12`
    - The inventory screen shares its draw call, so it changes too
- #15 Recheck the reticles in game on a rebuilt ISO `User task`
```

Add a work item, a research item, or a user task with:

```
agent-dashboard item add --headline "<one line>" [--goal G3|none] [--kind work|research|user-task] [--sub "<line>"]... [--ref "<label>=<target>"]... [--step "<line>"]... [--check "<line>"] [--not-before YYYY-MM-DD] [--blocked-by 12,13] [--model fable|opus|sonnet] [--before 14 | --after 14] [--report <name> [--untested]]
```

It prints `added #57 to G3`. The headline is one line of at most 100 characters, without tags; the command refuses a longer headline or goal title, so move the rest into a `--sub`. Each `--sub` is one sub-bullet line: `--sub "The inventory screen shares its draw call"` stores `- The inventory screen shares its draw call`, and a value that starts with spaces and `- ` is stored as given, nested one level deeper. Each `--ref` is one reference, a label and its target: an `http(s)` URL, a report name, or a path under `.agent/` written without that prefix, with an optional `#anchor`, as `--ref "design=doc/hud-blending.md#pause-screen"`. The pages turn it into a link. An item, decision, or call about a pull request carries its URL, as `--ref "PR 188=https://github.com/<owner>/<repo>/pull/188"`, so the user opens it from the page in one click. A decision or user task about a deliverable in `outbox/`, such as a mock or a draft the user reviews, references it the same way, as `--ref "mock=outbox/round11-layout-mock/README.md"`, so the user opens it from the page. The user, on a decision about a PR: "A decision like this should include a hyperlink to the PR". Each `--step` is one step of a user task, in order, which the user ticks as they go, so a user task states what the user does as steps rather than sub-bullets. `--report` links the item to the report of the run that opened it, as `practices/reports.md` describes, and `--untested` with it marks the item as work that run left untested, which the report then lists under `Untested`.

A document with several open points gets one item per point, each referencing it, so the user can rank an urgent question above unrelated work. Group points that would be resolved together into one item.

## IDs
The server gives every item a permanent ID, `#N`, which `item add` or `decision add` prints, so a dependency, a report, a log line, or the user ("do 14") can name it. Never write an ID anywhere, a report included, before the command has printed it. Write a number from outside the agenda, such as a pull request, without the `#`, as in `PR 188`, so no reader takes it for an item.

An ID is never reused or renumbered, because an old reference would then point at the wrong item. An item narrowed to its remaining work with `item edit`, as `Updating` describes, keeps its ID. An item split in two keeps its ID on the part that stays, narrowed with `item edit`, and the part split off is a new item added with `--after` the first.

## Kinds and blockers
Each kind and blocker below records a fact a session confirmed, so the next session does not rediscover it, and the pages and `items` show it as the tag after the headline:
- **Research** (`Research`), added with `--kind research` - an agent's work that changes only the agenda and `.agent/doc/`, as `What to record` describes. It closes by becoming the decision it worked out, by resolving once it raised what it found as decisions, calls, or items, or by dropping as moot
- **User task** (`User task`), added with `--kind user-task` - only the user can carry it out: a check on their hardware, a step needing their credentials, an action on a PR, a task outside the project. The user marks it done, with a note, in the `User tasks` tab of the project's page on the dashboard. Where an agent can confirm it took effect, give it `--check "<one line an agent verifies>"`: the user's `Done` then leaves it open as `verifying` in the agents' queue until the user starts its check from the dashboard, a read-only session that closes it with `item resolve` when the check passes, or returns it to the user with `agent-dashboard item check-failed <id> --text "<what failed>"`
- **Decision** (`Decision`), added with `decision add` under `Decisions` below - a decision only the user can make. No session makes it on its own lean, even where it would recommend an answer
- **Blocked** (`blocked by #12, #13`), from `--blocked-by 12,13` - the item cannot start until those items close. Every block names an item, so blocked work always waits on someone. An item that waits on a decision is blocked by that decision. A wait on the user's own event or choice, such as a release that is theirs, is a user task or decision that blocks the item. A wait on an event outside the agenda, such as an upstream release, is a research item to check whether it happened, dated with `--not-before YYYY-MM-DD` so it is not doable before a recheck is worth it, shown as `not before 2026-12-20`, that blocks the item. The server refuses a block that would make items wait on each other
- **Model** (`Fable`, `Opus`, `Sonnet`), from `--model` - the model a session working the item should run, where the work needs more judgment, or less, than the default. `item edit` sets it with `--model` and clears it with `--clear-model`

Work that waits on a pull request merging, or on another git event such as a release tag, is blocked by one item per event, never by a wait written into its headline alone, such as "When P4 merges, tell the team", which no page can show as blocked. Where the user or their team makes the event happen, the blocker is a user task named for the event, such as `P4 merged`, with the pull request linked by `--ref` and a `--check` an agent runs with `gh`, such as "`gh pr view 188` shows it merged". Where it is outside the user's hands, such as an upstream pull request, the blocker is a research item dated with `--not-before`, as above.

A dependency is set on the blocked item only. The server clears a blocker from every item it blocked once it closes, so a blocker never goes stale. On an existing item, `item edit <id>` changes these: `--blocked-by 12,13` replaces the blockers, `--add-blocked-by 13` adds one, `--clear-blocked-by` removes them all, `--not-before` and `--clear-not-before` set and clear a research item's date, `--check` and `--clear-check` set and clear a user task's check, and `--kind work|research|user-task|decision` changes the kind, `decision` with `--question` as for `decision add`.

## Status
`agent-dashboard item status <id> --text "<one line>"` adds a dated entry to an open item's status log, signed by your session: where the work stands now, in a line that reads alone without the earlier entries, as "Ported the pause screen. The inventory screen still draws straight alpha". Add one when a session leaves an item partly done, or learns something that changes what the next session does first. The server adds its own entries when an item is resolved or dropped, when a decision is answered, and when an item it blocked is unblocked, so never restate those. `item show` lists the log newest first.

## Decisions
A decision only the user can make is raised with its whole question, the moment it is known, because the user answers it in the `Decisions` tab of the project's page on the dashboard from the question alone, long after the session that raised it has ended:

```
agent-dashboard decision add --headline "<one line>" --question - [--goal G3] [--sub "<line>"]... [--ref "<label>=<target>"]... [--blocked-by 12,13] [--before 14 | --after 14] [--report <name>] <<'EOF'
preamble = """
Optional markdown above the first question: background the questions share."""

[[question]]
heading = "The question?"
elaboration = """
Markdown: what is at stake, data, examples."""
picks = "one"

[[question.option]]
text = "An option, and what it leads to."
recommended = true

[[question.option]]
text = "Another option, and what it leads to."
EOF
```

`--question` takes this TOML file, or `-` for stdin as above, and `agent-dashboard decision add --help` gives its full form. Questions are numbered and options lettered in file order. The content follows the questionnaire rule in `output-styles/concise-plus.md`, with the context a reader who has not seen the code needs, but the file sets what that rule's layout says in words: `picks = "several"` makes a choose-all-that-apply question, a veto list included, which the form shows as checkboxes, and `recommended = true` marks the option the rule would mark `(Recommended)`. Each option is one line. The command prints `added #58 to G3`, then one line per question saying what the form will show, as `question 1: one pick of 3, b recommended`. Check each line against the control and the recommendation you meant, and where one is wrong, drop the decision with `item drop` and raise it again fixed, before the user answers it. Then block the work that waits on it, with `--add-blocked-by 58` on an existing item and `--blocked-by 58` on a new one, and carry on with other work or end. On Opus or above, read `practices/question-drafting.md` before writing a question yourself.

A design gap is known the moment a session meets it: a choice that later work will need, that nothing written settles, and that only the user can make. Raise it then, even where the session's own task does not wait on it, rather than leaving it for a later session to stumble on mid-run, because an orchestrated run should start with every answer it needs. The user: "The ideal orchstration has has all the answers it needs before it starts." Where the options still need research to work out, add the research item instead, as `What to record` describes.

A finished research item can instead become the decision itself, with `item edit <id> --kind decision --question -`. `agent-dashboard decision ask <id> --question -` sets or replaces the question of an open decision before any part of it is answered.

The user answers in the project page's `Decisions` tab. `agent-dashboard decision answer <id> --text "<the user's words>"` records an answer the user gave in a session instead, word for word, as the `/consult` of an `/orchestrate` pre-flight does. It closes the decision, so use it only for the user's own answer to that decision's question.

## Calls
A call is a choice a session made without asking that the user could observe and might plausibly veto, as `Decided without asking` in `practices/decisions.md` defines one, never a routine choice. Record each the moment it is made, not at the run's close, so the user can review it in the `Calls` tab of the project's page, accepting or vetoing it with a note, even where the run never closes:

```
agent-dashboard call add --text "<what was chosen>" --context "<the background that made the choice come up>" --alternative "<the alternative given up>" [--item 14] [--ref "<label>=<target>"] [--domain "<governance domain>"] [--group CG2] [--goal G3] [--report <name>]
```

It prints `added C4`: a call has an ID of its own, `C<n>`, never `#<n>`. `--text` is at most 100 characters, as a headline is, and the command refuses a longer one. `--context` is required: markdown, the call's description on the page, written for a reader who has not seen the run and never repeating `--text`, because the user reviews the call from it. The command refuses a call without one, or with one that only repeats the text. Every other value is one line. `--item` names the item the call shaped, `--ref` the doc or spec section it shaped, as `item add --ref` takes one, and `--report` the run's report, which then lists the call under its `Decided without asking`, as `Body` in `practices/reports.md` describes. In a project with a governance doc, as `practices/governance.md` describes, `--domain` names the domain the call falls in, and the command takes its authority from the doc, refusing a domain the doc does not list: an `Autonomous` domain's calls are recorded but shown only under the Calls tab's filter. Tuning and markup the user never reads, such as a breakpoint, a spacing, or a markup structure, is `--domain Implementation`, so its call is hidden where the doc sets `Implementation` to `Autonomous`. Wording the user reads, such as a label, is not tuning and keeps its own domain.

When you know several calls will share background before you make them, such as the calls of one item's build or of one design pass, open a group first: `agent-dashboard call group --title "<what they share, at most 100 characters>" --context "<the shared background>" [--goal G3] [--report <name>]` prints `added CG2`. Add each of those calls with `--group CG2`, and keep its `--context` to what is its own, since the page shows the group's context above it. A lone call keeps its whole background in its own `--context`.

A call needs no decision, and nothing waits on its review. `answers` lists each veto still standing, with the user's note, and so does `call list --vetoed`: revert the call or do what the note asks, then record that with `agent-dashboard call supersede C4 --by "<one line, such as reverted in a1b2c3d>"`. A call a later call replaces is superseded the same way, `--by C7`.

## Updating
- Close what the session resolved and add what it left open. A session that changed nothing open leaves the agenda alone.
- Check an item against `inbox/`, `agent-dashboard report list`, and recent git history before starting it, as `Reconciling` describes.

Close an item with one of:

```
agent-dashboard item resolve <id> --evidence "<one line>" [--report <name>]
agent-dashboard item drop <id> --evidence "<reason>" [--report <name>]
```

The server logs the item with its evidence, clears it from every item it blocked, dates its goal, and marks archived each report whose opened items are now all closed. It prints `resolved #14` or `dropped #14`, then `unblocked #15` for each item that no longer waits on anything, then `report <name>.md is archived` for each report it archived. Name a report in the evidence by its file name. To narrow an item instead of closing it, use `item edit <id>` with `--headline "<one line>"`, `--sub "<line>"`... (replacing every sub-bullet), `--clear-subs` (dropping them all, as when a sub-bullet moved to a reference), or `--add-sub "<line>"`. `--ref` and `--step` replace an item's references and a user task's steps in the same way, and `--add-ref` and `--add-step` append one. Where it is partly done, add a status entry as well, as `Status` describes.

No session reads the log by default: `agent-dashboard log --grep <text>` lets the user, or a session they ask, trace an item that vanished, from lines like `- 2026-11-20 #14 resolved: Port the premultiplied draw path to the pause screen. Landed in a1b2c3d`.

## Inbox independence
`inbox/` is the user's, and they may delete anything in it at any time, so no item names, links, or depends on an `inbox/` asset. Triaging one, the work `/triage` does, means carrying every action it implies into items that stand alone: the headline and sub-bullets state the work, and where the detail runs longer, a copy or distillation under `.agent/doc/` carries it, linked as any doc is. A plan not yet executed is copied whole, since the executing session must read all of it. Once its actions are on the agenda or done, the asset is safe to delete. Never wait on the user to delete it, and never delete or archive it yourself unless the user names it in a request: archiving the inbox is the user's, so an asset stays in place, finished or not, until they archive or delete it.

## Other projects
Each project owns its agenda, and only its own sessions write it, since every write acts on the project of the current directory. The user: "they own their own agendas, but they drop each other information into each others' inbox to triage at their discretion." So before deciding no work exists, a session whose work touches another project of the account searches there too, with `search` or `--project`, because the session that found the work may have recorded it in its own project. A session whose work implies work in another project of the account sends that project a note instead of writing its agenda: `agent-dashboard note --project <slug> --text "<markdown>"`, or `--text -` for stdin. The note lands in that project's `inbox/` under a line naming the sending project, and that project's sessions triage it like any inbox asset, so it stands alone: it states the work and the facts behind it, never only the sender's item IDs, which name nothing there.

## Chat reports
The user: "Don't mention agenda updates in chat unless I mention them explicitly". So a reply, a task's closing reply and a skill's close included, gives agenda counts, or names the items a session added, closed, or changed, only where the user's message mentions the agenda, its items, or the dashboard. Otherwise describe the work you did by what it changed in the project, never by the items it touched. Where the user's message does mention them, give counts by kind from `status` or `goals`, as in "Resolved 3 items and added 2. 12 decisions and 2 user tasks wait on you.", without item IDs mid-sentence, because the user skims past a list of IDs and reads the dashboard to learn which items they are.

An item that needs the user's action, and holds up much of the work until they act, gets one line whether they mentioned the agenda or not, such as a decision just raised that blocks most of the objective: say what it is about in words, with its ID after, so the user can name it back. That line asks for their action rather than reporting an update.

Items you are about to open count as agenda state: the context of a question about them gives their number and kinds, never a table of the items or their options, which the agenda holds once they are added.

When the user asks which items, or to choose between items, name each one. A question that ranks items names only those it asks to rank.

## Reading
- `agent-dashboard status` - the open counts, named as the dashboard's tabs name them, as `Decisions (4) | User tasks (2) | Agent work (1 research, 1 verifying, 3 doable, 1 blocked)`, a zero count left out, or `nothing open`. `research` counts the open research items and `verifying` the user tasks done and awaiting an agent's check
- `agent-dashboard goals [--closed]` - one line per open goal in order, with its date and what it holds open, as `G3 Hook refactor - 2026-11-19: Decisions (2) | User tasks (1) | Agent work (3 doable, 1 blocked)`, ending ` - no objective` on a goal that needs one. `--closed` lists the closed goals instead
- `agent-dashboard goal show G3` - one goal whole: its status, its objective and who wrote it, and what it holds open
- `agent-dashboard items [--goal G3 | --all] [--kind work|research|decision|user-task] [--doable | --blocked]` - open items in goal order, under each goal's heading. `--doable` alone means work items; `--kind research --doable` lists the research an agent can take now
- `agent-dashboard item show 12` - one item whole: its goal, blockers, what it blocks, linked reports, references, sub-bullets, a user task's steps, its status log, and a decision's question and answer
- `agent-dashboard answers [--goal G3 | --all] [--since YYYY-MM-DD]` - the user's answers to decisions, notes on user tasks, and vetoes of calls still standing, newest first, the last 30 days by default
- `agent-dashboard call list [--goal G3 | --all] [--unreviewed | --vetoed | --superseded]` - the calls that stand, as `Calls` describes, each with its review
- `agent-dashboard log [--grep <text>] [--limit <n>]` - closed items, oldest first, the last 50 by default
- `agent-dashboard search <text>` - the open items of every project of the account whose headline or a sub-bullet holds the text, ignoring case, under each project's slug

`goals`, `goal show`, `items`, `item show`, and `log` take `--project <slug>` to read another project of the same account instead, as `Other projects` describes.

An answered decision closes and drops off every item it blocked, each of which gains an entry in its status log carrying a one-line answer, or pointing to `item show` for a longer one. Read the answer in `item show` before working such an item, because it is the user's word on how.

## Goals
A goal is a large milestone of a project, such as a phase, a release, or a ticket the user names, holding the items against it, so the reader can take or skip the group whole. A project holds few goals, often one or two, as in `Phase 1` and `Phase 2`, because the user reads every goal as list clutter: "The goals created so far have been far too granular."
- **Never group by kind** - decisions, user tasks, and follow-ups go in the goal of the work they serve, since the `Decisions` and `User tasks` tabs already gather each kind
- **Never group by source or theme** - a feedback round, an audit's findings, a plan's packages, a wishlist, or a theme such as guards is a set of items in the milestone it advances, each linking the doc it came from
- **Add a goal only for a new milestone** - one the user names, or one a design doc defines, such as its next phase. Otherwise put an item in the open goal it advances, and leave one that fits none without a goal

`agent-dashboard goal add --title "<title>" [--objective "<one paragraph>"] [--before G1 | --after G1]` prints `added G7`, and `goal rename G3 --title "<title>"` renames one, a title of at most 100 characters. The server dates a goal on every change to its items, which tells `/consult agenda` which goals have gone quiet.

Every goal has an objective: one paragraph on one line saying what the goal achieves and the criteria that make it done. It tells each session working the goal what the work is for and when to stop, and the user reads and edits it on the goal's view of the project page.
- **Drafting** - a goal without one ends with ` - no objective` in `goals`. Before other work in it, draft one from its title, its items, and the docs they link, never adding scope its items do not support, and record it with `agent-dashboard goal objective G3 --text "<one paragraph>"`. A new goal gets one at once, through `goal add --objective`. `goal objective` also rewrites an objective an agent wrote, where the work showed it wrong
- **The user's objective is final** - once the user has written or accepted an objective, `goal objective` refuses it. Propose a change instead with `agent-dashboard goal propose G3 --text "<one paragraph>" [--sub "<reason>"]...`, which raises a decision showing the old and the new text and drops any earlier proposal still open on the goal. The objective changes only if the user accepts it
- **Only the user closes a goal** - once its done criteria are met and nothing else in it is open, ask them to with `agent-dashboard goal confirm G3 [--sub "<line>"]...`, one `--sub` per done criterion with its evidence. It adds the user task `Confirm <goal title> is done`, and marking that done closes the goal. While it waits, adding an item to the goal or moving one into it drops it, so a goal never closes over open work: the command then prints `dropped #62` after its usual line, and the goal needs a new `goal confirm` once that work is done. A closed goal takes no new items until the user reopens it on its page

## Order
The order decides what the next session works on. Insert a new item or goal where its priority puts it, with `--before` or `--after`.

Item order is not sticky. The user, on #116: "1a Item order is not sticky, but user-ordering is given extra considered when e.g. an agent is organizing a project's items." So when you organize a project's items, you may move existing ones with `item move 14 (--before 12 | --after 12 | --goal G4 | --goal none)`, `--goal` appending it to that goal, which must be open, or with `none` taking it out of every goal. The user moves items on the dashboard's pages, and an item they placed last carries the tag `placed by the user` in `items` and `item show`: give that placement extra weight, and move such an item only for a reason that outweighs it. Your move clears the tag.

Goal order stays the user's: never move or merge a goal without their agreement, and propose it instead. With their agreement, `goal move G3 (--before G1 | --after G1)` moves a goal, and `goal merge G3 --into G1` moves everything of G3 into G1, its open items after G1's, and deletes G3.

## Veto lists
A change only the user can settle, one that is controversial or whose details the user contested or showed interest in, goes to them as a decision or a call, never as a work item, because a work item waits for an agent, and nothing in it makes the user settle it. A change a session already made is a call, which the user may veto, as `Calls` describes. A change proposed but not yet made is a decision, and a batch of such proposals is one veto list: a decision with one choose-all-that-apply question, "Would you like to veto any of the following?", one option per proposal saying what it changes and where, and a last option `None of the above`. Every proposal the user does not veto gets applied by a later session, so add with the veto list the work item that applies them, blocked by it, which receives the user's answer in its status log. Routine changes get neither, since the unstaged diff already lists them.

A commit settles no decision and accepts no call, because the user commits a diff in bulk and a commit approves nothing in particular. Neither does any model's review, whatever a project's governance doc says.

## Reconciling
Reconciling checks items against the repo, because an agenda falls behind it: a commit resolves an item, or its linked document goes. A session working items checks only the item it is about to start. Walking the whole agenda is `/groom`'s, the agenda upkeep pass, which the user starts from the dashboard. Classify each item checked:
- **Resolved** - evidence proves it done. A commit shows only that work landed, never that the user decided or approved anything, so it resolves a work item but never a decision. Evidence is a commit containing the item's change, the described behavior or file present in the repo, a deliverable that finished it, a plan whose boxes are all checked and whose changes landed, the user's decision recorded in a doc or plan, or a linked document gone with the work it named finished. Close it with `item resolve`
- **Unclear** - only partial or circumstantial evidence that it is done. Never close one on a guess. A session checking the item it is about to start leaves it in place, and `/groom` raises it for the user
- **Blocked** - it needs something only the user can give: a decision not yet made, a task outside the agent's reach, validation that needs their hardware or credentials, or a `/consult` in unattended mode. Or it waits on another item still open
- **Open** - doable now

Trust the kind and blockers before re-deriving anything. A user task, a decision, an item with a blocker, or a research item before its `not before` date is blocked without a check, and `items --doable` leaves all of them out.

Record each blocker the check finds that the item did not yet name with `item edit <id> --add-blocked-by <n>`, first adding the blocking item where none exists: a user task or decision for a wait on the user, a dated research item for a wait outside the agenda, as `Kinds and blockers` describes.

## What's next
Answer "What's next on the agenda?" with the top item of the top goal in `agent-dashboard items`: what resolving it takes and why it ranks first, then a line each for the next two. Stop there. The user agrees or reorders, then asks next turn to implement it or to walk through its decisions. `/next` is the user's way to work the agenda in one run.

Answer "What's on me?" with `agent-dashboard items --all --kind decision` and `items --all --kind user-task`, by goal in agenda order, and point the user to the `Decisions` and `User tasks` tabs of the project's page on the dashboard, where they answer decisions and mark user tasks done.

## Record verbs
`/orchestrate`, `/refine`, and `/consult` also run in a project with no dashboard, so they record through verbs: each verb means the commands listed below on the dashboard, and what `Without the dashboard` gives it elsewhere. A skill step that names one of these commands performs its verb.

At its start, such a run checks for the dashboard once, with `agent-dashboard status`, and keeps the answer for the whole run:
- Exit 0 - the dashboard. Record through the commands below
- The shell finds no `agent-dashboard` command (exit 127), or it exits 4 - no dashboard. Follow `Without the dashboard`, and run no other `agent-dashboard` command, since each would fail the same way
- Exit 3 - the dashboard is down, as `The command` describes. Say so and stop, as on any exit 3. The runner is what decides exit 4, so while it is down, a project off the dashboard looks the same as one on it

The verbs, and the commands each covers on the dashboard:
- **Start a report** - `report start`, as `practices/reports.md` describes
- **Raise a decision** - `decision add` and `goal propose`, as `Decisions` describes
- **Record a call** - `call add`, as `Calls` describes
- **Add an item** - `item add` and `goal confirm`, as `Items` and `Goals` describe
- **Close an item** - `item resolve`, `item drop`, and `decision answer`, as `Updating` and `Decisions` describe
- **Update an item** - `item edit`, `item status`, `item move`, `goal objective`, `goal move`, and `goal merge`
- **Read the agenda** - `status`, `goals`, `goal show`, `items`, `item show`, `answers`, `call list`, `log`, and `search`
- **Read earlier reports** - `report list` and `report show`
- **Submit the report** - `report submit`, as `Closing a run` in `practices/reports.md` describes

## Without the dashboard
A run of `/orchestrate`, `/refine`, or `/consult` that found no dashboard, as `Record verbs` describes, keeps its records in one report file, `.agent/outbox/report-<skill>[-<subject>]-<YYYY-MM-DD>.md`, with `-2`, `-3`, and so on appended where that name is taken. The file is for the user alone: no later run reads it, and no local agenda stands in for the dashboard, so the work it lists comes back only when the user asks for it. Each verb means:
- **Start a report** - at the point the skill starts its report, write the file with the front matter `practices/reports.md` gives, filling `skill`, `date`, `branch`, `commit`, and `subject` yourself and leaving out `config`, `goal`, `opened`, and `closed`, which only the command and the server fill. A subagent writes a file only where it runs one of these skills itself, such as a `/refine` an orchestrator dispatched, and names it in its result. Any other subagent lists its records in its result, and its parent writes them into its own file
- **Raise a decision** - while the user is at the keyboard, ask in chat instead, as `practices/decisions.md` directs, including the plain questions a dashboard run would raise there rather than ask. Once nobody is there to answer, as in unattended mode, write the question whole into the file, laid out as the questionnaire rule in `output-styles/concise-plus.md` lays one out, under the section the skill names for open questions, or `## Unanswered questions` where it names none. Leave the work that waits on it undone, under `Open work`, naming the question
- **Record a call** - a numbered line under the skill's section for calls, or `## Decided without asking` where it names none, written the moment the choice is made: what was chosen, why, and the alternative given up
- **Add an item** - a bullet under `## Open work`: the headline, then its sub-bullets, a user task's steps, and the question or work it waits on
- **Close an item** and **Update an item** - nothing, since no item exists. The skill's sections say what the run did
- **Read the agenda** and **Read earlier reports** - nothing to read. A step that takes its input from them goes without, as the skill's own `Without the dashboard` section describes
- **Submit the report** - complete the file after the run's last edit, leaving out the item and call IDs the skill's body gives, with `Open work` and `Unanswered questions` last. Close in chat with the file's path and the counts of open work and unanswered questions, since the file is the only place the user can find them
