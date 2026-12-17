## Save the thumbnail for ROM, a file or hash, as the thumb command
## describes, or with --thegamesdb-id and no ROM, for that TheGamesDB game.
## With hasheous_thumb_skip_existing set, a file that exists already is
## skipped with a note, instead of being an error.
## Usage: hasheous_thumb [ROM]
hasheous_thumb() {
  local target=${1:-} id=${args[--thegamesdb-id]:-}
  local output=${args[--output]:-} dir=${args[--target]:-}
  local type="" body json name link base="" tmp

  if [[ -n $id ]]; then
    # Without a ROM, there's no game name to go on, so the file is named
    # after the ID and the kind of image, e.g. 136-boxart.jpg.
    name="TheGamesDB game $id"
    link=$(hasheous_thegamesdb_image_path "$id" "${args[--image]}" "game $id") || exit
    base=$id-${args[--image]}
  else
    # || exit keeps the exit status of a failure, as hasheous_thumb also
    # runs in a subshell when saving several, where Bash 4.3 exits 1 instead.
    type=$(hasheous_target_type "$target") || exit
    body=$(hasheous_target_body "$target" "$type") || exit
    json=$(hasheous_find "$(hasheous_query returnFields Attributes,Metadata)" "$body" hasheous_target_headerless "$target" "$type") || exit
    name=$(jq -r '.name // "thumbnail"' <<<"$json")
    if [[ ${args[--source]} == thegamesdb ]]; then
      link=$(hasheous_thegamesdb_image "$json" "${args[--image]}") || exit
    else
      link=$(jq -r 'first(.attributes[]? | select(.attributeType == "ImageId" and .link != null) | .link) // empty' <<<"$json")
    fi
    if [[ -z $link ]]; then
      hasheous_fail 5 "no thumbnail for $name"
    fi
  fi

  if [[ -n $output ]]; then
    if [[ $output != - && -e $output && -z ${args[--force]:-} ]]; then
      hasheous_fail 2 "$output already exists; add --force to replace it"
    fi
    hasheous_download "${link#/api/v1}" "$output"
    if [[ $output != - ]]; then
      echo "Saved the thumbnail for $name to $output"
    fi
    return
  fi

  # Without --output, name the file after the ROM, or the game for a hash,
  # and give it the extension the image's contents call for. A TheGamesDB
  # image adds its kind, e.g. game-screenshot.jpg, so it doesn't clash with
  # Hasheous's own image, or other kinds. --target sets the folder it goes in.
  if [[ -n $base ]]; then
    :
  elif [[ $type == file || $type == zip ]]; then
    base=${target##*/}
    base=${base%.*}
  else
    base=${name//\//-}
  fi
  if [[ -z $id && ${args[--source]} == thegamesdb ]]; then
    base+=-${args[--image]}
  fi

  tmp=$(mktemp)
  hasheous_download "${link#/api/v1}" "$tmp"
  output=$base.$(hasheous_image_extension "$tmp")
  if [[ -n $dir ]]; then
    if ! mkdir -p "$dir"; then
      rm -f "$tmp"
      hasheous_fail 2 "cannot create folder: $dir"
    fi
    output=${dir%/}/$output
  fi
  if [[ -e $output && -z ${args[--force]:-} ]]; then
    rm -f "$tmp"
    if [[ -n ${hasheous_thumb_skip_existing:-} ]]; then
      echo "Skipped $name: $output already exists"
      return
    fi
    hasheous_fail 2 "$output already exists; add --force to replace it"
  fi
  mv "$tmp" "$output"
  echo "Saved the thumbnail for $name to $output"
}
