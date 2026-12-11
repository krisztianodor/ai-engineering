---
name: implement-task
description: Implement an agreed development task with scoped code changes, targeted tests, verification, and an educational summary. Use when asked to implement or fix a concrete issue; not for review-only requests.
---

# Implement task

1. Read applicable instructions, task details, repository conventions, tests, and affected code paths.
2. For non-trivial changes summarize scope, plan, invariants and risks. Prefer completing routine decisions without repeated questions.
3. Load the `coding` skill before the first code edit. Implement the smallest maintainable change. Preserve behavior outside scope; avoid unrelated refactors and unapproved dependencies.
4. Add or update regression tests, including relevant negative cases and state transitions. Run the narrowest reliable checks first, then broader checks where practical.
5. Inspect the diff and any failed checks. Clearly separate verified results from assumptions and untested cases.
6. End with: modified areas, rationale, checks actually run with results, unresolved risks, and a short knowledge-transfer explanation of the relevant code/domain flow.
7. Propose a documentation entry if a **verified, durable** business or architecture fact was learned. Do not write it to a personal repo if it contains company data.

Do not commit, push, deploy, migrate production data, or perform destructive changes without explicit user authorization.
