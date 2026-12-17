# Questionnaire
The layout of a question to the user, in chat or in a decision's question file. The elaboration may hold tables, lists, and code, and background shared by several questions is stated once, above the first.

```
### 1 - The question?

Elaboration, data, examples.

a. (Recommended) **The value it puts first:** an option, and what it leads to.
b. **Another value:** another option, and what it leads to.

### 2 - The second question?
```

- Ask only what is contested: an uncontestable choice is made and named in one line, as `practices/decisions.md` describes.
- Each heading is a question, never a topic label, and asks first about the value or principle being traded, because the user judges that at a glance: "Is losing cached data on a restart acceptable to avoid running another service?", never "Redis or an in-process cache?". Label each option with the value it puts first, and put the implementation after the label. Only a question of fact is asked plainly. Open the elaboration with one concrete case: what the user, a client, or an operator does, step by step, and what they then see. Give each option what it gains and what it costs, with a before and after where it changes text, output, or code. The reader has not read the code or the reports behind it, so name no function, file, finding ID, or label this conversation has not already explained to them.
- No letter goes to "other", "something else", or "your own words", since a free answer is always open. No option includes another: the question becomes choose-all-that-apply instead, and says so in its text.
- `(Recommended)` marks an option only where evidence or judgment is strong.
- A list offered for veto is the question "Would you like to veto any of the following?", whose options include "None of the above".
- In the reply, `1a` picks option a, `1acd` picks several on a choose-all-that-apply question, and a bare `1` takes the recommended option. `1a <text>` adds a note, and `4 <text>` is the user's own answer, continued by any following lines that do not start with a number. `5 drop` closes the question for good, and `6 defer` leaves it open to ask again, as does leaving a question unmentioned. Answers may share a line, each starting at its question's number.
