#!/bin/bash
# frames.sh <keys> [gap ms] [label]: presses keys on the phone remote and prints PKG's frames over them:
# frames, janky frames, 50th, 90th and 99th percentile (dumpsys gfxinfo).
source "$(dirname "$0")/../lib.sh"; need_pkg
[ -n "$1" ] || { sed -n 2,3p "$0"; exit 2; }
ensure_remote || exit 1
tv shell dumpsys gfxinfo $PKG reset >/dev/null
press "$1" "${2:-450}" || exit 1
printf "%-24s %s\n" "${3:-$1}" "$(tv shell dumpsys gfxinfo $PKG | grep -E 'Total frames rendered|Janky frames:|50th percentile|90th percentile|99th percentile' \
  | grep -v gpu | sed -E 's/.*: //' | tr '\n' ' ')"
