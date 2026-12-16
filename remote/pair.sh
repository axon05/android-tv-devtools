#!/bin/bash
# pair.sh: pairs the phone remote with the TV and confirms both pairing dialogs over adb, then lets the TV connect.
# Needs bt-remote installed on the phone and bttool.dex in /data/local/tmp on the TV (see bt-remote/README.md).
source "$(dirname "$0")/../lib.sh"
TV_ADDR=$(tv shell settings get secure bluetooth_address | tr -d '\r')
phone shell input keyevent KEYCODE_HOME; tv shell input keyevent KEYCODE_HOME; sleep 1
remote_cmd --es cmd pair --es addr "$TV_ADDR"
tv_ok=0; phone_ok=0
# Wait for the bond itself: depending on the devices, one or both dialogs may not appear.
for i in $(seq 1 45); do
  [ -n "$(remote_addr)" ] && break
  # The TV's dialog: OK only once it has focus, or OK lands on whatever app is open.
  if [ $tv_ok = 0 ] && tv shell dumpsys window | grep mCurrentFocus | grep -qi "pairing\|btservices"; then
    tv shell input keyevent KEYCODE_DPAD_CENTER; tv_ok=1; fi
  # The phone's dialog: tap its pair button (English or German).
  if [ $phone_ok = 0 ]; then
    b=$(phone shell "uiautomator dump /data/local/tmp/ui.xml >/dev/null 2>&1; cat /data/local/tmp/ui.xml" | python3 -I -c '
import sys, re, xml.etree.ElementTree as E
for n in E.fromstring(sys.stdin.read()).iter("node"):
    if re.fullmatch("(?i)pair( & connect)?|koppeln( und verbinden)?", n.get("text") or ""):
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds"))); print((x1 + x2) // 2, (y1 + y2) // 2); break' 2>/dev/null)
    if [ -n "$b" ]; then phone shell input tap $b; phone_ok=1; fi; fi
  sleep 1
done
sleep 3
[ -n "$(remote_addr)" ] || { echo "not paired: confirm the dialogs by hand and run remote/connect.sh" >&2; exit 1; }
exec "$(dirname "$0")/connect.sh"
