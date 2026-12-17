# Bashly gives repeated arguments as one string of quoted words.
targets=()
eval "targets=(${args[target]})"

if ((${#targets[@]} > 1)); then
  hasheous_lookup_many "${targets[@]}"
  return
fi

target=${targets[0]}
type=$(hasheous_target_type "$target")
if [[ $type == zip ]]; then
  hasheous_lookup_zip "$target"
else
  body=$(hasheous_target_body "$target" "$type")
  hasheous_lookup "$body" hasheous_target_headerless "$target" "$type"
fi
