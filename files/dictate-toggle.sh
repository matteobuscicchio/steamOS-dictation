#!/usr/bin/env bash
# System-wide dictation: first click = record, second click = stop, transcribe and copy to the clipboard.
set -u

DIR="$HOME/dictation"
MODEL="${DICTATION_MODEL:-$DIR/models/ggml-small-q5_1.bin}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/dictation/config"
# Language: DICTATION_LANG (environment) > "LANGUAGE=xx" in the config file > automatic detection.
LANG_CODE="${DICTATION_LANG:-}"
if [ -z "$LANG_CODE" ] && [ -f "$CONFIG" ]; then
  LANG_CODE="$(sed -n 's/^[[:space:]]*LANGUAGE[[:space:]]*=[[:space:]]*\([A-Za-z-]*\)[[:space:]]*$/\1/p' "$CONFIG" | tail -1)"
fi
LANG_CODE="${LANG_CODE:-auto}"
WHISPER="$DIR/src/whisper.cpp/build/bin/whisper-cli"
WHISPER_VK_DIR="$DIR/src/whisper.cpp/build-vulkan/bin"
WHISPER_VK="$WHISPER_VK_DIR/whisper-cli"
RUNTIME="$HOME/.cache/dictation"
PIDFILE="$RUNTIME/rec.pid"
WAV="$RUNTIME/rec.wav"
WATCHFILE="$RUNTIME/watch.pid"
export LD_LIBRARY_PATH="$DIR/src/whisper.cpp/build/bin:${LD_LIBRARY_PATH:-}"

mkdir -p "$RUNTIME"
LOG="$RUNTIME/dictate.log"
log() { echo "$(date +%T) $*" >> "$LOG"; }
# A single notification that updates itself: same ID replaced at every state.
# $1 = text, $2 = timeout in ms (0 = stays until replaced)
NID_FILE="$RUNTIME/notify.id"
notify() {
  local timeout="${2:-0}" old new
  old="$(cat "$NID_FILE" 2>/dev/null || echo 0)"
  new="$(notify-send -a Dictation -p -r "$old" -t "$timeout" "$1" 2>/dev/null)" || return 0
  [ -n "$new" ] && echo "$new" > "$NID_FILE"
}


if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  # --- STOP: stop recording, transcribe and paste
  log "STOP"
  # Manual stop: turn off the pause watcher (if the watcher is the caller, it ends by itself).
  if [ -z "${DICTATION_AUTOSTOP:-}" ] && [ -f "$WATCHFILE" ]; then
    kill "$(cat "$WATCHFILE")" 2>/dev/null
  fi
  rm -f "$WATCHFILE"
  kill -INT "$(cat "$PIDFILE")" 2>/dev/null
  rm -f "$PIDFILE"
  sleep 0.3
  notify "Transcribing…"
  # Shrinks the encoder window in proportion to the duration (1500 = 30 s):
  # halves the time on short recordings. Above ~25 s the full value is kept.
  BYTES=$(stat -c %s "$WAV" 2>/dev/null || echo 0)
  SECS=$(( (BYTES - 44) / 32000 ))
  AC_ARGS=()
  if [ "$SECS" -gt 0 ] && [ "$SECS" -lt 25 ]; then
    AC=$(( SECS * 50 + 200 ))        # 50 tokens/s of audio + margin
    AC_ARGS=(-ac "$AC")
  fi
  log "duration ${SECS}s, ac: ${AC_ARGS[*]:-full}"
  # GPU first (Vulkan/Adreno), without the Gamescope layers that crash
  # whisper; if it fails or returns no text, fall back to the CPU.
  RAW="$(LD_LIBRARY_PATH="$WHISPER_VK_DIR:${LD_LIBRARY_PATH:-}" ENABLE_GAMESCOPE_WSI=0 DISABLE_GAMESCOPE_WSI=1 \
         VK_LOADER_LAYERS_DISABLE='*' "$WHISPER_VK" -m "$MODEL" -l "$LANG_CODE" -nt -np "${AC_ARGS[@]}" -f "$WAV" 2>/dev/null)"
  if [ -z "${RAW//[[:space:]]/}" ]; then
    log "GPU returned nothing, falling back to the CPU"
    RAW="$("$WHISPER" -m "$MODEL" -l "$LANG_CODE" -t 5 -nt -np "${AC_ARGS[@]}" -f "$WAV" 2>/dev/null)"
  fi
  TEXT="$(printf '%s' "$RAW" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | tr '\n' ' ' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  log "text: ${TEXT:0:80}"
  if [ -z "$TEXT" ]; then notify "No text recognized" 3000; exit 0; fi
  if [ "${DICTATION_OUTPUT:-clipboard}" = "type" ]; then
    # VR mode: types directly into the active field (the clipboard does not reach the dashboard).
    # ydotool sends physical US keys: accents and typographic quotes are stripped.
    TYPED="$(printf '%s' "$TEXT" | python3 -I -c 'import sys,unicodedata as u
t=sys.stdin.read().translate({0x2019:39,0x2018:39,0x201c:34,0x201d:34,0x2026:46,0x2013:45,0x2014:45})
print("".join(c for c in u.normalize("NFKD",t) if not u.combining(c)).encode("ascii","ignore").decode(),end="")')"
    export YDOTOOL_SOCKET="$RUNTIME/ydotool.sock"
    if [ ! -S "$YDOTOOL_SOCKET" ] || ! pgrep -u "$(id -u)" -x ydotoold >/dev/null; then
      rm -f "$YDOTOOL_SOCKET"
      setsid nohup "$HOME/.local/bin/ydotoold" --socket-path "$YDOTOOL_SOCKET" --socket-perm 0600 \
        >"$RUNTIME/ydotoold.log" 2>&1 < /dev/null &
      for _ in $(seq 1 20); do [ -S "$YDOTOOL_SOCKET" ] && break; sleep 0.1; done
    fi
    "$HOME/.local/bin/ydotool" type -d "${DICTATION_TYPE_DELAY:-2}" -H "${DICTATION_TYPE_HOLD:-2}" -- "$TYPED " >>"$RUNTIME/ydotoold.log" 2>&1
    log "typed: ${TYPED:0:80}"
    paplay /usr/share/sounds/freedesktop/stereo/complete.oga >/dev/null 2>&1 &
  else
    qdbus6 org.kde.klipper /klipper setClipboardContents "$TEXT" >/dev/null
    log "copied to clipboard"
    notify "Ready: you can paste (Ctrl+V)" 4000
  fi
else
  # --- START: start recording (16 kHz mono, the format whisper requires)
  log "START"
  rm -f "$WAV" "$NID_FILE"   # new cycle: no old ID to replace
  pw-record --rate 16000 --channels 1 --format s16 "$WAV" >/dev/null 2>&1 &
  REC_PID=$!
  echo "$REC_PID" > "$PIDFILE"
  # Automatic stop after a pause in speech (0 = disabled).
  SILENCE="${DICTATION_SILENCE:-3.0}"
  if [ "$SILENCE" != "0" ]; then
    setsid nohup python3 -I "$DIR/silence-watch.py" "$WAV" "$REC_PID" "$SILENCE" "$DIR/dictate-toggle.sh" "$LOG" \
      >/dev/null 2>&1 < /dev/null &
    echo $! > "$WATCHFILE"
  fi
  notify "Listening… (stops by itself after a pause)"
  paplay /usr/share/sounds/freedesktop/stereo/message.oga >/dev/null 2>&1 &
fi
