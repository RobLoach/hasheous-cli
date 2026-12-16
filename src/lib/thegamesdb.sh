## Print the API path of a TheGamesDB image of KIND, such as boxart, for the
## game in a /Lookup/ByHash response, or exit with an error when the game
## isn't in TheGamesDB or has no image of that kind. Box art is the front.
## Usage: hasheous_thegamesdb_image JSON KIND
hasheous_thegamesdb_image() {
  local id images file

  id=$(jq -r "$(hasheous_jq_defs) first(mapped[] | select(.source == \"TheGamesDb\") | .id) // empty" <<<"$1")
  if [[ -z $id ]]; then
    hasheous_fail 5 "$(jq -r '.name // "this ROM"' <<<"$1") isn't in TheGamesDB"
  fi

  images=$(hasheous_api GET "/MetadataProxy/TheGamesDB/Games/Images$(hasheous_query id "$id" pageSize 50)")
  file=$(jq -r --arg id "$id" --arg kind "$2" '
    [.data.images[$id][]? | select(.type == $kind)]
    | (map(select(.side == "front")) + .)
    | first.filename // empty' <<<"$images")
  if [[ -z $file ]]; then
    hasheous_fail 5 "no $2 for $(jq -r '.name // "this ROM"' <<<"$1") in TheGamesDB"
  fi

  echo "/MetadataProxy/TheGamesDB/Images/original/$file"
}
