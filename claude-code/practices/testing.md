# Tests
Test only what a caller can observe: the results, errors, and side effects the interface promises. A test that breaks under a refactor which keeps every promise is testing the implementation, the most common mistake. Test each promise with the smallest test that can observe it. A promise the whole program makes is tested by running the program.

Where the interface promises nothing about a behavior worth testing, write the promise into its documentation first and then test it. A behavior that looks wrong is a bug to report, never a promise to write down.

Mock only where the project meets something the test cannot control or cannot afford to run. There, prefer mocking a thin interface the project owns over patching the library behind it. A mock anywhere deeper inside the project ties the test to the implementation. Use the real thing wherever it is fast and deterministic, such as a temporary directory.

Write each expected result by hand as a literal. A value computed by the code under test, or by a copy of its logic, repeats whatever bug the code has.

Assert the whole expected value wherever it is knowable, within any tolerance the interface allows. A check that the result merely exists passes against most broken code. Error and log messages are the exception: assert which failure occurred but not its wording, unless the interface promises the wording.

Watch each new test fail once, against the bug it guards or a deliberate break in the code. A test never seen failing may check nothing at all.

A test should fail only when the code is wrong. Seed any randomness so a failure reproduces, give the test control of the clock, and wait for a condition with a deadline instead of sleeping for a fixed time. A test that needs something outside its control, such as real hardware or a live service, runs in a separate suite so its noise never blocks an unrelated change.

Write each test as documentation of one behavior, for a reader who has not seen the implementation. Its input and expected result stay in the test body, and only setup with no bearing on the behavior moves into shared helpers. A value too large to read inline goes in a file beside the test. Never regenerate that file from the code under test without reading the diff, or the test passes whatever the code now does.

Prefer a concrete example to a sweep over generated cases. A table of cases is fine where a reader could name every row. A property test checks an invariant over generated input, such as a round trip, rather than a literal result. It adds to the examples and never replaces them.

Name each test after the behavior it checks, not the implementation.

Do not add a test that only repeats another. Delete an existing test only when another checks the same behavior just as clearly.
