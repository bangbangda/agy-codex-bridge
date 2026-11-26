# agy-codex-bridge

> **Zero-dependency, local-only bidirectional collaboration & read-only code audit bridge between Antigravity CLI (`agy`) and OpenAI Codex CLI (`codex`).**

[English](./README.md) | [简体中文](./README_CN.md)

---

## Why `agy-codex-bridge`?

Each flagship coding CLI has complementary superpowers:

- **Antigravity CLI (`agy` / Gemini 4)**: Massive **1M-token context window** for whole-repository architecture mapping, cross-module dependency tracing, and UI/design-system audits.
- **OpenAI Codex CLI (`codex`)**: Razor-sharp independent code review and adversarial security/edge-case reasoning in an isolated **read-only sandbox**.

`agy-codex-bridge` connects both CLIs into a **100% local closed loop** using pure native Node.js ESM (`.mjs`) and declarative Markdown Agent/Skill templates — **zero `node_modules`**, millisecond startup, and built-in status telemetry for [`agy-hub-pro`](https://github.com/hossy-dev/agy-hub-pro).

---

## Architecture

```text
+------------------------------------------------------------------------------+
|                        100% Local Developer Machine                          |
|                                                                              |
|  +---------------------------+                +---------------------------+  |
|  |   Antigravity CLI (agy)   |                |   OpenAI Codex CLI        |  |
|  |   Gemini 4 · 1M Context   |                |   Isolated Sandbox        |  |
|  +-------------+-------------+                +-------------+-------------+  |
|                |                                            |                |
|   AGY Plugin:  | ~/.gemini/config/plugins/codex/            | ~/.codex/skills|
|   /codex:*     |   review · adversarial · doctor            |   agy-architect|
|                v                                            v                |
|  +------------------------------------------------------------------------+  |
|  |                     bin/bridge.mjs (Zero-Dep ESM)                      |  |
|  |                                                                        |  |
|  |  AGY  ──▶ Codex:  review [--staged|--branch]   (codex exec --sandbox   |  |
|  |                   adversarial [--target]        read-only --ephemeral) |  |
|  |                                                                        |  |
|  |  Codex ──▶ AGY:   ask-agy "<prompt>" [--files] (agy -p --mode plan     |  |
|  |                                                 --model gemini-4-neon) |  |
|  |                                                                        |  |
|  |  Safety Guards: CLI flag probing · 180s timeout · 24K output cap       |  |
|  +-----------------------------------+------------------------------------+  |
|                                      | atomic JSON status                    |
|                                      v                                       |
|                      /tmp/agy-bridge-status.json                             |
|                                      | read by StatusLine                    |
|                                      v                                       |
|                      agy-hub-pro (Live Audit HUD)                            |
+------------------------------------------------------------------------------+
```

---

## 10-Second Quickstart

### Option A: Local Clone & Install

```bash
git clone https://github.com/bangbangda/agy-codex-bridge.git
cd agy-codex-bridge
./install.sh
```

### Option B: Remote One-Liner (`curl | bash`)

```bash
curl -fsSL https://raw.githubusercontent.com/bangbangda/agy-codex-bridge/main/install.sh | bash
```

What `./install.sh` does safely:
1. Creates global symlink `~/.local/bin/agy-codex-bridge` -> `bin/bridge.mjs`.
2. Auto-detects whether `agy` and/or `codex` are installed (works even if only one CLI is present; use `--all` to install both templates).
3. Installs the native AGY `codex` plugin into `~/.gemini/config/plugins/codex/` (registering explicit `/codex:review`, `/codex:adversarial`, `/codex:doctor` slash commands + the `codex-auditor` read-only subagent) and the Codex skill into `~/.codex/skills/agy-architect/SKILL.md` (respecting `$CODEX_HOME`), automatically creating timestamped `*.bak.YYYYMMDDHHMMSS` backups before overwriting any modified file.
4. Runs `agy-codex-bridge doctor` to verify readiness.

### Uninstall

```bash
./uninstall.sh
```

---

## Core CLI Commands (`bin/bridge.mjs`)

| Command | Direction | Description |
| :--- | :--- | :--- |
| `agy-codex-bridge doctor [--json]` | Local | Checks Node.js, `codex`, `agy`, auth states, Git status, `/tmp/agy-bridge-status.json`, and installed templates |
| `agy-codex-bridge review [--staged \| --branch <base>]` | `agy` → `codex` | Extracts Git diff and runs strict read-only structured code review via Codex |
| `agy-codex-bridge adversarial [--target <path>]` | `agy` → `codex` | Red-team audit targeting IDOR/auth bypass, injection, concurrency races, unhandled exceptions, and resource leaks |
| `agy-codex-bridge ask-agy "<prompt>" [--files <glob>]` | `codex` → `agy` | Packages matching source files and queries `agy -p` (prioritizing Gemini 4 Neon 1M context) |

### Common Options & Environment Variables

- `--cwd <dir>` — Override target working directory.
- `--model <id>` — Override target model (`codex` or `agy`).
- `--timeout <sec>` / `AGY_BRIDGE_TIMEOUT_SEC` — Hard timeout with `SIGTERM` → `SIGKILL` cleanup (default: `180`).
- `--max-output <chars>` / `AGY_BRIDGE_MAX_OUTPUT` — Context-safe output truncation ceiling (default: `24000`).
- `--dry-run` — Preview the exact probed CLI command without executing it.

---

## Explicit Slash Commands & Usage

### Inside Antigravity CLI (`agy`) — Explicit `/codex:*` Commands (Recommended)

With the native plugin installed at `~/.gemini/config/plugins/codex/`, invoke Codex deterministically via slash commands (just like `codex-plugin-cc` in Claude Code — zero prompt drift):

```text
/codex:review                   # Review all uncommitted changes (staged + unstaged + untracked)
/codex:review --staged          # Review staged changes before committing
/codex:review --branch main     # Review current branch diff against main
/codex:adversarial src/auth/    # Red-team security & edge-case audit on a path
/codex:doctor                   # Check local bridge & CLI readiness
```

Each command runs `agy-codex-bridge` in strict read-only mode and returns a structured Markdown report with severity tags (`[CRITICAL]`, `[HIGH]`, `[MEDIUM]`, `[LOW]`) and exact `file:line` references. Natural language requests also continue to work via the bundled `codex-auditor` read-only subagent.

### Inside OpenAI Codex CLI (`codex`) — Explicit `$agy-architect` Skill

With `~/.codex/skills/agy-architect/SKILL.md` installed, invoke Gemini 4's 1M context explicitly with `$agy-architect`:

- *"`$agy-architect` Map cross-module dependencies across `src/**/*.ts` and identify circular imports."*
- *"`$agy-architect` Audit state management and error handling consistency across all files in `web/src/components/`."*

---

## Loose-Coupled `agy-hub-pro` StatusLine Integration

During every run, `bin/bridge.mjs` atomically updates `/tmp/agy-bridge-status.json` (configurable via `AGY_BRIDGE_STATUS_FILE`):

```json
{
  "status": "done",
  "engine": "codex",
  "mode": "adversarial",
  "issueCount": 2,
  "updatedAt": "2026-11-26T05:15:00.000Z",
  "pid": 48120,
  "cwd": "/path/to/repo",
  "summary": "Adversarial audit completed (2 findings)"
}
```

- `status`: `"running"` | `"done"` | `"error"`
- `engine`: `"codex"` | `"agy"`
- `mode`: `"review"` | `"adversarial"` | `"ask-agy"`
- `issueCount`: Automatically parsed count of reported issues/findings.

`agy-hub-pro` (or any custom terminal HUD) can read this single file in <1ms without tight coupling.

---

## Security, Isolation & Compliance Boundaries

1. **Strict Read-Only Execution**:
   - Codex runs with `codex exec --sandbox read-only --ephemeral` (probed dynamically per installed CLI version).
   - Antigravity runs with `agy -p --mode plan --sandbox --disable-slash-commands`.
   - The `codex-auditor` subagent is explicitly restricted to read-only operations.
2. **100% Local Closed Loop**:
   - Reuses your existing local `agy` and `codex` CLI authentications directly via child-process stdio.
   - No external proxy servers, no OAuth token scraping/replay, and no third-party npm packages.
   - Status telemetry (`AGY_BRIDGE_STATUS_FILE`, default `/tmp/agy-bridge-status.json`) is written atomically with `0600` permissions and refuses to overwrite symlinks.
3. **Sensitive File & Diff Filtering**:
   - Both file context packaging and Git diff extraction automatically exclude `.env` / `.env.*` (while keeping safe templates like `.env.example`), private keys (`*.pem`, `*.key`, `*.p12`, `*.p8`, `*.pfx`, `*.jks`, `id_rsa`, `id_ed25519`), credential configs (`auth.json`, `credentials.*`, `secrets.*`, `.npmrc`, `.netrc`, `service-account*.json`), binary files, and `node_modules/`.
4. **Timeout, Context & Prompt-Injection Protection**:
   - Every invocation enforces a strict timeout (default `180s`), caps output length (default `24,000` chars), and explicitly instructs models to treat repository files and diffs strictly as untrusted data.
   - When auditing untrusted third-party repositories, inspect findings manually before applying changes and check for untrusted repo-level `.codex/config.toml` files.
5. **Provider Terms & Usage Compliance**:
   - **On-Demand vs. Automation**: Personal ChatGPT subscription logins (`Sign in with ChatGPT`) are best reserved for interactive, human-triggered local reviews. For CI/CD pipelines, scheduled jobs, or high-frequency autonomous loops, use pay-as-you-go `OPENAI_API_KEY` or enterprise Codex access tokens to stay within provider rate limits and usage policies.
   - **Cross-Vendor Data Flow**: Bidirectional collaboration sends local code snippets/diffs to both OpenAI (`codex`) and Google (`agy`). For confidential or corporate repositories, use enterprise/API accounts with appropriate data-retention and zero-training guarantees.

---

## License

[MIT](./LICENSE)
