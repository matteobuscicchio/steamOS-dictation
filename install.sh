#!/usr/bin/env bash
# Installs voice dictation for Steam Frame (SteamOS).
# Usage: ./install.sh [--no-service] [--no-vr] [--no-panel] [--lang CODE] [--updates yes|no]
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
DIR="$HOME/dictation"
NO_SERVICE=0; NO_VR=0; NO_PANEL=0
LANG_OPT=""; UPD_OPT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --no-service) NO_SERVICE=1;;
    --no-vr) NO_VR=1;;
    --no-panel) NO_PANEL=1;;
    --lang) shift; LANG_OPT="${1:-}"; [ -n "$LANG_OPT" ] || { echo "--lang needs a language code, for example: --lang en"; exit 2; };;
    --lang=*) LANG_OPT="${1#--lang=}"; [ -n "$LANG_OPT" ] || { echo "--lang needs a language code, for example: --lang=en"; exit 2; };;
    --updates) shift; UPD_OPT="${1:-}";;
    --updates=*) UPD_OPT="${1#--updates=}";;
    *) echo "Unknown option: $1"; exit 2;;
  esac
  shift
done
case "$LANG_OPT" in ""|auto|[a-z][a-z]|[a-z][a-z][a-z]) ;; *) echo "Invalid language code: $LANG_OPT (use auto, en, it, es, fr, de, ...)"; exit 2;; esac
case "$UPD_OPT" in ""|yes|no) ;; *) echo "--updates must be yes or no"; exit 2;; esac

# Versions used and tested
WHISPER_URL=https://github.com/ggml-org/whisper.cpp;  WHISPER_REV=b028db2ee0a4cba654c1699b0f5400d515227365
YDOTOOL_URL=https://github.com/ReimuNotMoe/ydotool;   YDOTOOL_REV=708e96ff27e381a8c549418a9d34cdde12305317
SPIRV_URL=https://github.com/KhronosGroup/SPIRV-Headers; SPIRV_REV=f6f78c717057ac7f5f3ea021f3f962aaf9d4da7e
MODEL_URL=https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin

