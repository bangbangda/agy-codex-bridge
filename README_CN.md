# agy-codex-bridge

> **零外部依赖、100% 本地闭环的 Antigravity CLI (`agy`) ↔ OpenAI Codex CLI (`codex`) 双向跨模型协作与只读代码审计桥接引擎。**

[English](./README.md) | [简体中文](./README_CN.md)

---

## 核心价值

两大顶尖终端编码 Agent 各有所长，天然互补：

- **Antigravity CLI (`agy` / Gemini 4)**：拥有 **1M 超长上下文窗口**，擅长大型仓库全局架构梳理、跨模块依赖追踪与 UI/多文件一致性分析。
- **OpenAI Codex CLI (`codex`)**：在严格 **只读沙盒 (`read-only`)** 中进行独立代码审查与红队对抗式安全/边界挑刺，视角客观、信噪比极高。

`agy-codex-bridge` 基于 **原生 Node.js ESM (`.mjs`) + 声明式 Markdown Agent/Skill 规范**构建，**零 `node_modules` 依赖**，拉取即用，并与 [`agy-hub-pro`](https://github.com/hossy-dev/agy-hub-pro) 状态栏通过标准 JSON 状态文件松耦合联动。

---

## 双模型交叉协作架构

```text
+------------------------------------------------------------------------------+
|                            100% 本地开发机闭环                                |
|                                                                              |
|  +---------------------------+                +---------------------------+  |
|  |   Antigravity CLI (agy)   |                |   OpenAI Codex CLI        |  |
|  |   Gemini 4 · 1M 上下文    |                |   独立只读沙盒审查         |  |
|  +-------------+-------------+                +-------------+-------------+  |
|                |                                            |                |
|   原生 AGY 插件:| ~/.gemini/config/plugins/codex/            | ~/.codex/skills|
|   /codex:*     |   review · adversarial · doctor            |   agy-architect|
|                v                                            v                |
|  +------------------------------------------------------------------------+  |
|  |                   bin/bridge.mjs（零依赖 ESM 调度引擎）                  |  |
|  |                                                                        |  |
|  |  AGY  ──▶ Codex:  review [--staged|--branch]   (codex exec --sandbox   |  |
|  |                   adversarial [--target]        read-only --ephemeral) |  |
|  |                                                                        |  |
|  |  Codex ──▶ AGY:   ask-agy "<prompt>" [--files] (agy -p --mode plan     |  |
|  |                                                 --model gemini-4-neon) |  |
|  |                                                                        |  |
|  |  安全护栏: 动态参数探测 · 180 秒超时强杀 · 24K 输出截断保护              |  |
|  +-----------------------------------+------------------------------------+  |
|                                      | 原子写入实时状态                       |
|                                      v                                       |
|                      /tmp/agy-bridge-status.json                             |
|                                      | 状态栏毫秒级读取                       |
|                                      v                                       |
|                      agy-hub-pro（实时审计状态展示）                          |
+------------------------------------------------------------------------------+
```

---

## 10 秒极速安装

### 方式一：本地克隆安装

```bash
git clone https://github.com/bangbangda/agy-codex-bridge.git
cd agy-codex-bridge
./install.sh
```

### 方式二：远程一键安装（`curl | bash`）

```bash
curl -fsSL https://raw.githubusercontent.com/bangbangda/agy-codex-bridge/main/install.sh | bash
```

安装脚本会自动完成：
1. 在 `~/.local/bin/agy-codex-bridge` 创建全局命令软链接，指向 `bin/bridge.mjs`。
2. 自动探测本机已安装的 `agy` 和/或 `codex`（仅安装其中一个也能智能适配；传入 `--all` 可强制同时安装两端模板）。
3. 安全安装原生 AGY 插件 `~/.gemini/config/plugins/codex/`（注册 `/codex:review`、`/codex:adversarial`、`/codex:doctor` 显式斜杠命令与 `codex-auditor` 只读子代理）及 Codex 技能 `~/.codex/skills/agy-architect/SKILL.md`（支持 `$CODEX_HOME`；覆盖不同内容的已有文件前自动创建带时间戳的 `*.bak.YYYYMMDDHHMMSS` 备份）。
4. 自动执行 `agy-codex-bridge doctor` 输出环境就绪报告。

### 一键卸载

```bash
./uninstall.sh
```

---

## 核心子命令 (`bin/bridge.mjs`)

| 子命令 | 协作方向 | 功能说明 |
| :--- | :--- | :--- |
| `agy-codex-bridge doctor [--json]` | 本机体检 | 一键检测 Node.js 版本、`codex` / `agy` 二进制与登录态、Git 仓库、状态文件与双端集成就绪度 |
| `agy-codex-bridge review [--staged \| --branch <base>]` | `agy` → `codex` | 提取 Git diff（无变更时优雅提示），调用本地 Codex 只读审查并输出分级 Markdown 报告 |
| `agy-codex-bridge adversarial [--target <path>]` | `agy` → `codex` | 红队对抗式深度审计：专攻鉴权绕过/IDOR、注入漏洞、并发竞态、未捕获异常与资源泄漏 |
| `agy-codex-bridge ask-agy "<prompt>" [--files <glob>]` | `codex` → `agy` | 打包匹配文件上下文，调用 `agy -p`（优先路由 Gemini 4 Neon）进行 1M 超长上下文全局分析 |

### 常用参数与环境变量

- `--cwd <dir>`：指定目标工作目录。
- `--model <id>`：手动覆盖 Codex 或 AGY 使用的模型。
- `--timeout <sec>` / `AGY_BRIDGE_TIMEOUT_SEC`：执行超时秒数（默认 `180` 秒，超时先 `SIGTERM` 后 `SIGKILL`）。
- `--max-output <chars>` / `AGY_BRIDGE_MAX_OUTPUT`：最大输出字符截断上限（默认 `24000`），防止撑爆调用方上下文。
- `--dry-run`：仅打印探测后的最终无头命令，不实际执行。

---

## 显式斜杠命令与日常用法

### 在 `agy` 中使用显式 `/codex:*` 命令（推荐，零偏差）

安装原生插件 `~/.gemini/config/plugins/codex/` 后，在 `agy` 中像 Claude Code 的 `codex-plugin-cc` 一样直接输入命名空间斜杠命令（支持 `/` 自动补全）：

```text
/codex:review                   # 审查当前全部未提交改动（暂存 + 未暂存 + 未跟踪）
/codex:review --staged          # 提交前只读审查暂存区改动
/codex:review --branch main     # 审查当前分支相对 main 的全部 Diff
/codex:adversarial src/auth/    # 对指定目录/文件做红队对抗式安全审计
/codex:doctor                   # 体检本地桥接环境与双端就绪状态
```

命令会确定性地调用 `agy-codex-bridge`，在只读沙盒中返回带严重级别标签（`[CRITICAL]` / `[HIGH]` / `[MEDIUM]` / `[LOW]`）和精确 `file:line` 行号的结构化报告，确认后再由主会话修复；同时插件内置的 `codex-auditor` 子代理也兼容自然语言触发。

### 在 `codex` 中使用显式 `$agy-architect` 技能

安装 `~/.codex/skills/agy-architect/SKILL.md` 后，在 `codex` 中直接用 `$agy-architect` 显式调用 Gemini 4 的 1M 上下文：

- *“`$agy-architect` 梳理整个 `src/**/*.ts` 的跨模块依赖图，找出潜在循环依赖并给出解耦方案。”*
- *“`$agy-architect` 一次性分析 `web/src/components/**/*.tsx` 的状态流和错误处理一致性。”*

---

## 与 `agy-hub-pro` 状态栏松耦合联动

每次执行审计或跨模型分析时，`bin/bridge.mjs` 会原子写入 `/tmp/agy-bridge-status.json`（可通过 `AGY_BRIDGE_STATUS_FILE` 覆盖）：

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

- `status`：`"running"` | `"done"` | `"error"`
- `engine`：`"codex"` | `"agy"`
- `mode`：`"review"` | `"adversarial"` | `"ask-agy"`
- `issueCount`：从报告中自动解析的问题总数。

`agy-hub-pro` 状态栏可直接读取该文件并毫秒级展示当前实时审计状态（如 `Audit: codex running...` 或 `Audit: 2 issues`），无需任何进程间强耦合。

---

## 安全边界与合规说明

1. **严格只读隔离**：
   - 调用 Codex 时自动探测并启用 `codex exec --sandbox read-only --ephemeral`，禁止文件写入且不污染本地历史会话。
   - 调用 Antigravity 时自动启用 `agy -p --mode plan --sandbox --disable-slash-commands`。
   - `codex-auditor` 子代理模板明确限制仅允许只读操作。
2. **100% 本地闭环**：
   - 直接调用本机官方 `agy` 与 `codex` CLI，通过本地子进程 stdio 通信，不窃取/重放 OAuth Token，不经任何第三方中转或云端代理。
   - 状态文件（`AGY_BRIDGE_STATUS_FILE`，默认 `/tmp/agy-bridge-status.json`）采用 `0600` 权限原子写入，并拒绝覆盖软链接目标。
3. **敏感文件与 Git Diff 自动过滤**：
   - 文件上下文打包与 Git Diff 提取均自动剔除 `.env` / `.env.*`（保留 `.env.example` 等安全模板）、私钥与证书（`*.pem`、`*.key`、`*.p12`、`*.p8`、`*.pfx`、`*.jks`、`id_rsa`、`id_ed25519`）、凭据文件（`auth.json`、`credentials.*`、`secrets.*`、`.npmrc`、`.netrc`、`service-account*.json`）、二进制文件与 `node_modules/`。
4. **超时、上下文与提示词注入防护**：
   - 默认 180 秒强制超时保护与 24,000 字符安全截断，并在系统提示中强制将仓库代码、Diff 与注释视为不可信数据。
   - 审阅外部不可信仓库时，请先人工核对报告再应用修改，并注意检查仓库内是否携带不可信的 `.codex/config.toml` 配置。
5. **服务条款与合规建议**：
   - **按需使用 vs 自动化**：个人 ChatGPT 订阅登录（`Sign in with ChatGPT`）建议仅用于本机人工按需触发的审查，避免接入无人值守死循环、定时任务或 CI 批量跑库；如需高频自动化或 CI/CD 集成，请改用按量计费的 `OPENAI_API_KEY` 或企业 Codex Access Token。
   - **跨厂商数据流**：双向协作会分别将代码片段/Diff 发送至 OpenAI（`codex`）与 Google（`agy`）。处理公司涉密或受合规约束的仓库时，请使用具备相应数据留存与禁训练保障的企业版或 API 账号。

---

## License

[MIT](./LICENSE)
