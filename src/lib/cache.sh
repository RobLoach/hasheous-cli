## Print the path of the cache file for NAME, for the server in use, e.g.
## ~/.cache/hasheous/hasheous.org/platforms.json.
## Usage: hasheous_cache_file NAME
hasheous_cache_file() {
  local server=${hasheous_url#*://}

  printf '%s/hasheous/%s/%s.json\n' "${XDG_CACHE_HOME:-$HOME/.cache}" "${server//[^a-zA-Z0-9.-]/_}" "$1"
}

## Copy stdin to stdout, and save it to the cache FILE. A cache that can't be
## written is skipped, as is stdin that is empty.
## Usage: hasheous_cache_write FILE
hasheous_cache_write() {
  local file=$1 data

  data=$(cat)
  [[ -n $data ]] || return 0
  printf '%s\n' "$data"
  if mkdir -p "$(dirname "$file")" 2>/dev/null && printf '%s\n' "$data" >"$file.tmp" 2>/dev/null; then
    mv "$file.tmp" "$file" 2>/dev/null || rm -f "$file.tmp"
  fi
}

## Succeed when the cache FILE exists and was saved less than MINUTES ago.
## Usage: hasheous_cache_fresh FILE MINUTES
hasheous_cache_fresh() {
  [[ -n $(find "$1" -mmin "-$2" 2>/dev/null) ]]
}

## Print the cache folder for the server in use.
hasheous_cache_dir() {
  local file

  file=$(hasheous_cache_file x)
  echo "${file%/*}"
}

## Print how much space FILE or folder takes, e.g. "12 KB" or "2.7 MB".
## Usage: hasheous_cache_size PATH
hasheous_cache_size() {
  local kb

  kb=$(du -sk "$1" 2>/dev/null | cut -f 1) || true
  kb=${kb:-0}
  if ((kb < 1024)); then
    echo "$kb KB"
  else
    echo "$((kb / 1024)).$((kb % 1024 * 10 / 1024)) MB"
  fi
}

## Print how many lookups are cached: those that matched, then those that
## didn't, separated by a space.
hasheous_cache_counts() {
  local dir

  dir=$(hasheous_cache_dir)/lookups
  echo "$(find "$dir" -name '*.json' 2>/dev/null | wc -l | tr -d ' ') $(find "$dir" -name '*.miss' 2>/dev/null | wc -l | tr -d ' ')"
}
