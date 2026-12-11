---
name: commit-staged
description: Commit exactly what is currently staged, with a message written by the commit-message skill, and never push. Use when the developer asks to commit the staged changes; it does not stage anything itself.
---

# Commit staged

Commit the staged changes and nothing else. Never push: after the commit, say that pushing is the developer's separate task.

## Steps

1. **Check the state.** Run `git status --short` and `git branch --show-current`.
   - Nothing staged: say so and stop. Do not stage anything yourself and do not write a message from unstaged changes (if unstaged or untracked files exist, mention in one line that they stay out of this commit).
   - A merge, rebase, cherry-pick or revert is in progress, or HEAD is detached: stop and report; do not commit.
   - The current branch is `main` or `master`: stop and ask the developer to confirm before committing.
2. **Check the staged files.** Run `git diff --cached --name-only`. If it contains a secret-like file (`.env`, `.env.*`, `*.pem`, `*.key`, `credentials*`, a file that looks generated from secrets), do not commit: name the file and ask the developer to unstage it.
3. **Write the message with the `commit-message` skill.** Load it and follow its steps for the staged changes (task id, type, format, language). Use only its message-composition steps; the commit itself is done here, not by that skill.
4. **Commit.** Use `git commit` with the message as `-m` arguments (subject first, then the body) or `-F` with a temporary file. Do not use `--no-verify`, `--amend`, `--allow-empty` or any flag that skips hooks or rewrites history. If a hook fails, show its output, fix nothing silently, and stop; the developer decides what to do. Do not retry in a way that bypasses the hook.
5. **Report.** Show the commit message in one fenced code block, then `git log -1 --stat --format='%h %s'`, then the remaining unstaged or untracked files if any. End with this line: "Nothing was pushed; pushing is up to you."

## Never

`git push` in any form, `git add`, `git stash`, `git reset`, `git restore`, `git checkout`, `git rebase`, `git commit --amend`, or any command that changes the index or history beyond the one commit.
