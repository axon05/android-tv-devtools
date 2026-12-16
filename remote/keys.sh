#!/bin/bash
# keys.sh <keys> [gap ms]: presses keys on the phone remote, for example: remote/keys.sh DUDURRLL 450
# U D L R arrows, C OK, H OK held, B back, M home, P play/pause, + - volume, X mute, N menu.
source "$(dirname "$0")/../lib.sh"
[ -n "$1" ] || { sed -n 2,3p "$0"; exit 2; }
ensure_remote && press "$1" "${2:-450}"
