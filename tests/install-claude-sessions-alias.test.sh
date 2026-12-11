#!/usr/bin/env bash
set -euo pipefail

INSTALLER="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd -P)/install-claude-sessions-alias.sh"

testRoot=$(mktemp -d)
trap 'rm -rf "$testRoot"' EXIT
shellRcFile="$testRoot/zshrc"

assert_equals() {
  local actual="$1" expected="$2" description="$3"
  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: $description (expected '$expected', got '$actual')" >&2
    exit 1
  fi
}

count_alias_lines() {
  grep -c "^alias cs='.*claude-sessions\.sh all'$" "$shellRcFile" || true
}

printf 'export KEEP_ME=1\n' > "$shellRcFile"

CLAUDE_SESSIONS_RC_FILE="$shellRcFile" "$INSTALLER" >/dev/null
CLAUDE_SESSIONS_RC_FILE="$shellRcFile" "$INSTALLER" >/dev/null
assert_equals "$(count_alias_lines)" "1" "alias is added exactly once after two installs"
assert_equals "$(grep -c 'KEEP_ME' "$shellRcFile")" "1" "unrelated lines are kept"

CLAUDE_SESSIONS_RC_FILE="$shellRcFile" "$INSTALLER" --uninstall >/dev/null
assert_equals "$(count_alias_lines)" "0" "alias is removed"
assert_equals "$(grep -c 'KEEP_ME' "$shellRcFile")" "1" "unrelated lines survive uninstall"

printf "alias cs='something-else'\n" >> "$shellRcFile"
if CLAUDE_SESSIONS_RC_FILE="$shellRcFile" "$INSTALLER" >/dev/null 2>&1; then
  echo "FAIL: installer must refuse to overwrite a foreign cs alias" >&2
  exit 1
fi
assert_equals "$(grep -c "something-else" "$shellRcFile")" "1" "foreign alias is untouched"

echo "OK"
