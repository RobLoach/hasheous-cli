## Print a JSON array of every platform. They're kept in the cache folder for
## a day, as fetching them all takes a few seconds; --refresh fetches them
## again anyway.
hasheous_platforms_all() {
  local cache platforms

  cache=$(hasheous_cache_file platforms)
  if [[ -z ${args[--refresh]:-} ]] && hasheous_cache_fresh "$cache" 1440 && jq -e 'type == "array"' "$cache" >/dev/null 2>&1; then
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
