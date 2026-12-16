## Send a request to the Hasheous API and print the response body. Exits with
## an error when the server cannot be reached, returns a non-2xx status, or
## returns something other than JSON, such as a proxy's login page.
## Usage: hasheous_api METHOD PATH [JSON_BODY]
hasheous_api() {
  hasheous_request "$@"
  hasheous_response
}

## Print the JSON body of the last hasheous_request, or exit with an error
## like hasheous_api's.
hasheous_response() {
  hasheous_check_status

  if [[ -z $hasheous_body ]]; then
    return
  fi
  if ! jq empty <<<"$hasheous_body" 2>/dev/null; then
    hasheous_die "$hasheous_url did not answer with JSON. Check that the URL points at Hasheous itself, not a login page or another service."
  fi
  printf '%s\n' "$hasheous_body"
}

## Download PATH from the Hasheous API into FILE, or to stdout when FILE is
## -. Exits with an error like hasheous_api's when the download fails, and
## leaves FILE alone. Images are often redirected to another host, so this
## follows redirects, and sends no API keys, which images don't need.
## Usage: hasheous_download PATH FILE
hasheous_download() {
  local path=$1 file=$2
  local tmp hasheous_api_key="" hasheous_client_api_key="" hasheous_redirects=5

  tmp=$(mktemp -d)
  # shellcheck disable=SC2064 # expand $tmp now; it is local to this function
  trap "rm -rf '$tmp'" EXIT
  hasheous_fetch GET "$hasheous_url/api/v1$path" "$tmp"

  hasheous_body=""
  if [[ $hasheous_status != 2?? && -f $tmp/body ]]; then
    hasheous_body=$(<"$tmp/body")
  fi
  hasheous_check_status

  if [[ $file == - ]]; then
    cat "$tmp/body"
  else
    mv "$tmp/body" "$file"
  fi
  rm -rf "$tmp"
  trap - EXIT
}

## Exit with an error unless hasheous_status is a 2xx status.
hasheous_check_status() {
  case $hasheous_status in
    2??) ;;
    000) hasheous_fail 6 "$(hasheous_connect_error)" ;;
    401 | 403) hasheous_fail 4 "$(hasheous_http_error)" ;;
    404) hasheous_fail 5 "$(hasheous_http_error)" ;;
    429) hasheous_fail 7 "$(hasheous_http_error)" ;;
    *) hasheous_die "$(hasheous_http_error)" ;;
  esac
}

## Send a request to the Hasheous API without exiting on failure.
## Sets hasheous_status (HTTP status, or 000 when the server could not be
## reached), hasheous_body, and hasheous_error (the HTTP client's error text).
## Usage: hasheous_request METHOD PATH [JSON_BODY]
hasheous_request() {
  local method=$1 path=$2 body=${3:-}
  local tmp

  tmp=$(mktemp -d)
  # shellcheck disable=SC2064 # expand $tmp now; it is local to this function
  trap "rm -rf '$tmp'" EXIT
  if [[ -n $body ]]; then
    printf '%s' "$body" >"$tmp/request"
  fi

  hasheous_fetch "$method" "$hasheous_url/api/v1$path" "$tmp"

  hasheous_body=""
  if [[ -f $tmp/body ]]; then
    hasheous_body=$(<"$tmp/body")
  fi
  rm -rf "$tmp"
  trap - EXIT
}

## Send a request with curl or wget, saving the response in TMP/body and
## sending TMP/request as the body when it exists. When Hasheous answers 429
## because too many requests were made, this waits as long as it asks, or 2,
## 4, then 8 seconds, and tries again, up to 3 times. It doesn't wait more
## than a minute; hasheous_check_status reports the 429 instead.
## Usage: hasheous_fetch METHOD URL TMP
hasheous_fetch() {
  local attempt wait

  for ((attempt = 1; ; attempt++)); do
    if [[ $hasheous_http_client == wget ]]; then
      hasheous_request_wget "$@"
    else
      hasheous_request_curl "$@"
    fi

    if [[ $hasheous_status != 429 ]] || ((attempt > 3)); then
      return
    fi
    wait=$(hasheous_retry_after "$3/body")
    wait=${wait:-$((2 ** attempt))}
    if ((wait > 60)); then
      return
    fi
    printf 'hasheous: Hasheous is limiting how many requests can be made; trying again in %ss\n' "$wait" >&2
    sleep "$wait"
  done
}

## Print how many seconds a 429 response in FILE asks to wait, or nothing
## when it doesn't say.
## Usage: hasheous_retry_after FILE
hasheous_retry_after() {
  local wait

  wait=$(jq -r '.retryAfterSeconds // empty' "$1" 2>/dev/null) || true
  if [[ $wait =~ ^[0-9]+$ ]]; then
    echo "$wait"
  fi
}

