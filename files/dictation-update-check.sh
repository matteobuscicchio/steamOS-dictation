#!/usr/bin/env bash
# Update check for Dictation.
#
# Started automatically when the desktop starts, but it contacts the internet ONLY if the user turned
# update checks on (CHECK_UPDATES=yes in ~/.config/dictation/config). If there is no new version it shows
# nothing at all. If there is one, it asks before installing anything.
# "--now" (from Dictation Settings): the user asked on purpose, so it always answers.
set -u
DIR="$HOME/dictation"
TITLE="Dictation update"
REPO="matteobuscicchio/steamOS-dictation"
# The two variables below exist so the script can be tested against a local server.
RAW_BASE="${DICTATION_RAW_BASE:-https://raw.githubusercontent.com/$REPO/main}"
ARCHIVE_URL="${DICTATION_ARCHIVE_URL:-https://github.com/$REPO/archive/refs/heads/main.tar.gz}"
MANUAL=0; [ "${1:-}" = "--now" ] && MANUAL=1

# shellcheck source=/dev/null
. "$DIR/gui-lib.sh"

# Cleanup at desktop start: the last recording, the logs and leftovers of old updates are no longer
# needed, so they are deleted to keep the device clean. Skipped while a dictation is in progress.
clean_old_files() {
  local rt="$HOME/.cache/dictation"
  [ -d "$rt" ] || return 0
  if [ -f "$rt/rec.pid" ] && kill -0 "$(cat "$rt/rec.pid" 2>/dev/null)" 2>/dev/null; then return 0; fi
  rm -f "$rt"/*.log "$rt/rec.wav" "$rt/rec.pid" "$rt/watch.pid" "$rt/notify.id"
  rm -rf "$rt"/update.??????
}

if [ "$MANUAL" = 0 ]; then
  clean_old_files                                          # always, even with update checks off
  [ "$(get_setting CHECK_UPDATES no)" = yes ] || exit 0   # not enabled: do nothing, contact nobody
  sleep "${DICTATION_UPDATE_DELAY:-30}"                    # let the desktop and the network come up
fi
command -v kdialog >/dev/null || exit 0

# One check at a time.
mkdir -p "$HOME/.cache/dictation"
exec 9> "$HOME/.cache/dictation/update.lock"
flock -n 9 || exit 0

say_error() { [ "$MANUAL" = 1 ] && kdialog --title "$TITLE" --error "$1"; exit 1; }
is_version() { printf '%s' "$1" | grep -Eq '^[0-9]+(\.[0-9]+){1,3}$'; }

remote="$(curl -fsS --max-time 20 --retry 2 --retry-delay 5 "$RAW_BASE/VERSION" 2>/dev/null | head -c 64 | tr -d '[:space:]')"
is_version "$remote" || say_error "Could not check for updates. Is the device connected to the internet?"

local_v="$(head -c 64 "$DIR/VERSION" 2>/dev/null | tr -d '[:space:]')"
is_version "$local_v" || local_v="0.0"

newer=0
if [ "$remote" != "$local_v" ] && [ "$(printf '%s\n%s\n' "$local_v" "$remote" | sort -V | tail -n 1)" = "$remote" ]; then
  newer=1
fi
if [ "$newer" = 0 ]; then
  [ "$MANUAL" = 1 ] && kdialog --title "$TITLE" --msgbox "You have the latest version ($local_v)."
  exit 0
fi

kdialog --title "$TITLE" --yes-label "Update now" --no-label "Close" --yesno \
  "A new version of Dictation is available: $remote (you have $local_v).

Updating takes a few minutes and keeps your settings." || exit 0

# --- Download into a brand new folder, check it, then run its installer ---------------
WORK="$(mktemp -d "$HOME/.cache/dictation/update.XXXXXX")" || exit 1
trap 'rm -rf "$WORK"' EXIT
fail() { kdialog --title "$TITLE" --error "$1"; exit 1; }

curl -fsSL --max-time 180 -o "$WORK/new.tar.gz" "$ARCHIVE_URL" 2>/dev/null \
  || fail "The update could not be downloaded. Check the internet connection and try again."
mkdir "$WORK/new" && tar -xzf "$WORK/new.tar.gz" -C "$WORK/new" --strip-components=1 --no-same-owner 2>/dev/null \
  || fail "The downloaded update could not be opened."
[ -f "$WORK/new/install.sh" ] && [ "$(head -c 64 "$WORK/new/VERSION" 2>/dev/null | tr -d '[:space:]')" = "$remote" ] \
  || fail "The downloaded update does not match version $remote, so it was not installed."

run_install_with_progress "$WORK/new" "$TITLE"   # no options: language and update setting are kept
case $? in
  0) kdialog --title "$TITLE" --msgbox "Dictation was updated to version $remote.";;
  2) kdialog --title "$TITLE" --msgbox "The update was cancelled. You can try again from Dictation Settings.";;
  *) kdialog --title "$TITLE" --error "The update did not finish.

$(install_error_text)

The full log is in:
$INSTALL_LOG";;
esac
