api_key="not set"
if [[ -n $hasheous_api_key ]]; then
  api_key="****"
  if ((${#hasheous_api_key} > 8)); then
    api_key="${hasheous_api_key:0:4}...${hasheous_api_key: -4}"
  fi
fi

timeout=$hasheous_timeout
if [[ $timeout =~ ^[0-9]+$ ]]; then
  timeout+=s
fi

printf '%-13s %s\n' \
  "Config file:" "${hasheous_config_file:-none found}" \
  "URL:" "${hasheous_url:-not set}" \
  "API key:" "$api_key" \
  "Timeout:" "$timeout" \
  "HTTP client:" "$hasheous_http_client"

# Other commands stop at a missing or bad config file without showing
# anything, so check it only after showing the settings.
hasheous_config_check
