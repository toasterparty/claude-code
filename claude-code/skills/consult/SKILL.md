---
name: consult
description: Interview the user for the decisions, values, judgments, rankings, and undiscoverable facts that should steer a subject. Use at a contestable decision costly to reverse, or when the user takes a bird's-eye view or is reinforcing a plan, concept, or design before implementing it. With the subject `agenda`, it audits the agenda for gaps, order, scope creep, and ambiguity. Never during an unattended plan run.
argument-hint: "[G<n> \"<goal title>\"] [subject|agenda]"
---

# Consult

Sessions narrow: agents silently rule out alternatives. The aim is enough bird's-eye guidance that the user is satisfied with the outcome without nitpicking its implementation.

Every consult writes a report, under `practices/reports.md`: start it once the subject is resolved, with `--skill consult` and a `--subject` slug for the subject. The report serves later sessions, not the user: never mention it in chat or in a question. Before step 1, check for the dashboard, as `Record verbs` in `practices/agenda.md` describes, and where there is none, read `Without the dashboard` at the end of this skill too.

A consult changes nothing in the project outside `.agent/`: it records through `agent-dashboard` and writes only the report and docs under `.agent/`. The dashboard runs it as a read-only session that other read-only sessions share the directory with, so whatever it settles reaches tracked docs and code through the items it adds, never through its own edits.

## 1. Subject
Subject given with the invocation is used as-is. A subject that opens with a goal, as `G3 "Hook refactor"`, is that goal: read it through `agent-dashboard goal show G3` and `agent-dashboard items --goal G3`, and take any text after the title as what to settle about it. Its objective is part of what the consult may settle: record the text the user agrees to with `goal objective`, or with `goal propose` where the user wrote the current one, as `Goals` in `practices/agenda.md` describes. The subject `agenda` also follows `The agenda as subject` below. Invoking the skill yourself, name the subject from the decision at hand. Otherwise ask which subject, as a questionnaire under the questionnaire rule in `output-styles/concise-plus.md`, naming each candidate concretely and omitting empty ones, or pick the likeliest where nobody can answer:
- The current session topic, or a related one
- Recent git activity: uncommitted changes, recent commits, or the branch diff against the default branch
- The project as a whole
- The project's agenda
- A specific plan, requirements set, or design

## 2. Research
Read the subject, the standards that govern it, and earlier consult reports on it, found with `agent-dashboard report list --skill consult --grep <text>` and read with `agent-dashboard report show <name>`, where on conflict the newest wins. Stop once more reading would not change the questions. Look for:
- Contradictions: a plan against the implementation, a doc against the code, one requirement against another, anything against the standards. Each becomes a question unless evidence settles it
- Decisions already made, by anyone: everything is open to challenge, including the user's own decisions, plans, and standards
- Alternatives the conversation never considered, and framings a reasonable person would reject
- Facts only the user can supply
- Where the subject is a change (a diff, commit, branch, or PR): each place its design or intent may conflict with a value the user holds. The answers turn these into review findings, which Step 4 can write out

Then cut any value question two reasonable people would not disagree on, any candidate research can answer or whose answer would not change the outcome, and any agent-owned decision as `practices/decisions.md` defines it. Decide those yourself. Check each factual premise a remaining question rests on against the code or data, as `practices/decisions.md` requires.

## 3. Ask
Ask as a questionnaire, under the questionnaire rule in `output-styles/concise-plus.md`, in rounds. Hold a question for a later round where an earlier answer could change or retire it, and ask the rest together, most consequential first. Let answers spawn follow-ups and retire questions. Stop when nothing left would change the outcome, or when the user says to. An answer in the user's own words can redefine the question: follow what it says. To rank, list the contenders and ask for their order.

Record each round's answers as they arrive, not only at the close, because a questionnaire ends the turn and the user may `/clear` before the next round: write every answer into the report's `Decisions` and `Facts`, and each decision into the doc it governs where that doc lies under `.agent/doc/`, unless a calling skill records it, quoting whatever the user typed rather than picked. A doc outside `.agent/` gets the decision through the capture item step 4 opens.

Each question:
- **Probes a value, unless asking a fact** - implementation is secondary. Not "Redis or an in-process cache?" but "Is losing cached state on restart acceptable to avoid running another service?", with the implementations in the options
- **Holds one decision** - never bundle unrelated decisions into one choose-all-that-apply question where an unpicked option means "change it", because an unpicked option cannot say whether the user rejected the choice or passed over it
- **Stays neutral** - recommend an option, with the reason, only where it is strongly advisable
- **Shows its history** - revisiting a decision quotes it, from a report or the session, and says why it is back

A dashboard session can still be answered: its questionnaire reaches the user as a form, as `Dashboard sessions` in `practices/decisions.md` describes. Where nobody can answer, as in a headless run the dashboard did not start, close the run as `Closing a run` in `practices/reports.md` describes, raising each question as a decision, with your lean marked recommended, as `Decisions` in `practices/agenda.md` describes, and listing each under `Open` in the report body Step 4 gives. Then stop. A subagent closes the same way but returns those questions to its parent session instead of raising them, as `practices/agenda.md` says.

