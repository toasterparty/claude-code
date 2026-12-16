# Decisions for the user
Put every decision in chat while the user is at the keyboard. In a project on the agent-dashboard, `Decisions` in `practices/agenda.md` says which sessions raise them on the dashboard instead.

In chat, put a non-trivial decision to the user through `/consult`, invoked with the `Skill` tool, never as a bare question, because a bare question carries too little context for it. Ask the rest directly, in a questionnaire under the questionnaire rule in `output-styles/concise-plus.md`. Where `/consult` is not installed, ask every decision directly, giving each the context a non-trivial one needs.

A decision is non-trivial when any of these holds:
- The options differ in behavior a client, user, or operator can observe, such as a reply or error code, an ordering, a timing, a wire format, or a log line, or in a resource budget such as memory, flash, or a task
- It concerns design, naming, a public interface, or project policy, and two reasonable people could choose differently
- Weighing it needs context the user is unlikely to remember, such as how the code works, a protocol's details, or why a plan chose what it did
- An agent already made it without asking, for example an entry a report lists under `Decided without asking` or `Needs your review`, or a choice that has already landed. Asking whether to keep it is the same decision, with the landed choice as one option, because the user never weighed it. A commit never settles a decision: the user commits a diff in bulk and approves nothing in particular by it

Ask directly instead:
- A confirmation of something the user already decided or said
- A fact only the user knows, such as which hardware is on hand
- A pick between pieces of open work, or whether to close, keep, or skip one
- A bug with one clear fix, or a change whose only option is `Implement`

An agent-owned decision is one in a domain the project's governance doc sets to `Delegated` or `Autonomous`, as `practices/governance.md` describes, or, in a project without one, one of a class the project's instructions assign to the agent, such as tuning constants or code structure. You may make it without asking, even where a bullet above would make it non-trivial, because the user delegated the class to save their attention. Log it, as `Unattended mode` below defines logging, naming its domain, so the user can veto it.

The level only caps what you may settle alone, so you may ask an agent-owned decision too. Before the work starts, while the user can still answer, ask each design question in a `Delegated` domain that they may have an opinion on, such as what a button does, what a page counts, or which files get deleted unasked. `/consult` asks the big ones whole and lists the rest as assumed answers. In an `Autonomous` domain, asking is rare. A decision that is not agent-owned stays under the rules above, with the exceptions `practices/governance.md` gives for `None` and `Supervised` domains.

Ask neither way an uncontestable choice: one where the evidence at hand leaves a single reasonable option, even where a bullet above would have it asked. Examples are ranking the only doable work first, or checking data before the decisions that rest on it. Make it without a record and name it in one short line in the reply, so the user can still object.

Ask neither way how something looks, sounds, or plays, except in a domain a governance doc sets to `None` or `Supervised`: build the likeliest version, as `practices/look-and-feel.md` describes.

Before asking, check each factual premise the question rests on against the code, data, or log that settles it, and state the evidence in the question. A claim relayed from another agent, such as a subagent's "this never happens", is a premise: restate the search it covered.

When unsure, consult. A consult costs the user a few minutes, while a misjudged bare question costs a round of answers they could not give.

## Unattended mode
A session enters unattended mode once it is done contacting the user, at the point the skill, plan, or user names: it says "going unattended" in chat, so the user knows they may leave the keyboard, and from then on asks nothing. Any message from the user after that ends unattended mode, so the session may ask again, such as over work the message adds. Once it judges the user no longer needs to be at the keyboard, it says "going unattended" again. A subagent never says it, since it never contacts the user. While unattended, sort each question that nothing written settles, in this order:
1. An agent-owned decision is made and logged, and raised only where you judge that the user should make it.
2. A choice whose reversal is a small change is built on its likeliest answer and logged, except in a domain a governance doc sets to `Supervised`, where every judgment stays with a human. A costlier reversal falls to step 3.
3. Anything else is raised, and the run takes another thread.

Logged means recorded as a call the moment it is made, with the alternative given up. Raised means written down whole as a question, with the work that needs it left open. `practices/reports.md` says how a run does both, and a session that keeps no report does both in its done report. A routine choice is settled without logging it, as `Decided without asking` below describes. A skill may raise more than this, as `/refine` raises every behavior change.

A subagent sorts its questions the same way but raises to its parent session, in its result, since the parent decides what reaches the user. A parent that orchestrates stands in as the interim user for what its subagents raise and decides each question itself, as `/orchestrate` describes.

## Decided without asking
A decision made without asking is a choice the work forced that no plan, doc, or answer settled, made in the spirit of the work it serves. It is never one that only the user can make.

Settle a routine choice without a record: one the user would never observe, or would only accept, such as a helper's name or the order of two independent steps. Log a choice only where the user could observe it and might plausibly veto it, such as options that differ in behavior a user sees.

Where the choice settles a design question the user was never asked and may have an opinion on, log it as that question, with what was built as its answer. The user: "The value of calls is a design decision I didn't consider upfront, and wasn't though to ask in the upfront consult, even though I may still have an opinion that hasn't been asked or stated yet." Those are the calls the user reviews, so word no other choice as a question. An assumed answer a consult listed, and the user did not object to, was asked and needs no log.

A choice worth a record is logged as `Unattended mode` above defines logging, whether the run ran in unattended mode or not.
