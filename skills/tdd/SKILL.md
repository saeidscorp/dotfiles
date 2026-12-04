---
name: tdd
description: Test-first development for features and bug fixes, including hard-to-reproduce bugs. Use when adding or changing logic (branches, loops, parsing, state, money, security), fixing any bug, or when the user mentions TDD, red-green or regression tests. Not for trivial edits such as renames, copy or config values.
---

# TDD

**Loop**, one behavior at a time:

1. **Red.** Write one test for the next behavior, through the public interface. Run it and see it fail for the expected reason, not a setup or import error.
2. **Green.** Write the least code that passes. Run the test, then the surrounding suite.
3. **Refactor** only while green, then run again.

Never write all the tests first; each cycle should learn from the last.

**Bug fix.** Reproduce the bug as a failing test at the seam where it occurs, fix the root cause rather than the symptom, and keep the test as the regression guard. Search for every caller of what you change.

**Good tests**

- Assert behavior, so a refactor that keeps behavior keeps them green.
- Take expected values from an independent source (spec, worked example), never by recomputing them the way the code does.
- Mock only at system boundaries (network, clock, filesystem), never the unit under test.
- Follow the project's existing test framework and conventions.

**Hard bug** (no quick repro, flaky, slow):

1. Before theorizing, build a fast, deterministic command that goes red on this exact symptom: a test, a script, a replayed request, `git bisect run`, or a loop that raises a flaky failure's rate.
2. Rank 3 to 5 falsifiable hypotheses; test one variable at a time.
3. After three failed fixes, stop and question the design or your assumptions with the user.
4. Remove temporary logging when done.

**Fallback.** No test setup and none requested: leave the smallest runnable check (an assert script) and say so.
