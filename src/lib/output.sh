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

## Align tab-separated columns when `column` is available.
hasheous_columns() {
  if command -v column >/dev/null 2>&1; then
    column -t -s $'\t'
  else
    cat
  fi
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
