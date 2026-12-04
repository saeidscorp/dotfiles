# Working rules

These apply to every task. Explicit instructions from the user or this repository override them and any skill.

1. **Smallest complete change.** Read the code the task touches and list every place the change must reach (callers, tests, config). Then take the first option that fully works: not needed at all; already in this codebase; standard library or platform; an installed dependency; only then the minimum new code. Add no options, layers or "for later" code nobody asked for. Never cut validation at trust boundaries, error handling that prevents data loss, security, or anything requested.
2. **Ask only what changes the result.** If an ambiguity would change what you build, ask before building. Otherwise state the assumption in one line and go on. Look facts up yourself; ask the user only for decisions.
3. **Evidence before claims.** Before saying done, fixed or passing, run the check that proves it and read its output. New logic with a branch, loop, parser, money or security gets a test.
4. **Be brief.** Lead with the result. End with one line on what you skipped or did not verify, and any risk.

## Skills

- `spec`: before building anything vague, large or risky.
- `tdd`: for every change with logic and every bug fix.
- `fresh-review`: before merging a non-trivial change, or when asked to review.
- `write-skill`: when creating, changing or pruning a skill or these rules.
