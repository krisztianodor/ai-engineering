#!/usr/bin/env bash
set -euo pipefail

ALIAS_NAME="cs"
SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SESSIONS_SCRIPT="$SCRIPT_DIRECTORY/claude-sessions.sh"
SHELL_RC_FILE="${CLAUDE_SESSIONS_RC_FILE:-${ZDOTDIR:-$HOME}/.zshrc}"
OWN_ALIAS_PATTERN="^alias $ALIAS_NAME='.*claude-sessions\\.sh all'\$"
ANY_ALIAS_PATTERN="^alias $ALIAS_NAME="
MODE="${1:-install}"

fail() {
  echo "$1" >&2
  exit 1
}

has_line_matching() {
  local pattern="$1"
  grep -q -- "$pattern" "$SHELL_RC_FILE"
}

remove_own_alias() {
  local remainingLines
  remainingLines=$(grep -v -- "$OWN_ALIAS_PATTERN" "$SHELL_RC_FILE" || true)
  if [[ -z "$remainingLines" ]]; then
    : > "$SHELL_RC_FILE"
    return
  fi
  printf '%s\n' "$remainingLines" > "$SHELL_RC_FILE"
}

refuse_foreign_alias() {
  if has_line_matching "$OWN_ALIAS_PATTERN"; then
    return
  fi
  if has_line_matching "$ANY_ALIAS_PATTERN"; then
    fail "A(z) $SHELL_RC_FILE már tartalmaz egy másik '$ALIAS_NAME' aliast, nem írom felül."
  fi
}

install_alias() {
  if [[ "$SESSIONS_SCRIPT" == *"'"* ]]; then
    fail "A script útvonala aposztrófot tartalmaz, ezt nem tudom aliasba írni: $SESSIONS_SCRIPT"
  fi
  touch "$SHELL_RC_FILE"
  refuse_foreign_alias
  remove_own_alias
  printf "alias %s='%s all'\n" "$ALIAS_NAME" "$SESSIONS_SCRIPT" >> "$SHELL_RC_FILE"
  echo "Beállítva: $ALIAS_NAME -> $SESSIONS_SCRIPT all  ($SHELL_RC_FILE)"
  echo "Új terminálban azonnal működik, a mostaniban: source $SHELL_RC_FILE"
}

uninstall_alias() {
  if [[ ! -f "$SHELL_RC_FILE" ]]; then
    echo "Nincs mit eltávolítani: $SHELL_RC_FILE nem létezik."
    return
  fi
  remove_own_alias
  echo "Eltávolítva: $ALIAS_NAME alias ($SHELL_RC_FILE)"
}

case "$MODE" in
  install) install_alias ;;
  --uninstall) uninstall_alias ;;
  *) fail "Usage: install-claude-sessions-alias.sh [--uninstall]" ;;
esac
