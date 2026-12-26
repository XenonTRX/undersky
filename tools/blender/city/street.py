"""Kerbside: lamps, lights, barriers, cargo, and the odds and ends that fly when you hit them."""
import math
import random

from kit import Kit, offset, ngon, rect
from parts import *

SHOP = dict(color="#ffffff", rough=0.15, emit="#ffffff", power=1.5, tex="shops")


def street_lamp():
    """9 m lamp. The arm reaches 3.4 m to the front, over the road."""
    k = Kit("street_lamp", Trim=dict(color="#3a3a4c"), LampGlow=dict(color="#ffd7a0", emit="#ffb868", power=6.0), Neon=dict(color="#ff4fa8", emit="#ff2f92", power=3.0))
    k.grime = 0.8
    k.prism("Trim", ngon(0.42, 8, 22.5), 0, 0.9, top=ngon(0.26, 8, 22.5), cap="t")
    k.tube("Trim", [(0, 0, 0.8), (0, 0, 6.6), (0, -0.5, 8.0), (0, -1.6, 8.8), (0, -3.0, 9.0)], 0.15, 6, r1=0.08)
    k.tube("Trim", [(0, 0, 5.6), (0, -1.3, 8.3)], 0.05, 4)
    k.box("Trim", -0.24, -3.9, 8.9, 0.24, -2.3, 9.16, b=0.08)
    k.box("LampGlow", -0.18, -3.8, 8.82, 0.18, -2.4, 8.92, skip="t")
    k.box("Neon", -0.035, -0.19, 2.4, 0.035, -0.13, 5.2, skip="b")
    k.cyl("Trim", 0.24, 1.9, 2.1, 6, caps="td")
    # small pedestrian lamp on the pavement side
    k.tube("Trim", [(0, 0, 4.4), (0, 0.9, 4.9)], 0.06, 4)
    with k.at(0, 0.95, 4.75):
        k.lathe("Trim", [(0.32, 0), (0.08, 0.22)], 8, caps="t")
        k.lathe("LampGlow", [(0, -0.12), (0.24, 0.0)], 8)
    return k


def traffic_light():
    """Pole at the origin; the arm crosses the driver's lanes to Godot +X. Lenses face the front. Amber is lit."""
    k = Kit("traffic_light", Trim=dict(color="#33333f"), Wall2=dict(color="#e0b23c"), LampGlow=dict(color="#ffc23c", emit="#ffa51f", power=5.0), Glass=dict(color="#3a2630"))
    k.grime = 0.8
    k.prism("Trim", ngon(0.4, 8, 22.5), 0, 0.8, top=ngon(0.24, 8, 22.5), cap="t")
    k.tube("Trim", [(0, 0, 0.7), (0, 0, 5.9), (-0.5, 0, 6.5), (-7.4, 0, 6.9)], 0.13, 6, r1=0.08)

    def head(x, z, y=-0.2):
        k.box("Trim", x - 0.32, y - 0.18, z - 0.95, x + 0.32, y + 0.12, z + 0.95, b=0.07)
        frame(k, "Wall2", x - 0.42, z - 1.05, x + 0.42, z + 1.05, 0.12, y + 0.02)
        for i, m in enumerate(("Glass", "LampGlow", "Glass")):
            zz = z + 0.58 - i * 0.58
            disc(k, m, x, zz, 0.21, y - 0.2, 8)
            for a0, a1 in ((30, 90), (90, 150)):  # hood
                p0 = (x + 0.25 * math.cos(math.radians(a0)), zz + 0.25 * math.sin(math.radians(a0)))
                p1 = (x + 0.25 * math.cos(math.radians(a1)), zz + 0.25 * math.sin(math.radians(a1)))
                k.face("Trim", [(p0[0], y - 0.5, p0[1]), (p1[0], y - 0.5, p1[1]), (p1[0], y - 0.18, p1[1]), (p0[0], y - 0.18, p0[1])][::-1])
                k.face("Trim", [(p0[0], y - 0.5, p0[1]), (p1[0], y - 0.5, p1[1]), (p1[0], y - 0.18, p1[1]), (p0[0], y - 0.18, p0[1])])
    head(-6.6, 6.7)
    head(-3.6, 6.55)
    head(0, 3.7, -0.3)
    k.box("Trim", -0.28, -0.3, 1.2, 0.28, 0.0, 1.9, b=0.05, skip="b")
    k.box("LampGlow", -0.1, -0.33, 1.5, 0.1, -0.29, 1.7, skip="b")
    return k


