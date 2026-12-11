#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CLAUDE_PRIVATE_SHARED_DIR="${CLAUDE_PRIVATE_SHARED_DIR:-$HOME/.claude-private-shared}"
PRIVATE_DISABLED_MARKER="$ROOT/.local/private-disabled"
MODE="install"
CLIENT=""
LINKED_COUNT=0

usage() {
  echo "Usage: bash install.sh [all|--dry-run|--check|--uninstall|--enable-private|--disable-private] [--client codex|claude|all]" >&2
  echo "  --client picks the agent (asked in a terminal for install and --dry-run; all otherwise, and --uninstall removes everything)" >&2
  exit 2
}

parse_arguments() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      all) MODE="install" ;;
      install|--dry-run|--check|--uninstall|--enable-private|--disable-private) MODE="$1" ;;
      --client)
        shift
        CLIENT="${1:-}"
        case "$CLIENT" in
          codex|claude|all) ;;
          *) usage ;;
        esac
        ;;
      *) usage ;;
    esac
    shift
  done
}

parse_arguments "$@"

choose_client() {
  echo "Link for:"
  echo "  1) Claude Code"
  echo "  2) Codex"
  echo "  3) both"
  local answer
  read -r -p "Choice [1/2/3]: " answer
  case "$answer" in
    1) CLIENT="claude" ;;
    2) CLIENT="codex" ;;
    3) CLIENT="all" ;;
    *) usage ;;
  esac
}

is_client_choice_needed() {
  [[ -t 0 ]] && [[ "$MODE" == "install" || "$MODE" == "--dry-run" ]]
}

resolve_client() {
  if [[ -n "$CLIENT" ]]; then
    return
  fi

  if is_client_choice_needed; then
    choose_client
  else
    CLIENT="all"
  fi
}

is_client_selected() {
  [[ "$CLIENT" == "all" || "$CLIENT" == "$1" ]]
}

link_item() {
  local source="$1" target="$2"
  case "$MODE" in
    --dry-run)
      if [[ -e "$target" || -L "$target" ]]; then
        if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
          echo "ALREADY $target"
        else
          echo "CONFLICT (skip) $target"
        fi
      else
        echo "WOULD LINK $target -> $source"
      fi
      ;;
    --check)
      if [[ -L "$target" && "$(readlink "$target")" == "$source" && -e "$target" ]]; then
        echo "OK $target"
      elif [[ -e "$target" || -L "$target" ]]; then
        echo "CONFLICT/DIFFERENT $target"
      else
        echo "MISSING $target"
      fi
      ;;
    --uninstall)
      if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
        rm -- "$target"
        echo "REMOVED $target"
      else
        echo "SKIP $target (not a link managed by this starter)"
      fi
      ;;
    install)
      if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
        echo "ALREADY $target"
      elif [[ -e "$target" || -L "$target" ]]; then
        echo "CONFLICT (skip) $target; inspect and merge manually"
      else
        mkdir -p -- "$(dirname "$target")"
        ln -s -- "$source" "$target"
        LINKED_COUNT=$((LINKED_COUNT + 1))
        echo "LINKED $target -> $source"
      fi
      ;;
  esac
}

remove_empty_regular_file() {
  local target="$1"
  if [[ "$MODE" == "install" && -f "$target" && ! -L "$target" && ! -s "$target" ]]; then
    rm -- "$target"
    echo "REMOVED empty placeholder $target"
  fi
}

link_skills_into() {
  local skillsDir="$1"
  for skill in "$ROOT"/skills/*; do
    [[ -f "$skill/SKILL.md" ]] || continue
    link_item "$skill" "$skillsDir/$(basename "$skill")"
  done
}

link_codex() {
  link_item "$ROOT/rules/global.md" "$CODEX_DIR/AGENTS.md"
  link_skills_into "$HOME/.agents/skills"
}

link_claude() {
  link_item "$ROOT/rules/global.md" "$CLAUDE_DIR/CLAUDE.md"
  link_skills_into "$CLAUDE_DIR/skills"
}

link_selected_clients() {
  if is_client_selected codex; then
    link_codex
  fi

  if is_client_selected claude; then
    link_claude
  fi
}

link_private_shared() {
  [[ -d "$CLAUDE_PRIVATE_SHARED_DIR" ]] || return 0
  remove_empty_regular_file "$CLAUDE_PRIVATE_SHARED_DIR/CLAUDE.md"
  link_item "$ROOT/rules/global.md" "$CLAUDE_PRIVATE_SHARED_DIR/CLAUDE.md"
  link_skills_into "$CLAUDE_PRIVATE_SHARED_DIR/skills"
}

is_private_enabled() {
  [[ ! -e "$PRIVATE_DISABLED_MARKER" ]]
}

link_private_shared_if_enabled() {
  if is_private_enabled; then
    link_private_shared
  else
    echo "SKIPPED private shared profile (disabled; run: bash install.sh --enable-private)"
  fi
}

run_change() {
  if [[ "$MODE" == "--dry-run" ]]; then
    echo "WOULD RUN $*"
  else
    echo "RUN $*"
    "$@"
  fi
}

is_dax_link() {
  [[ -L "$1" && "$(readlink "$1")" == */dax/dist/skills/* ]]
}

remove_dax_skill_links() {
  local skillsDir="$1" entry

  for entry in "$skillsDir"/*; do
    if is_dax_link "$entry"; then
      run_change rm -- "$entry"
    fi
  done
}

remove_dax_plugin() {
  local reference marketplace

  command -v claude > /dev/null || return 0

  while IFS= read -r reference; do
    run_change claude plugin uninstall "$reference"
  done < <(claude plugin list 2> /dev/null | grep -Eo 'dax@[A-Za-z0-9._-]+' | sort -u || true)

  for marketplace in dax-local dax-pinned; do
    if claude plugin marketplace list 2> /dev/null | grep -q "$marketplace"; then
      run_change claude plugin marketplace remove "$marketplace"
    fi
  done
}

remove_dax_installs() {
  if [[ "$MODE" != "install" && "$MODE" != "--dry-run" ]]; then
    return
  fi

  if is_client_selected claude; then
    remove_dax_plugin
    remove_dax_skill_links "$CLAUDE_DIR/skills"
  fi

  if is_client_selected codex; then
    remove_dax_skill_links "$HOME/.agents/skills"
  fi
}

resolve_client

case "$MODE" in
  --disable-private)
    mkdir -p -- "$(dirname "$PRIVATE_DISABLED_MARKER")"
    touch -- "$PRIVATE_DISABLED_MARKER"
    MODE="--uninstall"
    link_private_shared
    ;;
  --enable-private)
    rm -f -- "$PRIVATE_DISABLED_MARKER"
    MODE="install"
    link_private_shared
    ;;
  --uninstall)
    link_selected_clients
    if is_client_selected claude; then
      link_private_shared
    fi
    ;;
  *)
    remove_dax_installs
    link_selected_clients
    if is_client_selected claude; then
      link_private_shared_if_enabled
    fi
    ;;
esac

print_reload_hint() {
  if [[ "$MODE" != "install" || "$LINKED_COUNT" -eq 0 ]]; then
    return
  fi

  if is_client_selected claude; then
    echo "INFO running Claude Code sessions: run /reload-skills there to pick up the linked skills."
  fi
}

print_reload_hint
