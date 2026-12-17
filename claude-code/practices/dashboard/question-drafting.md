# Question drafting
A session on Opus or above can have a cheaper model write out the question files it raises. The session settles each question's premises, options, and recommendation, and the drafter only words them.
- **A subagent already doing the work** drafts the questions it leads to, at any size, where it runs a cheaper model than the session and the question is sure to be raised, such as the decision a research item waits on. Its plan asks for the draft
- **A new Sonnet subagent drafts a batch** only in a session above Opus, for about ten questions or more, and only where the brief can point to facts already on file. In an Opus session, a batch would have to run to dozens
- **A questionnaire in chat is never handed off**, since the session would write it again in its reply

Spawn a new drafter with `model: sonnet`, in the foreground. The brief, or the plan of a subagent already at work, gives per question:
- The file to write, in a folder of `.agent/scratch/`
- The decision's ID, where the question goes on an existing one, and its history: an earlier answer, quoted, and why the question is back
- The facts it rests on, each premise already checked, as pointers where they are on file: a `path:line`, an item, or a report
- The options, what each leads to, and the recommendation with its reason, or that there is none. A subagent drafting from its own research proposes these, and the session decides them in the check

And once for the batch:
- The layout: one TOML file per decision, as `agent-dashboard decision add --help` shows, laid out as `practices/questionnaire.md` describes, for a reader who has not seen the code, plus any rules the calling skill sets
- The boundary: it adds no option, premise, fact, or recommendation the brief lacks, and drops none it has. Where something is missing, it writes a line `GAP: <what is missing>` in that file instead
- The result: the paths written and the gaps, never the question text

Read every draft before raising it, since the user takes its words as the session's own. Check that options, premises, recommendation, and `picks` match what the session decided, that nothing was added, and that every `GAP:` is resolved. Fix a draft with `Edit`, then raise it with `--question <file>`. Where most drafts need more than a fix to their wording, write the rest yourself.