def barrier():
    """3 m of jersey barrier with a reflector strip."""
    k = Kit("barrier", Wall=dict(color="#b5afc0", rough=0.85), Wall2=dict(color="#e8743a"), LampGlow=dict(color="#ffb347", emit="#ff9a1f", power=3.0))
    k.grime, k.grime_top = 0.7, 0.8
    prof = [(-0.36, 0), (-0.36, 0.1), (-0.17, 0.34), (-0.11, 0.86), (-0.07, 0.92), (0.07, 0.92), (0.11, 0.86), (0.17, 0.34), (0.36, 0.1), (0.36, 0)]
    for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
        k.face("Wall", [(-1.5, y0, z0), (1.5, y0, z0), (1.5, y1, z1), (-1.5, y1, z1)])
    for s in (-1, 1):
        e = [(s * 1.5, y, z) for y, z in prof]
        k.face("Wall", e if s > 0 else e[::-1])
    for r in (0, 180):
        with k.at(rz=r):
            for i in range(5):
                x = -1.35 + i * 0.58
                k.face("Wall2", [(x, -0.166, 0.42), (x + 0.3, -0.166, 0.42), (x + 0.42, -0.137, 0.68), (x + 0.12, -0.137, 0.68)])
    for x in (-1.15, 1.15):
        k.box("LampGlow", x - 0.07, -0.05, 0.92, x + 0.07, 0.05, 1.06, skip="d")
    return k


def cone():
    k = Kit("cone", Wall=dict(color="#ff6a2a", rough=0.6), Wall2=dict(color="#f2eef8", rough=0.4))
    k.grime = 0.85
    k.prism("Wall", rect(0.42, 0.42, 0.06), 0, 0.05, b=0.015)
    r = lambda z: 0.16 - 0.125 * (z - 0.05) / 0.67
    for z0, z1, m in ((0.05, 0.25, "Wall"), (0.25, 0.38, "Wall2"), (0.38, 0.5, "Wall"), (0.5, 0.59, "Wall2"), (0.59, 0.72, "Wall")):
        k.lathe(m, [(r(z0), z0), (r(z1), z1)], 10, caps="t" if z1 > 0.7 else "")
    return k


def crate():
    """Wooden cargo crate, 1.2 m."""
    k = Kit("crate", Wall=dict(color="#c08a58", rough=0.85), Trim=dict(color="#4a4250"), Neon=dict(color="#ffb347", emit="#ff9626", power=2.0))
    k.grime, k.grime_top = 0.85, 1.0
    a = 0.55
    with k.tint(0.72):
        k.box("Wall", -a, -a, 0.05, a, a, 1.12, skip="")
    for i in range(4):
        with k.side(i, 1.2, 1.2):
            for x in (-0.53, 0.53):
                k.box("Wall", x - 0.07, 0, 0, x + 0.07, 0.06, 1.17, b=0.02, skip="b")
            for z in (0.0, 1.03):
                k.box("Wall", -0.46, 0.005, z, 0.46, 0.06, z + 0.14, b=0.02, skip="blr")
            ribbon(k, "Wall", [(-0.46, 0.14), (0.46, 1.03)], 0.13, 0.02, depth=0.03)
    with k.side(0, 1.2, 1.2):
        k.box("Neon", 0.2, -0.02, 0.24, 0.42, 0.02, 0.36, skip="b")
    for x in (-0.4, 0, 0.4):
        k.box("Wall", x - 0.17, -0.6, 1.12, x + 0.17, 0.6, 1.18, b=0.02, skip="d")
    return k


