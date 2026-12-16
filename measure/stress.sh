#!/bin/bash
# stress.sh <scenarios.sh> [phases]: runs the scenarios once per load phase and checks for crashes, ANRs and kills.
# phases: comma-separated from normal, cpu, ram, cpu+ram (default all four). See examples/axon-scenarios.sh.
# PROGRESS=1 also shows a progress window on the desktop (zenity).
source "$(dirname "$0")/../lib.sh"; need_pkg
[ -f "$1" ] || { sed -n 2,4p "$0"; exit 2; }
LOAD="$(dirname "$0")/../tv/load.sh"
# measure <label> <keys> [gap]: frames, janky, p50, p90, p99 over the keys.
measure() {
  ensure_remote
  tv shell dumpsys gfxinfo $PKG reset >/dev/null
  press "$2" "${3:-450}"
  printf "  %-22s frames/janky/p50/p90/p99: %s\n" "$1" "$(tv shell dumpsys gfxinfo $PKG | grep -E \
    'Total frames rendered|Janky frames:|50th percentile|90th percentile|99th percentile' | grep -v gpu | sed -E 's/.*: //' | tr '\n' ' ')"
}
source "$1"
type scenarios >/dev/null 2>&1 || { echo "$1 defines no scenarios function" >&2; exit 2; }
PHASES=${2:-normal,cpu,ram,cpu+ram}
if [ "$PROGRESS" = 1 ]; then
  log=$(mktemp); exec > >(tee "$log") 2>&1
  n=$(echo "$PHASES" | tr ',' '\n' | wc -l)
  "$(dirname "$0")/progress.sh" "$log" $(( ${STEPS:-6} * n )) "frames/janky" & 
fi
ram_on() { "$LOAD" apps; ( "$LOAD" ram >/dev/null 2>&1 ) & sleep 30; }
phase() { echo "== $1"; "$LOAD" state | sed 's/^/  /'; scenarios; "$LOAD" state | sed 's/^/  /'; "$LOAD" stop; sleep 3; }
tv logcat -c; tv logcat -b crash -c
for p in ${PHASES//,/ }; do
  case $p in
    normal) phase normal ;;
    cpu) "$LOAD" cpu; sleep 2; phase cpu ;;
    ram) ram_on; phase ram ;;
    cpu+ram) ram_on; "$LOAD" cpu; sleep 2; phase cpu+ram ;;
    *) echo "unknown phase $p" >&2 ;;
  esac
done
echo "== problems"
tv logcat -d | grep -E "ANR in $PKG|FATAL EXCEPTION|Process $PKG .*died|am_kill.*$PKG|lowmemorykiller.*$PKG" | head -20
tv logcat -b crash -d | head -20
echo "== done"
