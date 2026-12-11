---
name: reload-ai-engineering
description: Re-read the global rules and all skills from the ai-engineering repository mid-session, so edits made after the session started take effect. Use when asked to reload, refresh or re-read skills or ai-engineering.
---

# Reload ai-engineering

1. Locate the repo: resolve `~/.claude/skills/reload-ai-engineering` with `readlink` and take its grandparent directory; fall back to `~/projects/ai-engineering`. If neither exists, say so and stop.
2. Read the files fresh from disk with the Read tool (never from memory or earlier context): `rules/global.md` and every `skills/*/SKILL.md`. From now on follow these versions over anything loaded earlier in the session.
3. Run `bash <repo>/install.sh --check` and report any `MISSING` or `CONFLICT/DIFFERENT` lines. A skill that is new since session start is readable now, but may not be invocable as a slash command until a new session; say so for each such skill. Run `install.sh` in install mode only when invoked by the global rule "Maintaining this setup" (it is idempotent and skips conflicts) or when asked.
4. Run `git -C <repo> status --short` and `git -C <repo> log -3 --oneline`. Mention uncommitted changes. Do not pull, fetch or modify anything.
5. Report briefly (Hungarian): the list of skills now in effect, which ones were added or changed compared to what you knew earlier in the session (if you can tell), and any install problems.
