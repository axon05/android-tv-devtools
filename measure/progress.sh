#!/bin/bash
# progress.sh <log file> <total steps> [step pattern]: a progress window on the desktop (zenity) for a long run,
# such as stress.sh. Counts the lines matching the pattern (default "frames/janky"), shows the latest "== " phase,
# and closes when "== done" appears.
LOG=$1; TOTAL=$2; PAT=${3:-frames/janky}
[ -n "$TOTAL" ] || { sed -n 2,4p "$0"; exit 2; }
(
while true; do
  done_steps=$(grep -cE "$PAT" "$LOG" 2>/dev/null)
  phase=$(grep -E "^== " "$LOG" 2>/dev/null | tail -1 | sed 's/== //')
  last=$(grep -E "$PAT" "$LOG" 2>/dev/null | tail -1 | awk '{print $1}')
  if grep -q "^== done" "$LOG" 2>/dev/null; then echo 100; echo "# Done: $done_steps of $TOTAL steps"; break; fi
  pct=$(( done_steps * 100 / TOTAL )); [ $pct -gt 99 ] && pct=99
  echo $pct; echo "# Load: ${phase:-starting} · last: ${last:--} ($done_steps of $TOTAL)"
  sleep 2
done
) | zenity --progress --title="TV test run" --width=520 --percentage=0 --auto-close --auto-kill 2>/dev/null
