"""The two shared atlases, painted with numpy: 16x16 window cells and 4x4 lit interiors.
Values are sRGB 0..1. Each atlas is a _color and a _glow (emission) image."""
import math
import random
import struct
import zlib

import numpy as np

from kit import SHOPS


def write_png(path, a):
    a = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


class Canvas:
    """Unit square canvas, y down, 2x supersampled."""

    def __init__(self, px, bg=(0, 0, 0)):
        self.n = px * 2
        self.a = np.zeros((self.n, self.n, 3)) + np.array(bg)
        self.y, self.x = np.mgrid[0:self.n, 0:self.n] / self.n + 0.5 / self.n

    def put(self, mask, col, alpha=1.0):
        m = (mask * alpha)[..., None] if np.ndim(mask) == 2 else mask
        self.a = self.a * (1 - m) + np.asarray(col) * m

    def rect(self, x0, y0, x1, y1, col, alpha=1.0):
        self.put((self.x >= x0) & (self.x < x1) & (self.y >= y0) & (self.y < y1), col, alpha)

    def disc(self, x, y, r, col, alpha=1.0, sy=1.0):
        self.put((self.x - x) ** 2 + ((self.y - y) / sy) ** 2 < r * r, col, alpha)

    def poly(self, pts, col, alpha=1.0):
        m = np.ones_like(self.x, bool)
        for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
            m &= (bx - ax) * (self.y - ay) - (by - ay) * (self.x - ax) >= 0
        self.put(m, col, alpha)

    def glow(self, x, y, r, col, k=1.0):
        d = np.sqrt((self.x - x) ** 2 + (self.y - y) ** 2) / r
        self.a = self.a + (np.clip(1 - d, 0, 1) ** 2 * k)[..., None] * np.asarray(col)

    def shade(self, top, bottom):
        self.a = self.a * (top + (bottom - top) * self.y)[..., None]

    def out(self):
        n = self.n // 2
        return self.a.reshape(n, 2, n, 2, 3).mean((1, 3))


# ---------------------------------------------------------------- windows
WARM = ["ffb868", "ffca86", "ffdca8", "ffa650", "ffe6c0"]
COOL = ["a8dcff", "c4ecff", "8fc4ff"]
ODD = ["ff6fb5", "7a6bff", "58ffd8", "ff5a4a"]


def window_cell(rng, lit, office):
    px = 64
    c, g = Canvas(px, hexc("15182a")), Canvas(px)
    # unlit glass: a hint of dusk sky, brighter toward the top, one diagonal streak
    c.a += (np.clip(0.75 - c.y, 0, 1) ** 1.6)[..., None] * hexc("6a4a78") * rng.uniform(0.25, 0.5)
    s = rng.uniform(0.2, 1.1)
    c.put(np.abs(c.x + c.y * 0.6 - s) < rng.uniform(0.05, 0.12), hexc("7d7fae"), 0.14)
    if lit:
        col = hexc(rng.choice(COOL if office else (WARM * 3 + COOL + ODD)))
        lv = rng.uniform(0.5, 1.0)
        g.a[:] = col * lv
        g.shade(1.0, 0.45)
        g.glow(rng.uniform(0.3, 0.7), 0.12, 0.5, col, 0.5 * lv)
        k = rng.random()
        if office:
            for i in range(3):
                g.rect(0.15 + i * 0.27, 0.1, 0.33 + i * 0.27, 0.15, (1, 1, 1), 0.8)
            for i in range(rng.randint(0, 2)):
                x = rng.uniform(0.2, 0.7)
                g.rect(x, 0.62, x + 0.2, 0.76, col * 0.25)
        elif k < 0.3:      # blind
            h = rng.uniform(0.3, 0.75)
            for i in range(int(h * 16)):
                g.rect(0, i / 16, 1, i / 16 + 0.04, (0, 0, 0), 0.45)
            g.rect(0, 0, 1, h, col * 0.6, 0.35)
        elif k < 0.6:      # curtains
            w = rng.uniform(0.18, 0.34)
            dark = col * hexc(rng.choice(["d06a5a", "8a7ad0", "d0a060"])) * 0.5
            g.rect(0, 0, w, 1, dark)
            g.rect(1 - w, 0, 1, 1, dark)
            for i in range(4):
                g.rect(w * i / 4, 0, w * i / 4 + 0.02, 1, dark * 0.5)
                g.rect(1 - w + w * i / 4, 0, 1 - w + w * i / 4 + 0.02, 1, dark * 0.5)
        elif k < 0.72:     # somebody home, with ears
            x, r = rng.uniform(0.35, 0.65), 0.11
            d = col * 0.08
            g.disc(x, 0.55, r, d)
            g.disc(x, 0.95, 0.24, d, sy=1.3)
            for s in (-1, 1):
                g.poly([(x + s * 0.06 - 0.05, 0.5), (x + s * 0.09, 0.36), (x + s * 0.06 + 0.05, 0.5)], d)
        elif k < 0.85:     # plant
            x = rng.uniform(0.25, 0.75)
            for i in range(5):
                a = math.radians(-150 + 30 * i)
                g.disc(x + 0.13 * math.cos(a), 0.78 + 0.2 * math.sin(a), 0.07, col * 0.12)
            g.rect(x - 0.07, 0.84, x + 0.07, 1, col * 0.1)
    else:
        g.a[:] = hexc("0a0c18") * 0.5
    style = rng.randint(0, 2)
    f = hexc("1b1a24")
    m = 0.07
    for t in (c, g):
        col = f if t is c else (0, 0, 0)
        if style == 0:
            t.rect(0.48, 0, 0.52, 1, col)
        elif style == 1:
            t.rect(0, 0.3, 1, 0.34, col)
        for r in ((0, 0, m, 1), (1 - m, 0, 1, 1), (0, 0, 1, m), (0, 1 - m, 1, 1)):
            t.rect(*r, col)
    c.rect(0, 0, 1, 0.02, hexc("34323f"))
    return c.out(), g.out()


