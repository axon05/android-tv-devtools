# lib.sh: settings and helpers shared by the scripts, which source it.
#   TV      adb serial of the TV (always needed)
#   REMOTE  adb serial of the phone running bt-remote (scripts that press keys)
#   PKG     package of the app under test (measurements)
DEVTOOLS=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
: "${TV:?set TV to the adb serial of the TV, for example 192.168.1.50:5555}"
tv() { adb -s "$TV" "$@"; }
phone() { : "${REMOTE:?set REMOTE to the adb serial of the phone}"; adb -s "$REMOTE" "$@"; }
need_pkg() { : "${PKG:?set PKG to the package of the app under test}"; }

remote_cmd() { phone shell am start-foreground-service -n app.axon.btremote/.RemoteService "$@" >/dev/null; }
# The phone's Bluetooth name, which is also its input device name on the TV.
remote_name() { phone shell settings get secure bluetooth_name | tr -d '\r'; }
# The phone's Bluetooth address, as the TV has it bonded.
remote_addr() {
  local n; n=$(remote_name)
  tv shell dumpsys bluetooth_manager | sed -n '/Bonded devices:/,/^$/p' | awk -v n="$n" '{a=$1; sub(/^ *[^ ]+ \[[^]]*\] /, ""); if ($0 == n) {print a; exit}}'
}
# Whether the TV has the phone as an input device right now.
remote_connected() {
  local n; n=$(remote_name)
  tv shell dumpsys input | awk -v n="$n" '/^    [0-9]+: /{sub(/^    [0-9]+: /, ""); if ($0 == n) f=1} END{exit !f}'
}

# press <keys> [gap ms]: presses keys on the phone remote and waits until they're sent (see bt-remote/README.md).
press() {
  phone logcat -c
  remote_cmd --es cmd keys --es keys "$1" --ei gap "${2:-450}"
  local l="" i
  for i in $(seq 1 600); do l=$(phone logcat -d -s BtRemote | grep -E "sent |dropped" | tail -1); [ -n "$l" ] && break; sleep 0.3; done
  case "$l" in
    *dropped*) echo "remote not connected: ${l##*: }" >&2; return 1;;
    "") echo "no answer from the remote" >&2; return 1;;
  esac
}

# ensure_remote: lets the TV reconnect the phone if the link dropped (the TV sleeps, Bluetooth restarts).
ensure_remote() {
  remote_connected && return 0
  tv shell CLASSPATH=/data/local/tmp/bttool.dex app_process / BtTool connect "$(remote_addr)" >/dev/null 2>&1
  sleep 6
  remote_connected || { echo "remote not connected: run remote/connect.sh" >&2; return 1; }
}

# start_app [package]: starts an app's TV launcher activity.
start_app() { tv shell monkey -p "${1:-$PKG}" -c android.intent.category.LEANBACK_LAUNCHER 1 >/dev/null 2>&1; }