## The API key and request body are passed through files rather than the
## command line, so the key does not show up in `ps` output and large bodies
## do not hit the argument length limit. Lookups don't need a key, so it is
## only sent when one is set.
hasheous_request_curl() {
  local method=$1 url=$2 tmp=$3
  local options=(-sS -X "$method" -o "$tmp/body" -w '%{http_code}' --max-time "$hasheous_timeout" -H 'Accept: application/json')

  if ((${hasheous_redirects:-0} > 0)); then
    options+=(-L --max-redirs "$hasheous_redirects")
  fi

  if [[ -f $tmp/request ]]; then
    options+=(-H 'Content-Type: application/json' --data-binary "@$tmp/request")
  fi

  printf '%s' "${hasheous_api_key:+X-API-Key: $hasheous_api_key$'\n'}${hasheous_client_api_key:+X-Client-API-Key: $hasheous_client_api_key$'\n'}" >"$tmp/headers"
  hasheous_status=$(curl "${options[@]}" -H "@$tmp/headers" "$url" 2>"$tmp/error") || true
  hasheous_error=$(<"$tmp/error")
  hasheous_error=${hasheous_error#curl: (*) }
}

## wget reads its config file twice, so the API key goes in a temporary
## wgetrc inside the private temp directory instead of a pipe.
## wget retries up to 20 times by default, which could send a POST twice, so
## it gets one try.
hasheous_request_wget() {
  local method=$1 url=$2 tmp=$3
  local options=(-nv -S -O "$tmp/body" --content-on-error --max-redirect="${hasheous_redirects:-0}" --tries=1 --timeout="$hasheous_timeout" --method="$method" --header='Accept: application/json')

  if [[ -f $tmp/request ]]; then
    options+=(--header='Content-Type: application/json' --body-file="$tmp/request")
  fi

  printf '%s' "${hasheous_api_key:+header = X-API-Key: $hasheous_api_key$'\n'}${hasheous_client_api_key:+header = X-Client-API-Key: $hasheous_client_api_key$'\n'}" >"$tmp/wgetrc"
  wget --config="$tmp/wgetrc" "${options[@]}" "$url" 2>"$tmp/error" || true

  hasheous_status=$(sed -n 's/^ *HTTP\/[0-9.]* \([0-9][0-9][0-9]\).*/\1/p' "$tmp/error" | tail -n 1)
  hasheous_status=${hasheous_status:-000}
  hasheous_error=$(grep -v '^ ' "$tmp/error" | tail -n 1) || true
}

## Exit with an error unless wget is GNU Wget 1.15 or newer, which
## hasheous_request_wget needs for --method and --body-file. BusyBox wget,
## common on Alpine, routers, and NAS boxes, has neither.
hasheous_require_gnu_wget() {
  local version

  version=$(wget --version 2>/dev/null | head -n 1) || true
  if [[ ! $version =~ ^GNU\ Wget\ ([0-9]+)\.([0-9]+) ]] || ((BASH_REMATCH[1] == 1 && BASH_REMATCH[2] < 15)); then
    hasheous_die "wget must be GNU Wget 1.15 or newer; install curl or GNU Wget"
  fi
}

## Print the message in a response from Hasheous, or nothing when it has none.
## Errors are a JSON string, such as a hash that isn't found, ASP.NET problem
## details with "title" and "detail", or plain text.
hasheous_message() {
  if jq empty <<<"$1" 2>/dev/null; then
    jq -r 'if type == "string" then . elif type == "object" then .detail // .title // .message // .error // empty else empty end' <<<"$1" 2>/dev/null || true
  elif [[ $1 != *"<"* ]]; then
    printf '%s' "${1:0:200}"
  fi
}

## Describe a failed response, using the server's message when it sent one.
hasheous_http_error() {
  local message wait

  message=$(hasheous_message "$hasheous_body")
  printf 'HTTP %s%s' "$hasheous_status" "${message:+: $message}"

  case $hasheous_status in
    401 | 403) printf '\nCheck that your API key and client API key are correct (hasheous config show).' ;;
    3??) printf '\nThe server redirected the request. Check the URL, e.g. http vs https.' ;;
    429)
      wait=$(jq -r '.retryAfterSeconds // empty' <<<"$hasheous_body" 2>/dev/null) || true
      printf '\nHasheous limits how many requests can be made. Try again%s, or make fewer requests at once.' "${wait:+ in ${wait}s}"
      ;;
  esac
}

## Describe a request that got no response at all.
hasheous_connect_error() {
  printf 'could not reach %s%s' "$hasheous_url" "${hasheous_error:+: $hasheous_error}"

  if [[ ${hasheous_error,,} == *"timed out"* ]]; then
    printf '\nGave up after %ss. To wait longer, set HASHEOUS_TIMEOUT or run: hasheous config set timeout SECONDS' "$hasheous_timeout"
  fi
}

## Build a URL query string from key/value pairs, skipping empty values.
## Usage: hasheous_query PageNumber 2 PageSize 20   # ?PageNumber=2&PageSize=20
hasheous_query() {
  local query="" separator="?"

  while (($# >= 2)); do
    if [[ -n $2 ]]; then
      query+="$separator$1=$(jq -rn --arg value "$2" '$value | @uri')"
      separator="&"
    fi
    shift 2
  done

  printf '%s' "$query"
}
