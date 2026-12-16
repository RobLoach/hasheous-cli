target=${args[target]}
type=${args[--type]:-}

if [[ -z $type ]]; then
  if [[ -f $target ]]; then
    type="file"
  elif [[ -e $target ]]; then
    hasheous_fail 2 "not a file: $target"
  elif [[ $target =~ ^[[:xdigit:]]+$ ]] && type=$(hasheous_hash_type "$target"); then
    :
  else
    hasheous_fail 2 "file not found, and not a CRC32, MD5, SHA-1, or SHA-256 hash: $target"
  fi
fi

if [[ $type == file ]]; then
  [[ -f $target ]] || hasheous_fail 2 "file not found: $target"
  [[ -r $target ]] || hasheous_fail 2 "cannot read file: $target"
  if [[ ${target,,} == *.zip ]] && command -v unzip >/dev/null 2>&1; then
    hasheous_lookup_zip "$target"
  else
    hasheous_lookup "$(hasheous_file_hashes "$target")"
  fi
else
  if [[ ! $target =~ ^[[:xdigit:]]+$ || $(hasheous_hash_type "$target") != "$type" ]]; then
    hasheous_fail 2 "not a valid $type hash: $target"
  fi
  hasheous_lookup "$(jq -cn --arg type "$type" --arg hash "${target,,}" '{($type): $hash}')"
fi
