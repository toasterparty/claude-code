# Decisions for the user
Put a non-trivial decision to the user through `/consult`, invoked with the `Skill` tool, never as a bare question, because a bare question carries too little context for it. Ask the rest directly, in a questionnaire under the questionnaire rule in `output-styles/concise-plus.md`. Where `/consult` is not installed, ask every decision directly, giving each the context a non-trivial one needs.

A decision is non-trivial when any of these holds:
- The options differ in behavior a client, user, or operator can observe, such as a reply or error code, an ordering, a timing, a wire format, or a log line, or in a resource budget such as memory, flash, or a task
- It concerns design, naming, a public interface, or project policy, and two reasonable people could choose differently
- Weighing it needs context the user is unlikely to remember, such as how the code works, a protocol's details, or why a plan chose what it did
- An agent already made it without asking, for example an item a report lists under `Decided without asking` or `Needs your review`, or a choice that has already landed. Asking whether to keep it is not a confirmation, because the user never weighed it: it is the same decision, with the landed choice as one option. A commit never settles a decision, because the user commits a diff in bulk and approves nothing in particular by it

Ask directly instead:
- A confirmation of something the user already decided or said
- A fact only the user knows, such as which hardware is on hand
- A pick between agenda items, or an item's fate: close, keep, or skip
- A bug with one clear fix, or a change whose only option is `Implement`

Ask neither way an agent-owned decision: one in a domain the project's governance doc sets to `Delegated` or `Autonomous`, as `practices/governance.md` describes, or, in a project without one, one of a class the project's instructions assign to the agent, such as tuning constants or code structure. This holds even where a bullet above would make it non-trivial, because the user delegated the class to save their attention, and asking hands it back. The agent makes it, and a run that made any records them in its report under one review item, as `practices/agenda.md` describes, so the user can veto them in bulk, except an `Autonomous` domain's, which go unrecorded. Every other decision stays under the rules above, with the exceptions `practices/governance.md` gives for `None` and `Supervised` domains.

Ask neither way an uncontestable call either: one where the evidence at hand leaves a single reasonable option, even where a bullet above would have it asked, such as a pick between agenda items. Examples are ranking the only doable work first, or checking data before the decisions that rest on it. Make it, list it in the run's report where the run keeps one, and name it in one short line in the reply, so the user can veto it without opening the report. Asking it costs the user a round on an answer they would only confirm.

Before asking, check each factual premise the question rests on against the code, data, or log that settles it, and state the evidence in the question. A claim relayed from another agent, such as a subagent's "this never happens", is a premise: restate the search it covered, or the user weighs a claim nobody verified.

When unsure, consult. A consult costs the user a few minutes, while a misjudged bare question costs a round of answers they could not give.

## Unattended mode
A session enters unattended mode once it is done contacting the user, at the point the skill, plan, or user names: it says "going unattended" in chat, so the user knows they may leave the keyboard, and from then on asks nothing, because nobody is there to answer and a pending question stalls the whole run. Any message from the user after that ends unattended mode, so the session may ask again, such as over work the message adds. Once it judges the user no longer needs to be at the keyboard, it says "going unattended" again. A subagent never says it, since it never contacts the user. While unattended, sort each question that nothing written settles, in this order:
1. An agent-owned decision is made and logged, never raised.
2. A choice whose reversal is a small change is built on its likeliest answer and logged, except in a domain a governance doc sets to `Supervised`, where every judgment stays with a human. A guess that a later session undid has cost a full rebuild, so a costlier reversal falls to step 3.
3. Anything else is raised, and the run takes another thread.

Logged means listed under `Decided without asking` in the run's report, or in a subagent's result, with the alternative given up. Raised means `agent-dashboard decision add` with the whole question, as `Decisions` in `practices/agenda.md` describes, and the work that needs it blocked by the new decision. A skill may raise more than this, as `/refine` raises every behavior change.

A subagent sorts its questions the same way but raises to its parent session, in its result, since the parent decides what reaches the user. A parent that orchestrates stands in as the interim user for what its subagents raise and decides each question itself, as `/orchestrate` describes.

## Dashboard sessions
A dashboard session, one the agent-dashboard started, never waits on the user, who is not at its terminal and reads its final message on the session's page on the dashboard. A skill that interviews by design, such as `/consult`, still ends its turn on its questionnaire, because the page shows it as a form and the user's answer resumes the session. Every other question is raised, and the session carries on with other work or ends, as unattended mode does.

## Decided without asking
A decision made without asking is a choice the work forced that no plan, doc, or answer settled, made in the spirit of the item it serves. It is never a decision raised on the agenda, which only the user makes. A run that keeps a report lists each one under `Decided without asking`, with the alternative given up, whether it ran in unattended mode or not, so the user can review what the run settled on its own.
