target=${args[target]}
type=$(hasheous_target_type "$target")

if [[ $type == zip ]]; then
  hasheous_lookup_zip "$target"
else
  hasheous_lookup "$(hasheous_target_body "$target" "$type")" hasheous_target_headerless "$target" "$type"
fi
