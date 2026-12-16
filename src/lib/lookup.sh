## Look up the hashes in BODY, a JSON object for /Lookup/ByHash, and print
## the JSON response. When nothing matches, run COMMAND, if given, for the
## hashes without the ROM's header, and try those.
## Usage: hasheous_find QUERY BODY [COMMAND...]
hasheous_find() {
  local query=$1 body=$2
  shift 2

  hasheous_request POST "/Lookup/ByHash$query" "$body"
  if [[ $hasheous_status == 404 ]] && (($# > 0)); then
    body=$("$@")
    if [[ -n $body ]]; then
      hasheous_request POST "/Lookup/ByHash$query" "$body"
    fi
  fi
  hasheous_response
}

## Look up the hashes in BODY, like hasheous_find, and print what Hasheous
## knows about them, the JSON response when --json is set, only one metadata
## ID with --id, or only the description with --description.
## Usage: hasheous_lookup BODY [COMMAND...]
hasheous_lookup() {
  local json query id description

  # Return on failure explicitly: hasheous_lookup_zip runs this where set -e
  # doesn't apply.
  query=$(hasheous_query returnSources "${args[--sources]:-}" returnFields "${args[--fields]:-}")
  json=$(hasheous_find "$query" "$@") || return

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
  local zip=$1 entry crc name status=0 first=1
  local entries=()

  mapfile -t entries < <(hasheous_zip_entries "$zip")
  if ((${#entries[@]} == 0)); then
    hasheous_fail 2 "no files found in zip: $zip"
  fi
  if ((${#entries[@]} == 1)); then
    hasheous_lookup "$(hasheous_zip_entry_hashes "$zip" "${entries[0]#*$'\t'}" "${entries[0]%%$'\t'*}")" hasheous_headerless_body "$zip" "${entries[0]#*$'\t'}"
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
    (hasheous_lookup "$(hasheous_zip_entry_hashes "$zip" "$name" "$crc")" hasheous_headerless_body "$zip" "$name") || status=$?
  done

  if ((status != 0)); then
    exit "$status"
  fi
}
