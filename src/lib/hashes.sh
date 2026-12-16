## Print the name Hasheous uses for a hex HASH, chosen by its length, or
## return 1 when no hash is that long.
## Usage: hasheous_hash_type HASH
hasheous_hash_type() {
  case ${#1} in
    8) echo crc ;;
    32) echo md5 ;;
    40) echo sha1 ;;
    64) echo sha256 ;;
    *) return 1 ;;
  esac
}

## Print a JSON object with the hashes of FILE, for the /Lookup/ByHash
## endpoint: MD5 and SHA-1, plus CRC32 when hasheous_crc32 can work it out.
## Usage: hasheous_file_hashes FILE
hasheous_file_hashes() {
  hasheous_hashes_json "$(hasheous_md5 <"$1")" "$(hasheous_sha1 <"$1")" "$(hasheous_crc32 "$1")"
}

## Print a JSON object with an MD5, a SHA-1, and a CRC32 when there is one.
## Usage: hasheous_hashes_json MD5 SHA1 [CRC]
hasheous_hashes_json() {
  jq -cn --arg md5 "$1" --arg sha1 "$2" --arg crc "${3:-}" \
    '{md5: $md5, sha1: $sha1} + (if $crc == "" then {} else {crc: $crc} end)'
}

## Print the MD5 of stdin. Uses md5sum, or md5 on macOS.
hasheous_md5() {
  local hash

  if command -v md5sum >/dev/null 2>&1; then
    hash=$(md5sum)
  elif command -v md5 >/dev/null 2>&1; then
    hash=$(md5 -q)
  else
    hasheous_die "md5sum or md5 is needed to hash files"
  fi
  echo "${hash%% *}"
}

## Print the SHA-1 of stdin. Uses sha1sum, or shasum on macOS.
hasheous_sha1() {
  local hash

  if command -v sha1sum >/dev/null 2>&1; then
    hash=$(sha1sum)
  elif command -v shasum >/dev/null 2>&1; then
    hash=$(shasum -a 1)
  else
    hasheous_die "sha1sum or shasum is needed to hash files"
  fi
  echo "${hash%% *}"
}

## Print the CRC32 of FILE in lowercase, or nothing when neither crc32 nor
## gzip is installed.
## Usage: hasheous_crc32 FILE
hasheous_crc32() {
  local crc=""

  # crc32 only reads files, and exits 0 even when it fails, so check what it
  # printed instead.
  if command -v crc32 >/dev/null 2>&1; then
    crc=$(crc32 "$1" 2>/dev/null) || true
  fi
  if [[ $crc =~ ^[[:xdigit:]]{8}$ ]]; then
    echo "${crc,,}"
  else
    hasheous_crc32_gzip <"$1"
  fi
}

## Print the CRC32 of stdin in lowercase, or nothing when gzip isn't
## installed. A gzip file ends with the CRC32 of what it holds, as four bytes,
## least significant first.
hasheous_crc32_gzip() {
  local crc bytes

  if ! command -v gzip >/dev/null 2>&1; then
    return
  fi
  read -r -a bytes < <(gzip -c | tail -c 8 | od -An -tx1 -N4)
  crc=${bytes[3]:-}${bytes[2]:-}${bytes[1]:-}${bytes[0]:-}
  if [[ $crc =~ ^[[:xdigit:]]{8}$ ]]; then
    echo "${crc,,}"
  fi
}

## Print a line for each file in ZIP, with its CRC32, a tab, and its name.
## Folders are left out.
## Usage: hasheous_zip_entries ZIP
hasheous_zip_entries() {
  local length method crc name

  unzip -v "$1" 2>/dev/null | while read -r length method _ _ _ _ crc name; do
    if [[ $length =~ ^[0-9]+$ && $crc =~ ^[[:xdigit:]]{8}$ && -n $name && $name != */ ]]; then
      printf '%s\t%s\n' "${crc,,}" "$name"
    fi
  done
}

## Print a JSON object with the hashes of the file NAME inside ZIP, like
## hasheous_file_hashes. The zip already holds its CRC32.
## Usage: hasheous_zip_entry_hashes ZIP NAME CRC
hasheous_zip_entry_hashes() {
  hasheous_hashes_json "$(hasheous_source_read "$1" "$2" | hasheous_md5)" "$(hasheous_source_read "$1" "$2" | hasheous_sha1)" "$3"
}

## Print the contents of FILE, or of the file NAME inside the zip FILE.
## Usage: hasheous_source_read FILE [NAME]
hasheous_source_read() {
  local pattern

  if (($# == 1)); then
    cat <"$1"
    return
  fi

  # unzip treats the name as a wildcard pattern, so escape [ ] * ? and \.
  # shellcheck disable=SC2001 # Bash before 5.2 cannot put the match in a ${//} replacement
  pattern=$(sed 's/[][*?\\]/\\&/g' <<<"$2")
  unzip -p "$1" "$pattern"
}

## Print a JSON object with the hashes of a ROM without its header, like
## hasheous_file_hashes, or nothing when it has no header Hasheous's hashes
## would leave out: the 16-byte iNES header of an NES ROM, or the 512-byte
## header copiers put on SNES and other cartridge dumps, which makes the size
## 512 more than a multiple of 1024.
## Usage: hasheous_headerless_body FILE [NAME]
hasheous_headerless_body() {
  local magic size skip

  magic=$(hasheous_source_read "$@" | head -c 4 | od -An -tx1 | tr -d ' \n')
  size=$(hasheous_source_read "$@" | wc -c)
  if [[ $magic == 4e45531a ]]; then
    skip=16
  elif ((size > 512 && size % 1024 == 512)); then
    skip=512
  else
    return 0
  fi

  hasheous_hashes_json \
    "$(hasheous_source_read "$@" | tail -c +$((skip + 1)) | hasheous_md5)" \
    "$(hasheous_source_read "$@" | tail -c +$((skip + 1)) | hasheous_sha1)" \
    "$(hasheous_source_read "$@" | tail -c +$((skip + 1)) | hasheous_crc32_gzip)"
}

## Print the usual file extension for the image in FILE, from its first
## bytes: png, gif, webp, or jpg for anything else.
## Usage: hasheous_image_extension FILE
hasheous_image_extension() {
  local magic

  magic=$(od -An -tx1 -N12 "$1" | tr -d ' \n')
  case $magic in
    89504e47*) echo png ;;
    474946*) echo gif ;;
    52494646????????57454250) echo webp ;;
    *) echo jpg ;;
  esac
}
