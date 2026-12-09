# Agenda
The agenda lists what is still open in a project, for two readers: a fresh session asked "What's next on the agenda?", and every session closing out its work. A good session closes more items than it adds.

The agenda lives on the agent-dashboard server, which the user reads and answers from its pages. Sessions read and write it only through the `agent-dashboard` command, run from the project's directory or any directory under it. Read it when the user asks about it or what's next. Before reporting a task done, record what the session resolved and left open, because the next prompt usually lands in a fresh session that knows only what the agenda says. A hook reminds you of this once per session, after your first edit outside `.agent/`.

Any number of sessions may record at once, since the server serializes every write and hands out every ID. A subagent records its own work as the brief its parent wrote directs: it adds the items its work leaves open and closes the ones it settled, linking its report where it writes one, and lists both in its result. It never raises a decision, though: it returns each question to its parent session in its result, because the parent decides what reaches the user, and an orchestrator stands in for the user on what its subagents raise.

## The command
`agent-dashboard help` lists the subcommands, and `agent-dashboard <subcommand> --help` gives each one's flags. Item IDs are accepted as `12` or `#12`, and goals as `3` or `G3`. Output is plain text, sized to read whole.

A non-zero exit means the command did nothing, and its error text says what to do:
- `1` - the server refused the request, as `error: <reason>`. Fix the request and run it again
- `2` - the arguments are malformed, and the usage text says how. Fix them and run it again
- `3` - the dashboard is unreachable, because the runner on this host is not running or cannot reach the server. Say so in your final message and stop, since no record of the work can be kept
- `4` - the directory is in no dashboard project. Only the user adds a project, by running `agent-dashboard add [<name>]` in its root, because adding it imports the local agenda files and then deletes them. Tell them so and stop any work that needs the agenda. Never run it yourself. A project not yet added may still hold `.agent/doc/agenda.md`, `agenda/`, `agenda-id`, `agenda-log.md`, and reports under `.agent/reports/`: leave them unread and unedited, because adding the project imports them as they are

A dashboard session, one the dashboard started, runs with its goal set, so `items`, `item add`, `decision add`, `call add`, `call list`, `report start`, and `answers` act on that goal unless `--goal` names another. Elsewhere, `item add`, `decision add`, and `report start` need `--goal`, which `agent-dashboard goals` lists, `call add` takes the goal of the item it names, and `items`, `call list`, and `answers` cover every goal.

## Reading
- `agent-dashboard status` - the open counts, named as the dashboard's tabs name them, as `Decisions (4) | User tasks (2) | Agent work (3 doable, 1 blocked)`, a zero count left out, or `nothing open`
- `agent-dashboard goals [--closed]` - one line per open goal in order, with its date and what it holds open, as `G3 Hook refactor - 2026-11-19: Decisions (2) | User tasks (1) | Agent work (3 doable, 1 blocked)`, ending ` - no objective` on a goal that needs one. `--closed` lists the closed goals instead
- `agent-dashboard goal show G3` - one goal whole: its status, its objective and who wrote it, and what it holds open
- `agent-dashboard items [--goal G3 | --all] [--kind work|decision|user-task] [--doable | --blocked]` - open items in goal order, under each goal's heading
- `agent-dashboard item show 12` - one item whole: its goal, blockers, what it blocks, linked reports, references, sub-bullets, a user task's steps, its status log, and a decision's question and answer
- `agent-dashboard answers [--goal G3 | --all] [--since YYYY-MM-DD]` - the user's answers to decisions, notes on user tasks, and vetoes of calls still standing, newest first, the last 30 days by default
- `agent-dashboard call list [--goal G3 | --all] [--unreviewed | --vetoed | --superseded]` - the calls that stand, as `Calls` below describes, each with its review
- `agent-dashboard log [--grep <text>] [--limit <n>]` - closed items, oldest first, the last 50 by default
- `agent-dashboard search <text>` - the open items of every project of the account whose headline or a sub-bullet holds the text, ignoring case, under each project's slug

