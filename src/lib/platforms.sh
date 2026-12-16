## Print a JSON array of every platform, fetching each page in turn.
hasheous_platforms_all() {
  local json platforms="[]" page=1 pages

  while :; do
    json=$(hasheous_api GET "/Lookup/Platforms$(hasheous_query PageNumber "$page" PageSize 1000)")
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
