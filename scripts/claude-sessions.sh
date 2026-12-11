#!/usr/bin/env bash
set -euo pipefail

WORK_CONFIG_DIR="${CLAUDE_WORK_CONFIG_DIR:-$HOME/.claude}"
PRIVATE_SHARED_DIR="${CLAUDE_PRIVATE_SHARED_DIR:-$HOME/.claude-private-shared}"
FIELD_SEPARATOR=$'\037'
UNNAMED_SESSION_TITLE="(névtelen)"
UNKNOWN_PRIVATE_RANK=99
TRANSCRIPT_HEAD_BYTES=1048576
TRANSCRIPT_TAIL_BYTES=2097152
RANK_FIELD=1
LABEL_FIELD=2
CREATED_EPOCH_FIELD=3
TITLE_FIELD=4
START_DIRECTORY_FIELD=5
SESSION_ID_FIELD=6
CONFIG_DIR_FIELD=7
TRANSCRIPT_FIELD=8
SHORT_ID_LENGTH=6
DELETE_COMMAND_PREFIX="d"
SELECTION_PROMPT="Belépés: azonosító (pl. 7362f3) · Törlés: d + azonosító(k) (pl. d7362f3,a1b2c3) · Enter: kilépés > "
WORK_RANK=0

ACCOUNTS=""
SESSION_ROWS=""
JOB_ROWS=""
TERMINAL_WIDTH=0
LINE_RIGHT_MARGIN=3
TRUNCATION_MARKER="…"
DONE_JOB_STATE="done"
DONE_MARKER="✓"
NOT_DONE_MARKER=" "
CLEAR_SCREEN_SEQUENCE=$'\033[H\033[2J\033[3J'

usage() {
  echo "Usage: claude-sessions.sh [--list] [all] [search term | session id]   (all: privát munkamenetek is; egy azonosító közvetlenül belép)" >&2
}

fail() {
  echo "$1" >&2
  exit 1
}

read_account_uuid() {
  local configDir="$1"
  jq -r '.oauthAccount.accountUuid // empty' "$configDir/.claude.json" 2>/dev/null || true
}

print_account() {
  local configDir="$1" rank="$2" label="$3"
  local accountUuid
  accountUuid=$(read_account_uuid "$configDir")
  if [[ -n "$accountUuid" ]]; then
    printf '%s\t%s\t%s\t%s\n' "$accountUuid" "$rank" "$label" "$configDir"
  fi
}

print_accounts() {
  local privateDir privateNumber
  print_account "$WORK_CONFIG_DIR" 0 "work"
  for privateDir in "$HOME"/.claude-private-[0-9]*; do
    if [[ -d "$privateDir" ]]; then
      privateNumber="${privateDir##*-private-}"
      print_account "$privateDir" "$privateNumber" "private $privateNumber"
    fi
  done
}

find_account_by_uuid() {
  local accountUuid="$1"
  printf '%s\n' "$ACCOUNTS" | awk -F'\t' -v uuid="$accountUuid" '$1 == uuid { print $2 "\t" $3 "\t" $4; exit }'
}

first_private_config_dir() {
  printf '%s\n' "$ACCOUNTS" | awk -F'\t' '$2 > 0 { print $4; exit }'
}

resolve_resume_config_dir() {
  local storageRoot="$1" accountConfigDir="$2"
  if [[ "$storageRoot" == "$WORK_CONFIG_DIR" ]]; then
    echo "$WORK_CONFIG_DIR"
    return
  fi
  echo "$accountConfigDir"
}

resolve_account() {
  local ownerUuid="$1" storageRoot="$2"
  local account
  account=$(find_account_by_uuid "$ownerUuid")
  if [[ -n "$account" ]]; then
    echo "$account"
    return
  fi
  if [[ "$storageRoot" == "$WORK_CONFIG_DIR" ]]; then
    printf '0\twork\t%s\n' "$WORK_CONFIG_DIR"
    return
  fi
  printf '%s\tprivate\t%s\n' "$UNKNOWN_PRIVATE_RANK" "$(first_private_config_dir)"
}

