## Resolve the settings from flags, environment variables, and the config
## file, in that order of precedence, falling back to defaults.
##
## Sets these globals:
##   hasheous_config_file               config file in use, or empty
##   hasheous_url                       server URL (default: https://hasheous.org)
##   hasheous_api_key                   API key, only needed for submissions
##   hasheous_client_api_key            client API key, needed for search
##   hasheous_timeout                   seconds to wait for each request
##   hasheous_http_client               curl or wget
##
## Usage: hasheous_settings_resolve [lenient]
##   lenient is for `config set`, which may create the config file or fix a
##   bad value in it, and `config show`, which shows the settings before
##   saying what is wrong with them. Neither a missing file nor a bad value
##   stops them.
hasheous_settings_resolve() {
  hasheous_config_locate
  hasheous_config_url=""
  hasheous_config_api_key=""
  hasheous_config_client_api_key=""
  hasheous_config_timeout=""
  hasheous_config_http_client=""
  if [[ -f $hasheous_config_file ]] && { [[ -r $hasheous_config_file ]] || [[ ${1:-} != lenient ]]; }; then
    hasheous_config_read "$hasheous_config_file"
  fi

  if [[ ${1:-} != lenient ]]; then
    hasheous_config_check
  fi

  # The first value that isn't empty wins: flag, then environment, then file.
  hasheous_url=${args[--url]:-${HASHEOUS_URL:-$hasheous_config_url}}
  hasheous_api_key=${args[--api-key]:-${HASHEOUS_API_KEY:-$hasheous_config_api_key}}
  hasheous_client_api_key=${args[--client-api-key]:-${HASHEOUS_CLIENT_API_KEY:-$hasheous_config_client_api_key}}
  hasheous_timeout=${HASHEOUS_TIMEOUT:-${hasheous_config_timeout:-30}}
  hasheous_http_client=${HASHEOUS_HTTP_CLIENT:-${hasheous_config_http_client:-${deps[http_client]##*/}}}

  hasheous_url=${hasheous_url%/}
  hasheous_url=${hasheous_url%/api/v1}
  hasheous_url=${hasheous_url:-https://hasheous.org}

  if [[ ${1:-} != lenient && $hasheous_http_client == wget ]]; then
    hasheous_require_gnu_wget
  fi
}

## Exit with an error when a --config or HASHEOUS_CONFIG file doesn't exist, or
## the config file has a bad value. Bashly checks flags and environment
## variables, but not the config file.
hasheous_config_check() {
  local key var error

  if [[ -n $hasheous_config_file && ! -f $hasheous_config_file ]]; then
    hasheous_fail 3 "config file not found: $hasheous_config_file"
  fi
  if [[ -n $hasheous_config_file && -f $hasheous_config_file && ! -r $hasheous_config_file ]]; then
    hasheous_fail 3 "cannot read config file: $hasheous_config_file"
  fi

  for key in url timeout http_client; do
    var=hasheous_config_$key
    error=$(hasheous_config_validate "$key" "${!var}")
    if [[ -n $error ]]; then
      hasheous_fail 3 "$key in $hasheous_config_file: $error"
    fi
  done
}

## Print why VALUE isn't valid for config KEY, or nothing when it is. An empty
## value is valid, because it means the key isn't set.
## Usage: hasheous_config_validate KEY VALUE
hasheous_config_validate() {
  if [[ -z $2 ]]; then
    return
  fi

  case $1 in
    url) validate_url "$2" ;;
    timeout) validate_positive_integer "$2" ;;
    http_client) validate_http_client "$2" ;;
  esac
}

## Find the config file and store its path in hasheous_config_file, or leave it
## empty when there is none. A --config or HASHEOUS_CONFIG path is used even
## when it doesn't exist; hasheous_config_check reports that.
hasheous_config_locate() {
  local explicit=${args[--config]:-${HASHEOUS_CONFIG:-}}
  local candidate candidates

  hasheous_config_file=""
  if [[ -n $explicit ]]; then
    hasheous_config_file=$explicit
    return
  fi

  # Read every candidate before checking them. Returning from a loop that
  # reads hasheous_config_candidates directly can leave its printf writing
  # to a closed pipe, which prints "Broken pipe" to stderr.
  mapfile -t candidates < <(hasheous_config_candidates)
  for candidate in "${candidates[@]}"; do
    if [[ -f $candidate ]]; then
      hasheous_config_file=$candidate
      return
    fi
  done
}

## Print the default config file locations, in the order they are searched.
hasheous_config_candidates() {
  local base=${XDG_CONFIG_HOME:-$HOME/.config}

  printf '%s\n' "$base/hasheous/hasheous-cli.yaml" "$base/hasheous-cli.yaml" "$HOME/.hasheous-cli.yaml"
}

## Read the settings from a YAML config file into hasheous_config_url,
## hasheous_config_api_key, hasheous_config_client_api_key,
## hasheous_config_timeout, and hasheous_config_http_client.
## Values are assigned as plain strings and never evaluated, so the file
## cannot run code. Unknown keys are ignored.
hasheous_config_read() {
  local line key value

  [[ -r $1 ]] || hasheous_fail 3 "cannot read config file: $1"

  while IFS= read -r line; do
    key=${line%%=*}
    value=${line#*=}
    value=${value#\"}
    value=${value%\"}
    value=${value%"${value##*[![:space:]]}"}

    case $key in
      url) hasheous_config_url=$value ;;
      api_key) hasheous_config_api_key=$value ;;
      client_api_key) hasheous_config_client_api_key=$value ;;
      timeout) hasheous_config_timeout=$value ;;
      http_client) hasheous_config_http_client=$value ;;
    esac
  done < <(yaml_load "$1")
}

## Set a top-level KEY to VALUE in a YAML config file, replacing an existing
## KEY line or appending one. Other lines, including comments, are kept.
## The file is created if needed, and made readable only by you before
## anything is written, because it holds the API key.
## Usage: hasheous_config_write FILE KEY VALUE
hasheous_config_write() {
  local file=$1 key=$2 value=$3
  local line found="" lines=()

  if [[ -f $file ]]; then
    while IFS= read -r line || [[ -n $line ]]; do
      if [[ $line =~ ^${key}[[:space:]]*: ]]; then
        if [[ -n $found ]]; then
          continue
        fi
        line="$key: $value"
        found=1
      fi
      lines+=("$line")
    done <"$file"
  fi

  if [[ -z $found ]]; then
    lines+=("$key: $value")
  fi

  (
    umask 077
    mkdir -p "$(dirname "$file")"
    : >>"$file"
  )
  chmod 600 "$file"
  printf '%s\n' "${lines[@]}" >"$file"
}