def container():
    """Six-metre shipping container, doors at the front."""
    k = Kit("container", Wall=dict(color="#d0603f", rough=0.6), Trim=dict(color="#4a3f4a"), Wall2=dict(color="#e9e2ee"))
    k.grime, k.grime_top = 0.7, 2.0
    X, Y, H = 1.22, 3.03, 2.59
    for i in (1, 3):  # corrugated sides
        with k.side(i, 2 * X, 2 * Y):
            n = 10
            w = (2 * Y - 0.3) / n
            for j in range(n):
                x = -Y + 0.15 + j * w
                p = [(x, 0.08), (x + w * 0.2, 0.0), (x + w * 0.6, 0.0), (x + w * 0.8, 0.08), (x + w, 0.08)]
                for (a, ya), (b, yb) in zip(p, p[1:]):
                    k.face("Wall", [(a, ya, 0.2), (b, yb, 0.2), (b, yb, H - 0.18), (a, ya, H - 0.18)])
            for z0, z1 in ((0.05, 0.2), (H - 0.18, H)):
                k.box("Wall", -Y, -0.0, z0, Y, 0.1, z1, skip="b")
            glyph(k, 8, 0.8, 1.05, 0.9, y=-0.02, mat="Wall2", t=0.15)
            glyph(k, 5, 1.95, 1.05, 0.7, y=-0.02, mat="Wall2", t=0.15)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (X - 0.07), sy * (Y - 0.07)
            k.box("Wall", x - 0.09, y - 0.09, 0.12, x + 0.09, y + 0.09, H - 0.1, skip="td")
            for z in (0, H - 0.12):
                k.box("Trim", x - 0.11, y - 0.11, z, x + 0.11, y + 0.11, z + 0.13)
    k.floor("Wall", -X, -Y, X, Y, H - 0.02)
    with k.tint(0.8):
        for i in range(6):
            k.floor("Wall", -X + 0.15, -2.6 + i * 0.95, X - 0.15, -2.2 + i * 0.95, H - 0.005)
    with k.side(0, 2 * X, 2 * Y):  # doors
        for s in (-1, 1):
            k.box("Wall", min(0.02 * s, s * 1.1), 0.02, 0.2, max(0.02 * s, s * 1.1), 0.1, H - 0.18, b=0.03, skip="b")
            for x in (0.25, 0.8):
                k.tube("Trim", [(s * x, -0.03, 0.12), (s * x, -0.03, H - 0.1)], 0.035, 4)
                k.box("Trim", s * x - 0.13, -0.08, 1.05, s * x + 0.13, 0.0, 1.13, skip="b")
        k.box("Wall", -X, 0, 0.05, X, 0.1, 0.2, skip="b")
        k.box("Wall", -X, 0, H - 0.18, X, 0.1, H, skip="b")
    with k.side(2, 2 * X, 2 * Y):
        k.quad("Wall", -X, 0.05, X, H, 0.05)
    return k


def bench():
    k = Kit("bench", Wall=dict(color="#a8734e", rough=0.8), Trim=dict(color="#33323f"), Neon=dict(color="#4fdcff", emit="#22ccff", power=2.5))
    k.grime = 0.9
    for x in (-0.85, 0.85):
        k.box("Trim", x - 0.06, -0.28, 0, x + 0.06, 0.3, 0.42, b=0.03, skip="d")
        k.beam("Trim", (x, 0.24, 0.4), (x, 0.4, 0.95), 0.08)
        k.box("Trim", x - 0.05, -0.28, 0.62, x + 0.05, 0.28, 0.68)
        k.beam("Trim", (x, -0.24, 0.42), (x, -0.24, 0.64), 0.06)
    for i in range(4):
        y = -0.26 + i * 0.15
        k.box("Wall", -1.05, y - 0.06, 0.42, 1.05, y + 0.06, 0.48, b=0.015)
    for i in range(3):
        with k.at(0, 0.29 + i * 0.045, 0.6 + i * 0.15, rx=16):
            k.box("Wall", -1.05, -0.02, -0.06, 1.05, 0.025, 0.06, b=0.012)
    k.box("Neon", -0.78, -0.24, 0.36, 0.78, -0.2, 0.4)
    return k


def guard_rail():
    """4 m along X. The rail faces the front (-Z in Godot): put that side toward the road."""
    k = Kit("guard_rail", Metal=dict(color="#aab0c2", rough=0.35, metal=0.8), Trim=dict(color="#34333f"), LampGlow=dict(color="#ffb347", emit="#ff9a1f", power=3.0))
    k.grime = 0.9
    prof = [(-0.12, 0.44), (-0.2, 0.5), (-0.2, 0.58), (-0.1, 0.64), (-0.2, 0.7), (-0.2, 0.78), (-0.12, 0.84)]
    for r in (1, -1):
        for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
            q = [(-2, y0, z0), (2, y0, z0), (2, y1, z1), (-2, y1, z1)]
            k.face("Metal", q if r > 0 else [(x, y + 0.02, z) for x, y, z in q][::-1])
    for x in (-1, 1):
        k.box("Trim", x - 0.07, -0.08, 0, x + 0.07, 0.08, 0.92, b=0.02, skip="d")
        k.box("LampGlow", x - 0.05, -0.225, 0.61, x + 0.05, -0.12, 0.67, skip="b")
    return k


