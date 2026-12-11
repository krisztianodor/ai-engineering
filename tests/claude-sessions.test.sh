#!/usr/bin/env bash
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd -P)/claude-sessions.sh"
WORK_ACCOUNT_UUID="11111111-1111-1111-1111-111111111111"
PRIVATE_ACCOUNT_UUID="22222222-2222-2222-2222-222222222222"
WORK_SESSION_ID="aaaaaaaa-0000-0000-0000-000000000001"
PRIVATE_SESSION_ID="bbbbbbbb-0000-0000-0000-000000000002"

testRoot=$(mktemp -d)
trap 'rm -rf "$testRoot"' EXIT
fakeHome="$testRoot/home"
projectDirectory="$testRoot/project"
mkdir -p "$projectDirectory" "$testRoot/bin"

write_account() {
  local configDir="$1" accountUuid="$2"
  mkdir -p "$configDir"
  printf '{"oauthAccount":{"accountUuid":"%s"}}\n' "$accountUuid" > "$configDir/.claude.json"
}

write_transcript() {
  local transcriptPath="$1" sessionId="$2" accountUuid="$3" titleRecord="$4"
  local createdTimestamp="${5:-2026-01-01T00:00:00.000Z}"
  mkdir -p "$(dirname "$transcriptPath")"
  {
    printf '{"type":"user","cwd":"%s","sessionId":"%s","timestamp":"%s"}\n' "$projectDirectory" "$sessionId" "$createdTimestamp"
    printf '{"type":"session-owner","accountUuid":"%s","sessionId":"%s"}\n' "$accountUuid" "$sessionId"
    printf '%s\n' "$titleRecord"
  } > "$transcriptPath"
}

write_fake_claude() {
  cat > "$testRoot/bin/claude" <<'FAKE'
#!/usr/bin/env bash
echo "ARGS=$* CONFIG=$CLAUDE_CONFIG_DIR PWD=$(pwd -P)"
FAKE
  chmod +x "$testRoot/bin/claude"
}

assert_contains() {
  local output="$1" expected="$2"
  if [[ "$output" != *"$expected"* ]]; then
    echo "FAIL: expected output to contain: $expected" >&2
    echo "$output" >&2
    exit 1
  fi
}

assert_file_exists() {
  if [[ ! -e "$1" ]]; then
    echo "FAIL: expected file to exist: $1" >&2
    exit 1
  fi
}

assert_file_missing() {
  if [[ -e "$1" ]]; then
    echo "FAIL: expected file to be deleted: $1" >&2
    exit 1
  fi
}

assert_not_contains() {
  local output="$1" unexpected="$2"
  if [[ "$output" == *"$unexpected"* ]]; then
    echo "FAIL: expected output not to contain: $unexpected" >&2
    echo "$output" >&2
    exit 1
  fi
}

write_account "$fakeHome/.claude" "$WORK_ACCOUNT_UUID"
write_account "$fakeHome/.claude-private-1" "$PRIVATE_ACCOUNT_UUID"
write_transcript "$fakeHome/.claude/projects/-x/$WORK_SESSION_ID.jsonl" "$WORK_SESSION_ID" "$WORK_ACCOUNT_UUID" \
  '{"type":"custom-title","customTitle":"Céges munka"}'
write_transcript "$fakeHome/.claude-private-shared/projects/-x/$PRIVATE_SESSION_ID.jsonl" "$PRIVATE_SESSION_ID" "$PRIVATE_ACCOUNT_UUID" \
  '{"type":"ai-title","aiTitle":"Privát munka"}'
write_fake_claude

mkdir -p "$fakeHome/.claude/jobs/job1"
printf '{"state":"done","sessionId":"%s","detail":"első sor\\nmásodik   sor"}\n' "$WORK_SESSION_ID" > "$fakeHome/.claude/jobs/job1/state.json"

defaultListing=$(HOME="$fakeHome" "$SCRIPT" --list)
assert_contains "$defaultListing" "Céges munka"
assert_not_contains "$defaultListing" "Privát munka"
assert_not_contains "$defaultListing" "== private"

listing=$(HOME="$fakeHome" "$SCRIPT" --list all)
assert_contains "$listing" "== work =="
assert_contains "$listing" "== private 1 =="
assert_contains "$listing" "Céges munka"
assert_contains "$listing" "Privát munka"
assert_contains "$(grep 'Céges munka' <<<"$listing")" "✓"
assert_contains "$(grep 'Céges munka' <<<"$listing")" "első sor második sor"
assert_not_contains "$(grep 'Privát munka' <<<"$listing")" "✓"
assert_contains "$(grep 'Céges munka' <<<"$listing")" "aaaaaa "
assert_contains "$(grep 'Privát munka' <<<"$listing")" "bbbbbb "

