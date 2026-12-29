## Downloads the latest hasheous from GitHub, the same file the README
## installs, and puts it in place of this one. When the download fails, or
## isn't a hasheous script, this one is left as it was.

local hasheous_url=https://raw.githubusercontent.com/robloach/hasheous-cli/HEAD
local hasheous_api_key="" hasheous_client_api_key="" hasheous_redirects=5
local self=$0 link dir tmp new

# Replace the file a symlink points to, not the symlink.
while [[ -L $self ]]; do
  link=$(readlink "$self")
  if [[ $link == /* ]]; then
    self=$link
  else
    self=$(dirname "$self")/$link
  fi
done

dir=$(dirname "$self")

# mise keeps the version it installed, and would put it back, so leave it to
# mise. Its installs are in mise/installs/, or next to a .mise.backend.toml
# when MISE_DATA_DIR moves them.
if [[ $self == */mise/installs/* || -f $(dirname "$dir")/.mise.backend.toml ]]; then
  hasheous_die "$self was installed with mise, so update it with: mise upgrade"
fi

# The download goes next to hasheous, so moving it into place is one step.
if [[ ! -w $dir ]]; then
  hasheous_die "can't write to $dir, so $self can't be updated. Run hasheous update as a user who can."
fi
tmp=$(mktemp -d "$dir/.hasheous.XXXXXX")
# shellcheck disable=SC2064 # expand $tmp now; it is local to this function
trap "rm -rf '$tmp'" EXIT

hasheous_fetch GET "$hasheous_url/hasheous" "$tmp"
hasheous_body=""
if [[ $hasheous_status != 2?? && -f $tmp/body ]]; then
  hasheous_body=$(<"$tmp/body")
fi
hasheous_check_status

new=$(sed -n 's/^ *declare -g version="\(.*\)"$/\1/p' "$tmp/body")
if [[ $(head -n 1 "$tmp/body") != '#!/usr/bin/env bash' || -z $new ]] || ! bash -n "$tmp/body" 2>/dev/null; then
  hasheous_die "the download from $hasheous_url/hasheous isn't a hasheous script, so $self was left as it was"
fi

if cmp -s "$tmp/body" "$self"; then
  echo "hasheous $new is up to date"
else
  chmod 755 "$tmp/body"
  mv -f "$tmp/body" "$self"
  echo "Updated $self to hasheous $new"
fi
rm -rf "$tmp"
trap - EXIT
