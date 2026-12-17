---
name: consult
description: Interview the user for the decisions, values, judgments, rankings, and undiscoverable facts that should steer a subject. Use at a contestable decision costly to reverse, or when the user takes a bird's-eye view or is reinforcing a plan, concept, or design before implementing it. Never during an unattended plan run.
argument-hint: "[subject]"
---

# Consult

Sessions narrow: agents silently rule out alternatives. The aim is enough bird's-eye guidance that the user is satisfied with the outcome without nitpicking its implementation.

Every consult writes a report, under `practices/reports.md`: start it once the subject is resolved, with a subject slug. Mention it only in the closing lines, which name its path, never in a turn that ends on a questionnaire, except the one that closes the run. There the closing lines go above the questions.

A consult changes nothing in the project outside `.agent/`. Whatever it settles reaches tracked docs and code through the open work it leaves, never through its own edits.

## 1. Subject
Subject given with the invocation is used as-is. Where you cannot find what it refers to, say so in one line and ask for another. Invoking the skill yourself, name the subject from the decision at hand. Otherwise ask which subject, as a questionnaire laid out as `practices/questionnaire.md` describes, naming each candidate concretely and omitting empty ones, or pick the likeliest where nobody can answer:
- The current session topic, or a related one
- Recent git activity: uncommitted changes, recent commits, or the branch diff against the default branch
- The project as a whole
- A specific plan, requirements set, or design

## 2. Research
Read the subject and the standards that govern it. Stop once more reading would not change the questions. Look for:
- Contradictions: a plan against the implementation, a doc against the code, one requirement against another, anything against the standards. Each becomes a question unless evidence settles it
- Decisions already made, by anyone: everything is open to challenge, including the user's own decisions, plans, and standards
- Alternatives the conversation never considered, and framings a reasonable person would reject
- Facts only the user can supply
- Where the subject is a change (a diff, commit, branch, or PR): each place its design or intent may conflict with a value the user holds. The answers turn these into review findings, which Step 4 can write out

Then cut any value question two reasonable people would not disagree on, any candidate research can answer or whose answer would not change the outcome, and any agent-owned decision, as `practices/decisions.md` defines it, and decide those yourself. Where the project sets authority levels, as `practices/governance.md` describes, keep each design question in a `Delegated` domain that the user may have an opinion on. Check each factual premise a remaining question rests on against the code or data, as `practices/decisions.md` requires.

## 3. Ask
Ask as a questionnaire laid out as `practices/questionnaire.md` describes, in rounds. Hold a question for a later round where an earlier answer could change or retire it, and ask the rest together, most consequential first. Let answers spawn follow-ups and retire questions. Stop when nothing left would change the outcome, or when the user says to. An answer in the user's own words can redefine the question: follow what it says. To rank, list the contenders and ask for their order.

**Assumed answers** - where the project sets authority levels, as `practices/governance.md` describes, ask only the big design questions of a `Delegated` domain in full. Put every other one you can foresee in a list above the round's first question, opening with "I will assume these unless you object:". Each is one line giving the answer, never the question, such as "Buttons start a session at once, with no model pick". The list is not a lettered question, and silence accepts it: an assumption that a reply to the round leaves unmentioned is settled as if the user had picked it, and one they object to follows their words or becomes a question of the next round. Where no question is left to carry the list, end the turn on the list and the one-line question "Go ahead on these?"

Record each round's answers as they arrive, not only at the close, because a questionnaire ends the turn and the user may `/clear` before the next round: write every answer, the accepted assumptions included, into the report's `Decisions` and `Facts`, and each decision into the doc it governs where that doc lies under `.agent/doc/`, unless a calling skill records it, quoting whatever the user typed rather than picked. A doc outside `.agent/` gets the decision through the open work step 4 leaves.

Each question:
- **Holds one decision** - never bundle unrelated decisions into one choose-all-that-apply question where an unpicked option means "change it", because an unpicked option cannot say whether the user rejected the choice or passed over it
- **Stays neutral** - recommend an option, with the reason, only where it is strongly advisable
- **Shows its history** - revisiting a decision quotes it, from a doc or the session, and says why it is back

Where nobody can answer, as in a headless run, close the run, raising each question with your lean marked recommended, and stop. A subagent closes the same way but returns those questions to its parent session.

## 4. Close
Flag answers that conflict with each other, the standards, or research findings, and ask the user to resolve them in another round.

Then close the run, before the closing question below, so the answers are on file even if the user leaves at that question. Each question left open goes whole under `Open`. Leave as open work:
- Capturing the conclusions in the project's documentation outside `.agent/`, naming the file in the headline: the doc where the topic lives, and `AGENTS.md` only for what every session needs
- The conclusions not yet implemented, where some conclusion asks for work

The body is:

```
# Consult <subject>

## Decisions
- **<decision>** - <the value behind it>. <what it implies for implementation>
    - > <the user's words, verbatim, wherever they typed the answer rather than picked an option>
- **<assumed answer>** - assumed, and the user did not object

## Facts
- <what the user supplied that research could not>

## Open
- <each question left unanswered, whole, laid out as `practices/questionnaire.md` says, with your lean marked `(Recommended)`>
```

Report in a couple of lines what the consult settled and left open, with what closing the run says to end on. The conclusions live in the report, the docs, and the open work, not in chat. Then, by the subject:
- **A change reviewed as a pull request**, with findings against it - write them as comments without asking, as `review.md` beside this file describes, then ask for the review's verdict as it directs.
- **Anything else, where some conclusion asks for work** and the user typed the invocation at a terminal - end on the one-line question "Implement it now?". A yes ends the consult and its limit to `.agent/`: the session does the work.

## Called by another skill
Another skill may hand you decisions to put to the user, because its own questions would carry too little context. The caller owns the work the decisions steer, so it implements them, records them, and tracks them. Run steps 1 to 3 and the conflict check of step 4 as usual, offering any extra options the caller asks for. Then skip the rest of step 4: complete the report, leaving no open work in it, and return to the caller the report's path, each decision, each assumed answer that stands, and each question left unanswered.
