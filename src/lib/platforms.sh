## Print a JSON array of every platform. They're kept in the cache folder for
## a day, as fetching them all takes a few seconds; --refresh fetches them
## again anyway.
hasheous_platforms_all() {
  local cache platforms

  cache=$(hasheous_cache_file platforms)
  if [[ -z ${args[--refresh]:-} && -n $(find "$cache" -mmin -1440 2>/dev/null) ]] && jq -e 'type == "array"' "$cache" >/dev/null 2>&1; then
    cat "$cache"
    return
  fi

  # Exit explicitly: set -e doesn't apply in the command substitutions this
  # runs in, and a pipe would hide the failure.
  platforms=$(hasheous_platforms_fetch) || exit
  hasheous_cache_write "$cache" <<<"$platforms"
}

## Print a JSON array of every platform, fetching each page in turn.
hasheous_platforms_fetch() {
  local json platforms="[]" page=1 pages

  while :; do
    json=$(hasheous_api GET "/Lookup/Platforms$(hasheous_query PageNumber "$page" PageSize 1000)") || exit
    # Through stdin, as the JSON is too big for a command line argument.
    platforms=$(printf '%s\n%s\n' "$platforms" "$json" | jq -cs '.[0] + .[1].objects')
    pages=$(jq -r '.totalPages // 1' <<<"$json")
    if ((page >= pages)); then
      break
    fi
    page=$((page + 1))
  done

  printf '%s\n' "$platforms"
}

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
  [[ -n $data ]] || return
  printf '%s\n' "$data"
  if mkdir -p "$(dirname "$file")" 2>/dev/null && printf '%s\n' "$data" >"$file.tmp" 2>/dev/null; then
    mv "$file.tmp" "$file" 2>/dev/null || rm -f "$file.tmp"
  fi
}
