---
name: write-skill
description: Evaluation-driven authoring and pruning of agent skills (SKILL.md) and always-on rules (AGENTS.md, CLAUDE.md). Use when creating, editing, reviewing or deleting a skill or rule, or when deciding whether one is worth keeping.
---

# Write skill

A skill earns its place only by beating the same agent without it. Models already know general practice: write only what they omit or get wrong. Paths below are relative to this skill's folder; the tool needs `lean` (via elan).

1. **Baseline first.** Pick 3 or more realistic tasks the skill should improve and at least 1 where it must not fire or change anything. Run each without the skill in a fresh session and write down the exact failures.
2. **Pick the mechanism.**
   - Applies to nearly every task: one line in AGENTS.md, not a skill.
   - A procedure for a recognizable kind of task: a skill.
   - Must never be skipped: a hook or CI check, not prose.
3. **Write the minimum** that fixes the observed failures.
   - Frontmatter: only `name` (lowercase and hyphens, equal to the folder name) and `description`: third person, what it is, then "Use when ..." triggers, then "Not for ..." if it could be confused with something. Keep the steps out of the description; agents may follow it instead of reading the body.
   - Body: steps, not essays. Say when to skip it and give a light fallback. Explicit task instructions override the skill.
   - Under about 400 words. Rarely needed detail goes in a `references` folder, one level deep. No hard-coded paths or values the procedure does not need.
   - One job per skill. Point to other skills by name instead of copying them.
4. **Lint**: `lean --run scripts/skilltool.lean check <skills-dir>`
5. **Measure.** Run every task with and without the skill, several runs each. Log one row per run as `task<TAB>arm<TAB>pass<TAB>cost` (arm `base` or `skill`, pass 0 or 1), then run `lean --run scripts/skilltool.lean ab <file>`. Keep the skill only if target tasks improve, must-not-fire tasks hold, and the extra cost is worth it. Otherwise shrink or delete it.
6. **Re-test after model or harness upgrades.** Delete skills the baseline now passes without help.

Never ship a skill that was generated but not tested: untested self-written skills scored below having no skill at all.
