---
name: fresh-review
description: Fresh-eyes review of a change against its goal and the code around it, plus handling of review feedback. Use when a non-trivial change is about to be merged or handed off, when the user asks to review a diff, branch or PR, or when acting on review comments. Not for trivial diffs.
---

# Fresh review

The author's context hides the author's mistakes, so review with a reader who did not write the change.

1. **Pin the target**: the diff (`git diff <base>...HEAD`, staged changes, or the PR) and its goal (spec, issue or request). Ask if either is missing.
2. **Get fresh eyes.** If subagents are available, give one only the diff command, the goal and step 3, never your session history. Otherwise re-read the diff top to bottom before your notes.
3. **Check**, reading the code the diff touches, not only the diff:
   - Goal: requirements missing or partial; behavior nobody asked for.
   - Correctness: edge cases, error paths, broken callers, data loss.
   - Trust boundaries: input validation, injection, secrets, authorization.
   - Tests: risky logic untested; tests that cannot fail.
   - Simplicity: code that can be deleted or replaced by existing code.
4. **Report** findings ranked must-fix, should-fix, nit. Each gives the location, what goes wrong, and the fix. No praise and no summary of the diff. If there are no findings, say so plainly.

**Receiving feedback**, from people or agents: verify each point against the code before changing anything. Fix what is right, push back with evidence on what is wrong, and ask about what is unclear. Never agree just to be agreeable.
