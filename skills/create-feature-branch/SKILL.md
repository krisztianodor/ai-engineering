---
name: create-feature-branch
description: Create a local feature/{issueNumber}-{slug} branch from the fresh default branch in one or more repos under ~/projects, based on a GitHub issue URL. Use when starting work on an issue; never pushes, and does nothing in repos with work in progress.
---

# Create feature branch

Input: a GitHub issue URL (e.g. `https://github.com/atmtk/adriana/issues/2545`) and a list of repository folder names under `~/projects`. If either is missing or unparsable, ask for it. The issue's own repo is not implied to be in the list.

## 1. Branch name

1. Parse `owner/repo` and the issue number from the URL.
2. Get the title: `gh issue view <number> -R <owner>/<repo> --json title,number`. If it fails (auth, access, not found), say so and ask for the title instead; do not guess.
3. Build `feature/<number>-<slug>`. The slug is a short English, lowercase, ASCII, hyphen-separated summary of the title: translate Hungarian to English, drop accents, replace `/`, spaces and punctuation with `-`, collapse repeated hyphens, trim, keep it roughly under 50 characters. It is a meaningful summary, not a literal transliteration. Examples:
   - `Connect - Adx bevezetés` -> `feature/2381-connect-adx-implementation`
   - `Connect - Domain név/SES identity` -> `feature/<n>-connect-domain-name-ses-identity`
   - `Connect adattisztítás - Lementett sémánál hibát dob` -> `feature/2525-connect-large-data-cleaning-error`
   - **SysOps tasks:** if the title starts with `SysOps` (any case, with or without a separator after it), the slug always starts with `sysops-`, followed by the rest of the summary, e.g. `SysOps - Connect v2 API endpoint update` -> `feature/2609-sysops-connect-v2-api-endpoint-update`, `SysOps - sebezhetőségek` -> `feature/<n>-sysops-vulnerabilities`. Never drop the `sysops` word while shortening.
4. Show the proposed name and ask whether it is OK (AskUserQuestion: accept / provide own name). If the user gives their own, use it after the same sanitizing check (`git check-ref-format --branch`). One name is used for all repos.

## 2. Per repository

Resolve `~/projects/<name>`. If the folder is missing or is not a git repo, report it and continue with the next. Run read-only checks first:

- **Work in progress -> do nothing, report why.** Any of: `git status --porcelain` is non-empty (modified, staged or untracked files); `.git` contains `MERGE_HEAD`, `CHERRY_PICK_HEAD`, `REVERT_HEAD`, `BISECT_LOG`, `rebase-merge/` or `rebase-apply/` (use `git rev-parse --git-path <x>`, since worktrees/submodules differ); HEAD is detached.
- **Default branch:** `git symbolic-ref --short refs/remotes/origin/HEAD` (strip `origin/`); fall back to `main`, then `master`, whichever exists. If none exists, report and skip.
- **Branch already exists** (local, or `origin/<name>`): do not touch anything, report and skip.

If clean:

1. `git fetch origin --prune`
2. `git checkout <default>`
3. `git pull --ff-only` (if it fails, e.g. diverged local default branch, stop for this repo and report; do not reset or merge)
4. `git checkout -b <branch>`

Never push, never set upstream, never stash, reset, clean or force anything. Repos are independent: a skip or failure in one does not stop the others.

## 3. Report

Short table per repo: result (created / skipped + reason / failed + git error), the base branch and short commit it branched from, and the final branch name. Skipped repos need a one-line next step for the user (e.g. commit or stash, then rerun for that repo only).