`goals`, `goal show`, `items`, `item show`, and `log` take `--project <slug>` to read another project of the same account instead, as `Other projects` describes.

An answered decision closes and drops off every item it blocked, each of which gains an entry in its status log carrying a one-line answer, or pointing to `item show` for a longer one. Read the answer in `item show` before working such an item, because it is the user's word on how.

## Items
An item is one piece of open work in a goal: a work item for an agent, a user task, or a decision. It has a permanent ID and a one-line headline stating what is open, and nothing else: never its source in parentheses, such as `` (`hud-blending.md`) ``. The documents that carry the detail, where one exists, are its references instead: a report, a doc, a URL. Never an `inbox/` asset, under the rule below. Sub-bullets under the headline may carry short background a later session would otherwise rediscover: a finding, a constraint, an approach already ruled out. Where the work stands now, such as "half the screens ported" or "waiting on the user's hardware check", goes in the item's status log under `Status` below, never in a sub-bullet, because a dated note in a sub-bullet stays after it goes stale and nothing marks which one is current. Anything longer goes in a referenced doc, and an item never holds reports, code snippets, proposals, plans, or data. `items` prints them like this:

```
## G3 Hook refactor - 2026-11-19
- #12 Decide whether the pause screen draws premultiplied like the HUD `Decision`
- #14 Port the premultiplied draw path to the pause screen `blocked by #12`
    - The inventory screen shares its draw call, so it changes too
- #15 Recheck the reticles in game on a rebuilt ISO `User task` `open @8464ba4`
```

Add a work item or a user task with:

```
agent-dashboard item add --headline "<one line>" [--goal G3] [--kind work|user-task] [--sub "<line>"]... [--ref "<label>=<target>"]... [--step "<line>"]... [--blocked-by 12,13] [--blocked-note "<text>"] [--model fable|opus|sonnet] [--before 14 | --after 14] [--report <name>]
```

It prints `added #57 to G3`. The headline is one line of at most 100 characters, without tags; the command refuses a longer headline or goal title, so move the rest into a `--sub`. Each `--sub` is one sub-bullet line: `--sub "The inventory screen shares its draw call"` stores `- The inventory screen shares its draw call`, and a value that starts with spaces and `- ` is stored as given, nested one level deeper. Each `--ref` is one reference, a label and its target: an `http(s)` URL, a report name, or a path under `.agent/` written without that prefix, with an optional `#anchor`, as `--ref "design=doc/hud-blending.md#pause-screen"`. The pages turn it into a link. Each `--step` is one step of a user task, in order, which the user ticks as they go, so a user task states what the user does as steps rather than sub-bullets. `--report` links the item to the report of the run that opened it, as `practices/reports.md` describes.

A document with several open points gets one item per point, each referencing it, so the user can rank an urgent question above unrelated work. Group points that would be resolved together into one item.

## Status
`agent-dashboard item status <id> --text "<one line>"` adds a dated entry to an open item's status log, signed by your session: where the work stands now, in a line that reads alone without the earlier entries, as "Ported the pause screen. The inventory screen still draws straight alpha". Add one when a session leaves an item partly done, or learns something that changes what the next session does first. The server adds its own entries when an item is resolved or dropped, when a decision is answered, and when an item it blocked is unblocked, so never restate those. `item show` lists the log newest first.

## Inbox independence
`inbox/` is the user's, and they may delete anything in it at any time, so no item names, links, or depends on an `inbox/` asset. Triaging one, the work `/triage` does, means carrying every action it implies into items that stand alone: the headline and sub-bullets state the work, and where the detail runs longer, a copy or distillation under `.agent/doc/` carries it, linked as any doc is. A plan not yet executed is copied whole, since the executing session must read all of it. Once its actions are on the agenda or done, the asset is safe to delete. Never wait on the user to delete it, and never delete or archive it yourself, except through `/triage` or `/tidy` when the user picks that there.

