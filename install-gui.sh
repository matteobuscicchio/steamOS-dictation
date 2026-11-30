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

# --- Updates (default: no) ----------------------------------------------------
if kdialog --title "$TITLE" --yes-label "Yes, keep it updated" --no-label "No, thanks" --yesno \
  "Keep Dictation up to date?

If you say yes, each time the desktop starts, Dictation quietly checks GitHub for a new version. If there is one it asks before installing anything. If there is none, you see nothing.

If you say no, Dictation never connects to the internet by itself.

You can change this later in Dictation Settings."; then
  UPDATES=yes
else
  UPDATES=no
fi

# --- Run the real installer and show its progress ---------------------------------
run_install_with_progress "$PWD" "$TITLE" --lang "$LANGCODE" --updates "$UPDATES"
case $? in
  0)
    kdialog --title "$TITLE" --msgbox "All done!

In VR: open the SteamVR dashboard. The microphone button is on your left controller. Click inside a text field, then point at the button with the right controller and click it.

On the desktop: open Dictation from the application menu.

To change the language or the update setting later, open Dictation Settings from the application menu.";;
  2)
    kdialog --title "$TITLE" --msgbox "The installation was cancelled.

You can run the installer again at any time: it continues where it stopped."
    exit 0;;
  *)
    kdialog --title "$TITLE" --error "The installation did not finish.

$(install_error_text)

The full log is in:
$INSTALL_LOG

You can run the installer again: it continues where it stopped."
    exit 1;;
esac