def terminal_kiosk():
    """Street terminal: hooded screen, keypad shelf, a cable run into the ground."""
    k = Kit("terminal_kiosk", Wall=dict(color="#6d7796", rough=0.45), Trim=dict(color="#2a2b38"), Glass=dict(SHOP, power=1.8), Neon=dict(color="#58ffb8", emit="#2dff9f", power=4.0))
    k.grime = 0.85
    k.prism("Trim", rect(1.5, 1.1, 0.2), 0, 0.14, b=0.04)
    k.prism("Wall", rect(1.0, 0.62, 0.14, 0, 0.08), 0.14, 1.0, cap="", top=rect(1.14, 0.72, 0.14, 0, 0.06))
    # head: side profile extruded, screen leaning back
    prof = [(-0.42, 0.98), (-0.44, 1.12), (-0.12, 1.2), (0.08, 1.98), (-0.34, 2.16), (-0.34, 2.28), (0.42, 2.28), (0.42, 0.98)]
    X = 0.62
    for (y0, z0), (y1, z1) in zip(prof, prof[1:] + prof[:1]):
        k.face("Wall", [(-X, y0, z0), (X, y0, z0), (X, y1, z1), (-X, y1, z1)])
    for s in (-1, 1):
        k.box("Wall", s * X - 0.05, -0.46, 0.96, s * X + 0.05, 0.45, 2.32, b=0.04)
        k.box("Neon", s * (X + 0.06) - 0.02, -0.3, 1.1, s * (X + 0.06) + 0.02, -0.22, 2.2, skip="l" if s > 0 else "r")
    with k.at(0, -0.035, 1.59, rx=-14.4):
        k.shop(-0.5, -0.32, 0.5, 0.32, -0.03, "screens")
        frame(k, "Trim", -0.54, -0.36, 0.54, 0.36, 0.08, -0.05, 0.05)
    with k.at(0, -0.28, 1.165, rx=-76):
        for i in range(5):
            for j in range(2):
                k.quad("Neon" if (i + j) % 4 == 0 else "Trim", -0.38 + i * 0.16, -0.1 + j * 0.11, -0.27 + i * 0.16, -0.02 + j * 0.11, -0.02)
    glyph(k, 11, -0.2, 0.38, 0.4, y=-0.292, t=0.16)
    k.box("Neon", -0.5, -0.36, 2.17, 0.5, -0.3, 2.27, skip="b")
    k.tube("Trim", [(0.3, 0.42, 1.9), (0.3, 0.62, 1.8), (0.3, 0.62, 0.0)], 0.05, 5)
    k.tube("Trim", [(0, 0.2, 2.28), (0, 0.2, 2.9)], 0.03, 4)
    with k.at(0, 0.2):
        k.lathe("Neon", [(0, 2.86), (0.07, 2.93), (0, 3.0)], 5)
    k.box("Trim", -0.35, 0.42, 1.1, 0.12, 0.52, 1.8, skip="f")
    return k