## Other projects
Each project owns its agenda, and only its own sessions write it, since every write acts on the project of the current directory. The user: "they own their own agendas, but they drop each other information into each others' inbox to triage at their discretion." So before deciding no work exists, a session whose work touches another project of the account searches there too, with `search` or `--project`, because the session that found the work may have recorded it in its own project. A session whose work implies work in another project of the account sends that project a note instead of writing its agenda: `agent-dashboard note --project <slug> --text "<markdown>"`, or `--text -` for stdin. The note lands in that project's `inbox/` under a line naming the sending project, and that project's sessions triage it like any inbox asset, so it stands alone: it states the work and the facts behind it, never only the sender's item IDs, which name nothing there.

## What to record
Open work the agenda tracks includes:
- design not yet created
- functionality not yet implemented
- changes not yet reviewed, under the rule below
- decisions not yet made
- questions not yet researched, under the rule below
- verification or validation not yet done
- tasks outside the project's scope or beyond an agent's capabilities, for the user to carry out
- plans not yet executed
- releases not yet made
- data not yet gathered
- feature-complete code not yet `/refine`d
- incomplete plans not yet `/consult`ed

Feature-complete code passes through `/refine` at least once, though not after every change. When to refine is a judgment call, weighing the risk of building on unrefined code, what the refine would gain, and how soon queued work will rewrite the code, because a refine of code that changes again soon is paid for twice. Good moments are once work on an area has settled, and before risky work leans on it. A session that finishes a feature, a rewrite, or a large fix adds a refine item naming that scope, or widens a refine item already open, since one item per module reads better than a trail of small ones. Where open items will still reshape that code, such as decisions waiting on the user and the work they gate, the refine item is blocked by them. A small fix gets none.

A session that meets an unknown outside its task records it as an item rather than researching it on the spot, because the detour grows the session past its scope. The item states the question and what its answer would change. Where the answer feeds a decision only the user can make, the item is still a work item for the research, and whoever completes it raises the decision then, with its whole question, as `Decisions` below describes, because the user can only weigh a question whose options the research has worked out. Research worth doing only on one answer of a pending decision gets its own item, blocked by that decision.

Never record git state. The user owns staging, committing, and pushing, so an item like "commit and push the staged changes" never appears. A release not yet made is open work. The commits leading up to it are not.

Skip work that is minor and cannot be forgotten, especially when something else already forces it: a check that gates the merge of a PR, a build error the next build reports, a step the running plan already lists. Every such item pushes a real one further down.

## IDs
The server gives every item a permanent ID, `#N`, which `item add` or `decision add` prints, so a dependency, a report, a log line, or the user ("do 14") can name it. Never write an ID anywhere, a report included, before the command has printed it. Write a number from outside the agenda, such as a pull request, without the `#`, as in `PR 188`, so no reader takes it for an item.

An ID is never reused or renumbered, because an old reference would then point at the wrong item. An item narrowed to its remaining work with `item edit`, as `Updating` describes, keeps its ID. An item split in two keeps its ID on the part that stays, narrowed with `item edit`, and the part split off is a new item added with `--after` the first.

## Kinds and blockers
Each kind and blocker below records a fact a session confirmed, so the next session does not rediscover it, and the pages and `items` show it as the tag after the headline:
- **User task** (`User task`), added with `--kind user-task` - only the user can carry it out: a check on their hardware, a step needing their credentials, an action on a PR, a task outside the project. The user marks it done, with a note, in the `User tasks` tab of the project's page on the dashboard
- **Decision** (`Decision`), added with `decision add` under `Decisions` below - a decision only the user can make. No session makes it on its own lean, even where it would recommend an answer
- **Blocked** (`blocked by #12, #13`), from `--blocked-by 12,13` - the item cannot start until those items close. An item that waits on a decision is blocked by that decision. A blocker outside the agenda, such as an upstream release, is a note instead: `--blocked-note "c-wspp lacks permessage-deflate"`, shown as `blocked: c-wspp lacks permessage-deflate`
- **Model** (`Fable`, `Opus`, `Sonnet`), from `--model` - the model a session working the item should run, where the work needs more judgment, or less, than the default. `item edit` sets it with `--model` and clears it with `--clear-model`
- **Stamp** (`open @<commit>`), from `item stamp` - a session checked the item against the repo at that commit and found it still open, as `Reconciling` describes

