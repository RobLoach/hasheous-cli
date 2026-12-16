## Look up the hashes in BODY, a JSON object for /Lookup/ByHash, and print
## what Hasheous knows about them, or the JSON response when --json is set.
## Usage: hasheous_lookup BODY
hasheous_lookup() {
  local json

  # Return on failure explicitly: hasheous_lookup_zip runs this where set -e
  # doesn't apply.
  json=$(hasheous_api POST "/Lookup/ByHash$(hasheous_query returnSources "${args[--sources]:-}")" "$1") || return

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
    hasheous_lookup "$(hasheous_zip_entry_hashes "$zip" "${entries[0]#*$'\t'}" "${entries[0]%%$'\t'*}")"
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
    (hasheous_lookup "$(hasheous_zip_entry_hashes "$zip" "$name" "$crc")") || status=$?
  done

  if ((status != 0)); then
    exit "$status"
  fi
}
