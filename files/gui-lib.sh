#!/usr/bin/env bash
# Shared helpers for the graphical windows (KDE "kdialog") and for the settings file.
# This file is sourced, not run.

CONF_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dictation/config"

# --- Settings file (KEY=value lines) -------------------------------------------------

# Value of a setting, or the default. $1 = key, $2 = default
get_setting() {
  local v=""
  [ -f "$CONF_FILE" ] && v="$(sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\([A-Za-z0-9._-]*\)[[:space:]]*\$/\1/p" "$CONF_FILE" | tail -1)"
  echo "${v:-$2}"
}

# Stores a setting, keeping the rest of the file as it is.
# $1 = key (capital letters and underscores), $2 = value (already validated by the caller)
set_setting() {
  mkdir -p "$(dirname "$CONF_FILE")"
  if [ -f "$CONF_FILE" ] && grep -qE "^[[:space:]]*$1[[:space:]]*=" "$CONF_FILE"; then
    sed -i "s/^[[:space:]]*$1[[:space:]]*=.*/$1=$2/" "$CONF_FILE"
  else
    [ -s "$CONF_FILE" ] || cat > "$CONF_FILE" <<'EOT'
# Dictation settings. Changes apply right away, no restart needed.
# LANGUAGE: "auto" (detect it every time) or a code such as en, it, es, fr, de, pt.
# CHECK_UPDATES: "yes" = when the desktop starts, check GitHub for a new version and ask before
#                installing it; "no" = never connect to the internet by itself.
EOT
    printf '%s=%s\n' "$1" "$2" >> "$CONF_FILE"
  fi
}

get_language() { get_setting LANGUAGE auto; }
set_language() { set_setting LANGUAGE "$1"; }

# --- Language list -----------------------------------------------------------------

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

# --- Running the installer with a progress window --------------------------------------

strip_ansi() { sed 's/\x1b\[[0-9;]*m//g'; }

# Runs "<dir>/install.sh [args]" in the background and shows a progress window with a Cancel button.
# Returns 0 when it finished well, 1 when it failed, 2 when the user cancelled.
# $1 = folder that contains install.sh, $2 = window title, the rest = arguments for install.sh.
# Afterwards INSTALL_LOG holds the path of the log.
run_install_with_progress() {
  local dir="$1" title="$2"; shift 2
  local logdir="$HOME/.cache/dictation" steps=9 status ref svc obj clean n cur size mins start cancelled=0
  INSTALL_LOG="$logdir/install.log"; status="$logdir/install.status"
  mkdir -p "$logdir"; rm -f "$status"; : > "$INSTALL_LOG"
  setsid bash -c 'bash "$1" "${@:4}" >"$2" 2>&1; echo $? >"$3"' _ "$dir/install.sh" "$INSTALL_LOG" "$status" "$@" &
  local pid=$!

  ref="$(kdialog --title "$title" --progressbar "Starting..." "$steps")"
  svc="${ref%% *}"; obj="${ref##* }"
  _dbus() { qdbus6 "$svc" "$obj" "$@" 2>/dev/null; }
  _dbus org.kde.kdialog.ProgressDialog.showCancelButton true >/dev/null

  start="$(date +%s)"
  while [ ! -f "$status" ]; do
    clean="$(strip_ansi < "$INSTALL_LOG")"
    n="$(printf '%s\n' "$clean" | grep -c '^==> ')"
    cur="$(printf '%s\n' "$clean" | grep '^==> ' | tail -n 1 | sed 's/^==> //')"
    [ -n "$cur" ] || cur="Starting..."
    case "$cur" in
      *"speech model"*)
        size="$(stat -c %s "$HOME/dictation/models/ggml-small-q5_1.bin" 2>/dev/null || echo 0)"
        cur="$cur - $(( size / 1000000 )) MB so far";;
    esac
    mins=$(( ( $(date +%s) - start ) / 60 ))
    _dbus Set org.kde.kdialog.ProgressDialog value "$n" >/dev/null
    _dbus org.kde.kdialog.ProgressDialog.setLabelText "$cur

Elapsed: ${mins} min. Please keep the device on." >/dev/null
    if [ "$(_dbus org.kde.kdialog.ProgressDialog.wasCancelled)" = "true" ]; then
      cancelled=1
      kill -- "-$pid" 2>/dev/null
      break
    fi
    sleep 1
  done
  _dbus org.kde.kdialog.ProgressDialog.close >/dev/null

  [ "$cancelled" = 1 ] && return 2
  [ "$(cat "$status" 2>/dev/null || echo 1)" = 0 ]
}

# The part of the installer log that explains a failure: only the step that failed.
install_error_text() {
  strip_ansi < "$INSTALL_LOG" | tr '\r' '\n' \
    | awk '/^==> / {buf=""} {buf = buf $0 "\n"} END {printf "%s", buf}' \
    | grep -vE '^[[:space:]]*[0-9]+[[:space:]]+[0-9A-Za-z.]+[[:space:]]|% Total|Dload|^[[:space:]]*$' | tail -n 8
}
