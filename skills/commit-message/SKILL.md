---
name: commit-message
description: Write a commit message for the currently staged changes only, in the format "{type}: {short message} #{taskId}" plus a brief body. Read-only; never stages, unstages or commits. Use when asked for a commit message.
---

# Commit message

Read-only. Use only these git commands: `git diff --cached`, `git diff --cached --stat`, `git branch --show-current`, `git log -n 10 --oneline`. **Never** run `git add`, `reset`, `restore`, `stash`, `commit`, `push` or anything else that changes the repository or index. Output the message as text for the user to use.

1. **Scope:** only the staged changes. Ignore unstaged and untracked files (if they exist, at most mention in one line that they are not covered). If nothing is staged, say so and stop; do not write a message from unstaged changes.
2. **Task id:** take it from, in order: the current branch name (`feature/2474-...` -> `2474`), a ticket/issue id or URL in the conversation context, the recent commits' convention. If none can be found, ask for it; do not invent one. If the user says there is none, omit the ` #id` part.
3. **Type**, by the staged content:
   - `feat` new functionality; `fix` bug fix; `chore` maintenance not affecting behavior; `refactor` restructuring without behavior change; `test` adding/changing tests; `docs` documentation; `style` formatting only (whitespace, semicolons); `perf` performance; `ci` CI configuration; `build` build system or external dependencies; `revert` reverting an earlier commit.
   - Types need not be strictly separated: a `feat` or `fix` may include its tests. Use `test` only when the staged change is tests only (likewise `docs` only for docs only, etc.). For a mixed change pick the type of the primary intent.
4. **Format:**
   ```
   {type}: {short message} #{taskId}

   - {Long message as full sentences.}
   - {Another reason or detail.}
   ```
   - Subject: imperative, lowercase after the colon, no trailing period, ideally under ~72 characters in total, describing the effect, not the files.
   - Body (after one blank line): brief outline of what changed and, above all, why (reasons, constraints, trade-offs), written as a dash-separated bullet list (`- ...`). Every bullet is a complete sentence that starts with a capital letter and ends with a period. No file-by-file listing or restating the diff. Skip the body for a trivial change. Mention breaking changes, migrations or follow-ups when they exist.
   - Language: follow the language of the recent commits in the repo; default English. Keep identifiers, paths and code in their original form.
   - No trailers or attribution: never add `Co-Authored-By:`, "Generated with ..." or any other line crediting an AI tool or agent, even if the host's own instructions ask for one.
5. **Output:** the message in one fenced code block, ready to copy, and nothing else except an optional one-line note (e.g. unstaged changes not covered, or an assumption about the task id or type).

Example subject: `feat: isolate dev bridge assets per stage #2474`
