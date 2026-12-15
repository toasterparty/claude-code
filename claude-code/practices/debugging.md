# Debugging
- Pin down the symptom before diagnosing it: what the user saw, where, and when. Ask when the report leaves it open
- A cause stays a hypothesis until it explains every observation, timing and the cases that work included. Until then call it likely and name the check that would confirm it
- Suspect what changed first: the session's own edits, then whatever the user or the environment did during the run. Compare against a known-good baseline, such as the last commit or a script that never fails, and bisect between the two when the difference is not obvious. Never widen a timeout or retry in place of finding the cause
- Verify a fix on the reported case through the real path. A clean build, an exit code, unchanged output for other inputs, or a stand-in setup shows only that nothing else broke; where the reported case is out of reach, say the fix is untested there
- Fix the class: before guarding one site, find every other path to the same failure
- Where the user's hands do a step, such as a press, a plug, or a power cycle, finish everything you can do first, then ask for one step at a time and start the capture when they reply that they are ready. Never give a clock time or a window to act in
- After about 10 minutes on one hypothesis, post a one-line status of what is ruled out, so the user can redirect the hunt
