# Pull requests
The user pushes, posts, and merges. Prepare each of those steps as a file and one command, as the `!` rule in `CLAUDE.md` describes. A repository's own PR skill or template outranks this file.

## Description
Work that finishes a branch bound for a pull request, or changes what its open one does, ends with the description drafted and handed over, as `Deliverables` in `practices/agent-dir.md` describes, unasked. `Documents other people read` in `languages/english.md` gives its content and length.
- Where the pull request exists, start from its live body (`gh pr view <n> --json body`), never from an earlier draft, because the user edits it there. Otherwise start from the repository's template.
- Match the layout and length of the user's last two merged ones: `gh pr list --author @me --state merged --limit 2 --json url,body`.
- Include the latest validation runs, as links with their outcome.
- Hand over `gh pr edit <n> --body-file <path>`, or `gh pr create` with `--head`, `--base`, `--title`, and `--body-file`.

## Feedback
Asked to address feedback, take every open comment on the current branch's pull request, or only those of the reviewer the user names:
1. Read inline threads, reviews, and the conversation, which are three separate endpoints. Where this pull request has none from that reviewer, name the open ones that do.
2. Check each comment against the code. Fix the real ones, and refuse one whose case could not plausibly occur.
3. Report each comment with what you did about it, in one line. Draft replies to a bot's threads with the one command that posts them. Where a person's comment calls for an answer, draft one and hand it over the same way, mention it once, and never bring it up again, posted or not.

## Stacked branches
Never rebase a stack. Merge the base up the chain, one branch into the next, in one scratch clone, then hand over one push command that names every branch.
