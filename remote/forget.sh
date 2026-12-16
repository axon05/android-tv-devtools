#!/bin/bash
# forget.sh: unpairs the phone remote on both sides (needed after a change to the HID descriptor).
source "$(dirname "$0")/../lib.sh"
addr=$(remote_addr); TV_ADDR=$(tv shell settings get secure bluetooth_address | tr -d '\r')
[ -n "$addr" ] && tv shell CLASSPATH=/data/local/tmp/bttool.dex app_process / BtTool unpair "$addr"
remote_cmd --es cmd unpair --es addr "$TV_ADDR"
