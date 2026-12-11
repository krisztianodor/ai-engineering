---
name: stage-and-commit
description: Stage all current changes, commit them with a message written by the commit-message skill, and never push. Use when the developer asks to stage and commit everything in the working tree.
---

# Stage and commit

Stage every change in the working tree and commit it as one commit. Never push: after the commit, say that pushing is the developer's separate task.

## Steps

1. **Check the state.** Run `git status --short` and `git branch --show-current`.
   - No changes at all: say so and stop.
   - A merge, rebase, cherry-pick or revert is in progress, or HEAD is detached: stop and report; do not commit.
   - The current branch is `main` or `master`: stop and ask the developer to confirm before committing.
2. **Look before staging.** List the changed and untracked files. Exclude secret-like files from staging (`.env`, `.env.*`, `*.pem`, `*.key`, `credentials*`, generated env files) and name them in the report; stage everything else. If the change is clearly several unrelated changes, say so in one line and still commit as asked.
3. **Stage.** Run `git add` on the files, or `git add -A` followed by unstaging the excluded secret-like files. Never use `git add -f` to include an ignored file. Check `git diff --cached --name-only` afterwards: it must match the plan from step 2.
4. **Write the message with the `commit-message` skill.** Load it and follow its steps for the now staged changes (task id, type, format, language). Use only its message-composition steps; the commit itself is done here, not by that skill.
5. **Commit.** Use `git commit` with the message as `-m` arguments (subject first, then the body) or `-F` with a temporary file. Do not use `--no-verify`, `--amend`, `--allow-empty` or any flag that skips hooks or rewrites history. If a hook fails, show its output and stop; the developer decides what to do. A hook that reformats files may leave new unstaged changes: report them and do not commit them silently.
6. **Report.** Show the commit message in one fenced code block, then `git log -1 --stat --format='%h %s'`, then the files left uncommitted (excluded secret-like files, hook-made changes) if any. End with this line: "Nothing was pushed; pushing is up to you."

## Never

`git push` in any form, `git stash`, `git reset --hard`, `git checkout`/`git restore` of the developer's changes, `git rebase`, `git commit --amend`, `git add -f`, or any command that discards work or rewrites history.
