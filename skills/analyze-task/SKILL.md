---
name: analyze-task
description: Analyze a development issue or ticket before implementation. Use for task planning, impact mapping, acceptance criteria, edge cases, or implementation estimates; do not edit code unless explicitly asked.
---

# Analyze task

1. Read the task, discussion, linked decisions, and relevant repo files when accessible. Identify missing context explicitly.
2. Name the conversation: only if this is a new conversation (the analysis is its first task, no earlier substantive exchange) that has no name yet, and never an existing, named or ongoing one. Format: `{task id} ({task name})` with the exact task title (`{repository slug}/{task id} ({task name})` when the issue is not under `https://github.com/atmtk/adriana/issues/`), e.g. `2545 (Connect adattisztítás - Megszűnt számlahozzájárulásnál beragadó tranzakciók)`. Do it by following the `rename-chat` skill with this name; it handles the host differences and falls back to a first-line instruction telling the user what to enter manually when the host cannot be renamed from here. Do not claim a rename that was not verified.
3. Restate the problem, the desired behavior, and the non-goals. Distinguish task requirements from assumptions.
4. Trace the relevant data flow, dependencies, call sites, state changes, and impacted repositories/components. Cite paths/symbols for concrete findings.
5. Identify business invariants, boundary/invalid cases, authorization, compatibility, concurrency, and rollback risks when applicable.
6. Propose the smallest safe implementation approach, alternatives only where useful, and exact acceptance/verification steps.
7. Provide a sequenced AI-executable TODO and a time estimate broken down by discovery, implementation, tests, and validation; flag uncertainty.
8. Include a brief **Mit tanulhatsz ebből?** section: genuinely useful domain or architecture insights.
9. End with a decisive **Következő lépés** section (last section of the answer). State one next step, not a menu, with the exact command filled in from the analysis:
   - **Open questions block the work** (missing requirement, unclear business rule): the next step is to resolve them. Name who or what is needed and the exact questions; no skill is called yet.
   - **Branch missing** (check `git branch --show-current` in each affected repo; a `feature/<id>-...` branch already in place counts as done): `/create-feature-branch <issue URL> <repo folder names>` with the real issue URL and the exact list of repos the analysis found affected (all of them, in one call). Say that the skill asks for confirmation of the branch name and does nothing in repos with work in progress.
   - **Branch exists or was just created:** `/implement-task <issue URL>` for the implementation, naming which repo and which part of the TODO it starts with when several repos are affected, and in which order the repos follow (one repo at a time, in a single thread).
   After the implementation the user commits (`/commit-message`) and opens the PR (`/create-pr <issue URL> <repo>`); mention that as one closing line, not as a plan. The next step is only named, never started, without the user's go-ahead.

Do not change files in this skill. Do not claim to have inspected repositories or links that are unavailable.
