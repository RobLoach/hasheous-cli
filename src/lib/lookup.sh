## Look up the hashes in BODY, a JSON object for /Lookup/ByHash, and print
## the JSON response. When nothing matches, run COMMAND, if given, for the
## hashes without the ROM's header, and try those.
##
## Answers are kept in the cache folder, under BODY and QUERY: a match for a
## week, and no match for a day, as Hasheous adds ROMs over time. --refresh
## asks Hasheous again anyway.
## Usage: hasheous_find QUERY BODY [COMMAND...]
hasheous_find() {
  local query=$1 body=$2 cache miss
  shift 2

  cache=$(hasheous_cache_file "lookups/$(hasheous_md5 <<<"$query $body")")
  miss=${cache%.json}.miss
  if [[ -z ${args[--refresh]:-} ]]; then
    if hasheous_cache_fresh "$cache" 10080 && jq -e 'type == "object"' "$cache" >/dev/null 2>&1; then
      cat "$cache"
      return
    fi
    if hasheous_cache_fresh "$miss" 1440; then
      hasheous_status=404
      hasheous_body=$(<"$miss")
      hasheous_response
    fi
  fi

  hasheous_request POST "/Lookup/ByHash$query" "$body"
  if [[ $hasheous_status == 404 ]] && (($# > 0)); then
    body=$("$@") || body=""
    if [[ -n $body ]]; then
      hasheous_request POST "/Lookup/ByHash$query" "$body"
    fi
  fi

  if [[ $hasheous_status == 2?? ]] && jq -e 'type == "object"' >/dev/null 2>&1 <<<"$hasheous_body"; then
    hasheous_cache_write "$cache" <<<"$hasheous_body" >/dev/null
    rm -f "$miss"
  elif [[ $hasheous_status == 404 ]]; then
    hasheous_cache_write "$miss" <<<"$hasheous_body" >/dev/null
  fi
  hasheous_response
}

## Look up the hashes in BODY, like hasheous_find, and print what Hasheous
## knows about them, the JSON response when --json is set, only one metadata
## ID with --id, or only the description with --description.
## Usage: hasheous_lookup BODY [COMMAND...]
hasheous_lookup() {
  local json query id description

  # Exit on failure explicitly, with its exit status: Bash 4.3 exits 1
  # instead when set -e stops a subshell, as hasheous_lookup_zip runs this in.
  query=$(hasheous_lookup_query)
  json=$(hasheous_find "$query" "$@") || exit

  if [[ -n ${args[--id]:-} ]]; then
    id=$(jq -r --arg source "${args[--id],,}" "$(hasheous_jq_defs) first(mapped[] | select(.source | ascii_downcase == \$source) | .id) // empty" <<<"$json")
    if [[ -z $id ]]; then
      hasheous_fail 5 "no ${args[--id]} ID for $(jq -r '.name // "this ROM"' <<<"$json")"
    fi
    echo "$id"
    return
  fi

  if [[ -n ${args[--description]:-} ]]; then
    description=$(jq -r 'first(.attributes[]? | select(.attributeName == "AIDescription") | .value) // empty' <<<"$json")
    if [[ -z $description ]]; then
      hasheous_fail 5 "no description for $(jq -r '.name // "this ROM"' <<<"$json")"
    fi
    printf '%s\n' "$description"
    return
  fi

  if [[ -n ${args[--json]:-} ]]; then
    jq . <<<"$json"
    return
  fi

  hasheous_table "$json" '
    ["Name:", .name],
    ["Platform:", .platform.name],
    ["Publisher:", .publisher.name],
    ["Year:", .signature.game.year],
    ["ROM:", .signature.rom.name],
    ["Size:", .signature.rom.size],
    ["Signature:", .signature.rom.signatureSource],
    ["Hasheous ID:", .id]'

  if jq -e "$(hasheous_jq_defs) mapped | length > 0" >/dev/null <<<"$json"; then
    echo
    hasheous_table "$json" '
      ["SOURCE", "ID", "LINK"],
      (mapped[] | [.source, .id, .link])'
  fi
}

## Look up each file inside ZIP. A zip holding one file is looked up like
## that file. With more, each gets a heading, and a file that doesn't match
## doesn't stop the rest; the exit status is that of the last one that failed.
## Usage: hasheous_lookup_zip ZIP
hasheous_lookup_zip() {
  local zip=$1 entry crc name body status=0 first=1
  local entries=()

  mapfile -t entries < <(hasheous_zip_entries "$zip")
  if ((${#entries[@]} == 0)); then
    hasheous_fail 2 "no files found in zip: $zip"
  fi
  if ((${#entries[@]} == 1)); then
    body=$(hasheous_zip_entry_hashes "$zip" "${entries[0]#*$'\t'}" "${entries[0]%%$'\t'*}")
    hasheous_lookup "$body" hasheous_headerless_body "$zip" "${entries[0]#*$'\t'}"
    return
  fi

  for entry in "${entries[@]}"; do
    crc=${entry%%$'\t'*}
    name=${entry#*$'\t'}
    if [[ -z ${args[--json]:-} ]]; then
      [[ -n $first ]] || echo
      echo "==> $name <=="
    fi
    first=""
    hasheous_try hasheous_lookup_zip_entry "$zip" "$name" "$crc"
    if ((hasheous_try_status != 0)); then
      status=$hasheous_try_status
    fi
  done

  if ((status != 0)); then
    exit "$status"
  fi
}

## Print the /Lookup/ByHash query string for --sources and --fields.
hasheous_lookup_query() {
  hasheous_query returnSources "${args[--sources]:-}" returnFields "${args[--fields]:-}"
}

## Look up each TARGET, and print one row for each: a table of what matched,
## or with --id, each one's ID in that source, or with --json, an array of
## {target, result} objects, or {target, error, status} for those that
## failed. Each file in a zip holding several gets its own row. A target that
## fails doesn't stop the rest. Exits 5 when anything didn't match, or with
## the exit status of any other failure.
## Usage: hasheous_lookup_many TARGET...
hasheous_lookup_many() {
  local target tmp n=0 status

  if [[ -n ${args[--description]:-} ]]; then
    hasheous_fail 2 "--description takes one TARGET"
  fi

  tmp=$(mktemp -d)
  # shellcheck disable=SC2064 # expand $tmp now; it is local to this function
  trap "rm -rf '$tmp'" EXIT
  : >"$tmp/items"
  for target in "$@"; do
    n=$((n + 1))
    hasheous_progress "$n" "$#"
    hasheous_try hasheous_lookup_target_items "$target" "$tmp" >>"$tmp/items" 2>"$tmp/error"
    if ((hasheous_try_status != 0)); then
      hasheous_lookup_error_item "$target" "$hasheous_try_status" "$tmp/error" >>"$tmp/items"
    fi
  done

  if [[ -n ${args[--json]:-} ]]; then
    jq -s . "$tmp/items"
  elif [[ -n ${args[--id]:-} ]]; then
    hasheous_columns < <(jq -rs --arg source "${args[--id],,}" "$(hasheous_jq_defs)"'
      ["FILE", "ID"],
      (.[] | [.target, ((.result // {}) | first(mapped[] | select(.source | ascii_downcase == $source) | .id) // "-")])
      | map(tostring | one_line) | join("\t")' "$tmp/items")
  else
    hasheous_columns < <(jq -rs "$(hasheous_jq_defs)"'
      ["FILE", "NAME", "PLATFORM", "SIGNATURE"],
      (.[] | if .result then
        [.target, .result.name, .result.platform.name, .result.signature.rom.signatureSource]
      elif .status == 5 then
        [.target, "not found", null, null]
      else
        [.target, "error: \(.error)", null, null]
      end)
      | map(if . == null or . == "" then "-" else tostring | one_line end) | join("\t")' "$tmp/items")
  fi

  # Any failure other than no match says more, so it wins.
  status=$(jq -rs '[.[] | .status // empty] | (map(select(. != 5)) | last) // (if length > 0 then 5 else 0 end)' "$tmp/items")
  rm -rf "$tmp"
  trap - EXIT
  if ((status != 0)); then
    exit "$status"
  fi
}

## Print a JSON line for each lookup TARGET needs, as hasheous_lookup_item
## does: one, or one for each file in a zip holding several. TMP is a folder
## for working files.
## Usage: hasheous_lookup_target_items TARGET TMP
hasheous_lookup_target_items() {
  local target=$1 tmp=$2 type body entry entries=()

  # || exit keeps the exit status of a failure: Bash 4.3 exits 1 instead
  # when set -e stops a subshell at a failed assignment.
  type=$(hasheous_target_type "$target") || exit
  if [[ $type != zip ]]; then
    body=$(hasheous_target_body "$target" "$type") || exit
    hasheous_lookup_item "$target" "$tmp" "$body" hasheous_target_headerless "$target" "$type"
    return
  fi

  mapfile -t entries < <(hasheous_zip_entries "$target")
  if ((${#entries[@]} == 0)); then
    hasheous_fail 2 "no files found in zip: $target"
  fi
  for entry in "${entries[@]}"; do
    body=$(hasheous_zip_entry_hashes "$target" "${entry#*$'\t'}" "${entry%%$'\t'*}") || exit
    hasheous_lookup_item "$target${entries[1]+: ${entry#*$'\t'}}" "$tmp" "$body" \
      hasheous_headerless_body "$target" "${entry#*$'\t'}"
  done
}

## Look up BODY, like hasheous_find, and print a JSON line with LABEL as its
## target, and the response as its result, or the error and exit status.
## Usage: hasheous_lookup_item LABEL TMP BODY [COMMAND...]
hasheous_lookup_item() {
  local label=$1 tmp=$2
  shift 2

  hasheous_try hasheous_find "$(hasheous_lookup_query)" "$@" >"$tmp/json" 2>"$tmp/item-error"
  if ((hasheous_try_status == 0)); then
    jq -c --arg target "$label" '{target: $target, result: .}' "$tmp/json"
  else
    hasheous_lookup_error_item "$label" "$hasheous_try_status" "$tmp/item-error"
  fi
}

## Print a JSON line for a TARGET that failed with exit STATUS, and the error
## hasheous_fail printed to FILE.
## Usage: hasheous_lookup_error_item TARGET STATUS FILE
hasheous_lookup_error_item() {
  jq -cn --arg target "$1" --argjson status "$2" --arg error "$(hasheous_error_message "$3")" \
    '{target: $target, error: $error, status: $status}'
}

## Look up the file NAME inside ZIP, whose CRC32 is CRC, like hasheous_lookup.
## Usage: hasheous_lookup_zip_entry ZIP NAME CRC
hasheous_lookup_zip_entry() {
  local body

  body=$(hasheous_zip_entry_hashes "$1" "$2" "$3") || exit
  hasheous_lookup "$body" hasheous_headerless_body "$1" "$2"
}