filteredListing=$(HOME="$fakeHome" "$SCRIPT" --list all "Privát")
assert_contains "$filteredListing" "Privát munka"
assert_not_contains "$filteredListing" "Céges munka"

resumeOutput=$(printf 'BBBBBB\n' | HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" all 2>/dev/null)
resolvedProjectDirectory=$(cd "$projectDirectory" && pwd -P)
assert_contains "$resumeOutput" "ARGS=--resume $PRIVATE_SESSION_ID"
assert_contains "$resumeOutput" "CONFIG=$fakeHome/.claude-private-1"
assert_contains "$resumeOutput" "PWD=$resolvedProjectDirectory"

directOutput=$(HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" bbbbbb </dev/null 2>/dev/null)
assert_contains "$directOutput" "ARGS=--resume $PRIVATE_SESSION_ID"
assert_contains "$directOutput" "CONFIG=$fakeHome/.claude-private-1"

directWithAllOutput=$(HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" all BBBBBB </dev/null 2>/dev/null)
assert_contains "$directWithAllOutput" "ARGS=--resume $PRIVATE_SESSION_ID"

identifierListing=$(HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" --list all bbbbbb)
assert_not_contains "$identifierListing" "ARGS=--resume"
assert_contains "$identifierListing" "Privát munka"

if HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" abcdef0 </dev/null >/dev/null 2>&1; then
  echo "FAIL: an unknown identifier must not resume anything" >&2
  exit 1
fi

privateTranscript="$fakeHome/.claude-private-shared/projects/-x/$PRIVATE_SESSION_ID.jsonl"
printf 'dbbbbbb\nn\n' | HOME="$fakeHome" "$SCRIPT" all >/dev/null 2>&1
assert_file_exists "$privateTranscript"

printf 'dbbbbbb\ni\n' | HOME="$fakeHome" "$SCRIPT" all >/dev/null 2>&1
assert_file_missing "$privateTranscript"
assert_file_exists "$fakeHome/.claude/projects/-x/$WORK_SESSION_ID.jsonl"

secondWorkSessionId="dddddddd-0000-0000-0000-000000000003"
secondWorkTranscript="$fakeHome/.claude/projects/-x/$secondWorkSessionId.jsonl"
write_transcript "$secondWorkTranscript" "$secondWorkSessionId" "$WORK_ACCOUNT_UUID" \
  '{"type":"custom-title","customTitle":"Második céges"}'
write_transcript "$privateTranscript" "$PRIVATE_SESSION_ID" "$PRIVATE_ACCOUNT_UUID" \
  '{"type":"ai-title","aiTitle":"Privát munka"}'
workTranscript="$fakeHome/.claude/projects/-x/$WORK_SESSION_ID.jsonl"

idStartingWithDeleteLetterOutput=$(printf 'dddddd\n' | HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" all 2>/dev/null)
assert_contains "$idStartingWithDeleteLetterOutput" "ARGS=--resume $secondWorkSessionId"

printf 'daaaaaa, dddddd,bbbbbb,zzzzzz\ni\n' | HOME="$fakeHome" "$SCRIPT" all >/dev/null 2>&1
assert_file_missing "$workTranscript"
assert_file_missing "$secondWorkTranscript"
assert_file_missing "$privateTranscript"

olderSessionId="c1c1c1c1-0000-0000-0000-000000000004"
newerSessionId="c2c2c2c2-0000-0000-0000-000000000005"
olderTranscript="$fakeHome/.claude/projects/-x/$olderSessionId.jsonl"
newerTranscript="$fakeHome/.claude/projects/-x/$newerSessionId.jsonl"
write_transcript "$olderTranscript" "$olderSessionId" "$WORK_ACCOUNT_UUID" '{"type":"custom-title","customTitle":"Régebbi"}' "2020-01-01T00:00:00.123Z"
write_transcript "$newerTranscript" "$newerSessionId" "$WORK_ACCOUNT_UUID" '{"type":"custom-title","customTitle":"Frissebb"}' "2021-01-01T00:00:00.123Z"
touch -t 202201010000 "$olderTranscript"
touch -t 202001010000 "$newerTranscript"

afterDeletionOutput=$(printf 'dc1c1c1\ni\nc2c2c2\n' | HOME="$fakeHome" PATH="$testRoot/bin:$PATH" "$SCRIPT" 2>/dev/null)
assert_contains "$afterDeletionOutput" "ARGS=--resume $newerSessionId"
assert_file_missing "$olderTranscript"

echo "OK"
