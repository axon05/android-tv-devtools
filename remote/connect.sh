#!/bin/bash
# connect.sh: the TV opens the HID connection to the paired phone remote (it refuses one the phone starts first).
source "$(dirname "$0")/../lib.sh"
addr=$(remote_addr); [ -n "$addr" ] || { echo "the TV has no bond with $(remote_name): run remote/pair.sh" >&2; exit 1; }
if remote_connected; then echo "connected: $(remote_name) $addr"; exit 0; fi
tv shell CLASSPATH=/data/local/tmp/bttool.dex app_process / BtTool connect "$addr"
for i in $(seq 1 10); do remote_connected && { echo "connected: $(remote_name) $addr"; exit 0; }; sleep 1; done
echo "not connected" >&2; exit 1