A dependency is set on the blocked item only. The server clears a blocker from every item it blocked once it closes, so a blocker never goes stale. On an existing item, `item edit <id>` changes these: `--blocked-by 12,13` replaces the blockers, `--add-blocked-by 13` adds one, `--blocked-note "<text>"` and `--clear-blocked-note` set and clear the note, `--clear-stamp` drops the stamp, and `--kind work|user-task|decision` changes the kind, `decision` with `--question` as for `decision add`. Clear the stamp when an edit changes what done means; a new headline clears it by itself.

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

A finished research item can instead become the decision itself, with `item edit <id> --kind decision --question -`. A decision imported from a local agenda may have no question yet, which `items` marks `not asked`: give it one with `agent-dashboard decision ask <id> --question -`, which works only on such a decision.

The user answers in the project page's `Decisions` tab. `agent-dashboard decision answer <id> --text "<the user's words>"` records an answer the user gave in a session instead, word for word, as the deprecated `/unblock` and the `/consult` of an `/orchestrate` pre-flight do. It closes the decision, so use it only for the user's own answer to that decision's question.

## Calls
A call is a choice a session made without asking, as `Decided without asking` in `practices/decisions.md` defines one. Record each the moment it is made, not at the run's close, so the user can review it in the `Calls` tab of the project's page, accepting or vetoing it with a note, even where the run never closes:

```
agent-dashboard call add --text "<what was chosen>" --context "<the background that made the choice come up>" --alternative "<the alternative given up>" [--item 14] [--ref "<label>=<target>"] [--domain "<governance domain>"] [--goal G3] [--report <name>]
```

It prints `added C4`: a call has an ID of its own, `C<n>`, never `#<n>`. `--text` is at most 100 characters, as a headline is, and the command refuses a longer one. `--context` is markdown, the call's description on the page: give it on every call, written for a reader who has not seen the run, because the user reviews the call from it. Every other value is one line. `--item` names the item the call shaped, `--ref` the doc or spec section it shaped, as `item add --ref` takes one, and `--report` the run's report, whose line for the call under `Decided without asking` names its ID. In a project with a governance doc, as `practices/governance.md` describes, `--domain` names the domain the call falls in, and the command takes its authority from the doc, refusing a domain the doc does not list: an `Autonomous` domain's calls are recorded but left off the pages.

A call needs no decision and no review item, and nothing waits on its review. `answers` lists each veto still standing, with the user's note, and so does `call list --vetoed`: revert the call or do what the note asks, then record that with `agent-dashboard call supersede C4 --by "<one line, such as reverted in a1b2c3d>"`. A call a later call replaces is superseded the same way, `--by C7`.

## Goals
A goal is a large milestone of a project, such as a phase, a release, or a ticket the user names, holding the items against it, so the reader can take or skip the group whole. A project holds few goals, often one or two, as in `Phase 1` and `Phase 2`, because the user reads every goal as list clutter: "The goals created so far have been far too granular."
- **Never group by kind** - decisions, user tasks, reviews, and follow-ups go in the goal of the work they serve, since the `Decisions` and `User tasks` tabs already gather each kind
- **Never group by source or theme** - a feedback round, an audit's findings, a plan's packages, a wishlist, or a theme such as guards is a set of items in the milestone it advances, each linking the doc it came from
- **Add a goal only for a new milestone** - one the user names, or one a design doc defines, such as its next phase. Otherwise put an item in the open goal it advances, and one that fits none in the project's one `General` goal

