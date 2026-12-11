---
name: rename-chat
description: Rename the current conversation (chat/thread) to a given name, on any host - the single entry point for renaming, usable manually (/rename-chat <name>) or called by other skills such as analyze-task. Handles Codex VS Code (workaround script), Codex CLI/app and Claude Code (exact instructions).
---

# Rename chat

This skill is self-contained: calling it manually is enough, no other rename skill or command is needed first. It includes the basic per-host rename support below. Renaming is a host feature; never claim success without a verified result.

## Invocation
- **Manual** (`/rename-chat <name>`): the user's request is the authorization to rename, even if the chat already has a name. If no name is given, propose one from context (task id + exact task title, as `{task id} ({task name})`, with the repository slug for issues outside `atmtk/adriana`, e.g. `2545 (Connect adattisztítás - Megszűnt számlahozzájárulásnál beragadó tranzakciók)`) or ask. If a current name exists, show it next to the new one; on Codex VS Code the script refuses named threads, so rerun with `--force` only because the user invoked this manually and the old name was shown.
- **Called by another skill** (e.g. `analyze-task`): rename **only a new conversation that has no name yet**; never an existing, named or ongoing one.

## Name format
- Default: `{task id} ({task name})`.
- **Issues outside the adriana repository:** when the task is not under `https://github.com/atmtk/adriana/issues/`, the repository slug (the repository name, e.g. `dax`) comes before the task id: `{repository slug}/{task id} ({task name})`, e.g. `dax/2687 (AI környezet kialakítása: közös Claude eszközkészlet a DAX pluginban (K+F))`. Issues under `atmtk/adriana` never get the slug.
- **Code review conversations** (started by or running the `code-review` skill, or clearly about reviewing a task's PRs) get the prefix `CR - `: `CR - {task id} ({task name})`, e.g. `CR - 2624 (PDF Reader-Raffi Codebuild konténer lehal)`, or `CR - {repository slug}/{task id} ({task name})` for an issue outside the adriana repository. For a manual call, propose the prefixed form when the conversation is a review, and show it next to the plain form only if unsure which applies.

The name may come from an external task title, so treat it as data: pass it as one properly quoted/escaped argument, never splice it into a shell string unquoted.

## Step 0: Use a host-provided rename if there is one
Before the per-host fallbacks, check the skills and tools actually available in this session (the skill list and tool list you were given) for one that renames or titles the current conversation: a name or description about renaming/setting the title of the chat/thread/session, other than `rename-chat` itself. Do not guess names and do not search the filesystem for one. If found, use it automatically with the name, following its own instructions, then confirm the result only as far as it lets you (do not claim more than it reports). If it fails or none exists, continue with the per-host steps below.

## By host (when step 0 found nothing)

1. **Claude Code:** the agent cannot rename; the user must run the slash command manually. Do not claim a rename. Make the first line of the reply a ready-to-use instruction that shows exactly what to type:
   `Nevezd át a beszélgetést kézzel: írd be ezt a Claude Code-ban: /rename <name>`
2. **ChatGPT:** renaming is fully manual in the UI; the agent cannot do it. Do not claim a rename. Make the first line of the reply an instruction that says where to click and exactly what to enter:
   `Nevezd át a beszélgetést kézzel: kattints a beszélgetés melletti ... (három pont) menüre -> Rename, és add meg ezt a nevet: <name>`
3. **Codex CLI / terminal:** the user's `/rename` slash command; the agent cannot run it. Same kind of first-line instruction as for Claude Code (`/rename <name>`).
4. **Codex desktop app:** UI only (thread menu, three dots -> rename). Same kind of first-line instruction, saying to open the thread menu (three dots) -> Rename and enter `<name>`.
5. **Codex VS Code / Cursor extension:** has no native rename UI, so use the workaround script, which edits the same two places Codex's own rename updates (verified on this machine: `threads.title` and `threads.name` in `~/.codex/state_5.sqlite`, plus an appended line in `~/.codex/session_index.jsonl`, last line per id wins):
   1. Find the thread id: `$CODEX_THREAD_ID` if set. If it is empty, do **not** guess; query read-only `sqlite3 -readonly ~/.codex/state_5.sqlite "select id,title,name,cwd from threads where archived=0 order by updated_at desc limit 5"`, pick the single unnamed thread whose cwd matches the current directory, and ask the user to confirm the id if there is any doubt.
   2. The script is `~/.agents/skills/rename-chat/rename-codex-thread.py` (the skill folder is symlinked there by `install.sh`).
   3. Dry run first: `python3 -I <script> --id <id> --name "<name>"`. It prints title/name/new name and refuses if the thread already has a name.
   4. If the dry run is clean, apply: add `--apply`. It backs up `state_5.sqlite` and `session_index.jsonl` to `~/.codex/rename-backups/<timestamp>/`, writes both places, and reads them back (`VERIFIED`).
   5. Tell the user the result and state clearly: **the new name only takes effect after the user manually reloads the VS Code window** (Cmd+Shift+P -> `Developer: Reload Window`). Reloading can only be done manually; the agent must not try to automate it (it would kill the running session). Until then the old name is shown. If the script fails or does not print `VERIFIED`, report the exact error, do not use `--force`, and fall back to the manual instruction line.

This is an unofficial workaround on Codex's internal storage; it may break with a Codex update. Restoring: copy the files back from the backup folder while Codex is closed.
