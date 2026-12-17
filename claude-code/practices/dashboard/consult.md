# /consult
- **Report** - it serves later sessions, not the user: never mention it in chat, the close included, or in a question
- **Read-only** - the dashboard runs a consult beside other read-only sessions, so what it settles reaches tracked files only through the items it adds
- **Subject** - one that opens with a goal, as `G3 "Hook refactor"`, is that goal, from `goal show G3` and `items --goal G3`, and any text after the title is what to settle about it. Its objective is part of what the consult may settle: record the agreed text as `practices/dashboard/goals.md` describes
- **Research** - read earlier consult reports on the subject, from `report list --skill consult --grep <text>`. On conflict the newest wins
- **Nobody to answer** - a session the dashboard started can be answered, by the form its page shows. Only a headless run it did not start raises its questions as decisions and stops
- **Close** - raise each open question as a decision, its ID opening its line under `Open`. Add one work item for capturing the conclusions and one for implementing them. Close any item asking for this subject to be consulted, and, where the user says to implement now, the item opened for that
- **Called by another skill** - submit the report with no item linked to it, and return each decision with the item ID it settles
