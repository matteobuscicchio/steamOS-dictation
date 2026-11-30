#!/usr/bin/env bash
# Shared helpers for the graphical windows (KDE "kdialog"). This file is sourced, not run.

CONF_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dictation/config"

# Human-readable name of a language code.
lang_label() {
  case "$1" in
    auto) echo "Automatic detection";;
    en) echo "English";;       it) echo "Italiano";;
    es) echo "Español";;       fr) echo "Français";;
    de) echo "Deutsch";;       pt) echo "Português";;
    nl) echo "Nederlands";;    pl) echo "Polski";;
    ru) echo "Русский";;       ja) echo "日本語";;
    zh) echo "中文";;           *) echo "$1";;
  esac
}

# Language currently stored in the config file ("auto" if there is none).
get_language() {
  local l=""
  [ -f "$CONF_FILE" ] && l="$(sed -n 's/^[[:space:]]*LANGUAGE[[:space:]]*=[[:space:]]*\([A-Za-z-]*\)[[:space:]]*$/\1/p' "$CONF_FILE" | tail -1)"
  echo "${l:-auto}"
}

# Stores a language code in the config file, keeping the rest of the file as it is.
# The code must already be validated (letters and dashes only).
set_language() {
  mkdir -p "$(dirname "$CONF_FILE")"
  if [ -f "$CONF_FILE" ] && grep -qE '^[[:space:]]*LANGUAGE[[:space:]]*=' "$CONF_FILE"; then
    sed -i "s/^[[:space:]]*LANGUAGE[[:space:]]*=.*/LANGUAGE=$1/" "$CONF_FILE"
  else
    {
      [ -s "$CONF_FILE" ] || printf '%s\n%s\n' \
        '# Recognition language: "auto" (detect it every time) or a code such as en, it, es, fr, de, pt.' \
        '# Changes apply to the next dictation, no restart needed.'
      printf 'LANGUAGE=%s\n' "$1"
    } >> "$CONF_FILE"
  fi
}

# Shows the list of languages. Prints the chosen code and returns 0; returns 1 if the user cancels.
# $1 = code to preselect, $2 = window title
pick_language() {
  local cur="$1" title="$2" known=" auto en it es fr de pt nl pl ru ja zh "
  local other_state=off c st label sel code
  case "$known" in *" $cur "*) ;; *) other_state=on;; esac
  local args=()
  for c in auto en it es fr de pt nl pl ru ja zh; do
    st=off; [ "$c" = "$cur" ] && st=on
    label="$(lang_label "$c")"
    [ "$c" = auto ] && label="Automatic detection (best if you speak several languages)"
    args+=("$c" "$label" "$st")
  done
  args+=(other "Another language (type its code)..." "$other_state")
  while true; do
    sel="$(kdialog --title "$title" --radiolist "Which language will you speak?" "${args[@]}")" || return 1
    if [ "$sel" = other ]; then
      code="$(kdialog --title "$title" --inputbox \
        "Type the language code, for example: sv (Swedish), tr (Turkish), ko (Korean), ar (Arabic)." \
        "$([ "$other_state" = on ] && echo "$cur")")" || continue
      code="$(printf '%s' "$code" | tr 'A-Z' 'a-z' | tr -d '[:space:]')"
      case "$code" in
        [a-z][a-z]|[a-z][a-z][a-z]) echo "$code"; return 0;;
        *) kdialog --title "$title" --sorry "That is not a valid language code. Use two or three letters, such as sv or tr.";;
      esac
    else
      echo "$sel"; return 0
    fi
  done
}
