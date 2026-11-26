---
name: doctor
description: >-
  Diagnose local agy-codex-bridge environment readiness (Node.js, Codex CLI, Antigravity CLI,
  auth states, Git repo, status bridge, and plugin/skill installations). Invoke explicitly as /codex:doctor.
---

# /codex:doctor — Environment & Readiness Diagnostics

Check whether the bidirectional `agy-codex-bridge` environment is ready on the current machine.

## Workflow

1. Run `agy-codex-bridge doctor` (fallback: `node ~/.agy-codex-bridge/bin/bridge.mjs doctor`). Pass `--json` if the user requested JSON output.
2. Show the diagnostic output clearly.
3. For any item marked failed (`✘`) or not ready (`NOT READY`), provide the exact one-line command to fix it (e.g., `codex login`, `./install.sh`, or updating `PATH`).
