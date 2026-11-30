#!/usr/bin/env bash
# Sends a key to the active window through ydotool (writes to /dev/uinput).
# Usage: send-key.sh NAME CODE   (e.g. send-key.sh ENTER 28)
# Codes (linux input): Enter=28, Esc=1, Tab=15, Backspace=14
set -u
NAME="${1:?key name}"; CODE="${2:?key code}"

BIN="$HOME/.local/bin"
RUNTIME="$HOME/.cache/dictation"
export YDOTOOL_SOCKET="$RUNTIME/ydotool.sock"
mkdir -p "$RUNTIME"

if [ ! -S "$YDOTOOL_SOCKET" ] || ! pgrep -u "$(id -u)" -x ydotoold >/dev/null; then
  rm -f "$YDOTOOL_SOCKET"
  setsid nohup "$BIN/ydotoold" --socket-path "$YDOTOOL_SOCKET" --socket-perm 0600 \
    >"$RUNTIME/ydotoold.log" 2>&1 < /dev/null &
  for _ in $(seq 1 20); do [ -S "$YDOTOOL_SOCKET" ] && break; sleep 0.1; done
fi

"$BIN/ydotool" key "$CODE:1" "$CODE:0" >>"$RUNTIME/ydotoold.log" 2>&1
echo "$(date +%T) $NAME" >> "$RUNTIME/dictate.log"
