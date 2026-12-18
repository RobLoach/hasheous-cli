dir=$(hasheous_cache_dir)
read -r matches misses < <(hasheous_cache_counts)
lookups=$((matches + misses))

# Without --lookups or --platforms, clear both.
if [[ -z ${args[--lookups]:-} && -z ${args[--platforms]:-} ]]; then
  args[--lookups]=1
  args[--platforms]=1
fi

cleared=()
if [[ -n ${args[--lookups]:-} ]]; then
  rm -rf "$dir/lookups"
  if ((lookups > 0)); then
    cleared+=("$lookups cached lookup$( ((lookups == 1)) || echo s)")
  fi
fi
if [[ -n ${args[--platforms]:-} ]]; then
  if [[ -f $dir/platforms.json ]]; then
    cleared+=("the platform list")
  fi
  rm -f "$dir/platforms.json"
fi
rmdir "$dir" 2>/dev/null || true

if ((${#cleared[@]} == 0)); then
  echo "Nothing to clear in $dir"
elif ((${#cleared[@]} == 1)); then
  echo "Cleared ${cleared[0]} from $dir"
else
  echo "Cleared ${cleared[0]} and ${cleared[1]} from $dir"
fi
