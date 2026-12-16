#!/bin/bash
# trace.sh <out.pftrace> <keys> [gap ms]: Perfetto trace of PKG while the phone remote presses keys.
# Read it with late_frames.py and slow_frames.py, or at https://ui.perfetto.dev.
source "$(dirname "$0")/../lib.sh"; need_pkg
[ -n "$2" ] || { sed -n 2,3p "$0"; exit 2; }
out=$1; keys=$2; gap=${3:-1100}
ms=$(( ${#keys} * (gap + 150) + 3000 ))
ensure_remote || exit 1
# The config goes in on stdin: perfetto may not read files from /data/local/tmp.
cfg=$(sed "s/@PKG@/$PKG/; s/@MS@/$ms/" "$(dirname "$0")/trace.cfg" | grep -v '^#')
( echo "$cfg" | tv shell "perfetto --txt -c - -o /data/misc/perfetto-traces/devtools.pftrace" 2>&1 | grep -iE "error|fail" ) & k=$!
sleep 1.5; press "$keys" "$gap"; wait $k
tv pull /data/misc/perfetto-traces/devtools.pftrace "$out" >/dev/null && echo "$out"