read_transcript_head() {
  local transcript="$1"
  head -c "$TRANSCRIPT_HEAD_BYTES" "$transcript"
}

read_transcript_tail() {
  local transcript="$1"
  tail -c "$TRANSCRIPT_TAIL_BYTES" "$transcript" | tail -n +2
}

read_start_directory() {
  local transcript="$1"
  { read_transcript_head "$transcript" | grep -m1 '"cwd":' || true; } | jq -r '.cwd // empty'
}

read_owner_and_title() {
  local transcript="$1"
  read_transcript_tail "$transcript" \
    | { grep -F -e '"type":"session-owner"' -e '"type":"custom-title"' -e '"type":"ai-title"' -e '"type":"agent-name"' || true; } \
    | jq -rs --arg separator "$FIELD_SEPARATOR" '
        ((map(select(.type == "session-owner").accountUuid) | last) // "") as $ownerUuid
        | ((map(select(.type == "custom-title").customTitle) | last)
            // (map(select(.type == "ai-title").aiTitle) | last)
            // (map(select(.type == "agent-name").agentName) | last)
            // "") as $title
        | $ownerUuid + $separator + ($title | gsub("[\\t\\n\\r]"; " "))'
}

read_first_record_timestamp() {
  local transcript="$1"
  { read_transcript_head "$transcript" | grep -F '"timestamp":' | jq -r '.timestamp // empty' 2>/dev/null | head -n 1; } || true
}

read_created_epoch() {
  local transcript="$1" firstRecordTimestamp createdEpoch
  firstRecordTimestamp=$(read_first_record_timestamp "$transcript")
  if [[ -z "$firstRecordTimestamp" ]]; then
    read_modified_epoch "$transcript"
    return
  fi
  createdEpoch=$(jq -rn --arg timestamp "$firstRecordTimestamp" '$timestamp | sub("\\.[0-9]+"; "") | fromdateiso8601' 2>/dev/null || true)
  if [[ -z "$createdEpoch" ]]; then
    read_modified_epoch "$transcript"
    return
  fi
  echo "$createdEpoch"
}

read_modified_epoch() {
  local transcript="$1"
  stat -f %m "$transcript" 2>/dev/null || stat -c %Y "$transcript"
}

format_epoch() {
  local epoch="$1"
  date -r "$epoch" '+%m-%d %H:%M' 2>/dev/null || date -d "@$epoch" '+%m-%d %H:%M'
}

print_session_row() {
  local transcript="$1" storageRoot="$2"
  local startDirectory ownerAndTitle ownerUuid title account rank label configDir
  startDirectory=$(read_start_directory "$transcript")
  if [[ -z "$startDirectory" ]]; then
    return
  fi
  ownerAndTitle=$(read_owner_and_title "$transcript")
  ownerUuid="${ownerAndTitle%%"$FIELD_SEPARATOR"*}"
  title="${ownerAndTitle#*"$FIELD_SEPARATOR"}"
  account=$(resolve_account "$ownerUuid" "$storageRoot")
  IFS=$'\t' read -r rank label configDir <<<"$account"
  configDir=$(resolve_resume_config_dir "$storageRoot" "$configDir")
  printf '%s\n' "$rank$FIELD_SEPARATOR$label$FIELD_SEPARATOR$(read_created_epoch "$transcript")$FIELD_SEPARATOR${title:-$UNNAMED_SESSION_TITLE}$FIELD_SEPARATOR$startDirectory$FIELD_SEPARATOR$(basename "$transcript" .jsonl)$FIELD_SEPARATOR$configDir$FIELD_SEPARATOR$transcript"
}

collect_session_rows() {
  local storageRoot transcript
  for storageRoot in "$WORK_CONFIG_DIR" "$PRIVATE_SHARED_DIR"; do
    while IFS= read -r transcript; do
      print_session_row "$transcript" "$storageRoot"
    done < <(find "$storageRoot/projects" -mindepth 2 -maxdepth 2 -name '*.jsonl' ! -name '*.orphaned-*' 2>/dev/null)
  done
}

sort_rows_by_account_then_creation() {
  sort -t "$FIELD_SEPARATOR" -k"$RANK_FIELD","$RANK_FIELD"n -k"$CREATED_EPOCH_FIELD","$CREATED_EPOCH_FIELD"nr
}

filter_rows_by_visibility() {
  local includePrivate="$1"
  if [[ "$includePrivate" == true ]]; then
    cat
    return
  fi
  awk -F"$FIELD_SEPARATOR" -v workRank="$WORK_RANK" -v rankField="$RANK_FIELD" '$rankField == workRank'
}

filter_rows_by_search_term() {
  local searchTerm="$1"
  if [[ -z "$searchTerm" ]]; then
    cat
    return
  fi
  grep -i -F -- "$searchTerm" || true
}

row_field() {
  local row="$1" fieldNumber="$2"
  printf '%s\n' "$row" | awk -F"$FIELD_SEPARATOR" -v field="$fieldNumber" '{ print $field }'
}

read_job_rows() {
  local configDir
  { printf '%s\n' "$WORK_CONFIG_DIR"; printf '%s\n' "$ACCOUNTS" | awk -F'\t' '$2 > 0 { print $4 }'; } \
    | while IFS= read -r configDir; do
        find "$configDir/jobs" -mindepth 2 -maxdepth 2 -name state.json \
          -exec jq -r --arg separator "$FIELD_SEPARATOR" \
            '[.sessionId, (.state // ""), ((.detail // "") | tostring | gsub("\\s+"; " "))] | join($separator)' {} + 2>/dev/null || true
      done
}

find_job_row() {
  local sessionId="$1"
  printf '%s\n' "$JOB_ROWS" | awk -F"$FIELD_SEPARATOR" -v sessionId="$sessionId" '$1 == sessionId { print; exit }'
}

completion_marker() {
  local jobState="$1"
  if [[ "$jobState" == "$DONE_JOB_STATE" ]]; then
    echo "$DONE_MARKER"
    return
  fi
  echo "$NOT_DONE_MARKER"
}

read_terminal_width() {
  local outputFileDescriptor="$1"
  if [[ ! -t "$outputFileDescriptor" ]]; then
    echo 0
    return
  fi
  stty size <&"$outputFileDescriptor" 2>/dev/null | awk '{ print $2 }'
}

fit_to_terminal_width() {
  local line="$1"
  if (( TERMINAL_WIDTH == 0 )); then
    echo "$line"
    return
  fi
  printf '%s\n' "$line" | jq -Rr --argjson width "$((TERMINAL_WIDTH - LINE_RIGHT_MARGIN))" --arg marker "$TRUNCATION_MARKER" \
    'if length > $width then .[0:($width - 1)] + $marker else . end'
}

describe_row() {
  local row="$1"
  local sessionId directory jobRow jobState jobDetail line
  sessionId=$(row_field "$row" "$SESSION_ID_FIELD")
  directory=$(row_field "$row" "$START_DIRECTORY_FIELD")
  jobRow=$(find_job_row "$sessionId")
  IFS="$FIELD_SEPARATOR" read -r _ jobState jobDetail <<<"$jobRow"
  line=$(printf '%s %s %s  %s  —  %s' \
    "${sessionId:0:SHORT_ID_LENGTH}" \
    "$(completion_marker "$jobState")" \
    "$(format_epoch "$(row_field "$row" "$CREATED_EPOCH_FIELD")")" \
    "$(row_field "$row" "$TITLE_FIELD")" \
    "${directory/#$HOME/~}")
  if [[ -n "$jobDetail" ]]; then
    line="$line  —  $jobDetail"
  fi
  fit_to_terminal_width "$line"
}

print_grouped_list() {
  local row label previousLabel=""
  while IFS= read -r row; do
    label=$(row_field "$row" "$LABEL_FIELD")
    if [[ "$label" != "$previousLabel" ]]; then
      printf '\n== %s ==\n' "$label"
      previousLabel="$label"
    fi
    printf '%s\n' "$(describe_row "$row")"
  done <<<"$SESSION_ROWS"
}

find_row_by_short_id() {
  local shortId="$1"
  printf '%s\n' "$SESSION_ROWS" | awk -F"$FIELD_SEPARATOR" -v shortId="$shortId" -v minimumLength="$SHORT_ID_LENGTH" -v sessionIdField="$SESSION_ID_FIELD" '
    length(shortId) >= minimumLength && index($sessionIdField, shortId) == 1 { matchingRows[++matchCount] = $0 }
    END { if (matchCount == 1) print matchingRows[1] }'
}

remove_row_by_session_id() {
  local sessionId="$1"
  SESSION_ROWS=$(printf '%s\n' "$SESSION_ROWS" | awk -F"$FIELD_SEPARATOR" -v sessionId="$sessionId" -v sessionIdField="$SESSION_ID_FIELD" '$sessionIdField != sessionId')
}

clear_screen() {
  if [[ -t 2 ]]; then
    printf '%s' "$CLEAR_SCREEN_SEQUENCE" >&2
  fi
}

confirm_deletion() {
  local rowsToDelete="$1" answer sessionCount row
  sessionCount=$(printf '%s\n' "$rowsToDelete" | wc -l | tr -d ' ')
  while IFS= read -r row; do
    echo "  $(describe_row "$row")" >&2
  done <<<"$rowsToDelete"
  read -r -p "Véglegesen törölsz $sessionCount munkamenetet? [i/N] " answer || return 1
  [[ "$answer" == "i" ]]
}

delete_session_files() {
  local row="$1"
  local transcript sessionId configDir
  transcript=$(row_field "$row" "$TRANSCRIPT_FIELD")
  sessionId=$(row_field "$row" "$SESSION_ID_FIELD")
  configDir=$(row_field "$row" "$CONFIG_DIR_FIELD")
  rm -f -- "$transcript"
  rm -rf -- "${transcript%.jsonl}"
  if [[ -n "$configDir" ]]; then
    rm -rf -- "$configDir/session-env/$sessionId"
  fi
}

normalize_identifier() {
  local identifier="$1"
  printf '%s' "$identifier" | tr -d ' ' | tr '[:upper:]' '[:lower:]'
}

find_row_by_identifier_or_deletion_form() {
  local identifier="$1" row
  row=$(find_row_by_short_id "$identifier")
  if [[ -n "$row" ]]; then
    echo "$row"
    return
  fi
  find_row_by_short_id "${identifier#"$DELETE_COMMAND_PREFIX"}"
}

collect_rows_by_identifiers() {
  local commaSeparatedIdentifiers="$1"
  local identifiers identifier row
  IFS=',' read -ra identifiers <<<"$commaSeparatedIdentifiers"
  for identifier in "${identifiers[@]}"; do
    identifier=$(normalize_identifier "$identifier")
    row=$(find_row_by_identifier_or_deletion_form "$identifier")
    if [[ -z "$row" ]]; then
      echo "Ismeretlen vagy nem egyértelmű azonosító: $identifier" >&2
    else
      echo "$row"
    fi
  done
}

delete_sessions_by_identifiers() {
  local commaSeparatedIdentifiers="$1"
  local rowsToDelete row
  if [[ -z "$commaSeparatedIdentifiers" ]]; then
    echo "Add meg a törlendő azonosító(ka)t, pl. d7362f3,a1b2c3" >&2
    return
  fi
  rowsToDelete=$(collect_rows_by_identifiers "$commaSeparatedIdentifiers" | awk '!seen[$0]++')
  if [[ -z "$rowsToDelete" ]]; then
    return
  fi
  if ! confirm_deletion "$rowsToDelete"; then
    return
  fi
  while IFS= read -r row; do
    delete_session_files "$row"
    remove_row_by_session_id "$(row_field "$row" "$SESSION_ID_FIELD")"
  done <<<"$rowsToDelete"
  clear_screen
  echo "Törölve." >&2
}

choose_row_by_identifier() {
  local choice selectedRow
  while [[ -n "$SESSION_ROWS" ]]; do
    print_grouped_list >&2
    read -r -p "$SELECTION_PROMPT" choice || return 0
    choice=$(normalize_identifier "$choice")
    if [[ -z "$choice" ]]; then
      return 0
    fi
    selectedRow=$(find_row_by_short_id "$choice")
    if [[ -n "$selectedRow" ]]; then
      echo "$selectedRow"
      return 0
    fi
    if [[ "$choice" == "$DELETE_COMMAND_PREFIX"* ]]; then
      delete_sessions_by_identifiers "${choice#"$DELETE_COMMAND_PREFIX"}"
    else
      echo "Ismeretlen vagy nem egyértelmű azonosító: $choice" >&2
    fi
  done
}

looks_like_session_identifier() {
  local searchTerm="$1"
  local identifierPattern="^[0-9a-f]{$SHORT_ID_LENGTH,}\$"
  [[ "$searchTerm" =~ $identifierPattern ]]
}

resume_session() {
  local row="$1"
  local startDirectory sessionId configDir
  startDirectory=$(row_field "$row" "$START_DIRECTORY_FIELD")
  sessionId=$(row_field "$row" "$SESSION_ID_FIELD")
  configDir=$(row_field "$row" "$CONFIG_DIR_FIELD")
  if [[ -z "$configDir" ]]; then
    fail "Nincs bejelentkezett fiók ehhez a munkamenethez: $sessionId"
  fi
  if [[ -d "$startDirectory" ]]; then
    cd "$startDirectory"
  else
    echo "A könyvtár már nem létezik ($startDirectory), a jelenlegiben indítom." >&2
  fi
  CLAUDE_CONFIG_DIR="$configDir" exec claude --resume "$sessionId"
}

main() {
  local listOnly=false includePrivate=false searchTerm="" selectedRow
  while (( $# > 0 )); do
    case "$1" in
      --list) listOnly=true ;;
      all) includePrivate=true ;;
      -h|--help) usage; exit 0 ;;
      *) searchTerm="$1" ;;
    esac
    shift
  done

  ACCOUNTS=$(print_accounts)
  JOB_ROWS=$(read_job_rows)
  SESSION_ROWS=$(collect_session_rows | sort_rows_by_account_then_creation)
  if [[ "$listOnly" == false ]] && looks_like_session_identifier "$(normalize_identifier "$searchTerm")"; then
    selectedRow=$(find_row_by_short_id "$(normalize_identifier "$searchTerm")")
    if [[ -n "$selectedRow" ]]; then
      resume_session "$selectedRow"
    fi
  fi
  SESSION_ROWS=$(printf '%s\n' "$SESSION_ROWS" | filter_rows_by_visibility "$includePrivate" | filter_rows_by_search_term "$searchTerm")
  if [[ -z "$SESSION_ROWS" ]]; then
    fail "Nincs találat."
  fi

  if [[ "$listOnly" == true ]]; then
    TERMINAL_WIDTH=$(read_terminal_width 1)
    print_grouped_list
    return
  fi

  TERMINAL_WIDTH=$(read_terminal_width 2)
  selectedRow=$(choose_row_by_identifier)
  if [[ -z "$selectedRow" ]]; then
    return
  fi
  resume_session "$selectedRow"
}

main "$@"
