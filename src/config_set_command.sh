key=${args[key]}
value=${args[value]:-}
file=${hasheous_config_file:-$(hasheous_config_candidates | head -n 1)}

if [[ -z ${args[value]+set} ]]; then
  if [[ -t 0 ]]; then
    case $key in
      api_key | client_api_key)
        read -r -s -p "${key//_/ }: " value
        echo >&2
        ;;
      url) read -r -p "Hasheous URL: " value ;;
      timeout) read -r -p "Timeout in seconds: " value ;;
      http_client) read -r -p "HTTP client (curl or wget): " value ;;
    esac
  else
    read -r value || true
  fi
fi

if [[ -z $value ]]; then
  hasheous_fail 2 "no value given for $key"
fi
if [[ $value == *$'\n'* ]]; then
  hasheous_fail 2 "$key cannot contain a line break"
fi
error=$(hasheous_config_validate "$key" "$value")
if [[ -n $error ]]; then
  hasheous_fail 2 "$key: $error"
fi

hasheous_config_write "$file" "$key" "$value"
echo "Saved $key to $file"

env_var=HASHEOUS_${key^^}
if [[ -n ${!env_var:-} ]]; then
  echo "Note: $env_var is set, and it overrides the config file." >&2
fi
