---
name: spec
description: Interview-driven spec and slice plan, agreed before coding. Use when a request is vague, large, multi-step or costly to get wrong (new feature, redesign, migration, unclear goal), or when the user says "spec", "plan", "grill me" or "think this through". Not for small, clear changes.
---

# Spec

Reach shared understanding before code exists.

**Skip** when the change is small and clear, or the user says to just build it: state your assumptions in one line and proceed.

1. **Explore.** Read the code, docs and history the request touches. Find facts yourself (or with a subagent); the user only makes decisions.
2. **Interview in rounds.** List every open decision whose prerequisites are settled. Ask them together, numbered, each with your recommended answer, worded so that "yes" accepts it. Wait for the answers, then recompute and ask the next round. Stop when nothing is open or the user says "your call".
3. **Write the spec**, in chat for small work or in a file for large work (ask where):
   - Goal: one sentence, including who benefits.
   - Decisions: one line each.
   - Out of scope: what will not be built.
   - Slices: ordered, thin, end to end; each names the check (test or command) that proves it.

   Keep it as short as the work allows: a two-slice change gets a two-line plan.
4. **Get explicit approval**, then build one slice at a time (use `tdd` or even `spec` again for slices with logic). If a slice shows a decision was wrong, stop and revise the spec with the user.
