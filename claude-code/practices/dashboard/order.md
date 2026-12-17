# Order
Item order is not sticky. The user, on #116: "1a Item order is not sticky, but user-ordering is given extra considered when e.g. an agent is organizing a project's items." So when you organize a project's items, you may move existing ones with `item move 14 (--before 12 | --after 12 | --goal G4 | --goal none)`. An item the user placed last carries the tag `placed by the user`: move it only for a reason that outweighs their placement.

Goal order stays the user's: never move or merge a goal without their agreement, and propose it instead. With it, `goal move G3 (--before G1 | --after G1)` moves a goal, and `goal merge G3 --into G1` moves everything of G3 into G1, after its items, and deletes G3.
