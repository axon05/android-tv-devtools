#!/bin/bash
# nav.sh "<text>" [key]: presses key (default DPAD_DOWN) on the TV until the focused item shows <text>, then OK.
# Finds settings entries without fixed positions, for example: tv/nav.sh "Accessibility"
source "$(dirname "$0")/../lib.sh"
want=$1; key=${2:-DPAD_DOWN}
[ -n "$want" ] || { sed -n 2,3p "$0"; exit 2; }
focused() {
  tv shell uiautomator dump /data/local/tmp/ui.xml >/dev/null 2>&1
  tv shell cat /data/local/tmp/ui.xml | python3 -I -c '
import sys, xml.etree.ElementTree as E
for n in E.fromstring(sys.stdin.read()).iter("node"):
    if n.get("focused") == "true":
        print(" | ".join(m.get("text") for m in n.iter("node") if m.get("text"))); break'
}
for i in $(seq 1 25); do
  f=$(focused); echo "focus: $f"
  if echo "$f" | grep -qF -- "$want"; then tv shell input keyevent KEYCODE_DPAD_CENTER; sleep 1.5; exit 0; fi
  tv shell input keyevent KEYCODE_$key; sleep 0.4
done
exit 1
