## Print the path of the cache file for NAME, for the server in use, e.g.
## ~/.cache/hasheous/hasheous.org/platforms.json.
## Usage: hasheous_cache_file NAME
hasheous_cache_file() {
  local server=${hasheous_url#*://}

  printf '%s/hasheous/%s/%s.json\n' "${XDG_CACHE_HOME:-$HOME/.cache}" "${server//[^a-zA-Z0-9.-]/_}" "$1"
}

## Copy stdin to stdout, and save it to the cache FILE. A cache that can't be
## written is skipped, as is stdin that is empty.
## Usage: hasheous_cache_write FILE
hasheous_cache_write() {
  local file=$1 data

  data=$(cat)
  [[ -n $data ]] || return 0
  printf '%s\n' "$data"
  if mkdir -p "$(dirname "$file")" 2>/dev/null && printf '%s\n' "$data" >"$file.tmp" 2>/dev/null; then
    mv "$file.tmp" "$file" 2>/dev/null || rm -f "$file.tmp"
  fi
}

## Succeed when the cache FILE exists and was saved less than MINUTES ago.
## Usage: hasheous_cache_fresh FILE MINUTES
hasheous_cache_fresh() {
  [[ -n $(find "$1" -mmin "-$2" 2>/dev/null) ]]
}
