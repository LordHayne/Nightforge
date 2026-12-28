#!/usr/bin/env python3
"""VR prototype, canvas self-test: does one picture of the encoded stream show the canvas, in both eyes?

    canvas-check.py <video> <frame> <canvas|game>

Takes frame <frame> of the recorded stream (side by side, left eye then right eye) and counts, per eye,
the pixels of the canvas test picture's background and of its corner markers (red, green, blue). A canvas
picture has the background in both eyes (at least 2 % of the pixels) and some marker; a game picture has
next to none of the background (under 0.1 %). Prints one line per eye; exit status 0 if it is as expected.
"""
import subprocess
import sys

W, H = 840, 440  # the picture, scaled down: 420 x 440 per eye


def main():
    video, frame, expect = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", video, "-vf", f"select=eq(n\\,{frame}),scale={W}:{H}",
         "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        check=True, capture_output=True).stdout
    if len(raw) != W * H * 3:
        print(f"frame {frame}: ffmpeg gave {len(raw)} bytes, expected {W * H * 3}")
        return 1
    ok = True
    for name, x0 in (("left", 0), ("right", W // 2)):
        background = markers = 0
        for y in range(H):
            row = raw[(y * W + x0) * 3:(y * W + x0 + W // 2) * 3]
            for i in range(0, len(row), 3):
                r, g, b = row[i], row[i + 1], row[i + 2]
                if abs(r - 22) < 14 and abs(g - 24) < 14 and abs(b - 34) < 14:
                    background += 1
                elif (r > 200 and g < 60 and b < 60) or (g > 200 and r < 80 and b < 80) \
                        or (b > 200 and r < 60 and 40 < g < 140):
                    markers += 1
        share = background / (H * W // 2) * 100
        fits = (share >= 2 and markers > 0) if expect == "canvas" else share < 0.1
        ok &= fits
        print(f"frame {frame} {name} eye: canvas background {share:.2f} %, marker pixels {markers}: "
              f"{'as expected' if fits else 'NOT as expected'} ({expect})")
    return 0 if ok else 1


sys.exit(main())
