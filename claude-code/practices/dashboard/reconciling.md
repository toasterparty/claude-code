# Reconciling
An agenda falls behind its repo: a commit resolves an item, or its linked document goes. A session working items checks only the item it is about to start, against `agent-dashboard inbox list`, `agent-dashboard report list`, and recent git history. Walking the whole agenda is `/groom`'s, which the user starts from the dashboard. Classify the item:
- **Resolved** - evidence proves it done: a commit containing its change, the described behavior or file present in the repo, a deliverable that finished it, a plan whose boxes are all checked and whose changes landed, the user's decision recorded in a doc or plan, or a linked document gone with the work it named finished. A commit resolves a work item but never a decision. Close it with `item resolve`
- **Unclear** - only partial or circumstantial evidence that it is done. Never close one on a guess. Leave it in place, for `/groom` to settle or put to the user
- **Blocked** - it needs something only the user can give: a decision, a task outside the agent's reach, validation that needs their hardware or credentials, or a `/consult` in unattended mode. Or it waits on another item still open. Record a blocker it did not yet name with `item edit <id> --add-blocked-by <n>`, first adding the blocking item where none exists, as `Kinds and blockers` in `practices/agenda.md` describes
- **Open** - doable now

Trust the kind and blockers before re-deriving anything: `items --doable` leaves out every user task, decision, blocked item, and research item before its date.

An answered decision closes and frees the items it blocked. Read the answer with `item show` before working such an item, because it is the user's word on how.
