#!/bin/bash
# walk.sh <steps.sh> [out dir]: walks through the app with the phone remote under full load (four busy cores,
# about 1.2 GB held, streaming apps in memory) and saves a screenshot after every step. WALK_LOAD=none skips
# the load.
# See examples/axon-walk.sh. Afterwards it reports whether the app's process survived, and any crash or ANR.
source "$(dirname "$0")/../lib.sh"; need_pkg
[ -f "$1" ] || { sed -n 2,5p "$0"; exit 2; }
OUT=${2:-walk}; mkdir -p "$OUT"; rm -f "$OUT"/*.png
LOAD="$(dirname "$0")/../tv/load.sh"
n=0
# shot <name>: a screenshot of the TV as <out>/<nn>-<name>.png.
shot() { n=$((n + 1)); f=$(printf "%s/%02d-%s.png" "$OUT" $n "$1"); tv exec-out screencap -p > "$f"; echo "  $f"; }
back() { press B 300; sleep 0.7; }
source "$1"
type steps >/dev/null 2>&1 || { echo "$1 defines no steps function" >&2; exit 2; }
if [ "$WALK_LOAD" != none ]; then
  "$LOAD" apps; ( "$LOAD" ram >/dev/null 2>&1 ) & sleep 30; "$LOAD" cpu
fi
"$LOAD" state
tv logcat -c; pid0=$(tv shell pidof $PKG)
ensure_remote
steps
"$LOAD" stop
pid1=$(tv shell pidof $PKG)
echo "$PKG pid before $pid0, after $pid1$([ "$pid0" = "$pid1" ] && echo " (survived)")"
tv logcat -d | grep -E "ANR in $PKG|FATAL EXCEPTION|Process $PKG .*died|am_kill.*$PKG" | head
