#!/usr/bin/env bash
# Puts the Dictation, Enter, Esc and Slash buttons in the middle of the desktop taskbar, or takes them away.
# Usage: panel.sh add|remove
# Only the desktop panel is touched (a file in ~/.config); nothing runs at boot. If the desktop is not
# running (game mode, VR, ssh), it does nothing and says so. It never makes the installer fail.
MODE="${1:-add}"
HERE="$(cd "$(dirname "$0")" && pwd)"
RC="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

QDBUS="$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus || true)"
if [ -z "$QDBUS" ] || ! pgrep -u "$(id -u)" -x plasmashell >/dev/null \
   || ! "$QDBUS" org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
  echo "The desktop is not running here: the taskbar buttons were not changed (they are in the application menu)."
  exit 0
fi

[ -f "$RC" ] && [ ! -f "$RC.before-dictation" ] && cp "$RC" "$RC.before-dictation"

out="$("$QDBUS" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
  "var MODE = \"$MODE\"; var HOME = \"$HOME\";
$(cat "$HERE/panel.js")" 2>&1)" || { echo "Could not change the taskbar: $out"; exit 0; }
case "$out" in *NOPANEL*) echo "No taskbar found: the buttons are in the application menu."; exit 0;; esac

panel="$(sed -n 's/^PANEL //p' <<<"$out" | head -1)"
order="$(sed -n 's/^ORDER //p' <<<"$out" | head -1)"
if [ "$MODE" = add ] && [ -n "$panel" ] && [ -n "$order" ]; then
  current="$(kreadconfig6 --file "$RC" --group Containments --group "$panel" --group General --key AppletOrder 2>/dev/null)"
  [ "$current" = "$order" ] && { echo "Taskbar buttons already in place."; exit 0; }
fi

# Plasma applies the new order only when the panel starts, so restart the panel (not the session).
if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
  systemctl --user stop plasma-plasmashell.service
  restart() { systemctl --user start plasma-plasmashell.service; }
else
  kquitapp6 plasmashell >/dev/null 2>&1 || pkill -u "$(id -u)" -x plasmashell
  restart() { (setsid plasmashell >/dev/null 2>&1 &); }
fi
for _ in $(seq 20); do pgrep -u "$(id -u)" -x plasmashell >/dev/null || break; sleep 0.5; done
if [ "$MODE" = add ] && [ -n "$panel" ] && [ -n "$order" ]; then
  kwriteconfig6 --file "$RC" --group Containments --group "$panel" --group General --key AppletOrder "$order"
fi
restart
echo "Taskbar updated."
