---
name: create-pr
description: Open a GitHub pull request for the feature branch belonging to a task (issue URL) in a given repo, targeting a release/* branch only when a fresh open release PR exists, otherwise main/master, after showing a summary and getting confirmation. Use when asked to create or open a PR for a task.
---

# Create PR

Input: a task (GitHub issue) URL and a repository name (folder under `~/projects`). Do not ask for them when the current context makes them unambiguous (current working repo, current branch, issue discussed in the conversation); ask only for what is missing or ambiguous.

## 1. Resolve

1. **Task id:** the issue number from the URL (`.../issues/2525` -> `2525`).
2. **Repo:** `~/projects/<name>` (or the current repo). Get `owner/repo` from `git remote get-url origin`; use it for all `gh` calls via `-R`. The task URL's repo may differ from the code repo, so do not take the repo from it.
3. **Head branch:** find branches with the prefix `feature/<id>-` using read-only commands: `git ls-remote --heads origin 'feature/<id>-*'` and `git branch --list 'feature/<id>-*'`.
   - Exactly one name -> use it. Several different names -> ask which. None -> say so and stop (do not create branches).
   - Branch exists only locally (not on origin) -> the PR needs a push; this is part of the confirmation in step 3, never done silently.
   - Branch is on origin but the local one is ahead (`git rev-list --count origin/<b>..<b>`) -> mention unpushed commits in the summary.
4. **Base branch:** the default branch (`main`, else `master`; from `git symbolic-ref --short refs/remotes/origin/HEAD`) unless a release branch is actually in flight. A `release/*` branch is the target **only if there is an open pull request whose head is a `release/*` branch that looks fresh**:
   - Find them: `gh pr list -R <owner/repo> --state open --json number,headRefName,baseRefName,updatedAt,isDraft,url --jq '.[] | select(.headRefName|startswith("release/"))'`. A release branch that merely exists on origin without such an open PR does not count.
   - Fresh means recent activity: the PR's `updatedAt` and the release branch's latest commit date (`git log -1 --format=%cI origin/<release>`) are both within the last 30 days. An older one looks abandoned or already shipped: ignore it and say so in the summary.
   - If several qualify, take the highest version (version-aware sort, `sort -V`, so `release/1.10` > `release/1.9`).
   - If none qualifies, the target is the default branch.
   If the head branch is the same as the base, stop. The summary must state the evidence for the choice (release PR number, last activity date, or "no open fresh release PR, default `main`") so the user can overrule it.
5. **Existing PR:** `gh pr list -R <owner/repo> --head <branch> --state open --json number,url,baseRefName`. If one exists, report it and stop instead of creating a duplicate.
6. **Content for the body:** `git log <base>..<branch> --oneline` and `git diff --stat <base>...<branch>` (use `origin/` refs when the branch is remote) to understand the change.

## 2. PR definition

- **Title:** the branch name exactly, without `origin/`, e.g. `feature/2525-connect-large-data-cleaning-error`.
- **Assignee:** the user (`@me`; show the resolved login from `gh api user --jq .login` in the summary).
- **Base / head:** as resolved above.
- **Body:** first line `Related to <taskOwner>/<taskRepo>#<id>`, taken from the task URL in the full cross-repo form (not just `#<id>`, which would point at an issue in the code repo and be wrong when the task lives in another repo). Never use a closing keyword (`Resolves`, `Closes`, `Fixes`): the PR only references the task and must not close it. Then a blank line and a brief outline of what changed and why, based on the commits and diff (not file-by-file), written as a dash-separated bullet list (`- ...`) below the `Related to` line. Every bullet is a complete sentence that starts with a capital letter and ends with a period. Language follows recent commits in the repo, default English.

## 3. Confirm, then create

Always summarize first and ask for confirmation (AskUserQuestion: create / change something / cancel): repo, head -> base (and why that base was chosen, e.g. "open release PR #41 from `release/2.4`, last activity 3 days ago" or "no open fresh release PR, default `main`"), title, assignee, the body text (including the `Related to` line), and whether a push is needed. Creating anything before explicit approval is not allowed.

After approval:
1. If a push is needed (it was listed in the summary and approved): `git push -u origin <branch>`. Nothing else is pushed.
2. `gh pr create -R <owner/repo> --base <base> --head <branch> --title "<branch>" --body "<body>" --assignee @me`
3. **Task link.** `Related to` is a plain reference: the PR shows up as a mention in the task's timeline, but it is not listed in the task's Development sidebar and merging never closes the task. Say so in the report; if the user wants the sidebar entry, give the manual step with both URLs (open the PR, sidebar **Development** -> select the task issue), since GitHub's API cannot link an existing PR to an issue. Do not post a comment on the task unless asked.
4. Report the PR URL and how the task is linked. If `gh` fails, show the exact error; do not retry with other options silently.

Never force-push, change the branch, merge, or edit commits.
