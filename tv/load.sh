#!/bin/bash
# load.sh cpu|ram|apps|stop|state: loads the TV like a busy low-end device.
#   cpu    four busy loops, one per core
#   ram    holds about RAM_MB (default 1200) MB in a pipe; keep this script running, it holds the memory
#          until stopped (Ctrl+C or load.sh stop from another shell)
#   apps   opens the big streaming apps once, so they sit in memory (APPS overrides the list)
#   stop   ends the CPU and RAM load
#   state  free memory, and PKG's process with its OOM score if PKG is set
source "$(dirname "$0")/../lib.sh"
APPS=${APPS:-"com.netflix.ninja com.disney.disneyplus com.amazon.amazonvideo.livingroom com.google.android.youtube.tv"}
case "$1" in
  cpu) for i in 1 2 3 4; do tv shell 'nohup sh -c "yes > /dev/null" >/dev/null 2>&1 &'; done ;;
  ram) # A plain nohup dies with the adb shell, so the shell stays open while the memory is held.
       echo "holding ${RAM_MB:-1200} MB until load.sh stop"
       tv shell "(head -c ${RAM_MB:-1200}000000 /dev/zero; sleep 3600) | tail > /dev/null" ;;
  apps) for p in $APPS; do start_app $p; sleep 7; done; tv shell input keyevent KEYCODE_HOME ;;
  stop) tv shell 'pkill yes; pkill tail; pkill head; pkill -f "sleep 3600"' 2>/dev/null; true ;;
  state) tv shell cat /proc/meminfo | awk '/MemAvailable/{printf "available %d MB\n", $2/1024}'
         if [ -n "$PKG" ]; then pid=$(tv shell pidof $PKG | awk '{print $1}')
           echo "$PKG pid ${pid:-none}, oom_score_adj $([ -n "$pid" ] && tv shell cat /proc/$pid/oom_score_adj)"; fi ;;
  *) sed -n 2,9p "$0"; exit 2 ;;
esac
