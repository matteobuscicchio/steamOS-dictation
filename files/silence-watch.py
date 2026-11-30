#!/usr/bin/env python3
"""Stops the dictation by itself when you stop speaking.

Usage: silence-watch.py WAV RECORDER_PID SILENCE_SECONDS TOGGLE_SCRIPT LOG

Tails the WAV that pw-record is writing (16 kHz, mono, s16), computes the level
in 100 ms windows and, after hearing speech, waits SILENCE_SECONDS of pause
before calling the script back (which performs the STOP).
"""
import array
import math
import os
import subprocess
import sys
import time

RATE = 16000
WIN = RATE // 10              # 100 ms
HEADER = 44
MIN_THRESHOLD = 350           # minimum RMS (out of 32768) to count as "voice"
MIN_SPEECH_WINDOWS = 4        # at least 400 ms of voice before it may stop
MAX_WAIT_NO_SPEECH = 40       # s: if you never speak, it stops anyway


def log(logfile, msg):
    try:
        with open(logfile, "a") as f:
            f.write(f"{time.strftime('%T')} {msg}\n")
    except OSError:
        pass


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def main():
    wav, rec_pid, silence, toggle, logfile = sys.argv[1:6]
    rec_pid, silence = int(rec_pid), float(silence)
    offset = HEADER
    floor = None              # background noise level (minimum observed)
    speech_windows = 0
    last_voice = None
    start = time.monotonic()

    while alive(rec_pid):
        time.sleep(0.1)
        data = b""
        try:
            size = os.stat(wav).st_size
            if size - offset >= WIN * 2:
                with open(wav, "rb") as f:
                    f.seek(offset)
                    n = ((size - offset) // (WIN * 2)) * WIN * 2
                    data = f.read(n)
                offset += len(data)
        except OSError:
            pass

        samples = array.array("h")
        samples.frombytes(data[: len(data) // 2 * 2])
        for i in range(0, len(samples) - WIN + 1, WIN):
            chunk = samples[i : i + WIN]
            rms = math.sqrt(sum(s * s for s in chunk) / WIN)
            floor = rms if floor is None else min(floor, max(rms, 30.0))
            threshold = max(MIN_THRESHOLD, floor * 4)
            now = time.monotonic()
            if rms > threshold:
                speech_windows += 1
                last_voice = now

        now = time.monotonic()
        stop = False
        if speech_windows >= MIN_SPEECH_WINDOWS and last_voice is not None:
            stop = (now - last_voice) >= silence
        elif now - start > MAX_WAIT_NO_SPEECH:
            stop = True
        if stop:
            log(logfile, f"pause detected ({silence:g}s), stopping by itself")
            env = dict(os.environ, DICTATION_AUTOSTOP="1")
            subprocess.run([toggle], env=env, stdin=subprocess.DEVNULL,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return


if __name__ == "__main__":
    main()
