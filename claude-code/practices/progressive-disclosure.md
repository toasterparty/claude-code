# Progressive disclosure
Layer instructions and docs so each reader pays only for the depth their task needs.
- The always-loaded layer (a `CLAUDE.md`, a skill's description, a README) holds what every reader needs, plus a trigger for each deeper file: when to read it, never a summary of it.
- A deeper file loads only on its trigger and never restates the layer above it. A one-line pointer to a still-deeper file, on its own trigger, is not a restatement.
- Within a file, the common case comes first and detail follows in order of how few readers need it.
- Each file serves one reader task whole. A reader who must open a sibling file to finish their task is paying for coupling: move the fact into the file whose task needs it, and link sideways only to a different task. A fact two files both need lives in one of them, which the other names with a trigger, never in both.

## Instructions an agent follows
A rule in a `CLAUDE.md`, a skill, or a guidance file earns its place by the behavior it changes, and every session that loads it pays for its length. It is exempt from Rhythm.
- Before adding a rule, find the text that already covers the case, and sharpen, move, or replace it. A rule that was loaded and ignored needs another form, such as a number, a concrete boundary, or a place nearer the moment of use, never a second copy or more emphasis. Cut about as much as you add.
- Write the rule so the reader can act on it without decoding it. Where a compressed phrasing and a plain one differ in length, take the plain one.
- Say what to do and how. Add the reason only where a reader without it would misapply the rule, in one clause, and leave the incident behind it to the commit or the report.
- Give one example where the boundary of the rule is unclear.
- Where a hook enforces a policy, state the instruction in the hook's own terms and scope, and put the remedy in the hook's denial message. An instruction narrower than its hook invites the calls the hook then blocks.
- Change an instruction on evidence of what agents did (a denial log, a transcript, a user correction) in preference to a reading of its wording.