def scrap_pile():
    """Heap of flattened cars, girders, tyres and one still-blinking sign."""
    k = Kit("scrap_pile", Wall=dict(color="#b07a62", rough=0.85), Metal=dict(color="#8c8f9e", rough=0.55), Trim=dict(color="#3c3a46"), Neon=dict(color="#b6ff3d", emit="#9dff1f", power=3.0))
    k.grime, k.grime_top = 0.5, 3.5
    rng = random.Random(21)
    tones = [(1, .8, .7), (.55, .75, .85), (.9, .85, .5), (.6, .5, .65), (.75, .9, .75)]
    # crushed shells, stacked like bricks
    for x, y, z, a in ((-2.4, 0.4, 0, 8), (1.6, 0.9, 0, -14), (-0.4, -1.9, 0, 24), (-0.8, 0.8, 0.95, -20), (1.5, -0.6, 0.9, 60), (0.2, 0.3, 1.85, 12)):
        with k.at(x, y, z, rz=a, ry=rng.uniform(-6, 6) if z else 0):
            with k.tint(*rng.choice(tones)):
                k.box("Wall", -1.9, -0.85, 0, 1.9, 0.85, 0.6, b=0.14, skip="d")
                k.prism("Wall", rect(2.0, 1.45, 0.1, 0.1, 0), 0.6, 0.95, top=rect(1.7, 1.2, 0.1, 0.1, 0), cap="t")
            k.prism("Trim", rect(2.04, 1.49, 0.1, 0.1, 0), 0.66, 0.86, top=rect(1.8, 1.3, 0.1, 0.1, 0), cap="")
    for i in range(6):  # tyres
        a = rng.uniform(0, 6.28)
        r = rng.uniform(2.9, 4.0)
        tire(k, r * math.cos(a), r * 0.8 * math.sin(a), 0.08 if i % 2 else 0.3, 0.42, 0.26, rx=rng.uniform(-10, 10) if i % 2 else 70, rz=rng.uniform(0, 360), n=7)
    for i in range(6):  # girders and pipes sticking out
        a = rng.uniform(0, 6.28)
        p = (1.2 * math.cos(a), 1.2 * math.sin(a), rng.uniform(1.0, 2.2))
        q = (3.4 * math.cos(a + .4), 2.9 * math.sin(a + .4), rng.uniform(0.5, 4.2))
        k.tube("Metal", [p, q], rng.uniform(0.07, 0.15), 4 if i % 2 else 5, smooth=bool(i % 2 == 0), caps=True)
    with k.at(-0.7, -0.9, 2.35, rz=-18, rx=-22, ry=14):
        k.box("Trim", -1.1, -0.1, 0, 1.1, 0.1, 0.9, b=0.04)
        frame(k, "Neon", -1.02, 0.08, 1.02, 0.82, 0.06, -0.13)
        glyph(k, 10, -0.75, 0.2, 0.5, y=-0.13)
        glyph(k, 7, 0.1, 0.2, 0.5, y=-0.13)
    barrel(k, 3.1, -2.2)
    with k.at(-3.6, -1.8, 0.3, rx=90, rz=35):
        barrel(k, 0, 0, -0.45)
    return k


