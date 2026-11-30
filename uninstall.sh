#!/usr/bin/env bash
# Removes the dictation. Usage: ./uninstall.sh [--all]  (--all also deletes sources and model; --tutto still works)
set -u
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
systemctl --user disable --now vrwrist.service 2>/dev/null
rm -f "$HOME/.config/systemd/user/vrwrist.service"
pkill -u "$(id -u)" -x ydotoold 2>/dev/null
rm -f "$HOME"/.local/share/applications/{dictation,dictation-settings,enter,esc,slash,dettatura,invio}.desktop "$HOME/.local/bin/ydotool" "$HOME/.local/bin/ydotoold"
rm -rf "$HOME/.cache/dictation" "$HOME/dictation/vrbutton" "$HOME"/dictation/{*.sh,silence-watch.py}
{ [ "${1:-}" = "--all" ] || [ "${1:-}" = "--tutto" ]; } && rm -rf "$HOME/dictation" "$HOME/.config/dictation"
echo "Removed."
