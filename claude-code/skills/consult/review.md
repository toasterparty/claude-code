# Review comments
Write one comment per serious finding, one that could cause harm or is costly to change later, most consequential first, each on the one line range of the change's new side that best shows it.
- **Check the discussion first** - read the pull request's description and comments, and drop or reword a finding already answered there, unless the user asked for a blind review.
- **Explain the concern** - say what the code does and what that leads to, so a reader who has not studied the code follows it, in as few words as that takes. Never mention this consult or "the author".
- **Nudge, do not prescribe** - close with a light pointer toward the solution you recommend.
- **Format for reading** - use markdown such as a list, a code block, or bold where it helps, and plain prose where it does not.
- **List the rest** - below the comments, under `Not posted`, give each smaller finding one line, for the user to promote to a comment.

Write the comments to `.agent/scratch/review-<subject>-<YYYY-MM-DD>.md` and hand the file over, as `Deliverables` in `practices/agent-dir.md` describes, each laid out as:

```
`path/to/file.py:40-52`:
## <Title>

<the concern, then the nudge>
```

Where the pull request exists, end on one question: should the review approve, request changes, or only comment? Always get this from the user before submitting, and never pick it for them. A recommendation with its reason is welcome. GitHub accepts only a comment on the user's own pull request, so there say so, use `COMMENT`, and ask nothing.

Once they answer, write the review as a `.json` file beside the comments in `.agent/scratch/`: `event` set to `APPROVE`, `REQUEST_CHANGES`, or `COMMENT`, a one-line `body`, and `comments`, each with `path`, `line`, `start_line` for a range, `side` set to `RIGHT`, and a `body` that starts at the title. Then give the command that submits it:

```
! gh api repos/<owner>/<repo>/pulls/<n>/reviews --input <absolute path>.json --jq .html_url
```