def stilt_house():
    """Tumbledown home: patched boxes on legs, a leaning roof, one good lamp."""
    k = Kit("stilt_house", Wall=dict(color="#a88a78", rough=0.85), Trim=dict(color="#4b4350"), Windows=dict(power=1.8), Neon=dict(color="#c65bff", emit="#b23cff"), LampGlow=dict(color="#ffcf8f", emit="#ffb65e", power=4.0))
    k.grime_top = 5
    fz = 3.4
    for x, y, l in ((-3.6, -2.8, 0.3), (3.4, -2.9, -0.2), (-3.5, 2.9, 0.2), (3.5, 2.8, -0.35), (0, -3.0, 0.1), (0.1, 2.9, 0)):
        k.beam("Trim", (x + l, y, 0), (x, y, fz), 0.28)
    k.beam("Trim", (-3.4, -2.8, 0.6), (3.3, -2.9, 3.1), 0.14)
    k.beam("Trim", (-3.5, 2.9, 3.0), (3.4, 2.8, 0.7), 0.14)
    k.beam("Trim", (3.4, -2.8, 0.5), (3.5, 2.8, 3.1), 0.14)
    k.box("Wall", -4.4, -4.6, fz, 4.3, 3.5, fz + 0.22, b=0.05)
    with k.tint(0.55):
        for i in range(7):
            k.floor("Wall", -4.35, -4.5 + i * 1.15, 4.25, -4.42 + i * 1.15, fz + 0.225)
    # hut
    X0, X1, Y0, Y1, h = -3.7, 2.6, -2.6, 3.0, fz + 3.0
    k.box("Wall", X0, Y0, fz + 0.2, X1, Y1, h, skip="d")
    rng = random.Random(5)
    for i, (w, d) in enumerate(((X1 - X0, Y1 - Y0),) * 4):  # patchwork sheets
        with k.at((X0 + X1) / 2, (Y0 + Y1) / 2):
            with k.side(i, w, d):
                L = w if i % 2 == 0 else d
                x = -L / 2
                while x < L / 2 - 0.6:
                    s = rng.uniform(0.9, 1.7)
                    with k.tint(*rng.choice([(1, .9, .8), (.55, .72, .75), (.85, .55, .45), (.5, .48, .55), (.9, .8, .5)])):
                        z0, z1 = fz + 0.25 + rng.uniform(0, 0.5), h - rng.uniform(0, 0.6)
                        k.box("Wall", x, -rng.uniform(0.05, 0.11), z0, min(x + s, L / 2), 0, z1, skip="b")
                    x += s + rng.uniform(-0.1, 0.15)
    with k.side(0, 0, -2 * Y0):
        k.quad("Windows", -3.0, fz + 1.2, -1.3, fz + 2.4, -0.14, (3, 5, 4, 6))
        frame(k, "Trim", -3.05, fz + 1.15, -1.25, fz + 2.45, 0.14, -0.18, 0.06)
        with k.at(0.9, -0.1):
            door(k, 0, 1.0, 2.1, z=fz + 0.22, lamp=None)
        ribbon(k, "Neon", [(-3.2, fz + 2.75), (2.2, fz + 2.6)], 0.07, -0.16)
        lantern(k, -0.5, -1.3, fz + 2.5, 0.26, cord=0.35)
        lantern(k, 2.5, -1.4, fz + 2.45, 0.2, cord=0.3)
    with k.at(0.0, 0.2):
        with k.side(1, 5.2, 5.6):
            k.quad("Windows", -1.8, fz + 1.2, 0.0, fz + 2.5, -0.14, (10, 3, 11, 4))
            frame(k, "Trim", -1.85, fz + 1.15, 0.05, fz + 2.55, 0.14, -0.18, 0.06)
    # lean-to roof in three crooked sheets
    for i, (a, b, dz, t) in enumerate(((-4.5, -1.6, 0.0, (.6, .5, .5)), (-1.8, 1.0, 0.12, (.45, .6, .62)), (0.8, 3.5, -0.03, (.75, .5, .4)))):
        z0, z1 = h + 0.05 + dz, h + 1.35 + dz
        with k.tint(*t):
            top = [(a, -4.7, z0), (b, -4.7, z0 + 0.05), (b, 3.6, z1 + 0.05), (a, 3.6, z1)]
            k.face("Wall", top)
            k.face("Wall", [(x, y, z - 0.1) for x, y, z in top][::-1])
            for p, q in zip(top, top[1:] + top[:1]):
                k.face("Wall", [(p[0], p[1], p[2] - 0.1), (q[0], q[1], q[2] - 0.1), q, p])
    for s, x in ((-1, X0), (1, X1)):  # infill under the roof
        q = [(x, Y0, h), (x, Y1, h), (x, Y1, h + 1.2)]
        k.face("Wall", q if s > 0 else q[::-1])
    k.face("Wall", [(X1, Y1, h), (X0, Y1, h), (X0, Y1, h + 1.2), (X1, Y1, h + 1.2)])
    for x in (-4.1, 3.2):
        k.beam("Trim", (x, -4.4, fz + 0.2), (x, -4.4, h + 0.1), 0.14)
    railing(k, [(4.2, 3.3, fz + 0.2), (4.2, -4.5, fz + 0.2), (1.8, -4.5, fz + 0.2)], 0.95, posts=1.6)
    railing(k, [(0.4, -4.5, fz + 0.2), (-4.3, -4.5, fz + 0.2)], 0.95, posts=1.6)
    # ladder down to the street, junk, aerial
    for x in (0.7, 1.5):
        k.beam("Trim", (x, -5.6, 0), (x, -4.4, fz + 0.9), 0.1)
    for i in range(7):
        t = (i + 0.7) / 9
        k.box("Trim", 0.7, -5.6 + 1.2 * t - 0.05, (fz + 0.9) * t, 1.5, -5.6 + 1.2 * t + 0.05, (fz + 0.9) * t + 0.07, skip="lr")
    with k.tint(0.6, 0.8, 0.85):
        barrel(k, 3.6, 2.4, fz + 0.2, 0.38, 1.1, "Wall")
    barrel(k, 3.5, -3.6, fz + 0.2, 0.28, 0.6, "Trim", 7)
    tire(k, -1.0, 1.0, 0.05, 0.42, 0.26, n=8)
    tire(k, -1.1, 1.1, 0.31, 0.42, 0.26, n=8)
    k.box("Wall", 1.2, 0.4, 0, 2.4, 1.6, 0.9, b=0.05, skip="d")
    dish(k, 2.0, 2.2, h + 1.1, 0.75, rz=30)
    mast(k, -3.0, 2.4, h + 1.1, 3.4, 0.05, 2, tip="LampGlow")
    return k
