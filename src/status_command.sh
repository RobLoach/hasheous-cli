## Shows the version, the server and whether it answers, the settings in
## effect, and which tools hasheous uses are installed, then exits with an
## error when the server can't be reached or the config file has a problem.
## The API keys are only said to be set or not, never shown.

set_or_not() {
  if [[ -n $1 ]]; then echo "set"; else echo "not set"; fi
}

# Print "found", with the version number from the first line of
# VERSION_COMMAND when given, or "missing".
# Usage: tool_status TOOL [VERSION_COMMAND...]
tool_status() {
  local tool=$1 version=""
  shift

  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "missing"
    return
  fi
  if (($# > 0)) && [[ $("$@" 2>/dev/null | head -n 1) =~ [0-9]+(\.[0-9]+)+ ]]; then
    version=${BASH_REMATCH[0]}
  fi
  echo "found${version:+ ($version)}"
}

# Print tool_status for TOOL, saying "missing, not needed" when it's missing
# but OTHER, which does the same job, is installed.
# Usage: either_status TOOL OTHER [VERSION_COMMAND...]
either_status() {
  local tool=$1 other=$2 status
  shift 2

  status=$(tool_status "$tool" "$@")
  if [[ $status == missing ]] && command -v "$other" >/dev/null 2>&1; then
    status="missing, not needed"
  fi
  echo "$status"
}

# A timeout that isn't a number would break the request, and is reported
# with the rest of the config file's problems at the end.
if [[ -n $(hasheous_config_validate timeout "$hasheous_timeout") ]]; then
  hasheous_status=""
  server="not checked, as the timeout setting is wrong"
else
  hasheous_request GET /Healthcheck
  case $hasheous_status in
    2??) server="up" ;;
    000) server="can't be reached" ;;
    *) server="answered HTTP $hasheous_status" ;;
  esac
fi

wget_status=$(either_status wget curl)
if [[ $wget_status == found ]] && ! wget --version 2>/dev/null | head -n 1 | grep -q '^GNU Wget'; then
  wget_status="found, but not GNU Wget, which hasheous needs"
fi

timeout=$hasheous_timeout
if [[ $timeout =~ ^[0-9]+$ ]]; then
  timeout+=s
fi
cache=$(hasheous_cache_file x)

echo "hasheous $version, on Bash ${BASH_VERSION%%(*} ($(uname -sm 2>/dev/null || echo "$OSTYPE"))"
echo
printf '%-16s %s\n' \
  "Server:" "$hasheous_url, $server" \
  "Config file:" "${hasheous_config_file:-none found}" \
  "API key:" "$(set_or_not "$hasheous_api_key")" \
  "Client API key:" "$(set_or_not "$hasheous_client_api_key")" \
  "Timeout:" "$timeout" \
  "HTTP client:" "$hasheous_http_client" \
  "Cache:" "${cache%/*} ($(hasheous_cache_size "${cache%/*}"))"
echo
echo "Dependencies:"
{
  printf '%s\t%s\t%s\n' \
    TOOL STATUS "NEEDED FOR" \
    bash "found (${BASH_VERSION%%(*})" "Everything; 4.3 or newer" \
    curl "$(either_status curl wget curl --version)" "Talking to Hasheous; curl or wget" \
    wget "$wget_status" "Talking to Hasheous; curl or wget" \
    jq "$(tool_status jq jq --version)" "Everything" \
    md5sum "$(either_status md5sum md5)" "Looking up ROM files; md5sum or md5" \
    md5 "$(either_status md5 md5sum)" "Looking up ROM files; md5sum or md5" \
    sha1sum "$(either_status sha1sum shasum)" "Looking up ROM files; sha1sum or shasum" \
    shasum "$(either_status shasum sha1sum)" "Looking up ROM files; sha1sum or shasum" \
    crc32 "$(either_status crc32 gzip)" "Optional: a file's CRC32; crc32 or gzip" \
    gzip "$(either_status gzip crc32)" "Optional: a file's CRC32; crc32 or gzip" \
    unzip "$(tool_status unzip)" "Optional: looking inside .zip files"
} | hasheous_columns | sed 's/^/  /'

# What's missing, and what it means.
notes=()
if ! command -v md5sum >/dev/null 2>&1 && ! command -v md5 >/dev/null 2>&1; then
  notes+=("Without md5sum or md5, only hashes can be looked up, not ROM files.")
fi
if ! command -v sha1sum >/dev/null 2>&1 && ! command -v shasum >/dev/null 2>&1; then
  notes+=("Without sha1sum or shasum, only hashes can be looked up, not ROM files.")
fi
if ! command -v crc32 >/dev/null 2>&1 && ! command -v gzip >/dev/null 2>&1; then
  notes+=("Without crc32 or gzip, files are looked up without their CRC32.")
fi
if ! command -v unzip >/dev/null 2>&1; then
  notes+=("Without unzip, a .zip is looked up as it is, rather than the files inside it.")
fi
echo
if ((${#notes[@]} == 0)); then
  echo "Everything hasheous can use is installed."
else
  printf '%s\n' "${notes[@]}"
fi

# Settings that are wrong, and a server that doesn't answer, are errors.
if [[ $hasheous_http_client == wget ]]; then
  hasheous_require_gnu_wget
fi
hasheous_config_check
if [[ -n $hasheous_status ]]; then
  hasheous_check_status
fi
