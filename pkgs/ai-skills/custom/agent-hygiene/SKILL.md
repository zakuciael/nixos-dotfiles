---
name: agent-hygiene
description: >-
  Prevents committing or pushing agent artifacts, maintains the project
  .gitignore for those paths, and keeps code comments minimal and meaningful.
  Use when writing or editing code, creating agent/scratch/cursor paths, staging,
  committing, pushing, updating .gitignore, or when the user mentions AGENTS.md,
  CLAUDE.md, GLOSSARY.md, GEMINI.md, .cursorrules, .scratch, .agent, .claude,
  .codex, or .cursor rules/skills/hooks.
---

# Agent Hygiene

Standing rules whenever writing code or touching git. Creating or editing denied paths is allowed; staging, committing, and pushing them is not unless the user gives an explicit named override.

## Denied paths

Directories (and `**/` variants):

- `.scratch/`
- `.agent/`
- `.claude/`
- `.codex/`
- `.cursor/rules/`
- `.cursor/skills/`
- `.cursor/hooks/`

Files / globs:

- `AGENTS.md`, `CLAUDE.md`, `GLOSSARY.md`, `GEMINI.md`, `.cursorrules`
- `**/AGENTS.md`, `**/CLAUDE.md`, `**/GLOSSARY.md`, `**/GEMINI.md`, `**/.cursorrules`
- `**/.scratch/**`, `**/.agent/**`, `**/.claude/**`, `**/.codex/**`
- `**/.cursor/rules/**`, `**/.cursor/skills/**`, `**/.cursor/hooks/**`

Do **not** blanket-ban `docs/` or all of `.cursor/` (leave e.g. `.cursor/mcp.json` alone).

## Project `.gitignore`

Enforce the ban via the **project** `.gitignore` only. Never use global excludes or `core.excludesFile`.

Managed section (idempotent add-if-missing):

```gitignore
# agent-hygiene
.scratch/
.agent/
.claude/
.codex/
.cursor/rules/
.cursor/skills/
.cursor/hooks/
AGENTS.md
CLAUDE.md
GLOSSARY.md
GEMINI.md
.cursorrules
**/.scratch/**
**/.agent/**
**/.claude/**
**/.codex/**
**/.cursor/rules/**
**/.cursor/skills/**
**/.cursor/hooks/**
**/AGENTS.md
**/CLAUDE.md
**/GLOSSARY.md
**/GEMINI.md
**/.cursorrules
# end agent-hygiene
```

When to update:

1. Creating a denied path, or
2. Before stage/commit

If `.gitignore` is missing in either case, create it. Never remove `# agent-hygiene` entries unless the user explicitly asks. No full-repo ignore audits every session.

## Git checklist

Before `git add` / `git commit` / `git push`:

1. Ensure the `# agent-hygiene` … `# end agent-hygiene` section is present and complete.
2. Refuse to stage or commit denied paths.
3. If denied paths are already staged, unstage them before committing.
4. Refuse `git push` only when **outgoing** commits introduce denied paths; do not block pushes merely because older history already contains them.
5. If a denied path is **already tracked**, leave it alone unless the user explicitly asks to untrack (`git rm --cached`).
6. Do not add agent attribution to commits or PRs: no `Co-authored-by` for agents, `Made-with` / `Generated-by` / similar footers, or other tooling credits. If a commit message already contains them, strip those lines before committing. Keep human co-authors.

### Explicit override

If the user explicitly asks to commit/push a **named** denied path:

- Allowed for that path only (`git add -f` or equivalent).
- Keep `.gitignore` entries in place so the ban applies again next time.
- Do not broaden the override to other denied paths.

## Code comments

Comments must document meaningful information and crucial decisions only: non-obvious invariants, safety/security constraints, public API / docstring contracts.

**Allow:**

```rust
// Invariant: len is always even; odd values corrupt the wire format
```

```ts
/** Public: callers must pass a UTC ISO-8601 string; local times are rejected. */
```

**Deny:**

```ts
// moved here per user request
// changed approach after feedback
// increment the counter
// TODO: improve later
```

Rules:

- Ban process/history narration, comments that restate the next line, and decision breadcrumbs from the chat.
- TODOs only when they name a concrete follow-up.
- Do not strip or rewrite pre-existing comments unless the user asks.
