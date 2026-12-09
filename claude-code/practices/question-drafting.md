# Question drafting
A session on Opus or above can have a cheaper model write out the questions it raises on the agenda: the text that `agent-dashboard decision add`, `decision ask`, and `item edit --kind decision` take with `--question`. The session keeps every judgment. It settles each question's premises, options, and recommendation, and checks every draft before raising it, while the drafter only puts them into words.

## When it pays
The handoff saves the session's output on the question text and the thinking that drafts it, but the session still pays to read each draft back and check it, and a new subagent costs a fixed amount before it writes a word. Opus output costs twice Sonnet output and four to five times what reading the draft back costs, so a handed-off draft saves only part of what writing it would cost the session, while a Sonnet subagent's first turn already holds about 20,000 tokens of context, and the smallest Sonnet subagent measured cost as much as about 8,000 tokens of Opus output. Hence:
- **A subagent already doing the work drafts the questions it leads to**, where it runs a cheaper model than the session and the question is sure to reach the agenda, such as the decision a research item waits on. Its plan asks for the draft, so the handoff adds no subagent and pays at any size.
- **A new Sonnet subagent drafts a batch** only in a session above Opus, for about ten questions or more, and only where the brief can point to facts already on file, such as a report draft's lines or agenda items, rather than restate them. In an Opus session, a batch would have to run to dozens of questions before the saving covered the subagent.
- **A questionnaire in chat is never handed off.** A subagent's result never reaches the user, so the session would write the whole questionnaire again in its reply, and the handoff would only add cost.

## The brief
Spawn a new drafter with the `Agent` tool and `model: sonnet`, in the foreground, since nothing is raised until the drafts are checked. For a subagent already at work, its plan carries the same points. Per question, the brief gives:
- The file to write, one per question, in a directory from `mktemp -d`, because a draft is not a deliverable, and `.agent/outbox/` would publish it to the dashboard
- The decision's ID, where the question goes on an existing decision
- The facts and evidence the question rests on, each premise already checked as `practices/decisions.md` requires, as pointers where they are on file: a `path:line`, an item for `agent-dashboard item show`, or a report for `agent-dashboard report show`
- The options and what each leads to, and the recommendation with its reason, or that there is none. A subagent drafting the question its own research leads to proposes these instead, and the session decides them in the check
- Any history: an earlier answer, quoted, and why the question is back

And once for the batch:
- The layout: one TOML question file per decision, in the form `agent-dashboard decision add --help` shows, with its content under the questionnaire rule in `output-styles/concise-plus.md`, written for a reader who has not seen the code, plus any rules the calling skill sets for its questions
- The boundary: the drafter words the questions and decides nothing. It adds no option, premise, fact, or recommendation the brief lacks, and drops none it has. Where a question needs something the brief lacks, it writes a line `GAP: <what is missing>` in that file instead, because a guess in the question reaches the user as a checked fact
- The result: the paths written and the gaps, never the question text, because the session reads the files anyway and would pay for the text twice

## Checking
Read every draft before raising it, since the user takes its words as the session's own. Check each against what the session decided:
- Every option, premise, and recommendation matches, and nothing appears that the brief lacked
- Every `GAP:` line is resolved
- The content follows the questionnaire rule, and each question's `picks` and `recommended` match what the session decided, since the server checks only the file's form

Fix a draft with `Edit`, then raise it with `--question <file>`. Where most drafts need more than a fix to their wording, write the rest yourself, because a second handoff pays the fixed cost again.
