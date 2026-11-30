#!/usr/bin/env bash
# Dictation Settings: change the recognition language or uninstall, using simple windows.
set -u
DIR="$HOME/dictation"
TITLE="Dictation Settings"

command -v kdialog >/dev/null || { notify-send -a Dictation "$TITLE" "kdialog was not found." 2>/dev/null; exit 1; }
# shellcheck source=/dev/null
. "$DIR/gui-lib.sh"

while true; do
  cur="$(get_language)"
  choice="$(kdialog --title "$TITLE" --ok-label "Select" --cancel-label "Close" \
    --menu "Current language: $(lang_label "$cur")" \
    language "Change the language" \
    uninstall "Uninstall Dictation...")" || exit 0

  case "$choice" in
    language)
      if new="$(pick_language "$cur" "$TITLE")"; then
        set_language "$new"
        kdialog --title "$TITLE" --passivepopup "Language set to: $(lang_label "$new")" 4
      fi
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