`agent-dashboard goal add --title "<title>" [--objective "<one paragraph>"] [--before G1 | --after G1]` prints `added G7`, and `goal rename G3 --title "<title>"` renames one, a title of at most 100 characters. The server dates a goal on every change to its items, which tells `/consult agenda` which goals have gone quiet.

Every goal but `General` has an objective: one paragraph on one line saying what the goal achieves and the criteria that make it done. It tells each session working the goal what the work is for and when to stop, and the user reads and edits it on the goal's view of the project page.
- **Drafting** - a goal without one ends with ` - no objective` in `goals`. Before other work in it, draft one from its title, its items, and the docs they link, never adding scope its items do not support, and record it with `agent-dashboard goal objective G3 --text "<one paragraph>"`. A new goal gets one at once, through `goal add --objective`. `goal objective` also rewrites an objective an agent wrote, where the work showed it wrong
- **The user's objective is final** - once the user has written or accepted an objective, `goal objective` refuses it. Propose a change instead with `agent-dashboard goal propose G3 --text "<one paragraph>" [--sub "<reason>"]...`, which raises a decision showing the old and the new text and drops any earlier proposal still open on the goal. The objective changes only if the user accepts it
- **Only the user closes a goal** - once its done criteria are met and nothing else in it is open, ask them to with `agent-dashboard goal confirm G3 [--sub "<line>"]...`, one `--sub` per done criterion with its evidence. It adds the user task `Confirm <goal title> is done`, and marking that done closes the goal. While it waits, adding an item to the goal or moving one into it drops it, so a goal never closes over open work: the command then prints `dropped #62` after its usual line, and the goal needs a new `goal confirm` once that work is done. A closed goal takes no new items until the user reopens it on its page
- **`General`** holds work that fits no other goal. It has no objective, never closes, and keeps its title, so `goal objective`, `goal propose`, `goal confirm`, and `goal rename` refuse it

## Order
The order decides what the next session works on. Insert a new item or goal where its priority puts it, with `--before` or `--after`.

Item order is not sticky. The user, on #116: "1a Item order is not sticky, but user-ordering is given extra considered when e.g. an agent is organizing a project's items." So when you organize a project's items, you may move existing ones with `item move 14 (--before 12 | --after 12 | --goal G4)`, `--goal` appending it to that goal, which must be open. The user moves items on the dashboard's pages, and an item they placed last carries the tag `placed by the user` in `items` and `item show`: give that placement extra weight, and move such an item only for a reason that outweighs it. Your move clears the tag.

Goal order stays the user's: never move or merge a goal without their agreement, and propose it instead. With their agreement, `goal move G3 (--before G1 | --after G1)` moves a goal, and `goal merge G3 --into G1` moves everything of G3 into G1, its open items after G1's, and deletes G3.

## Review items
Add a review item only for a change that is controversial, or whose details the user contested or showed interest in. Routine changes get none, since the unstaged diff already lists them. The item resolves only when the user settles it in a session. A commit containing the change is not evidence of that, because the user commits a diff in bulk and a commit approves nothing in particular. Neither is any model's review, whatever a project's governance doc says.

A call made without asking gets none, because `call add` records it for review, as `Calls` describes.

An autonomous `/refine` adds one review item, a work item nothing waits on, for the taste-only proposals it raised, listed in its report under `Taste proposals`. It resolves when the user settles them in a session, or when a guided `/refine` over the same scope takes them up as its own raised items.

## Updating
- Close what the session resolved and add what it left open. A session that changed nothing open leaves the agenda alone.
- Check older items against `inbox/`, `agent-dashboard report list`, and recent git history, as `Reconciling` describes.
- A finished plan in `inbox/` stays where it is when its item goes, because `inbox/` is the user's: `/tidy` offers to archive or delete it, and on their answer archives it through `archive-inbox.sh` or deletes it through `clear-inbox.sh`.

Close an item with one of:

```
agent-dashboard item resolve <id> --evidence "<one line>" [--report <name>]
agent-dashboard item drop <id> --evidence "<reason>" [--report <name>]
```