def windows(n=16):
    rng = random.Random(7)
    rows_c, rows_g = [], []
    for y in range(n):
        office = rng.random() < 0.22
        dens = rng.uniform(0.6, 0.95) if office else rng.uniform(0.18, 0.5)
        cells = [window_cell(rng, rng.random() < dens, office) for _ in range(n)]
        rows_c.append(np.concatenate([c for c, _ in cells], 1))
        rows_g.append(np.concatenate([g for _, g in cells], 1))
    return np.concatenate(rows_c, 0), np.concatenate(rows_g, 0)


# ---------------------------------------------------------------- shopfronts
def critter(g, x, y, r, col, ears="point"):
    """Seated silhouette: head, shoulders, ears."""
    g.disc(x, y, r, col)
    g.disc(x, y + r * 2.6, r * 1.7, col, sy=1.15)
    for s in (-1, 1):
        if ears == "point":
            g.poly([(x + s * r * 0.6 - r * 0.42, y - r * 0.6), (x + s * r * 0.85, y - r * 1.7), (x + s * r * 0.6 + r * 0.42, y - r * 0.6)], col)
        elif ears == "long":
            g.disc(x + s * r * 0.5, y - r * 1.5, r * 0.28, col, sy=3.0)
        else:
            g.disc(x + s * r * 0.85, y - r * 0.75, r * 0.45, col)


