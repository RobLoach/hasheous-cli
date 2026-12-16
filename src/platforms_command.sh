name=${args[name]:-}

if [[ -z $name ]]; then
  json=$(hasheous_api GET "/Lookup/Platforms$(hasheous_query PageNumber "${args[--page]}" PageSize "${args[--take]}")")
else
  # Hasheous can't search platforms, so fetch them all and filter them here,
  # then page through the matches.
  platforms=$(hasheous_platforms_all)
  json=$(jq -c --arg name "${name,,}" --argjson page "${args[--page]}" --argjson take "${args[--take]}" '
    map(select(.name // "" | ascii_downcase | contains($name))) as $matches
    | {
        objects: $matches[($page - 1) * $take:$page * $take],
        count: ($matches | length),
        pageNumber: $page,
        totalPages: ((($matches | length) + $take - 1) / $take | floor)
      }' <<<"$platforms")
fi

hasheous_table "$json" '
  if (.objects | length) > 0 then ["ID", "NAME", "METADATA"] else empty end,
  (.objects[] | [.id, .name, sources])'
hasheous_footer "$json" page_footer
