# Personal AI Engineering — starter V1

Generic, privacy-conscious AI engineering harness for Codex and Claude Code. No company code or sensitive knowledge belongs here.

## Install on macOS / Linux

From the extracted directory:

```bash
bash install.sh --dry-run
bash install.sh
bash install.sh --check
```

The installer creates symlinks (not copies):

- `~/.codex/AGENTS.md` -> `rules/global.md`
- `~/.claude/CLAUDE.md` -> `rules/global.md`
- `~/.agents/skills/<skill>` -> `skills/<skill>`
- `~/.claude/skills/<skill>` -> `skills/<skill>`

It **skips existing conflicting files or folders** rather than overwriting them. Review the output and merge your existing customizations manually when necessary. If `CODEX_HOME` / `CLAUDE_CONFIG_DIR` is set, the corresponding configuration directory is respected.

The shared DAX setup (the `dax` plugin of the company repository) and this repository do the same job, so installing one removes the other, to avoid duplicated rules and skills: `install.sh` (and `--dry-run`, which only prints it) uninstalls the `dax` Claude Code plugin from any marketplace (with its `dax-local` and `dax-pinned` marketplaces) and removes the `dax` skill links from `~/.claude/skills` and `~/.agents/skills` for the selected clients. `--check`, `--uninstall` and the private-profile switches never do it.

```bash
bash install.sh --uninstall  # Remove only symlinks that point to this repository
bash uninstall.sh            # Same as install.sh --uninstall: removes everything, from every client
```

The private Claude profiles (`claude-private <n>`) share `~/.claude-private-shared`; if that folder exists, `install.sh` also links `CLAUDE.md` and the skills there, so every private profile gets them. Switch it off and on without touching the work profile or Codex:

```bash
bash install.sh --disable-private  # Remove the links from the shared private folder and stop re-creating them
bash install.sh --enable-private   # Link them again
```

The switch is a local, git-ignored marker file (`.local/private-disabled`).

After install restart Codex/Claude IDE session or open a fresh session; ask each agent to summarize its applicable instructions. In Claude Code, `/memory` or `/context` can help inspect loaded files.

## Included skills

- `draft-task`: title and description of a new task from a free-form description, in the team's Hungarian format; output only, never creates the issue.
- `analyze-task`: plan, risks, impact and sequenced implementation TODO.
- `coding`: the clean code and code quality rules, loaded when code is about to be written or changed (kept out of the always-loaded global rules).
- `init-repo`: create or update the repository-specific `CLAUDE.md` (and `AGENTS.md` where it exists) from verified commands, layout, conventions and pitfalls; shows the draft before writing, never stages or commits.
- `pair-programming`: develop a task in small reviewed steps with you at the wheel; temporary debug probes are tagged and removed before any commit.
- `commit-staged`: commit exactly what is staged with a `commit-message` message; never pushes.
- `stage-and-commit`: stage all working tree changes (minus secret-like files) and commit with a `commit-message` message; never pushes.
- `implement-task`: implementation, tests and knowledge transfer.
- `code-review`: review a task's PRs across repos (or re-review): confirmed branch checkout, evidence-backed findings, English inline PR comments, Hungarian task note, task status and assignee update; every write needs confirmation.
- `explain-system`: learn a codebase's real business and technical flow.
- `capture-learning`: propose an evidence-backed lasting knowledge note with classification.
- `create-feature-branch`: from a GitHub issue URL create a local `feature/{id}-{slug}` branch from the fresh default branch in the given `~/projects` repos; skips repos with work in progress.
- `reload-ai-engineering`: re-read the global rules and all skills from this repo mid-session; checks the install links.
- `commit-message`: read-only commit message (`{type}: {short} #{taskId}` + body) for the staged changes; never touches the index.
- `create-pr`: after confirmation open a PR for the task's `feature/{id}-*` branch against a `release/*` branch only if a fresh open release PR exists (else main/master), titled as the branch, assigned to you.
- `rename-chat`: set the conversation title (Codex VS Code workaround script with backup/verify; suggestion line elsewhere); called by `analyze-task`.
- `find-import-source-file`: read-only hunt for the original uploaded file and conversion result of a customer-reported Adriana import problem (DB lookup, S3 key layout, where deleted files might still exist); includes two helper scripts.
- `resolve-cr-issues`: step by step, stop-after-each review of a task's PR comments: validate, fix in the working tree, then (after your commit) draft and, with approval, post replies.

Claude Code: `/analyze-task`, `/code-review`, etc. Codex: `$analyze-task`, `$code-review`, etc.

## ChatGPT

Copy `adapters/chatgpt-project-instructions.md` into a suitable personal ChatGPT Project. If using a GitHub app/connector, allow this repository only after verifying access settings. ChatGPT chats do not automatically read your local symlinked skills. Do not upload company information to personal ChatGPT unless explicitly approved.

## Keeping the system healthy

- Start with 2–3 real issues; compare results with and without the new workflow.
- Remove instructions that duplicate model competence or increase noise without improving outcomes.
- Add a global instruction only when it applies broadly and prevents a recurring problem.
- Capture project-specific facts in **approved internal storage**, not here.
- Track qualitative outcomes: repeated prompts avoided, review noise, time to a verified result, and domain understanding.

## GitHub initialization

Create a private, non-company repository using the contents of this folder. Decide the remote and access policy before pushing. The starter intentionally does not initialize git or push anywhere.
