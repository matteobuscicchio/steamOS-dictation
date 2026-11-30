#!/usr/bin/env bash
# Graphical installer for voice dictation (KDE windows). Double-click "Install Dictation" to start it.
# It asks a few questions, then runs install.sh for you and shows the progress.
set -u
cd "$(dirname "$0")" || exit 1
TITLE="Dictation installer"

if ! command -v kdialog >/dev/null; then
  msg="This installer needs kdialog, which was not found. Open a terminal in this folder and run: bash install.sh"
  if command -v zenity >/dev/null; then zenity --error --text "$msg"; else echo "$msg" >&2; fi
  exit 1
fi
# shellcheck source=files/gui-lib.sh
. ./files/gui-lib.sh

# --- Welcome -------------------------------------------------------------
if [ -f "$HOME/dictation/dictate-toggle.sh" ]; then
  intro="Dictation is already installed on this device.

This will update it and repair anything that is missing."
else
  intro="This installs offline voice dictation on this device.

 - You need an internet connection and about 1 GB of free space.
 - It takes 10 to 20 minutes. You can keep using the device meanwhile.
 - No password is needed. Everything goes into your home folder."
fi
kdialog --title "$TITLE" --yes-label "Continue" --no-label "Cancel" --yesno "$intro" || exit 0

# --- Free space ------------------------------------------------------------
avail_kb="$(df -Pk "$HOME" | awk 'NR==2 {print $4}')"
if [ "${avail_kb:-0}" -lt 1500000 ]; then
  kdialog --title "$TITLE" --error "There is not enough free space.

About 1.5 GB are needed, but only $(( ${avail_kb:-0} / 1000000 )) GB are free. Free some space and run the installer again."
  exit 1
fi

# --- Language ----------------------------------------------------------------
LANGCODE="$(pick_language "$(get_language)" "$TITLE")" || exit 0

# --- Run the real installer in the background and show its progress ---------------
LOGDIR="$HOME/.cache/dictation"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/install.log"; STATUS="$LOGDIR/install.status"
rm -f "$STATUS"; : > "$LOG"
setsid bash -c 'bash ./install.sh --lang "$1" >"$2" 2>&1; echo $? >"$3"' _ "$LANGCODE" "$LOG" "$STATUS" &
PID=$!

STEPS=9
REF="$(kdialog --title "$TITLE" --progressbar "Starting..." "$STEPS")"
SVC="${REF%% *}"; OBJ="${REF##* }"
dbus() { qdbus6 "$SVC" "$OBJ" "$@" 2>/dev/null; }
dbus org.kde.kdialog.ProgressDialog.showCancelButton true >/dev/null

strip_ansi() { sed 's/\x1b\[[0-9;]*m//g'; }
START="$(date +%s)"; CANCELLED=0
while [ ! -f "$STATUS" ]; do
  clean="$(strip_ansi < "$LOG")"
  n="$(printf '%s\n' "$clean" | grep -c '^==> ')"
  cur="$(printf '%s\n' "$clean" | grep '^==> ' | tail -n 1 | sed 's/^==> //')"
  [ -n "$cur" ] || cur="Starting..."
  case "$cur" in
    *"speech model"*)
      size="$(stat -c %s "$HOME/dictation/models/ggml-small-q5_1.bin" 2>/dev/null || echo 0)"
      cur="$cur - $(( size / 1000000 )) MB so far";;
  esac
  mins=$(( ( $(date +%s) - START ) / 60 ))
  dbus Set org.kde.kdialog.ProgressDialog value "$n" >/dev/null
  dbus org.kde.kdialog.ProgressDialog.setLabelText "$cur

Elapsed: ${mins} min. Please keep the device on." >/dev/null
  if [ "$(dbus org.kde.kdialog.ProgressDialog.wasCancelled)" = "true" ]; then
    CANCELLED=1
    kill -- "-$PID" 2>/dev/null
    break
  fi
  sleep 1
done
dbus org.kde.kdialog.ProgressDialog.close >/dev/null

# --- Result -------------------------------------------------------------------
if [ "$CANCELLED" = 1 ]; then
  kdialog --title "$TITLE" --msgbox "The installation was cancelled.

You can run the installer again at any time: it continues where it stopped."
  exit 0
fi

code="$(cat "$STATUS" 2>/dev/null || echo 1)"
if [ "$code" = 0 ]; then
  kdialog --title "$TITLE" --msgbox "All done!

In VR: open the SteamVR dashboard. The microphone button is on your left controller. Click inside a text field, then point at the button with the right controller and click it.

On the desktop: open Dictation from the application menu.

To change the language later, open Dictation Settings from the application menu."
else
  kdialog --title "$TITLE" --error "The installation did not finish.

$(strip_ansi < "$LOG" | tr '\r' '\n' | awk '/^==> / {buf=""} {buf = buf $0 "\n"} END {printf "%s", buf}' | grep -vE '^[[:space:]]*[0-9]+[[:space:]]+[0-9A-Za-z.]+[[:space:]]|% Total|Dload|^[[:space:]]*$' | tail -n 8)

The full log is in:
$LOG

You can run the installer again: it continues where it stopped."
  exit 1
fi
