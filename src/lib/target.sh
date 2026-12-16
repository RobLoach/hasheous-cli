## Print what TARGET is: file, zip, or the hash type (crc, md5, sha1,
## sha256), from --type or else by looking at it. A .zip is only "zip" when
## unzip is installed; otherwise it is hashed as a file. Exits with a usage
## error when TARGET is none of these.
## Usage: hasheous_target_type TARGET
hasheous_target_type() {
  local target=$1 type=${args[--type]:-}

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
      type="zip"
    fi
  elif [[ ! $target =~ ^[[:xdigit:]]+$ || $(hasheous_hash_type "$target") != "$type" ]]; then
    hasheous_fail 2 "not a valid $type hash: $target"
  fi

  echo "$type"
}

## Print the /Lookup/ByHash body for TARGET without its header, like
## hasheous_headerless_body, or nothing when it is a hash or has no header.
## Usage: hasheous_target_headerless TARGET TYPE
hasheous_target_headerless() {
  local entries=()

  case $2 in
    file) hasheous_headerless_body "$1" ;;
    zip)
      mapfile -t entries < <(hasheous_zip_entries "$1")
      hasheous_headerless_body "$1" "${entries[0]#*$'\t'}"
      ;;
  esac
}

## Print the /Lookup/ByHash body for TARGET, whose TYPE is from
## hasheous_target_type. A zip must hold exactly one file.
## Usage: hasheous_target_body TARGET TYPE
hasheous_target_body() {
  local entries=()

  case $2 in
    file) hasheous_file_hashes "$1" ;;
    zip)
      mapfile -t entries < <(hasheous_zip_entries "$1")
      if ((${#entries[@]} != 1)); then
        hasheous_fail 2 "$1 holds ${#entries[@]} files; extract the one you want"
      fi
      hasheous_zip_entry_hashes "$1" "${entries[0]#*$'\t'}" "${entries[0]%%$'\t'*}"
      ;;
    *) jq -cn --arg type "$2" --arg hash "${1,,}" '{($type): $hash}' ;;
  esac
}
