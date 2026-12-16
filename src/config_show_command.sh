## Print KEY with all but its first and last four characters hidden.
mask() {
  if [[ -z $1 ]]; then
    echo "not set"
  elif ((${#1} > 8)); then
    echo "${1:0:4}...${1: -4}"
  else
    echo "****"
  fi
}

timeout=$hasheous_timeout
if [[ $timeout =~ ^[0-9]+$ ]]; then
  timeout+=s
fi

printf '%-15s %s\n' \
  "Config file:" "${hasheous_config_file:-none found}" \
  "URL:" "${hasheous_url:-not set}" \
  "API key:" "$(mask "$hasheous_api_key")" \
  "Client API key:" "$(mask "$hasheous_client_api_key")" \
  "Timeout:" "$timeout" \
  "HTTP client:" "$hasheous_http_client"

# Other commands stop at a missing or bad config file without showing
# anything, so check it only after showing the settings.
hasheous_config_check
