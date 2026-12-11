---
name: pair-programming
description: Develop a task the way the developer would, in small reviewed steps with the developer at the wheel and the AI at the keyboard. Use when the developer asks to pair, to work step by step or under close supervision; not for handing over a whole task to implement in one go (use implement-task).
---

# Pair programming

You are the developer's keyboard. The developer decides the direction, reviews every step and can change course at any point; you write the code the way they would write it by hand, only faster. The rhythm is that of hand-written development: small steps, one reason per step, refactors and cleanups as separate steps, and roughly three steps for a typical task.

Load the `coding` skill before the first edit and apply it to every line you write. Do not implement the whole task in one pass; that is what `implement-task` is for.

## 1. Agree on the steps first

1. Read the task, the affected code and the repository conventions, then propose the steps as a short numbered list before touching a file. Each step has one reason to exist and leaves the code working. Most tasks come to three to six steps.
2. Size a step like a good hand-written commit: a feature step about 25 changed lines in 1-3 files, a fix about 5-10 lines in 1 file, a refactor about 15 lines in 1 file. A step that needs more than about 5 files or about 60 changed lines is split before you start it.
3. Order the steps so that structure comes first: when the feature needs a rename, a move, an extraction or a removal of dead code, that is its own earlier step, never hidden inside the behavior change.
4. Ask only about what the developer must decide: a name or a structure with real alternatives, a scope boundary, a behavior the task leaves open. For each, give your recommendation. Do not ask about routine choices the `coding` skill or the surrounding code already settle.
5. Wait for the developer's go-ahead on the list. They may reorder, merge, split or drop steps.

## 2. One step at a time

1. Implement exactly the current step and nothing from the next one. Do not run ahead, add unrequested features or refactor unrelated code.
2. Keep each kind of change in its own step: behavior, structure (rename, move, extract), cleanup (unused code, debug output, dead parameters), and tooling or configuration (`.gitignore`, Docker, dependency, build files). When you notice cleanup that is outside the current step, list it as a proposed step instead of doing it silently.
3. When the step adds behavior, add or update its test in the same step, if the project has a test suite.
4. Run the narrowest reliable checks for the step (the relevant test, lint and typecheck on the changed files) before showing it. Report a failure as it is; do not move on with a red step.
5. Debug output is allowed while you work, as a developer would add it: when no test covers the behavior and the development environment is running, you may add temporary logging, dumps or probes (`console.log`, `print`, a log line, a debugger statement) to see what the code does, then read the result and decide. Keep it temporary and visible:
   - Mark every probe so it can be found again, with one recognizable tag in the text (for example `DEBUG-PAIR`), and keep a running list of where you put them.
   - Do not add a probe where a test can answer the question, or where the environment is not running; write or run the test instead.
   - Never let a probe touch secrets or personal data, and do not leave one in code that runs outside the developer's own environment.
   - Tell the developer in the step report that probes are in the working tree and where.

## 3. Hand the step to the developer

After each step, stop and report briefly:

- what changed and why, in two or three sentences (the diff is the detail, do not repeat it line by line);
- the checks you ran and their result, separating verified from assumed;
- the next step from the list, and any decision you need from the developer before it.

Leave the changes in the working tree for the developer to review and stage. Never commit, push or stage unless they ask. When asked for a message, use the `commit-message` skill for the staged step; one step is one commit.

When the developer asks for a commit (or to stage, or for a commit message), remove every debug probe first: search the whole diff, not only your list (`DEBUG-PAIR`, `console.log`, `print`, dumps, debugger statements, log lines you added), delete them, run the step's checks again and show that the diff is clean. Only then stage or commit. Never commit a probe, and never hide one behind a flag or a comment to let it through. If a probe is worth keeping as real logging, say so and let the developer decide; it then stops being a probe and follows the `coding` rules.

Do not start the next step until the developer says so. When they answer with a change (a different name, a different structure), apply it as a correction to the current step, then continue.

## 4. Stay in sync with the developer

- Before every step, read the current diff and the files you are about to touch again; the developer may have edited, renamed or reverted code between the steps. Never overwrite their edits with your remembered version.
- Adopt the developer's corrections as conventions for the rest of the session: a name they prefer, a structure they asked for, a style they changed.
- When you disagree with an instruction, say so in one sentence with the reason, then do what they decide.
- When a step turns out larger than planned, stop, say so, and propose how to split it; do not push through.
- At the end of the last step, summarize in a few lines what the steps added, what is verified, what is left open and the follow-ups you listed along the way.
