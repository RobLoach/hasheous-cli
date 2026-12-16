if [[ -z $hasheous_client_api_key ]]; then
  hasheous_fail 3 "search needs a Hasheous client API key, which Hasheous gives to registered apps; a TheGamesDB key won't work. Create one on hasheous.org, under an app's Client API Keys, then run: hasheous config set client_api_key"
fi

platforms=""
if [[ -n ${args[--platform]:-} ]]; then
  platforms=$(hasheous_thegamesdb_platforms "${args[--platform]}")
fi

json=$(hasheous_api GET "/MetadataProxy/TheGamesDB/Games/ByGameName$(hasheous_query name "${args[title]}" filter "$platforms" include platform page "${args[--page]}")")
hasheous_table "$json" '
  if (.data.games | length) > 0 then ["ID", "TITLE", "YEAR", "PLATFORM"] else empty end,
  (.include.platform.data // {}) as $platforms
  | (.data.games[]? | [.id, .game_title, (.release_date // "")[0:4], ($platforms[.platform | tostring].name // .platform)])'
hasheous_footer "$json" '
  if (.data.games | length) == 0 then "No results."
  else "\(.data.games | length) results" + (if .pages.next then ". More with --page \(.pages.current + 1)" else "" end)
  end'
