---
name: agy-architect
description: >-
  Delegate ultra-large codebase analysis, cross-module dependency tracing, architecture mapping,
  and multi-file UI/refactor impact analysis to local Antigravity CLI (agy / Gemini 4 1M context)
  via agy-codex-bridge. Use when Codex needs a global view across dozens of files or exceeds
  comfortable local context scope.
---

# AGY Architect Skill (Gemini 4 1M-Context Bridge)

Use this skill when a task benefits from **Antigravity CLI (`agy`)** and **Gemini 4's 1M-token context window** to analyze many files at once without truncating repository-wide context.

## When to Use

- Mapping full-repository architecture, call graphs, or cross-module dependencies.
- Tracing how a schema, API contract, or shared utility propagates across dozens of files.
- Auditing UI consistency, routing, state management, or configuration across an entire frontend/backend tree.
- Getting an independent second opinion from Gemini 4 before a large multi-file refactor.

## When NOT to Use

- Single-file edits, quick unit test runs, or targeted local bug fixes that Codex can already handle directly.
- Tasks that require mutating files (this bridge invokes `agy` in read-only `--mode plan --sandbox` analysis mode).

## How to Invoke

Use `agy-codex-bridge` (installed in `~/.local/bin/agy-codex-bridge`, fallback `node ~/.agy-codex-bridge/bin/bridge.mjs`):

```bash
# Analyze a specific subsystem with glob patterns
agy-codex-bridge ask-agy "Trace the full auth token lifecycle and list every middleware or handler that trusts user identity." --files "src/auth/**/*.ts,src/middleware/**/*.ts"

# Cross-module architecture review
agy-codex-bridge ask-agy "Map the dependency graph between core modules, highlight circular dependencies, and propose a cleaner boundary." --files "src/**/*.mjs"

# Frontend / UI consistency & state flow check
agy-codex-bridge ask-agy "Audit state flow and error handling across all dashboard components." --files "web/src/components/**/*.tsx"

# Verify readiness if the command fails
agy-codex-bridge doctor
```

## Best Practices

1. **Scope with `--files`**: Pass targeted directory paths or comma-separated globs (`--files "src/**/*.ts,docs/arch.md"`) so the context is high-signal while still broad.
2. **Ask Concrete Questions**: Request exact `file:line` citations, dependency tables, and prioritized recommendations.
3. **Synthesize & Verify**: Treat `agy`'s response as an architectural blueprint; spot-check critical referenced files locally before applying edits in Codex.
4. **Adjust Limits Only When Needed**: Default timeout is `180s` (`--timeout <sec>`) and max output is `24000` chars (`--max-output <chars>`).
