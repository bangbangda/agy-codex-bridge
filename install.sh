#!/usr/bin/env bash
# agy-codex-bridge — One-click lossless installer (local & curl | bash)
set -euo pipefail

APP_NAME="agy-codex-bridge"
DEFAULT_REPO="${AGY_BRIDGE_REPO:-https://github.com/bangbangda/agy-codex-bridge}"
DEFAULT_REF="${AGY_BRIDGE_REF:-main}"
INSTALL_HOME="${AGY_BRIDGE_HOME:-$HOME/.agy-codex-bridge}"
BIN_DIR="${AGY_BRIDGE_BIN_DIR:-$HOME/.local/bin}"
BIN_LINK="${BIN_DIR}/${APP_NAME}"

AGY_PLUGIN_DIR="$HOME/.gemini/config/plugins/codex"
CODEX_HOME_DIR="${CODEX_HOME:-$HOME/.codex}"
CODEX_SKILLS_DIR="${CODEX_HOME_DIR}/skills/agy-architect"

DRY_RUN=0
FORCE_ALL=0
COPY_MODE=0
SKIP_DOCTOR=0
PROJECT_DIR=""

TIMESTAMP="$(date +%Y%m%d%H%M%S)"

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_GREEN='\033[0;32m'
  C_YELLOW='\033[0;33m'
  C_RED='\033[0;31m'
  C_CYAN='\033[0;36m'
  C_DIM='\033[2m'
else
  C_RESET='' C_BOLD='' C_GREEN='' C_YELLOW='' C_RED='' C_CYAN='' C_DIM=''
fi

