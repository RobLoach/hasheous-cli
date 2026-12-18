dir=$(hasheous_cache_dir)
read -r matches misses < <(hasheous_cache_counts)

platforms="not cached"
if [[ -f $dir/platforms.json ]]; then
  platforms="cached"
  if ! hasheous_cache_fresh "$dir/platforms.json" 1440; then
    platforms+=", over a day old, so it will be fetched again"
  fi
fi

printf '%-11s %s\n' \
  "Folder:" "$dir" \
  "Lookups:" "$matches matched, kept for a week; $misses not found, kept for a day" \
  "Platforms:" "$platforms" \
  "Size:" "$(hasheous_cache_size "$dir")"
