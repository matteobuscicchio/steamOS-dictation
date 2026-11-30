#!/usr/bin/env bash
# Dictation Settings: change the language, the update setting, or uninstall, using simple windows.
set -u
DIR="$HOME/dictation"
TITLE="Dictation Settings"

command -v kdialog >/dev/null || { notify-send -a Dictation "$TITLE" "kdialog was not found." 2>/dev/null; exit 1; }
# shellcheck source=/dev/null
. "$DIR/gui-lib.sh"

while true; do
  cur="$(get_language)"
  upd="$(get_setting CHECK_UPDATES no)"
  [ "$upd" = yes ] && upd_text="ON" || upd_text="OFF"
  choice="$(kdialog --title "$TITLE" --ok-label "Select" --cancel-label "Close" \
    --menu "Language: $(lang_label "$cur")      Update checks: $upd_text" \
    language "Change the language" \
    updates "Update checks when the desktop starts..." \
    checknow "Check for updates now" \
    uninstall "Uninstall Dictation...")" || exit 0

  case "$choice" in
    language)
      if new="$(pick_language "$cur" "$TITLE")"; then
        set_language "$new"
        kdialog --title "$TITLE" --passivepopup "Language set to: $(lang_label "$new")" 4
      fi
      ;;
    updates)
      kdialog --title "$TITLE" --yes-label "Yes, check" --no-label "No, never" --yesnocancel \
        "Check for a new version when the desktop starts?

Yes: Dictation quietly checks GitHub. If there is a new version it asks before installing it; if there is none, you see nothing.

No: Dictation never connects to the internet by itself."
      case $? in
        0) set_setting CHECK_UPDATES yes;;
        1) set_setting CHECK_UPDATES no;;
      esac
      ;;
    checknow)
      bash "$DIR/dictation-update-check.sh" --now
      ;;
    uninstall)
      kdialog --title "$TITLE" --yes-label "Uninstall" --no-label "Cancel" --warningyesno \
        "Remove Dictation from this device?

This removes the microphone button and the launchers." || continue
      flag=()
      if kdialog --title "$TITLE" --yes-label "Delete them too" --no-label "Keep them" --yesno \
        "Also delete the speech model and the downloaded program files?

This frees about 1 GB, but installing again will download them again."; then
        flag=(--all)
      fi
      bash "$DIR/uninstall.sh" "${flag[@]}" >/dev/null 2>&1
      kdialog --title "$TITLE" --msgbox "Dictation was removed."
      exit 0
      ;;
  esac
done
