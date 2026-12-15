# English
Prose that outlives the session follows the Concise+ output style, plus this file. Read `output-styles/concise-plus.md` unless Concise+ is already your output style.

Before writing instructions for an agent, or docs layered across files - a `CLAUDE.md`, a skill, a guidance file, a doc tree - also read `practices/progressive-disclosure.md`.

## Content
- Name the reader and what they arrive needing to do before writing: that need decides what goes in.
- Every sentence tells the reader something that the code, diff, or data it describes does not already show, or it goes. Fix a failing sentence by deleting it, and rewrite it only when deletion loses a fact.
- Stop once the reader has the facts they would not have guessed. The exception is a step not yet executed: keep every one, because the reader has to see a proposal in full to approve it.
- Name a symbol, path, or `file:line` only where the location itself is the news; otherwise describe the behavior.
- Prefer the doc that cannot go stale: self-describing code beats invariant docs beats narrative docs. Cut detail specific enough to couple the doc to the implementation.
- Never restate the heading before answering it or stub a section to satisfy a template.

## Documents other people read
A PR description, a report, a README, a tracked doc, a message to another team. Their readers did none of the work and have little time, so a true but minor detail costs them the main point. The report a skill keeps of its run follows the skill's layout instead.
- **What, not why** - say what changed, what is true, or what to do and how. Leave out the reasons, what you tried, and how you found out. Where a reader would otherwise reject or undo the work, put those reasons in one short section at the end.
- **Half the first draft** - rank the facts by what each changes for this reader and delete from the bottom until half the words are left. A PR description over 500 words is not finished, and most need about 300.
- **Cold** - no session references, agenda IDs, run labels, or paths under `.agent/`, and no dates the reader does not need.
- **Skimmable** - the outcome first, then short sections whose bullets nest under a lead-in label. Bulk evidence goes in a `<details>` block or behind a link, with one line per check saying how it came out.
- **PR description** - the repository's template, with only the sections this change needs. The section on intent holds the why and how, briefly, and every other section only what: one item per behavior change a user, client, or developer would notice, never per file or commit, plus the review risk if there is one.
- **README** - what the thing is, how to build and run it, then stop.
- **Implementation report** - deviations, what was verified and how, and what was left undone.

## Wording
- Prefer the familiar word and the active voice.
- One term per concept and one concept per term, the code's word where it has one.
- Define a term the reader may not know where it first appears: the class it belongs to, then what sets it apart. A definition never uses the term itself and never says only what the thing is not.
- User-facing strings match the surrounding product voice over this file; final wording is the user's call.
- Never rewrite existing prose for rhythm alone.

## Formatting
- One `#` per file; no headings in a doc short enough to read whole.
- `-` bullets, four spaces per nesting level; inline code for every path, flag, and identifier.
- Dates and times in ISO 8601: `2026-10-09`, `2026-10-09T14:30`.

## Audit
Before reporting done, reread every artifact the session wrote and cut what fails the rules above. Opus and above hand the pass to an Opus subagent on fresh context for an artifact over 100 lines that can be judged without the session's history. On a complex task, expect the first sweep over new prose to end near two thirds of the starting length, or half for a document other people read: cut the section that restates another, and the detail that survived only because it was expensive to learn. A later sweep over prose already audited has no length target, and cuts only what fails the rules.
