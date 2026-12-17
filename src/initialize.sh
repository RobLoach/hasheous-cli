## Runs when hasheous starts, before the command line is read.

# Bashly checks for Bash 4.2, but on 4.2 its checks of flags, such as
# --take being a number, are skipped without a word, so ask for 4.3.
if ((BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 3)); then
  printf 'hasheous: Bash 4.3 or newer is needed; this is Bash %s\n' "${BASH_VERSION%%(*}" >&2
  exit 1
fi

# Git Bash on Windows often runs Windows' own jq.exe, which ends lines with
# CRLF, leaving a stray carriage return in names and tables, unless told
# not to with --binary.
if [[ $OSTYPE == msys || $OSTYPE == cygwin ]] && jq --help 2>&1 | grep -q -- --binary; then
  jq() {
    command jq --binary "$@"
  }
fi