# The desktop session can run with its own (nested) runtime directory, where systemd's user manager
# is not reachable. systemctl therefore always talks to the real user manager in /run/user/<uid>.
# Only systemctl is redirected: the rest of the scripts need the session's own settings.
usrctl() { XDG_RUNTIME_DIR="/run/user/$(id -u)" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" systemctl --user "$@"; }

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[33m! %s\033[0m\n' "$*"; }
die()  { printf '\033[31mError: %s\033[0m\n' "$*" >&2; exit 1; }

fetch_rev() {  # url rev dir
  [ -d "$3/.git" ] && [ "$(git -C "$3" rev-parse HEAD 2>/dev/null)" = "$2" ] && return 0
  rm -rf "$3"; mkdir -p "$3"
  git -C "$3" init -q && git -C "$3" remote add origin "$1"
  git -C "$3" fetch -q --depth 1 origin "$2" && git -C "$3" checkout -q FETCH_HEAD
}

say "Checking requirements"
missing=()
for c in git cmake make g++ glslc curl python3 pw-record notify-send; do command -v "$c" >/dev/null || missing+=("$c"); done
if [ ${#missing[@]} -gt 0 ]; then
  warn "Missing programs: ${missing[*]}"
  echo "  This script does not use sudo and does not modify the system: it installs everything in your home folder,"
  echo "  which stays intact after SteamOS updates. These programs are part of the standard SteamOS image"
  echo "  for Steam Frame: if they are missing, the image you are running is different from the usual one."
  die "missing programs: open an Issue on GitHub and paste the list above"
fi
[ -e /dev/uinput ] || die "/dev/uinput does not exist: it is needed to type into text fields."
[ -w /dev/uinput ] || warn "You cannot write to /dev/uinput: typing into text fields will not work (clipboard dictation still will)."
JOBS="$(nproc)"

mkdir -p "$DIR"/{src,models,local,vrbutton} "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/.cache/dictation"

say "Downloading the sources (pinned versions)"
fetch_rev "$WHISPER_URL" "$WHISPER_REV" "$DIR/src/whisper.cpp"
fetch_rev "$YDOTOOL_URL" "$YDOTOOL_REV" "$DIR/src/ydotool"
fetch_rev "$SPIRV_URL"   "$SPIRV_REV"   "$DIR/src/SPIRV-Headers"

say "Building whisper.cpp (speech recognition) - a few minutes"
cmake -S "$DIR/src/whisper.cpp" -B "$DIR/src/whisper.cpp/build" -DCMAKE_BUILD_TYPE=Release -DWHISPER_BUILD_TESTS=OFF >/dev/null
cmake --build "$DIR/src/whisper.cpp/build" -j"$JOBS" --target whisper-cli >/dev/null
say "Building the GPU version (Vulkan)"
if cmake -S "$DIR/src/SPIRV-Headers" -B "$DIR/src/SPIRV-Headers/build" -DCMAKE_INSTALL_PREFIX="$DIR/local" >/dev/null \
   && cmake --install "$DIR/src/SPIRV-Headers/build" >/dev/null \
   && cmake -S "$DIR/src/whisper.cpp" -B "$DIR/src/whisper.cpp/build-vulkan" -DCMAKE_BUILD_TYPE=Release \
        -DGGML_VULKAN=ON -DWHISPER_BUILD_TESTS=OFF -DCMAKE_PREFIX_PATH="$DIR/local" >/dev/null \
   && cmake --build "$DIR/src/whisper.cpp/build-vulkan" -j"$JOBS" --target whisper-cli >/dev/null; then
  echo "GPU version ready."
else
  warn "The GPU version failed to build: the CPU will be used (slower, but it works)."
fi

say "Building ydotool (typing into text fields)"
cmake -S "$DIR/src/ydotool" -B "$DIR/src/ydotool/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_DOCS=OFF -DCMAKE_INSTALL_PREFIX="$HOME/.local" >/dev/null
cmake --build "$DIR/src/ydotool/build" -j"$JOBS" >/dev/null
install -m755 "$DIR/src/ydotool/build/ydotool" "$DIR/src/ydotool/build/ydotoold" "$HOME/.local/bin/"

say "Downloading the speech model (about 190 MB)"
MODEL="$DIR/models/ggml-small-q5_1.bin"
if [ ! -f "$MODEL" ] || [ "$(stat -c %s "$MODEL")" -lt 100000000 ]; then
  curl -L --fail --retry 3 -C - -o "$MODEL" "$MODEL_URL"
fi
[ "$(stat -c %s "$MODEL")" -gt 100000000 ] || die "model download incomplete: run ./install.sh again"

say "Installing the scripts"
install -m755 "$SRC"/files/{dictate-toggle.sh,dictate-vr.sh,send-key.sh,send-enter.sh,send-esc.sh,send-slash.sh,dictation-settings.sh,dictation-update-check.sh,panel.sh} "$DIR/"
install -m644 "$SRC/files/silence-watch.py" "$SRC/files/gui-lib.sh" "$SRC/files/panel.js" "$DIR/"
install -m755 "$SRC/uninstall.sh" "$DIR/"   # so Dictation Settings can uninstall without the repository
install -m644 "$SRC/VERSION" "$DIR/VERSION"
mkdir -p "$DIR/icons" && install -m644 "$SRC"/icons/*.svg "$DIR/icons/"
# Settings file. A choice made earlier is kept unless an option below says otherwise.
# shellcheck source=files/gui-lib.sh
. "$SRC/files/gui-lib.sh"
if [ -n "$LANG_OPT" ]; then set_setting LANGUAGE "$LANG_OPT"; fi
if [ -n "$UPD_OPT" ]; then set_setting CHECK_UPDATES "$UPD_OPT"; fi
if ! grep -qE '^[[:space:]]*LANGUAGE[[:space:]]*=' "$CONF_FILE" 2>/dev/null; then set_setting LANGUAGE auto; fi
if ! grep -qE '^[[:space:]]*CHECK_UPDATES[[:space:]]*=' "$CONF_FILE" 2>/dev/null; then set_setting CHECK_UPDATES no; fi

# Update check at desktop start. The script does nothing, and contacts nobody, unless CHECK_UPDATES=yes.
mkdir -p "$HOME/.config/autostart"
cat > "$HOME/.config/autostart/dictation-update-check.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=Dictation update check
Comment=Asks if a new version of Dictation is available (only if you turned it on)
Exec=$DIR/dictation-update-check.sh
Terminal=false
NoDisplay=true
EOT

mk_launcher() {  # file name comment icon script
  cat > "$HOME/.local/share/applications/$1.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=$2
Comment=$3
Exec=$DIR/$5
Icon=$4
Terminal=false
Categories=Utility;
StartupNotify=false
EOT
}
mk_launcher dictation "Dictation" "Start/stop voice dictation (text goes to the clipboard)" "$DIR/icons/dictation.svg" dictate-toggle.sh
mk_launcher enter "Enter" "Send the Enter key to the active window" "$DIR/icons/enter.svg" send-enter.sh
mk_launcher esc "Esc" "Send the Esc key to the active window" "$DIR/icons/esc.svg" send-esc.sh
mk_launcher slash "Slash" "Type / into the active window" "$DIR/icons/slash.svg" send-slash.sh
mk_launcher dictation-settings "Dictation Settings" "Change the language and update settings, or uninstall Dictation" preferences-system dictation-settings.sh
# Remove the old Italian-named launchers from earlier versions
rm -f "$HOME"/.local/share/applications/{dettatura,invio}.desktop

if [ "$NO_PANEL" = 0 ]; then
  say "Putting the buttons in the middle of the taskbar"
  bash "$DIR/panel.sh" add || warn "Could not change the taskbar: the buttons are still in the application menu."
fi

if [ "$NO_VR" = 0 ]; then
  say "Dictation button in virtual reality"
  case "$(uname -m)" in aarch64|arm64) VRARCH=linuxarm64;; *) VRARCH=linux64;; esac
  LIB=""; [ -f "/opt/steamvr/bin/$VRARCH/libopenvr_api.so" ] && LIB="/opt/steamvr/bin/$VRARCH/libopenvr_api.so"
  HDR="$(find /opt/steamvr/tools -name openvr.h 2>/dev/null | head -1 || true)"
  if [ -z "$LIB" ] || [ -z "$HDR" ]; then
    warn "SteamVR not found in /opt/steamvr: skipping the VR button (desktop dictation still works)."
  else
    VB="$DIR/vrbutton"
    cp "$LIB" "$VB/libopenvr_api.so"; cp "$HDR" "$VB/openvr.h"; cp "$SRC/files/vrwrist.cpp" "$VB/"
    cp "$SRC"/files/icons/wave_*.png "$VB/"
    g++ -O2 -std=c++11 -I"$VB" "$VB/vrwrist.cpp" -o "$VB/vrwrist" -L"$VB" -lopenvr_api -Wl,-rpath,'$ORIGIN'
    if [ "$NO_SERVICE" = 0 ]; then
      mkdir -p "$HOME/.config/systemd/user"
      install -m644 "$SRC/files/vrwrist.service" "$HOME/.config/systemd/user/"
      # The service is tied to steamvr.service: it starts with SteamVR and stops with it, never at login.
      # Remove the links left by older versions, which started it at every login.
      rm -f "$HOME/.config/systemd/user/default.target.wants/vrwrist.service"
      if usrctl daemon-reload && usrctl enable vrwrist.service; then
        if usrctl is-active --quiet steamvr.service; then usrctl restart vrwrist.service || true; fi
        echo "Service installed: the VR button starts by itself when SteamVR starts (not at login)."
      else
        warn "The VR button was built, but it could not be set to start automatically. Run ./install.sh again."
      fi
    fi
  fi
fi

say "Done"
cat <<EOT
Desktop: click "Dictation" in the middle of the taskbar or in the application menu (first click records, second click stops),
then paste with Ctrl+V. In VR: open the SteamVR dashboard and click the microphone on the left controller.
Language: detected automatically. To fix one (recommended if you always speak the same language),
open "Dictation Settings" from the application menu, or edit ~/.config/dictation/config (LANGUAGE=en).
Updates: Dictation never connects to the internet by itself. To be asked about new versions when the desktop
starts, turn it on in "Dictation Settings" (or edit CHECK_UPDATES=yes in the same file).
Details and troubleshooting: README.md
EOT
