# steamOS-dictation

Offline voice dictation for Steam Frame (SteamOS): press a button, speak, and the transcribed text is typed into the focused field.

Dictate instead of using the on-screen keyboard. Everything runs **locally**: no account and no online
service. Speech recognition is done by [whisper.cpp](https://github.com/ggml-org/whisper.cpp) directly
on the device, using the GPU (Vulkan) when available and falling back to the CPU otherwise.

- **In VR**: a round Dictation button (voice wave) appears on the left controller whenever the SteamVR dashboard is open.
  Point at it with the right controller and click: recording starts (beep, the button turns red) and the
  text is typed into the active field, for example a search box. A second click stops immediately;
  after 3 seconds of silence it stops by itself. A space is added after each phrase, so you can dictate
  several phrases in a row.
- **On the desktop**: a "Dictation" button in the middle of the taskbar (and in the application menu). First click starts
  recording, second click stops it. The text is copied to the clipboard, accents included: paste with Ctrl+V.
- **Desktop extras**: "Enter", "Esc" and "Slash" buttons that send those keys to the active window.
  The installer puts all four in the middle of the taskbar, where they are easy to reach with the VR
  pointer (use `./install.sh --no-panel` to leave the taskbar alone; uninstalling takes them away again).

---

## Easy install (no terminal needed)

For people who have never used a terminal: you only need the mouse. Do this in **Desktop mode** (the
SteamOS desktop, not inside a game and not inside VR).

1. Open the web browser (**Chromium**) and go to
   https://github.com/matteobuscicchio/steamOS-dictation. Click the green **Code** button, then
   **Download ZIP**. The file is saved in your **Downloads** folder.
2. Open the **Dolphin** file manager and go to **Downloads**. **Double-click the ZIP file.** A window asks
   you to choose which application should open it. The list can be long (games, the browser, the
   software store and more): pick **Dolphin** and confirm. Now the ZIP opens like a normal folder.
   **Right-click the folder inside it and choose Copy**, then open **Documents**,
   **right-click on an empty space and choose Paste**.
3. Open the folder you just pasted and **double-click "Install Dictation"**. If a window warns that the
   launcher is not trusted, choose to launch it anyway: this is normal for files downloaded from the
   internet.
4. Follow the windows. Click **Continue**, choose your language, then you are asked **whether to keep
   Dictation updated** (see "Updates" below; if you are not sure, say **No, thanks**: it is the safe choice).
   Then wait for the progress bar (10 to 20 minutes). When it says **"All done!"** you can start using it.

Later, to **change the language**, to turn **update checks** on or off, or to **uninstall**, open
**Dictation Settings** from the application menu.

If something goes wrong, the window shows the last lines of the log and where to find the whole file
(`~/.cache/dictation/install.log`). You can always run the installer again: it continues where it stopped.

The same installation can also be done with the terminal, as explained below.

---

## Step-by-step installation with the terminal (for beginners)

You do **not** need to know how to program, and you do not need a GitHub account. You only need to copy
and paste a few lines. Read each step, do it, then go to the next one.

**Before you start**

- **No password and no administrator rights are needed.** Nothing here uses `sudo`, and nothing is
  installed on the system partition. Everything goes into your **home folder**, so it survives SteamOS
  updates (an update wipes the system, but not your home folder).
- You need an internet connection and about **1 GB of free space**.
- The installation takes **10 to 20 minutes**. It is normal that the screen fills with text for a while.
  Do not turn the device off until you see the word **"Done"**.
- Everything below is done in **Desktop mode** (the normal computer-like screen of SteamOS, with a taskbar
  and an application menu), not inside a game and not inside VR.

### Step 1 - Open the terminal

The terminal is a window where you type commands. On SteamOS it is called **Konsole**.

1. Open the **application menu** (the icon at the bottom left of the taskbar).
2. Search for **Konsole** and click on it. A window with a blinking cursor opens.

How to use it:

- To run a command, you **paste** it and then press **Enter**.
- To paste in Konsole use **Ctrl + Shift + V** (not just Ctrl + V). You can also right-click and choose Paste.
- Copy only the grey boxes below, **one box at a time**. Wait until it finishes (you get the cursor back
  and can type again) before you paste the next one.

### Step 2 - Download and install the dictation

Paste these three lines **one at a time**:

```bash
git clone https://github.com/matteobuscicchio/steamOS-dictation.git
```

```bash
cd steamOS-dictation
```

```bash
./install.sh
```

Now wait. It downloads the speech model (about 190 MB) and builds the program. When you see
**"Done"** at the end, the installation is complete. If you see a line in yellow or red starting with
`!` or `Error`, read it: it says what is missing and how to fix it. Then run `./install.sh` again.
It is always safe to run it again; it skips everything that is already done.

### Step 3 - Use it

**In VR**

1. Put the headset on and open the **SteamVR dashboard** (the menu).
2. Click inside a text field (for example a search box), so the cursor is blinking in it.
3. Look at your **left controller**: there is a **round button** with a voice wave on it.
4. Point at it with the **right controller** and click. You hear a beep and the button turns **red**:
   it is listening. **Speak now.**
5. Stop speaking: after **3 seconds of silence** it stops by itself and types the text into the field.
   You can also click the button again to stop right away.

**On the desktop**

1. Open the application menu, search for **Dictation** and click it (it starts listening).
2. Speak, then click **Dictation** again to stop (or just wait 3 seconds of silence).
3. Click where you want the text and press **Ctrl + V** to paste it.

**Language:** it detects the language you speak by itself. For short sentences it can guess wrong,
so if you always speak the same language it is better to set it: see "Changing the language" below.

### Something is wrong?

| Problem | What to do |
|---|---|
| `install.sh` says programs are missing | The standard Steam Frame image already includes them. Open an issue on GitHub and paste the list shown. |
| `Permission denied` when running `./install.sh` | Paste `bash install.sh` instead. |
| The microphone button does not appear in VR | Open the terminal and paste `XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus systemctl --user status vrwrist`. Then restart SteamVR. |
| It records but nothing is typed into the field | Paste `ls -l /dev/uinput`. On the standard image your user can write to it (group `input`). If not, open an issue on GitHub. Dictating on the desktop (clipboard) still works. |
| It writes some letters wrong or loses letters | Raise `DICTATION_TYPE_DELAY` and `DICTATION_TYPE_HOLD` to `8` (see "Configuration"). |
| Anything else | Open an issue on GitHub (page "Issues" of this repository) and paste the contents of `~/.cache/dictation/dictate.log`. |

### Update or uninstall

To **update**, the easiest way is **Dictation Settings → Check for updates now**: it tells you if there is a
new version and installs it if you say yes. You can also download the ZIP again and run **Install Dictation**
once more: it updates on top of the existing installation and keeps your settings.

If you installed with `git clone`, this works too:

```bash
cd ~/steamOS-dictation
git pull
./install.sh
```

To **uninstall** (removes the program but keeps the speech model and the sources):

```bash
cd ~/steamOS-dictation
./uninstall.sh
```

To uninstall **and** delete everything, including the speech model (frees about 1 GB):

```bash
./uninstall.sh --all
```

---

## What gets installed

Everything goes into your home directory; nothing is written to the read-only system partition.

| Location | Content |
|---|---|
| `~/dictation/` | scripts, whisper.cpp build, speech model, VR button |
| `~/.local/bin/` | `ydotool` and `ydotoold` (used to type into text fields) |
| `~/.local/share/applications/` | the desktop launchers |
| `~/.config/systemd/user/vrwrist.service` | starts the VR button automatically (see below) |
| `~/.config/autostart/dictation-update-check.desktop` | the update check at desktop start (it does nothing unless you turn it on) |
| `~/.config/dictation/config` | your settings: language and update checks |
| `~/dictation/icons/` | the round icons of the desktop launchers (Esc, Dictation, Enter, Slash) |
| `~/.cache/dictation/` | temporary recording and logs (deleted automatically every time the desktop starts) |

**Automatic start:** the installer sets up the VR button as a background service tied to SteamVR: it starts
a few seconds after SteamVR starts and stops when SteamVR stops. It does not run at login or in desktop mode, and it
never contacts SteamVR unless the SteamVR server is already running, so it cannot interfere with the
startup of the system. To check it, paste this in the terminal: `XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus systemctl --user status vrwrist`.

Installer options: `--no-vr` (desktop only), `--no-service` (do not start the VR button automatically),
`--lang CODE` (set the recognition language, for example `./install.sh --lang en`),
`--updates yes|no` (turn the update check on or off; it is off unless you ask for it).

## Updates

Dictation **never connects to the internet by itself**. Updates work like this:

- **By default nothing happens**: no check, no connection, no window. This is the choice if you answer
  "No, thanks" during the installation or if you never answered.
- If you answered **"Yes, keep it updated"** (during the installation, or later in **Dictation Settings**),
  then every time the **desktop starts** (a few seconds after it appears) Dictation downloads one tiny file
  (`VERSION`) from GitHub and compares it with yours. If you are up to date you see **nothing at all**. If there is
  a new version, a window asks **"Update now"** or **"Close"**, and nothing is installed unless you click
  "Update now".
- The check happens when the **desktop** starts. It does not run in VR, and the microphone button on the
  controller is never involved.
- Updating downloads the project from GitHub and runs its installer, so you are trusting this repository. The
  language and update settings are kept.
- Turn it off at any time in **Dictation Settings → Update checks when the desktop starts**.

## Known limitations

- **Accents in VR fields**: text typed directly into dashboard fields comes out without accents
  (`è` becomes `e`), because physical keys of a US keyboard are simulated. For searches this makes no
  difference; on the desktop the clipboard text keeps its accents.
- The button only shows up while the dashboard is open (or while recording), so it does not get in the way in games.
- The language is **detected automatically** by default. On very short sentences the detection can be
  wrong (it may pick another language). Setting the language yourself fixes this: see "Changing the language".
- SteamOS is an immutable system: an update resets everything outside your home folder. This project only
  uses the home folder, so an update does not remove it. The build tools it needs come with the system image.

## Changing the language

The speech model is **multilingual**: the same model understands English, Italian, Spanish, French, German,
Portuguese and many more. You never need to install anything else to change language.

**The easiest way:** open **Dictation Settings** from the application menu, click **Change the language**,
pick your language from the list and click OK. It applies to the next dictation.

The same thing from the terminal:

By default the language is detected automatically every time you dictate. To fix it, open the terminal
(Konsole) and paste one of these lines (pick your language):

```bash
echo "LANGUAGE=en" > ~/.config/dictation/config   # English
```

```bash
echo "LANGUAGE=it" > ~/.config/dictation/config   # Italian
```

Other codes: `es` Spanish, `fr` French, `de` German, `pt` Portuguese, `nl` Dutch, `pl` Polish,
`ru` Russian, `ja` Japanese, `zh` Chinese. To go back to automatic detection use `LANGUAGE=auto`.
The change applies to the next dictation, with no restart. You can also choose it at install time:
`./install.sh --lang en`.

Note: Whisper also has English-only models (their name ends in `.en`). They are slightly more accurate for
English but understand nothing else, so they are not needed. A different model can be used with `DICTATION_MODEL`.

## Configuration

The language and the update check are stored in `~/.config/dictation/config` (`LANGUAGE=` and
`CHECK_UPDATES=yes|no`); the easiest way to change them is **Dictation Settings**.

Environment variables, to be set in the systemd unit or in the scripts:

| Variable | Default | Meaning |
|---|---|---|
| `DICTATION_LANG` | *(from the config file)* | recognition language; overrides the config file |
| `DICTATION_SILENCE` | `3.0` | seconds of pause before it stops by itself (0 = never) |
| `DICTATION_TYPE_DELAY` / `DICTATION_TYPE_HOLD` | `2` / `2` | pause (ms) between typed characters; if letters get lost, raise to 8 |
| `DICTATION_MODEL` | `small` model | path to another ggml model |

Button position and size: arguments of `vrwrist` (height, forward/back, width, in meters; defaults
`0.07 0.03 0.07`), to be changed in `~/.config/systemd/user/vrwrist.service`.

## Logs

- `~/.cache/dictation/dictate.log` (dictation) and `~/.cache/dictation/vrwrist.log` (VR button).
- They are deleted every time the desktop starts, together with the last recording: if something goes wrong,
  copy them before restarting the device.

## License

The scripts in this repository are released under the [MIT License](LICENSE): anyone can download, use,
modify and redistribute them, with no restrictions.

During installation the following are downloaded and built, and none of them is redistributed here:
whisper.cpp (MIT), ydotool (AGPL-3.0), SPIRV-Headers, and the OpenAI Whisper model (MIT) from Hugging Face.
The VR button uses the OpenVR files (BSD-3) already present in your SteamVR installation.
