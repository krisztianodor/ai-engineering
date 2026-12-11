#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SHELL_RC_FILE="${CS_SHELL_RC_FILE:-$HOME/.zshrc}"
BLOCK_START="# >>> ai-engineering cs >>>"
BLOCK_END="# <<< ai-engineering cs <<<"
MODE="${1:-install}"

case "$MODE" in
  install|--remove) ;;
  *) echo "Usage: bash install-alias.sh [--remove]" >&2; exit 2 ;;
esac

has_block() {
  [[ -f "$SHELL_RC_FILE" ]] && grep -qF "$BLOCK_START" "$SHELL_RC_FILE"
}

remove_block() {
  local temporaryFile
  temporaryFile="$(mktemp)"
  awk -v start="$BLOCK_START" -v end="$BLOCK_END" '
    $0 == start { skipping = 1; next }
    $0 == end { skipping = 0; next }
    !skipping { print }
  ' "$SHELL_RC_FILE" > "$temporaryFile"
  cat -- "$temporaryFile" > "$SHELL_RC_FILE"
  rm -- "$temporaryFile"
}

append_block() {
  {
    echo ""
    echo "$BLOCK_START"
    echo "cs() {"
    echo "  bash \"$ROOT/install.sh\" \"\${@:-all}\""
    echo "}"
    echo "$BLOCK_END"
  } >> "$SHELL_RC_FILE"
}

if has_block; then
  remove_block
fi

if [[ "$MODE" == "--remove" ]]; then
  echo "REMOVED cs from $SHELL_RC_FILE"
  exit 0
fi

touch -- "$SHELL_RC_FILE"
append_block
echo "INSTALLED cs in $SHELL_RC_FILE (open a new terminal or run: source $SHELL_RC_FILE)"
