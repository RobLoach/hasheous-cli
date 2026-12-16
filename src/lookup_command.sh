target=${args[target]}

if [[ -f $target ]]; then
  [[ -r $target ]] || hasheous_fail 2 "cannot read file: $target"
  body=$(hasheous_file_hashes "$target")
elif [[ $target =~ ^[[:xdigit:]]+$ ]] && type=$(hasheous_hash_type "$target"); then
  body=$(jq -cn --arg type "$type" --arg hash "${target,,}" '{($type): $hash}')
elif [[ -e $target ]]; then
  hasheous_fail 2 "not a file: $target"
else
  hasheous_fail 2 "file not found, and not a CRC32, MD5, SHA-1, or SHA-256 hash: $target"
fi

json=$(hasheous_api POST "/Lookup/ByHash$(hasheous_query returnSources "${args[--sources]:-}")" "$body")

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
