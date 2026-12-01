#!/usr/bin/env bash
# Removes the dictation. Usage: ./uninstall.sh [--all]  (--all also deletes sources and model; --tutto still works)
set -u
# The desktop session can run with its own (nested) runtime directory, where systemd's user manager
# is not reachable. systemctl therefore always talks to the real user manager in /run/user/<uid>.
# Only systemctl is redirected: the rest of the scripts need the session's own settings.
usrctl() { XDG_RUNTIME_DIR="/run/user/$(id -u)" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" systemctl --user "$@"; }
usrctl disable --now vrwrist.service 2>/dev/null
pkill -u "$(id -u)" -x vrwrist 2>/dev/null
rm -f "$HOME/.config/systemd/user/vrwrist.service" "$HOME/.config/systemd/user/default.target.wants/vrwrist.service" "$HOME/.config/systemd/user/steamvr.service.wants/vrwrist.service"
pkill -u "$(id -u)" -x ydotoold 2>/dev/null
[ -f "$HOME/dictation/panel.sh" ] && bash "$HOME/dictation/panel.sh" remove
rm -f "$HOME"/.local/share/applications/{dictation,dictation-settings,enter,esc,slash,dettatura,invio}.desktop "$HOME/.local/bin/ydotool" "$HOME/.local/bin/ydotoold"
rm -f "$HOME/.config/autostart/dictation-update-check.desktop"
rm -rf "$HOME/.cache/dictation" "$HOME/dictation/vrbutton" "$HOME"/dictation/{*.sh,silence-watch.py,panel.js,VERSION} "$HOME/dictation/icons"
{ [ "${1:-}" = "--all" ] || [ "${1:-}" = "--tutto" ]; } && rm -rf "$HOME/dictation" "$HOME/.config/dictation"
echo "Removed."
