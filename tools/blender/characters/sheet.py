"""Contact sheet of portraits on a dark HUD-like ground. $BPY sheet.py DIR OUT.png SIZE COLS name [name...]
Needs ffmpeg for PNG reading and writing (Blender's Python has numpy but no image library)."""
import sys, subprocess
import numpy as np


def load(p, size):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", p, "-vf", "format=rgba,premultiply=inplace=1,scale=%d:%d:flags=area" % (size, size), "-f", "rawvideo", "-pix_fmt", "rgba", "-"], capture_output=True).stdout
    return np.frombuffer(r, np.uint8).reshape(size, size, 4).astype(np.float32) / 255


d, out, size, cols, names = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5:]
rows = -(-len(names) // cols); W, H = cols * size, rows * size
sheet = np.zeros((H, W, 3), np.float32)
for i, n in enumerate(names):
    a = load("%s/%s.png" % (d, n), size); y, x = (i // cols) * size, (i % cols) * size
    g = np.linspace(0, 1, size)[:, None, None]
    bg = np.array([0.07, 0.06, 0.13]) * (1 - g) + np.array([0.20, 0.13, 0.28]) * g
    sheet[y:y + size, x:x + size] = a[..., :3] + bg * (1 - a[..., 3:])
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-i", "-", out], input=(np.clip(sheet, 0, 1) * 255).astype(np.uint8).tobytes())
