## Print an error message to stderr and exit 1.
hasheous_die() {
  hasheous_fail 1 "$*"
}

## Print an error message to stderr and exit with CODE, one of the exit codes
## in the README: 2 usage, 3 configuration, 4 authentication, 5 not found,
## 6 network, 7 rate limited.
## Usage: hasheous_fail CODE MESSAGE
hasheous_fail() {
  local code=$1
  shift
  printf 'hasheous: %s\n' "$*" >&2
  exit "$code"
}

## Render JSON as an aligned table, or pretty-print it when --json is set.
## FILTER must emit one array per row. Extra arguments are passed to jq
## before the filter, e.g. --arg name "$name".
## Usage: hasheous_table JSON FILTER [JQ_ARGS...]
hasheous_table() {
  local json=$1 filter=$2 rows
  shift 2

  if [[ -n ${args[--json]:-} ]]; then
    jq . <<<"$json"
    return
  fi

  rows=$(jq -r "$@" "$(hasheous_jq_defs) ($filter) | map(if . == null or . == \"\" then \"-\" else (tostring | one_line) end) | join(\"\\t\")" <<<"$json") ||
    hasheous_die "could not read the response from $hasheous_url"
  if [[ -n $rows ]]; then
    hasheous_columns <<<"$rows"
  fi
}

## Print a summary line under a table. Does nothing when --json is set.
## Usage: hasheous_footer JSON FILTER
hasheous_footer() {
  if [[ -n ${args[--json]:-} ]]; then
    return
  fi

  echo
  jq -r "$(hasheous_jq_defs) $2" <<<"$1"
}

## Print MESSAGE, or the JSON response when --json is set.
## Usage: hasheous_report JSON MESSAGE
hasheous_report() {
  if [[ -n ${args[--json]:-} ]]; then
    if [[ -n $1 ]]; then
      jq . <<<"$1"
    fi
  else
    printf '%s\n' "$2"
  fi
}

## Align tab-separated columns, like column -t.
hasheous_columns() {
  # Done in jq, as column isn't installed everywhere, such as on Alpine or in
  # Git Bash. Like column -t, two spaces go between columns, and the last
  # column isn't padded.
  jq -Rrs '
    def pad($width): if $width > length then . + (" " * ($width - length)) else . end;
    [split("\n")[] | select(length > 0) | split("\t")] as $rows
    | [range(0; [$rows[] | length] | max // 0) as $i | [$rows[] | .[$i] // "" | length] | max] as $widths
    | $rows[]
    | . as $row
    | [range(0; $row | length) as $i | if $i < ($row | length) - 1 then $row[$i] | pad($widths[$i]) else $row[$i] end]
    | join("  ")'
}

## jq definitions shared by every table and footer.
hasheous_jq_defs() {
  cat <<'JQ'
def one_line: gsub("\\s+"; " ");
def mapped: [.metadata[]? | select(.status == "Mapped" and .id != "")];
def sources: mapped | map(.source) | join(", ");
def page_footer:
  if .count == 0 then "No results." else "Page \(.pageNumber) of \(.totalPages), \(.count) total" end;
JQ
}

## Run COMMAND in a subshell, which stops at the first error as hasheous
## does, and store its exit status in hasheous_try_status, without stopping
## hasheous. Calling COMMAND with || would turn set -e off inside it, so
## this turns set -e off only around the subshell instead.
## Usage: hasheous_try COMMAND...
hasheous_try() {
  set +e
  (
    set -e
    "$@"
  )
  hasheous_try_status=$?
  set -e
}

## Print the message of an error hasheous_fail printed to FILE: its first
## line, without the "hasheous: " in front.
## Usage: hasheous_error_message FILE
hasheous_error_message() {
  local message

  message=$(head -n 1 "$1")
  echo "${message#hasheous: }"
}

## Print "Looking up N of TOTAL" over the last one, when stderr is a
## terminal, so a long run shows how far along it is.
## Usage: hasheous_progress N TOTAL
hasheous_progress() {
  if [[ -t 2 ]]; then
    printf '\r\033[K%s %s of %s' "${3:-Looking up}" "$1" "$2" >&2
    if (($1 == $2)); then
      printf '\r\033[K' >&2
    fi
  fi
}
