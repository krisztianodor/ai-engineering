# Architecture principles

- The Git repository is the canonical home for non-confidential personal workflows and rules.
- `rules/global.md` is installed to Codex `AGENTS.md` and Claude Code `CLAUDE.md` user-scoped locations.
- The same `skills/*/SKILL.md` directories are linked into Codex and Claude Code user-scoped skills locations.
- Project-specific instructions and data live in project-appropriate, organization-approved storage. Company-internal facts must not be written to this personal repository.
- Global instructions stay short; task-specific multi-step procedures are skills; executable repetitive logic belongs in scripts; actual domain knowledge belongs in versioned, evidence-backed project documentation.
- A skill is guidance, not a security boundary. Permissions, sandboxing, approval gates and credential isolation must enforce high-risk restrictions separately.
- Cloud IDE agents and chat products might not see the local HOME directories. Use repository-scoped copies or account-specific sharing only when approved.
- Review changes to global instructions and skills with small real-world evaluations before expanding them.
