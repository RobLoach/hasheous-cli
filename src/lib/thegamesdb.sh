## Print the API path of a TheGamesDB image of KIND, such as boxart, for the
## game in a /Lookup/ByHash response, or exit with an error when the game
## isn't in TheGamesDB or has no image of that kind. Box art is the front.
## Usage: hasheous_thegamesdb_image JSON KIND
hasheous_thegamesdb_image() {
  local id

  id=$(jq -r "$(hasheous_jq_defs) first(mapped[] | select(.source == \"TheGamesDb\") | .id) // empty" <<<"$1")
  if [[ -z $id ]]; then
    hasheous_fail 5 "$(jq -r '.name // "this ROM"' <<<"$1") isn't in TheGamesDB"
  fi
  hasheous_thegamesdb_image_path "$id" "$2" "$(jq -r '.name // "this ROM"' <<<"$1")"
}

## Print the API path of a TheGamesDB image of KIND for the TheGamesDB game
## ID, or exit with an error naming the game as NAME when it has none.
## Usage: hasheous_thegamesdb_image_path ID KIND NAME
hasheous_thegamesdb_image_path() {
  local images file

  images=$(hasheous_api GET "/MetadataProxy/TheGamesDB/Games/Images$(hasheous_query id "$1" pageSize 50)")
  file=$(jq -r --arg id "$1" --arg kind "$2" '
    [.data.images[$id][]? | select(.type == $kind)]
    | (map(select(.side == "front")) + .)
    | first.filename // empty' <<<"$images")
  if [[ -z $file ]]; then
    hasheous_fail 5 "no $2 for $3 in TheGamesDB"
  fi

  echo "/MetadataProxy/TheGamesDB/Images/original/$file"
}

## Print the TheGamesDB IDs, comma-separated, of the platforms whose name
## contains NAME, or exit with an error when none do.
## Usage: hasheous_thegamesdb_platforms NAME
hasheous_thegamesdb_platforms() {
  local platforms ids

  platforms=$(hasheous_platforms_all)
  ids=$(jq -r --arg name "${1,,}" "$(hasheous_jq_defs)"'
    [.[] | select(.name // "" | ascii_downcase | contains($name)) | mapped[] | select(.source == "TheGamesDb") | .id]
    | unique | join(",")' <<<"$platforms")
  if [[ -z $ids ]]; then
    hasheous_fail 5 "no platform in TheGamesDB matches: $1"
  fi
  echo "$ids"
}
