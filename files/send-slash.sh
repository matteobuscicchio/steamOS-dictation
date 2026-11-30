#!/usr/bin/env bash
# Types "/" into the active window (opens the command menu in Claude Code).
# ydotool sends physical keys: the slash moves with the layout, so
# the active layout is read at the moment of the click (0 = us, 1 = it).
set -u
LAYOUT="$(qdbus6 org.kde.keyboard /Layouts org.kde.KeyboardLayouts.getLayout 2>/dev/null || echo 1)"
CODES_US=(53:1 53:0)                  # "/" key of the US layout
CODES_IT=(42:1 8:1 8:0 42:0)          # Shift + 7 on the Italian layout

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

if [ "$LAYOUT" = "0" ]; then CODES=("${CODES_US[@]}"); else CODES=("${CODES_IT[@]}"); fi
"$BIN/ydotool" key "${CODES[@]}" >>"$RUNTIME/ydotoold.log" 2>&1
echo "$(date +%T) SLASH (layout $LAYOUT)" >> "$RUNTIME/dictate.log"