The server logs the item with its evidence, clears it from every item it blocked, dates its goal, and marks archived each report whose opened items are now all closed. It prints `resolved #14` or `dropped #14`, then `unblocked #15` for each item that no longer waits on anything, then `report <name>.md is archived` for each report it archived. Name a report in the evidence by its file name. To narrow an item instead of closing it, use `item edit <id>` with `--headline "<one line>"`, `--sub "<line>"`... (replacing every sub-bullet), `--clear-subs` (dropping them all, as when a sub-bullet moved to a reference), or `--add-sub "<line>"`. `--ref` and `--step` replace an item's references and a user task's steps in the same way, and `--add-ref` and `--add-step` append one. Where it is partly done, add a status entry as well, as `Status` describes.

No session reads the log by default: `agent-dashboard log --grep <text>` lets the user, or a session they ask, trace an item that vanished, from lines like `- 2026-11-20 #14 resolved: Port the premultiplied draw path to the pause screen. Landed in a1b2c3d`.

## Reconciling
Reconciling checks items against the repo, because an agenda falls behind it: a commit resolves an item, or its linked document goes. Classify each item checked:
- **Resolved** - evidence proves it done. A commit shows only that work landed, never that the user decided or approved anything, so it resolves a work item but never a review item or a decision. Evidence is a commit containing the item's change, the described behavior or file present in the repo, a deliverable that finished it, a plan whose boxes are all checked and whose changes landed, the user's decision recorded in a doc or plan, or a linked document gone with the work it named finished. Close it with `item resolve`
- **Unclear** - only partial or circumstantial evidence that it is done. Never close one on a guess. The skill doing the walk says whether to ask the user about it or leave it in place
- **Blocked** - it needs something only the user can give: a decision not yet made, a task outside the agent's reach, validation that needs their hardware or credentials, or a `/consult` in unattended mode. Or it waits on another item still open
- **Open** - doable now

Trust the kind and blockers before re-deriving anything. A user task, a decision, or an item with a blocker or a blocked note is blocked without a check, and `items --doable` leaves all of them out. Treat an item stamped `open @<commit>` as still open unless a commit since then touches what it names.

Record what the check confirms, so the next walk can skip it: `agent-dashboard item stamp <id>...` stamps `open @<HEAD>` on each item checked and found still open, restamping one already stamped, and `item edit <id> --add-blocked-by <n>` or `--blocked-note` adds each blocker found that the item did not yet name. An item classified from its kind, blockers, or an existing stamp alone was not checked, so its stamp stays as it was, because a restamp claims a check that never ran.

## Chat reports
Wherever you report agenda state unasked, such as a task's closing reply, a skill's close, or the context in a question, give counts by kind from `status` or `goals`, as in "Resolved 3 items and added 2. 12 decisions and 2 user tasks wait on you." The user skims past a list of IDs, and reads the dashboard to learn which items they are. Describe the work you did by what it changed, without item IDs mid-sentence.

Elaborate on an item unprompted where it is important or interesting enough to earn the user's attention, such as a decision that holds up much of the agenda or a surprising finding. Say what it is about in words, with its ID after, so the user can name it back.

Items you are about to open count as agenda state: the context of a question about them gives their number and kinds, never a table of the items or their options, which the agenda holds once they are added.

When the user asks which items, or to choose between items, name each one. A question that ranks items names only those it asks to rank.

## What's next
Answer "What's next on the agenda?" with the top item of the top goal in `agent-dashboard items`: what resolving it takes and why it ranks first, then a line each for the next two. Stop there. The user agrees or reorders, then asks next turn to implement it or to walk through its decisions. `/next` is the user's way to work the agenda in one run.

Answer "What's on me?" with `agent-dashboard items --all --kind decision` and `items --all --kind user-task`, by goal in agenda order, and point the user to the `Decisions` and `User tasks` tabs of the project's page on the dashboard, where they answer decisions and mark user tasks done.