## 4. Close
Flag answers that conflict with each other, the standards, or research findings, and ask the user to resolve them in another round.

Then close the run as `Closing a run` in `practices/reports.md` describes, before the closing question, so the answers are on file even if the user leaves at that question. It raises a decision for each question left open, with its whole question. It adds one work item for capturing the conclusions in the project's documentation outside `.agent/`, naming the file in its headline: the doc where the topic lives, and `AGENTS.md` only for what every session needs. It adds one more for the conclusions not yet implemented, where some conclusion asks for work. And it closes any item asking for this subject to be consulted. The body after the front matter is:

```
# Consult <subject>

## Decisions
- **<decision>** - <the value behind it>. <what it implies for implementation>
    - > <the user's words, verbatim, wherever they typed the answer rather than picked an option>

## Facts
- <what the user supplied that research could not>

## Open
- #<id> <question left unanswered, with your lean if the user never saw it>
```

Report in a couple of lines: what the consult settled and left open, mentioning the agenda only as `Chat reports` in `practices/agenda.md` allows. The conclusions live in the report, the docs, and the items, not in chat. Where the subject is a change and the interview left findings against it, then ask in one line whether to write the review findings to `.agent/outbox/review-<subject>-<YYYY-MM-DD>.md`.

The review file holds one comment per finding, most consequential first, each paired with the one line range of the change's new side that best demonstrates it. Word each comment as a reviewer posting it on a PR: what the code does, the value it works against, and the change asked for, with no reference to this consult, since the user may paste it into a review as written.

```
# Review <subject>

1. `path/to/file.py:40-52` - <comment>
```

## The agenda as subject
`/consult agenda` asks whether the agenda captures the project's open work, in an order and at a scope that let sessions working it from the top do what the user wants. Read `practices/agenda.md` first and walk every item of every goal, from `agent-dashboard goals` and `agent-dashboard items --all`. Start the report with no `--subject`, since `practices/reports.md` gives none to a run over the whole agenda. Research looks for these, and each finding becomes a question under step 3's rules:
- **Gaps** - work probably needed that no item captures: open work a report's body names that no item carries, a TODO left in a doc, code with heavy churn since the last refine report whose `scope` covered it (that scope counts as unchanged by the `result` comparison in `practices/reports.md`), and work the code, docs, or recent history imply that nobody wrote down. An inbox asset no triage report lists is `/triage`'s to turn into items: name it at the close and suggest `/triage`
- **Order** - whether the order is efficient, with blockers above what they block and work that shares code or verification close together, and whether the priorities respect importance
- **Mismanagement** - scope creep, such as a goal that keeps gaining items while none resolve, or work drifting from what the project is for. Other signs include items reworded rather than resolved, and decisions left waiting while work piles up behind them
- **Ambiguity** - an item ambiguous or poorly scoped enough that an autonomous agent could misread it: a headline open to two readings, no clear point at which it is done, or a link to a doc that no longer carries what the item needs. A goal whose objective is missing or no longer matches its items is ambiguous the same way
- **Stale goals** - a goal whose date, which `goals` shows, has fallen well behind the rest. Judge "behind" by the project's own pace, never by the calendar: compare against the other goals' dates and the spacing of recent commits, since a project can sit idle for months and then move daily. A quiet goal in an idle project is not stale. One left behind while its neighbors kept moving likely is. Ask whether to keep its items or drop them
- **Moves** - items or goals that would serve better elsewhere, each proposed as a question, since the order is the user's. A goal that is not a milestone, as `Goals` in `practices/agenda.md` defines one, is proposed for merging into the milestone its items advance

Apply each round's answers before the next round, each change with `--report <name>` where the command takes it, so the report's `opened` and `closed` list them too: make the moves the user agrees to with `agent-dashboard item move`, `goal move`, and `goal merge`, rewrite the items they clarified with `item edit`, add the items they agreed to with `item add`, and drop the ones they dropped with `item drop`.

## Called by another skill
Another skill may hand you decisions to put to the user, because its own questions would carry too little context. The caller owns the work the decisions steer, so it implements them, records them, and tracks them on the agenda. Run steps 1 to 3 and the conflict check of step 4 as usual, offering any extra options the caller asks for. Then skip the rest of step 4: complete and submit the report with no item linked to it, and return to the caller each decision with the item ID it settles, and each question left unanswered.

## Without the dashboard
In a project with no dashboard, the consult records as `Without the dashboard` in `practices/agenda.md` describes, and the steps above change where they lean on the agenda:
- **Subject** - a goal and the subject `agenda` exist only on the dashboard: say so in one line and ask for another subject, leaving the agenda out of the candidates
- **Research** - no earlier consult report exists to read
- **Close** - a question left open goes whole under `Open`, and the capture and implementation items go under `Open work`. The report file is the user's only record of the consult, so the closing lines name its path, the one place the consult mentions its report
- **Called by another skill** - return the report file's path with the decisions, so the caller's report can name it
