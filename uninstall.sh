#!/usr/bin/env bash
# agy-codex-bridge — Clean uninstaller
set -euo pipefail

APP_NAME="agy-codex-bridge"
INSTALL_HOME="${AGY_BRIDGE_HOME:-$HOME/.agy-codex-bridge}"
BIN_DIR="${AGY_BRIDGE_BIN_DIR:-$HOME/.local/bin}"
BIN_LINK="${BIN_DIR}/${APP_NAME}"
STATUS_FILE="${AGY_BRIDGE_STATUS_FILE:-/tmp/agy-bridge-status.json}"

AGY_PLUGIN_DIR="$HOME/.gemini/config/plugins/codex"
LEGACY_AGY_AGENT_FILE="$HOME/.gemini/agents/codex-auditor.md"
CODEX_HOME_DIR="${CODEX_HOME:-$HOME/.codex}"
CODEX_SKILL_DIR="${CODEX_HOME_DIR}/skills/agy-architect"

DRY_RUN=0
KEEP_REPO=0
PROJECT_DIR=""

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_GREEN='\033[0;32m'
  C_YELLOW='\033[0;33m'
  C_CYAN='\033[0;36m'
  C_DIM='\033[2m'
else
  C_RESET='' C_BOLD='' C_GREEN='' C_YELLOW='' C_CYAN='' C_DIM=''
fi

info() { printf "%b[info]%b %s\n" "$C_CYAN" "$C_RESET" "$*"; }
ok()   { printf "%b[ok]%b   %s\n" "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf "%b[warn]%b %s\n" "$C_YELLOW" "$C_RESET" "$*"; }

usage() {
  cat <<EOF
${APP_NAME} uninstaller

Usage:
  ./uninstall.sh [options]

Options:
  --keep-repo        Keep ${INSTALL_HOME} directory if present
  --project <dir>    Also remove <dir>/.agents/plugins/codex (and legacy agent if present)
  --dry-run          Print planned removals without deleting anything
  -h, --help         Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --keep-repo) KEEP_REPO=1; shift ;;
    --dry-run)   DRY_RUN=1; shift ;;
    --project)
      [[ $# -ge 2 ]] || { echo "--project requires a directory argument" >&2; exit 1; }
      PROJECT_DIR="$2"; shift 2 ;;
    -h|--help)   usage; exit 0 ;;
    *)           echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

remove_path() {
  local target="$1"
  local label="$2"
  if [[ -L "$target" || -e "$target" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf "%b[dry-run]%b rm -rf %s (%s)\n" "$C_DIM" "$C_RESET" "$target" "$label"
    else
      rm -rf "$target"
      ok "Removed ${label}: ${target}"
    fi
  else
    info "Not present (${label}): ${target}"
  fi
}

main() {
  printf "\n%b%s Uninstaller%b\n\n" "$C_BOLD$C_CYAN" "$APP_NAME" "$C_RESET"

  # 1. Remove CLI symlink
  if [[ -L "$BIN_LINK" ]]; then
    remove_path "$BIN_LINK" "CLI symlink"
  elif [[ -e "$BIN_LINK" ]]; then
    warn "Skipping non-symlink file at ${BIN_LINK} (remove manually if desired)"
  else
    info "Not present (CLI symlink): ${BIN_LINK}"
  fi

  # 2. Remove AGY plugin (and legacy subagent path if present)
  remove_path "$AGY_PLUGIN_DIR" "AGY plugin"
  if [[ -e "$LEGACY_AGY_AGENT_FILE" || -L "$LEGACY_AGY_AGENT_FILE" ]]; then
    remove_path "$LEGACY_AGY_AGENT_FILE" "legacy AGY subagent"
  fi

  # 3. Remove optional project-scoped AGY plugin
  if [[ -n "$PROJECT_DIR" ]]; then
    remove_path "${PROJECT_DIR%/}/.agents/plugins/codex" "project AGY plugin"
    if [[ -e "${PROJECT_DIR%/}/.gemini/agents/codex-auditor.md" ]]; then
      remove_path "${PROJECT_DIR%/}/.gemini/agents/codex-auditor.md" "legacy project AGY subagent"
    fi
  fi

  # 4. Remove Codex skill directory
  remove_path "$CODEX_SKILL_DIR" "Codex skill"

  # 5. Remove status bridge file
  remove_path "$STATUS_FILE" "status bridge file"

  # 6. Remove remote/copied install dir (~/.agy-codex-bridge) unless --keep-repo
  if [[ "$KEEP_REPO" -eq 0 && -d "$INSTALL_HOME" ]]; then
    local cwd_real home_real
    cwd_real="$(pwd -P)"
    home_real="$(cd "$INSTALL_HOME" && pwd -P)"
    if [[ "$cwd_real" == "$home_real" ]]; then
      warn "Currently inside ${INSTALL_HOME}; skip deleting active directory (remove manually after leaving)."
    else
      remove_path "$INSTALL_HOME" "managed install directory"
    fi
  fi

  ok "Uninstall complete! Existing *.bak.* backup files (if any) were preserved."
}

main "$@"
