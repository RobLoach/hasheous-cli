target=${args[rom]}
output=${args[--output]:-}
dir=${args[--target]:-}
type=$(hasheous_target_type "$target")

if [[ -n $dir && -e $dir && ! -d $dir ]]; then
  hasheous_fail 2 "not a folder: $dir"
fi

json=$(hasheous_find "$(hasheous_query returnFields Attributes,Metadata)" "$(hasheous_target_body "$target" "$type")" hasheous_target_headerless "$target" "$type")
name=$(jq -r '.name // "thumbnail"' <<<"$json")
if [[ ${args[--source]} == thegamesdb ]]; then
  link=$(hasheous_thegamesdb_image "$json" "${args[--image]}")
else
  link=$(jq -r 'first(.attributes[]? | select(.attributeType == "ImageId" and .link != null) | .link) // empty' <<<"$json")
fi
if [[ -z $link ]]; then
  hasheous_fail 5 "no thumbnail for $name"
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

# Without --output, name the file after the ROM, or the game for a hash, and
# give it the extension the image's contents call for. --target sets the
# folder it goes in.
if [[ $type == file || $type == zip ]]; then
  base=${target##*/}
  base=${base%.*}
else
  base=${name//\//-}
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
  hasheous_fail 2 "$output already exists; add --force to replace it"
fi
mv "$tmp" "$output"
echo "Saved the thumbnail for $name to $output"
