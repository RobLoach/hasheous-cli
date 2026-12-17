# Bashly gives repeated arguments as one string of quoted words.
targets=()
eval "targets=(${args[rom]})"
dir=${args[--target]:-}

if [[ -n $dir && -e $dir && ! -d $dir ]]; then
  hasheous_fail 2 "not a folder: $dir"
fi

if [[ -n ${args[--thegamesdb-id]:-} ]]; then
  if ((${#targets[@]} > 0)); then
    hasheous_fail 2 "give a ROM or --thegamesdb-id, not both"
  fi
  hasheous_thumb
  return
fi

if ((${#targets[@]} == 0)); then
  hasheous_fail 2 "missing required argument: ROM, or --thegamesdb-id"
fi

if ((${#targets[@]} == 1)); then
  hasheous_thumb "${targets[0]}"
  return
fi

if [[ -n ${args[--output]:-} ]]; then
  hasheous_fail 2 "--output takes one ROM; use --target DIR to save several"
fi

# With several ROMs, one that fails is reported and skipped, as are images
# saved before, so running it again fills in what's missing.
hasheous_thumb_skip_existing=1
errors=$(mktemp)
status=0
for target in "${targets[@]}"; do
  hasheous_try hasheous_thumb "$target" 2>"$errors"
  if ((hasheous_try_status != 0)); then
    echo "hasheous: $target: $(hasheous_error_message "$errors")" >&2
    if ((status == 0 || status == 5)); then
      status=$hasheous_try_status
    fi
  fi
done
rm -f "$errors"
if ((status != 0)); then
  exit "$status"
fi
