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

## Print a JSON object with the MD5 and SHA-1 hashes of FILE, for the
## /Lookup/ByHash endpoint. Uses md5sum and sha1sum, or on macOS, md5 and
## shasum. The CRC32 is added when the crc32 command is installed.
## Usage: hasheous_file_hashes FILE
hasheous_file_hashes() {
  local md5 sha1 crc=""

  if command -v md5sum >/dev/null 2>&1; then
    md5=$(md5sum <"$1")
  elif command -v md5 >/dev/null 2>&1; then
    md5=$(md5 -q <"$1")
  else
    hasheous_die "md5sum or md5 is needed to hash files"
  fi

  if command -v sha1sum >/dev/null 2>&1; then
    sha1=$(sha1sum <"$1")
  elif command -v shasum >/dev/null 2>&1; then
    sha1=$(shasum -a 1 <"$1")
  else
    hasheous_die "sha1sum or shasum is needed to hash files"
  fi

  # crc32 only reads files, and exits 0 even when it fails, so check what it
  # printed instead.
  if command -v crc32 >/dev/null 2>&1; then
    crc=$(crc32 "$1" 2>/dev/null) || true
    [[ $crc =~ ^[[:xdigit:]]{8}$ ]] || crc=""
  fi

  jq -cn --arg md5 "${md5%% *}" --arg sha1 "${sha1%% *}" --arg crc "${crc,,}" \
    '{md5: $md5, sha1: $sha1} + (if $crc == "" then {} else {crc: $crc} end)'
}