def shop_tile(kind, rng):
    g = Canvas(256)
    dark = np.array([0.03, 0.025, 0.045])
    if kind == "noodle":
        g.a[:] = hexc("d98236")
        g.shade(1.0, 0.55)
        for i in range(6):
            g.rect(0.04 + i * 0.16, 0.2, 0.17 + i * 0.16, 0.42, hexc("7a3318") if i % 2 else hexc("9a4a20"))
        g.rect(0, 0.44, 1, 0.47, hexc("ffd890"))
        for i in range(16):
            g.rect(0.03 + i * 0.06, 0.38, 0.06 + i * 0.06, 0.44, hexc(rng.choice(["e8e0c8", "58b0a0", "c04038"])))
        g.rect(0, 0.66, 1, 1, dark * 1.5)
        g.rect(0, 0.655, 1, 0.68, hexc("ffc070"))
        for x, r, e in ((0.16, 0.05, "point"), (0.38, 0.055, "round"), (0.78, 0.05, "long")):
            critter(g, x, 0.56, r, dark, e)
        critter(g, 0.6, 0.45, 0.045, hexc("4a1c10"), "round")
        for x in (0.14, 0.38, 0.62, 0.86):
            g.rect(x - 0.004, 0, x + 0.004, 0.1, dark)
            g.glow(x, 0.15, 0.2, hexc("ffb050"), 0.7)
            g.disc(x, 0.15, 0.055, hexc("fff0c0"), sy=0.8)
    elif kind == "arcade":
        g.a[:] = hexc("2a1458")
        g.shade(1.2, 0.5)
        for i in range(9):
            g.rect(i / 9 + 0.02, 0.03, i / 9 + 0.09, 0.05, hexc("ff4fd0") if i % 2 else hexc("40e0ff"))
        for i, col in enumerate(["40e8ff", "ff5ab0", "b8ff50", "ffb030", "8a70ff"]):
            x = 0.02 + i * 0.195
            g.rect(x, 0.22, x + 0.17, 1, dark)
            g.rect(x + 0.01, 0.23, x + 0.16, 0.33, hexc(col) * 0.75)
            g.rect(x + 0.02, 0.38, x + 0.15, 0.58, hexc(col))
            for _ in range(7):
                px, py = rng.uniform(0.03, 0.12), rng.uniform(0.39, 0.54)
                g.rect(x + px, py, x + px + 0.02, py + 0.02, dark if rng.random() < 0.6 else (1, 1, 1))
            g.rect(x, 0.64, x + 0.17, 0.67, hexc(col) * 0.5)
            g.glow(x + 0.085, 0.48, 0.2, hexc(col), 0.25)
        critter(g, 0.3, 0.62, 0.05, dark * 0.5, "point")
        critter(g, 0.71, 0.6, 0.055, dark * 0.5, "round")
    elif kind == "shelves":
        g.a[:] = hexc("c8e4e8")
        g.shade(1.0, 0.7)
        for i in range(3):
            g.rect(0.05 + i * 0.32, 0.04, 0.3 + i * 0.32, 0.07, (1, 1, 1))
        for r in range(4):
            y = 0.18 + r * 0.19
            x = 0.03
            while x < 0.95:
                w, h = rng.uniform(0.025, 0.06), rng.uniform(0.07, 0.13)
                g.rect(x, y + 0.14 - h, x + w, y + 0.14, hexc(rng.choice(["e05070", "f0b040", "3a9ad0", "50b870", "8a60c0", "f0f0e0", "e07030"])) * rng.uniform(0.6, 1.0))
                x += w + 0.006
            g.rect(0, y + 0.14, 1, y + 0.165, hexc("5a6a78"))
        critter(g, 0.72, 0.6, 0.06, dark, "long")
    elif kind == "workshop":
        g.a[:] = hexc("d8a060")
        g.shade(1.0, 0.45)
        g.rect(0.05, 0.05, 0.95, 0.08, (1, 1, 0.92))
        for i in range(6):
            for j in range(2):
                x, y = 0.1 + i * 0.16, 0.24 + j * 0.2
                g.disc(x, y, 0.075, dark)
                g.disc(x, y, 0.045, hexc("c0c4d0"))
                g.disc(x, y, 0.018, dark)
        g.rect(0, 0.56, 1, 0.585, hexc("6a4020"))
        g.rect(0.08, 0.66, 0.46, 1, hexc("a82828"))
        for i in range(4):
            g.rect(0.1, 0.69 + i * 0.075, 0.44, 0.745 + i * 0.075, hexc("d84038"))
            g.rect(0.22, 0.705 + i * 0.075, 0.32, 0.715 + i * 0.075, hexc("ffd0b0"))
        critter(g, 0.72, 0.66, 0.06, dark, "round")
    elif kind == "fashion":
        g.a[:] = hexc("f070b0")
        g.shade(1.1, 0.6)
        g.rect(0.08, 0.1, 0.92, 0.78, hexc("ffb8d8"), 0.5)
        for i, col in enumerate(["2a2050", "f0f0ff", "38b8c8"]):
            x = 0.2 + i * 0.3
            g.disc(x, 0.27, 0.04, dark)
            g.rect(x - 0.01, 0.3, x + 0.01, 0.36, dark)
            g.poly([(x - 0.09, 0.62), (x - 0.06, 0.35), (x + 0.06, 0.35), (x + 0.09, 0.62)], hexc(col))
            g.rect(x - 0.05, 0.62, x - 0.01, 0.86, dark)
            g.rect(x + 0.01, 0.62, x + 0.05, 0.86, dark)
            g.glow(x, 0.05, 0.3, (1, 0.9, 0.95), 0.5)
        g.rect(0, 0.86, 1, 1, hexc("5a1840"))
    elif kind == "lobby":
        g.a[:] = hexc("c88a50")
        g.shade(1.1, 0.6)
        for i in range(7):
            g.rect(i / 7 + 0.01, 0.0, i / 7 + 0.025, 0.8, hexc("7a4a28"))
        g.rect(0.3, 0.2, 0.7, 0.5, hexc("40281c"))
        g.disc(0.5, 0.35, 0.11, hexc("ffd080"))
        g.disc(0.5, 0.35, 0.075, hexc("40281c"))
        g.rect(0, 0.82, 1, 1, hexc("8a5a38"))
        g.rect(0.32, 0.64, 0.68, 0.84, dark * 1.6)
        g.rect(0.32, 0.63, 0.68, 0.655, hexc("ffe0a0"))
        critter(g, 0.5, 0.54, 0.04, dark, "point")
        for x in (0.1, 0.9):
            for i in range(7):
                a = math.radians(-165 + 25 * i)
                g.disc(x + 0.07 * math.cos(a), 0.68 + 0.14 * math.sin(a), 0.035, hexc("1c3a28"), sy=1.4)
            g.rect(x - 0.045, 0.72, x + 0.045, 0.86, dark)
        for x in (0.25, 0.5, 0.75):
            g.glow(x, 0.02, 0.35, hexc("ffe0a8"), 0.6)
    elif kind == "bar":
        g.a[:] = hexc("0e4a5a")
        g.shade(1.1, 0.5)
        for r in range(2):
            y = 0.16 + r * 0.2
            g.rect(0.05, y, 0.95, y + 0.15, hexc("40d8d0"), 0.75)
            for i in range(20):
                x = 0.065 + i * 0.044
                h = rng.uniform(0.07, 0.12)
                g.rect(x, y + 0.15 - h, x + 0.026, y + 0.15, hexc(rng.choice(["c04038", "e8a030", "205040", "f0e8d0", "603080"])))
                g.rect(x + 0.008, y + 0.12 - h, x + 0.018, y + 0.15 - h, dark)
        g.rect(0, 0.64, 1, 1, dark)
        g.rect(0, 0.635, 1, 0.655, hexc("ff70b0"))
        for x, e in ((0.2, "long"), (0.42, "point"), (0.82, "round")):
            critter(g, x, 0.55, 0.05, dark * 0.6, e)
    elif kind == "laundry":
        g.a[:] = hexc("7ad0d8")
        g.shade(1.05, 0.65)
        g.rect(0.04, 0.05, 0.96, 0.08, (1, 1, 1))
        for r in range(2):
            for i in range(4):
                x, y = 0.03 + i * 0.24, 0.2 + r * 0.33
                g.rect(x, y, x + 0.22, y + 0.31, hexc("e8f0f4"))
                g.rect(x + 0.02, y + 0.02, x + 0.2, y + 0.06, hexc("405068"))
                g.disc(x + 0.11, y + 0.185, 0.085, hexc("405068"))
                g.disc(x + 0.11, y + 0.185, 0.065, hexc(rng.choice(["2a90b0", "d05a80", "e0a040", "203040"])))
        g.rect(0, 0.88, 1, 1, hexc("405a68"))
        critter(g, 0.3, 0.66, 0.055, dark, "long")
        critter(g, 0.8, 0.68, 0.05, dark, "point")
    elif kind == "florist":
        g.a[:] = hexc("f0c890")
        g.shade(1.05, 0.6)
        for r in range(3):
            y = 0.36 + r * 0.24
            for i in range(9):
                x = 0.05 + i * 0.112 + (r % 2) * 0.03
                for _ in range(5):
                    g.disc(x + rng.uniform(-0.04, 0.04), y - rng.uniform(0.04, 0.14), 0.03, hexc("2a6a40"))
                for _ in range(4):
                    g.disc(x + rng.uniform(-0.04, 0.04), y - rng.uniform(0.07, 0.16), 0.02, hexc(rng.choice(["ff5a8a", "ffd040", "fff0f8", "c060ff", "ff7a3a"])))
                g.rect(x - 0.03, y - 0.03, x + 0.03, y + 0.05, hexc("8a4a30"))
            g.rect(0, y + 0.05, 1, y + 0.07, hexc("6a4830"))
        critter(g, 0.62, 0.66, 0.06, dark, "round")
    elif kind == "records":
        g.a[:] = hexc("a03a5a")
        g.shade(1.1, 0.5)
        for i in range(6):
            x = 0.03 + i * 0.16
            c0 = hexc(rng.choice(["ffd060", "60d0e0", "f0f0e8", "ff7a50", "8a70e0"]))
            g.rect(x, 0.1, x + 0.13, 0.28, c0)
            g.disc(x + 0.065, 0.19, 0.045, dark)
            g.disc(x + 0.065, 0.19, 0.014, c0)
        for r in range(2):
            y = 0.5 + r * 0.25
            for i in range(60):
                g.rect(i / 60, y - 0.13 - rng.uniform(0, 0.02), i / 60 + 0.013, y, hexc(rng.choice(["e05070", "f0b040", "3a9ad0", "f0f0e0", "202030", "50b080"])) * 0.8)
            g.rect(0, y, 1, y + 0.1, hexc("4a2430"))
        critter(g, 0.36, 0.42, 0.06, dark, "point")
    elif kind == "cafe":
        g.a[:] = hexc("e8a868")
        g.shade(1.0, 0.55)
        g.rect(0.1, 0.12, 0.9, 0.34, hexc("2a2830"))
        for i in range(5):
            g.rect(0.14 + i * 0.15, 0.16, 0.25 + i * 0.15, 0.18, hexc("f0e8d8"))
            for j in range(3):
                g.rect(0.14 + i * 0.15, 0.21 + j * 0.035, 0.14 + i * 0.15 + rng.uniform(0.05, 0.11), 0.222 + j * 0.035, hexc("c0b8a8"))
        g.rect(0, 0.62, 0.55, 1, hexc("5a3424"))
        g.rect(0, 0.6, 0.57, 0.63, hexc("ffe0b0"))
        critter(g, 0.22, 0.48, 0.05, dark, "round")
        g.disc(0.75, 0.74, 0.12, dark, sy=0.18)
        g.rect(0.742, 0.74, 0.758, 0.95, dark)
        critter(g, 0.64, 0.6, 0.05, dark, "point")
        critter(g, 0.88, 0.61, 0.05, dark, "long")
        for x in (0.2, 0.45, 0.75):
            g.glow(x, 0.05, 0.25, hexc("fff0c0"), 0.6)
    elif kind == "bay_back":     # garage back wall, 16 x 6.6 m
        g.a[:] = hexc("b08a78")
        for i in range(8):
            g.rect(i / 8, 0, i / 8 + 0.004, 1, hexc("8a6a60"))
        g.rect(0, 0.62, 1, 0.68, hexc("e04a80"))
        g.rect(0, 0.69, 1, 0.705, hexc("f0e0e8"))
        g.rect(0, 0.72, 1, 1, hexc("5a4a58"))
        g.shade(1.0, 0.45)
        for x in (0.15, 0.4, 0.65, 0.88):
            g.glow(x, 0.0, 0.34, hexc("ffe8c0"), 0.6)
    elif kind == "bay_side":     # garage side wall with a tool board
        g.a[:] = hexc("a88472")
        g.rect(0, 0.62, 1, 0.68, hexc("e04a80"))
        g.rect(0, 0.72, 1, 1, hexc("5a4a58"))
        g.rect(0.1, 0.18, 0.6, 0.55, hexc("70808a"))
        for i in range(9):
            x = 0.13 + i * 0.05
            h = rng.uniform(0.1, 0.24)
            g.rect(x, 0.23, x + 0.014, 0.23 + h, dark)
            g.disc(x + 0.007, 0.24, 0.018, dark)
        for i, col in enumerate(("ffcf50", "50d0e0", "f0f0f0")):
            g.rect(0.68 + i * 0.1, 0.24 + (i % 2) * 0.05, 0.76 + i * 0.1, 0.42 + (i % 2) * 0.05, hexc(col) * 0.8)
            g.disc(0.72 + i * 0.1, 0.33 + (i % 2) * 0.05, 0.025, dark)
        g.shade(1.0, 0.45)
        for x in (0.25, 0.7):
            g.glow(x, 0.0, 0.4, hexc("ffe8c0"), 0.55)
    elif kind == "bay_floor":
        g.a[:] = hexc("6a5a5c") * 0.75
        for i in range(1, 4):
            g.rect(0, i / 4, 1, i / 4 + 0.004, dark * 2)
            g.rect(i / 4, 0, i / 4 + 0.004, 1, dark * 2)
        for x in (0.15, 0.4, 0.65, 0.88):
            g.put(np.exp(-((g.x - x) / 0.09) ** 2) * np.clip(1.2 - np.abs(g.y - 0.5) * 1.8, 0, 1), hexc("ffe0b8"), 0.5)
        for _ in range(7):
            g.disc(rng.uniform(0.1, 0.9), rng.uniform(0.1, 0.9), rng.uniform(0.02, 0.06), dark, 0.35, sy=0.7)
    elif kind == "bay_ceiling":
        g.a[:] = hexc("4a3c48") * 0.7
        for i in range(9):
            g.rect(0, i / 8 - 0.012, 1, i / 8 + 0.012, dark * 1.5)
        for x in (0.15, 0.4, 0.65, 0.88):
            g.put(np.exp(-((g.x - x) / 0.05) ** 2), hexc("ffe0b8"), 0.6)
    else:  # screens
        g.a[:] = hexc("101020")
        for r in range(4):
            for i in range(5):
                x, y = 0.02 + i * 0.196, 0.03 + r * 0.245
                col = hexc(rng.choice(["48c8ff", "ff6a9a", "ffd060", "70ffa8", "a080ff", "e8f0ff"]))
                g.rect(x, y, x + 0.18, y + 0.225, hexc("2a2834"))
                g.rect(x + 0.015, y + 0.015, x + 0.165, y + 0.17, col * 0.8)
                k = rng.randint(0, 3)
                if k == 0:
                    for j in range(5):
                        g.rect(x + 0.03 + j * 0.025, y + 0.15 - rng.uniform(0.02, 0.11), x + 0.045 + j * 0.025, y + 0.155, dark)
                elif k == 1:
                    critter(g, x + 0.09, y + 0.085, 0.03, dark, rng.choice(["point", "round"]))
                elif k == 2:
                    for j in range(6):
                        g.rect(x + 0.015, y + 0.02 + j * 0.026, x + 0.165, y + 0.03 + j * 0.026, (1, 1, 1), 0.35)
                else:
                    g.disc(x + 0.09, y + 0.092, 0.05, (1, 1, 1), 0.8)
                    g.disc(x + 0.09, y + 0.092, 0.03, col * 0.4)
    # shopfront frame: posts, transom and kick plate
    f = np.zeros(3)
    for r in () if kind.startswith("bay") else ((0, 0, 0.012, 1), (0.988, 0, 1, 1), (0.494, 0, 0.506, 1), (0, 0, 1, 0.012), (0, 0.96, 1, 1)):
        g.rect(*r, f)
    glow = np.clip(g.out(), 0, 1)
    return glow * 0.35 + 0.03, glow


def shops():
    rng = random.Random(3)
    t = [shop_tile(k, rng) for k in SHOPS]
    return tuple(np.concatenate([np.concatenate([t[r * 4 + i][k] for i in range(4)], 1) for r in range(4)], 0) for k in (0, 1))


def write_all(folder):
    for name, (color, glow) in (("windows", windows()), ("shops", shops())):
        write_png("%s/%s_color.png" % (folder, name), color)
        write_png("%s/%s_glow.png" % (folder, name), glow)