info()  { printf "%b[info]%b %s\n" "$C_CYAN" "$C_RESET" "$*"; }
ok()    { printf "%b[ok]%b   %s\n" "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf "%b[warn]%b %s\n" "$C_YELLOW" "$C_RESET" "$*"; }
error() { printf "%b[err]%b  %s\n" "$C_RED" "$C_RESET" "$*" >&2; }

usage() {
  cat <<EOF
${APP_NAME} installer

Usage:
  ./install.sh [options]
  curl -fsSL <raw-url>/install.sh | bash -s -- [options]

Options:
  --all              Install both AGY plugin (/codex:*) and Codex skill ($agy-architect)
  --copy             Copy project files into ${INSTALL_HOME} instead of symlinking local repo
  --project <dir>    Also install AGY plugin into <dir>/.agents/plugins/codex/
  --skip-doctor      Skip running \`doctor\` after installation
  --dry-run          Print planned operations without modifying any files
  -h, --help         Show this help

Environment Overrides:
  AGY_BRIDGE_HOME    Target home for remote/copy installs (default: ~/.agy-codex-bridge)
  AGY_BRIDGE_BIN_DIR Symlink directory for CLI entrypoint (default: ~/.local/bin)
  AGY_BRIDGE_REPO    Git repository URL for remote installs
  AGY_BRIDGE_REF     Branch or tag for remote installs (default: main)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)         FORCE_ALL=1; shift ;;
    --copy)        COPY_MODE=1; shift ;;
    --skip-doctor) SKIP_DOCTOR=1; shift ;;
    --dry-run)     DRY_RUN=1; shift ;;
    --project)
      [[ $# -ge 2 ]] || { error "--project requires a directory argument"; exit 1; }
      PROJECT_DIR="$2"; shift 2 ;;
    -h|--help)     usage; exit 0 ;;
    *)             error "Unknown option: $1"; usage; exit 1 ;;
  esac
done

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf "%b[dry-run]%b %s\n" "$C_DIM" "$C_RESET" "$*"
  else
    "$@"
  fi
}

find_cli() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    command -v "$name"
    return 0
  fi
  local candidate
  for candidate in "$HOME/.local/bin/$name" "/opt/homebrew/bin/$name" "/usr/local/bin/$name"; do
    if [[ -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

backup_and_copy() {
  local src="$1"
  local dst="$2"
  local dst_dir
  dst_dir="$(dirname "$dst")"

  run_cmd mkdir -p "$dst_dir"

  if [[ -f "$dst" ]]; then
    if cmp -s "$src" "$dst" 2>/dev/null; then
      ok "Already up to date: $dst"
      return 0
    fi
    local bak="${dst}.bak.${TIMESTAMP}"
    warn "Existing file differs; backing up to ${bak}"
    run_cmd cp -p "$dst" "$bak"
  fi

  run_cmd cp "$src" "$dst"
  ok "Installed: $dst"
}

install_agy_plugin() {
  local src_root="$1"
  local dst_root="$2"
  local rel
  local plugin_files=(
    "plugin.json"
    "assets/logo.svg"
    "agents/codex-auditor.md"
    "skills/review/SKILL.md"
    "skills/adversarial/SKILL.md"
    "skills/doctor/SKILL.md"
  )
  for rel in "${plugin_files[@]}"; do
    backup_and_copy "${src_root}/${rel}" "${dst_root}/${rel}"
  done
}

resolve_source_dir() {
  local script_path="${BASH_SOURCE[0]:-}"
  if [[ -n "$script_path" && -f "$script_path" ]]; then
    local script_dir
    script_dir="$(cd "$(dirname "$script_path")" && pwd)"
    if [[ -f "${script_dir}/bin/bridge.mjs" ]]; then
      printf '%s\n' "$script_dir"
      return 0
    fi
  fi
  return 1
}

fetch_remote_repo() {
  info "Remote mode detected — installing ${APP_NAME} into ${INSTALL_HOME}"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf "%b[dry-run]%b Would clone/update %s (%s) -> %s\n" "$C_DIM" "$C_RESET" "$DEFAULT_REPO" "$DEFAULT_REF" "$INSTALL_HOME"
    printf '%s\n' "$INSTALL_HOME"
    return 0
  fi

  if command -v git >/dev/null 2>&1; then
    if [[ -d "${INSTALL_HOME}/.git" ]]; then
      info "Updating existing installation in ${INSTALL_HOME}..."
      git -C "$INSTALL_HOME" fetch --depth 1 origin "$DEFAULT_REF"
      git -C "$INSTALL_HOME" checkout -f FETCH_HEAD
    else
      if [[ -e "$INSTALL_HOME" ]]; then
        mv "$INSTALL_HOME" "${INSTALL_HOME}.bak.${TIMESTAMP}"
        warn "Backed up existing ${INSTALL_HOME} to ${INSTALL_HOME}.bak.${TIMESTAMP}"
      fi
      git clone --depth 1 --branch "$DEFAULT_REF" "$DEFAULT_REPO" "$INSTALL_HOME"
    fi
  elif command -v curl >/dev/null 2>&1 && command -v tar >/dev/null 2>&1; then
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT
    local tar_url="${DEFAULT_REPO%.git}/archive/refs/heads/${DEFAULT_REF}.tar.gz"
    info "Downloading archive: ${tar_url}"
    curl -fsSL "$tar_url" | tar -xz -C "$tmp_dir"
    local extracted
    extracted="$(find "$tmp_dir" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
    [[ -n "$extracted" ]] || { error "Failed to extract remote archive"; exit 1; }
    mkdir -p "$INSTALL_HOME"
    cp -R "${extracted}/." "$INSTALL_HOME/"
  else
    error "Neither git nor curl+tar is available for remote installation."
    exit 1
  fi

  printf '%s\n' "$INSTALL_HOME"
}

main() {
  printf "\n%b%s Installer%b\n\n" "$C_BOLD$C_CYAN" "$APP_NAME" "$C_RESET"

  # 1. Check Node.js
  if ! command -v node >/dev/null 2>&1; then
    error "Node.js (>= 18) is required but was not found in PATH."
    exit 1
  fi
  local node_major
  node_major="$(node -p 'process.versions.node.split(".")[0]')"
  if [[ "$node_major" -lt 18 ]]; then
    error "Node.js >= 18 is required (found v$(node -v))."
    exit 1
  fi
  ok "Node.js $(node -v) detected"

  # 2. Resolve local or remote source
  local source_dir=""
  if source_dir="$(resolve_source_dir)"; then
    info "Using local repository: ${source_dir}"
    if [[ "$COPY_MODE" -eq 1 && "$source_dir" != "$INSTALL_HOME" ]]; then
      info "Copying files to ${INSTALL_HOME}..."
      run_cmd mkdir -p "$INSTALL_HOME"
      if [[ "$DRY_RUN" -eq 0 ]]; then
        cp -R "${source_dir}/bin" "${source_dir}/integrations" "${source_dir}/package.json" "${source_dir}/install.sh" "${source_dir}/uninstall.sh" "$INSTALL_HOME/"
      else
        printf "%b[dry-run]%b cp -R bin integrations package.json install.sh uninstall.sh -> %s/\n" "$C_DIM" "$C_RESET" "$INSTALL_HOME"
      fi
      source_dir="$INSTALL_HOME"
    fi
  else
    source_dir="$(fetch_remote_repo)"
  fi

  local bridge_bin="${source_dir}/bin/bridge.mjs"
  local agy_plugin_src="${source_dir}/integrations/agy/plugins/codex"
  local codex_skill_src="${source_dir}/integrations/codex/skills/agy-architect/SKILL.md"

  if [[ "$DRY_RUN" -eq 0 && ! -f "$bridge_bin" ]]; then
    error "Missing bridge engine at ${bridge_bin}"
    exit 1
  fi

  # 3. Ensure executable bits
  run_cmd chmod +x "$bridge_bin"
  [[ -f "${source_dir}/install.sh" ]] && run_cmd chmod +x "${source_dir}/install.sh"
  [[ -f "${source_dir}/uninstall.sh" ]] && run_cmd chmod +x "${source_dir}/uninstall.sh"

  # 4. Install global CLI symlink (~/.local/bin/agy-codex-bridge)
  run_cmd mkdir -p "$BIN_DIR"
  if [[ -e "$BIN_LINK" && ! -L "$BIN_LINK" ]]; then
    local bin_bak="${BIN_LINK}.bak.${TIMESTAMP}"
    warn "Non-symlink file exists at ${BIN_LINK}; backing up to ${bin_bak}"
    run_cmd mv "$BIN_LINK" "$bin_bak"
  fi
  run_cmd ln -sf "$bridge_bin" "$BIN_LINK"
  ok "CLI symlink ready: ${BIN_LINK} -> ${bridge_bin}"

  # 5. Auto-detect installed CLIs
  local has_agy=0
  local has_codex=0
  local agy_path="" codex_path=""

  if agy_path="$(find_cli agy)"; then
    has_agy=1
    ok "Detected Antigravity CLI: ${agy_path}"
  elif [[ -d "$HOME/.gemini" ]]; then
    has_agy=1
    info "Detected ~/.gemini directory (Antigravity config present)"
  else
    warn "Antigravity CLI (\`agy\`) not detected"
  fi

  if codex_path="$(find_cli codex)"; then
    has_codex=1
    ok "Detected Codex CLI: ${codex_path}"
  elif [[ -d "$CODEX_HOME_DIR" ]]; then
    has_codex=1
    info "Detected ${CODEX_HOME_DIR} directory (Codex config present)"
  else
    warn "Codex CLI (\`codex\`) not detected"
  fi

  # 6. Install declarative Plugin & Skill templates
  local installed_any_integration=0
  if [[ "$has_agy" -eq 1 || "$FORCE_ALL" -eq 1 ]]; then
    install_agy_plugin "$agy_plugin_src" "$AGY_PLUGIN_DIR"
    ok "AGY slash commands ready: /codex:review, /codex:adversarial, /codex:doctor"
    installed_any_integration=1
  else
    info "Skipping AGY plugin template (pass --all to force install)"
  fi

  if [[ "$has_codex" -eq 1 || "$FORCE_ALL" -eq 1 ]]; then
    backup_and_copy "$codex_skill_src" "${CODEX_SKILLS_DIR}/SKILL.md"
    installed_any_integration=1
  else
    info "Skipping Codex skill template (pass --all to force install)"
  fi

  if [[ -n "$PROJECT_DIR" ]]; then
    local project_plugin_dst="${PROJECT_DIR%/}/.agents/plugins/codex"
    install_agy_plugin "$agy_plugin_src" "$project_plugin_dst"
  fi

  if [[ "$installed_any_integration" -eq 0 ]]; then
    warn "Neither agy nor codex was detected. Re-run with --all after installing either CLI."
  fi

  # 7. PATH check
  case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
      warn "${BIN_DIR} is not currently in your PATH."
      printf "       Add this to your shell profile (~/.zshrc or ~/.bashrc):\n"
      printf "       %bexport PATH=\"%s:\$PATH\"%b\n" "$C_CYAN" "$BIN_DIR" "$C_RESET"
      ;;
  esac

  # 8. Post-install diagnostics
  if [[ "$SKIP_DOCTOR" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
    info "Running environment diagnostics..."
    node "$bridge_bin" doctor || true
  fi

  ok "Installation complete!"
}

main "$@"
