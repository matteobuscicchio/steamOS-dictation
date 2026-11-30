"""Generates the microphone button icons (256x256 PNG) without external libraries."""
import math, struct, sys, zlib
N = 256
def capsule(px, py, w, y0, y1):
    yy = min(max(py, y0), y1)
    return math.hypot(px, py - yy) <= w
def mic(dx, dy):
    return (capsule(dx, dy, 26, -62, 6)
            or (abs(math.hypot(dx, dy - 6) - 46) <= 6 and dy >= 6)
            or (abs(dx) <= 6 and 50 <= dy <= 78)
            or (abs(dx) <= 30 and 74 <= dy <= 84))
def png(path, bg, fg):
    rows = []
    for y in range(N):
        row = bytearray([0])
        for x in range(N):
            dx, dy = x - N / 2 + .5, y - N / 2 + .5
            r = math.hypot(dx, dy)
            a = 235 if r <= N / 2 - 4 else (int(235 * (N / 2 - 1 - r) / 3) if r <= N / 2 - 1 else 0)
            col = bg
            if mic(dx, dy) and r < N / 2 - 4:
                col, a = fg, 255
            row += bytes([*col, a])
        rows.append(bytes(row))
    def ch(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', N, N, 8, 6, 0, 0, 0))
                           + ch(b'IDAT', zlib.compress(b''.join(rows), 9)) + ch(b'IEND', b''))
out = sys.argv[1]
png(out + '/mic_idle.png', (45, 50, 60), (235, 238, 245))
png(out + '/mic_rec.png', (200, 30, 40), (255, 255, 255))
