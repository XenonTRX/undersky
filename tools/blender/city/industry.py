"""Docks and foundries."""
import math
import random

from kit import Kit, offset, ngon, rect
from parts import *

HOT = dict(color="#ff9a4a", emit="#ff5a12", power=3.5)


def _cladding(k, L, z0, z1, step=1.5, mat="Wall", skip=()):
    """Vertical ribs so big sheds read as corrugated."""
    n = max(1, round(L / step))
    for i in range(n + 1):
        x = -L / 2 + L * i / n
        if any(a < x < b for a, b in skip):
            continue
        k.box(mat, x - 0.12, -0.14, z0, x + 0.12, 0, z1, skip="btd")


def _dock_door(k, x, w=4.2, h=4.2, z=0.0, lit=False, number=0, mat="Metal"):
    if lit:
        k.quad("LampGlow", x - w / 2, z, x + w / 2, z + h * 0.42, -0.02)
        shutter(k, x - w / 2, z + h * 0.42, x + w / 2, z + h, -0.06, mat, 4)
    else:
        shutter(k, x - w / 2, z, x + w / 2, z + h, -0.06, mat, 7)
    for a, b in ((x - w / 2 - 0.35, x - w / 2), (x + w / 2, x + w / 2 + 0.35)):
        k.box("Trim", a, -0.35, z, b, 0, z + h + 0.35, skip="bd")
    k.box("Trim", x - w / 2, -0.35, z + h, x + w / 2, 0, z + h + 0.35, skip="blr")
    glyph(k, number, x - 0.6, z + h + 0.65, 1.2, y=-0.17, mat="Wall2", t=0.16)


def warehouse_a():
    """Gabled dock shed, door open a crack."""
    k = Kit("warehouse_a", Wall=dict(color="#5f8590", rough=0.6), Wall2=dict(color="#e8c34a"), LampGlow=dict(color="#ffd9a0", emit="#ffb765", power=4.0))
    W, D, H, R = 22.0, 30.0, 8.0, 11.6
    with k.tint(0.55):
        k.prism("Wall", rect(W + 0.4, D + 0.4), 0, 1.1, b=0.1)
    for i in (1, 3):
        with k.side(i, W, D):
            k.quad("Wall", -D / 2, 1.0, D / 2, H)
            _cladding(k, D, 1.1, H, 2.5)
            k.quad("Trim", -11, 5.6, 11, 6.9, -0.16)
            for j in range(6):
                k.quad("LampGlow" if j in (1, 2, 4) else "Metal", -10.6 + j * 3.6, 5.8, -7.4 + j * 3.6, 6.7, -0.19)
    for i in (0, 2):
        with k.side(i, W, D):
            k.face("Wall", [(-W / 2, 0, 0), (W / 2, 0, 0), (W / 2, 0, H), (0, 0, R), (-W / 2, 0, H)])
            n = 8
            for j in range(n + 1):
                x = -W / 2 + W * j / n
                top = R - (R - H) * abs(x) / (W / 2)
                if abs(x) > 4.6:
                    k.box("Wall", x - 0.12, -0.14, 1.1, x + 0.12, 0, top, skip="btd")
            if i == 0:
                _dock_door(k, 0, 8.0, 5.6, lit=True, number=6)
                disc(k, "Trim", 0, 9.4, 1.0, -0.05, 10)
                disc(k, "LampGlow", 0, 9.4, 0.75, -0.08, 10)
                door(k, 7.6)
                k.box("Wall2", -4.9, -0.7, 0, -4.5, -0.3, 1.2, b=0.08, skip="d")
                k.box("Wall2", 4.5, -0.7, 0, 4.9, -0.3, 1.2, b=0.08, skip="d")
                for x in (-7.6, 7.6):
                    k.beam("Trim", (x, 0, 6.6), (x, -1.0, 6.9), 0.09)
                    with k.at(x, -1.0, 6.55):
                        k.lathe("Trim", [(0.5, 0), (0.12, 0.4)], 8)
                        k.lathe("LampGlow", [(0.001, 0.05), (0.42, 0.05)], 8)
            else:
                _dock_door(k, -4.6, 5, 4.8, number=1)
                _dock_door(k, 4.6, 5, 4.8, number=10)
    # roof with eaves, ribs and ridge vent
    E, F = W / 2 + 0.7, D / 2 + 0.8
    ze = H - 0.7 * (R - H) / (W / 2)
    for s in (-1, 1):
        a = [(0, -F, R + .15), (0, F, R + .15), (s * E, F, ze + .15), (s * E, -F, ze + .15)]
        with k.tint(0.72, 0.7, 0.75):
            k.face("Wall", a if s < 0 else a[::-1])
            b = [(x, y, z - 0.3) for x, y, z in a]
            k.face("Wall", b[::-1] if s < 0 else b)
            for i in range(9):
                y = -F + 0.15 + (2 * F - 0.3) * i / 8
                q = [(0.0, y - .1, R + .3), (0.0, y + .1, R + .3), (s * E, y + .1, ze + .3), (s * E, y - .1, ze + .3)]
                k.face("Wall", q if s < 0 else q[::-1])
        for y, f in ((-F, 1), (F, -1)):
            q = [(0, y, R - .15), (s * E, y, ze - .15), (s * E, y, ze + .15), (0, y, R + .15)]
            k.face("Wall2", q if s * f > 0 else q[::-1])
        q = [(s * E, -F, ze - .15), (s * E, F, ze - .15), (s * E, F, ze + .15), (s * E, -F, ze + .15)]
        k.face("Trim", q if s > 0 else q[::-1])
    k.box("Trim", -1.0, -11, R - 0.2, 1.0, 11, R + 0.9, b=0.2, skip="d")
    for y in (-7, 7):
        with k.at(5.5, y, 9.6):
            k.cyl("Metal", 0.45, 0, 1.0, 8, caps="")
            k.lathe("Metal", [(0.8, 0.9), (0.6, 1.35), (0, 1.6)], 8)
    for i in range(3):
        with k.at(W / 2 + 1.2, -9 + i * 1.4):
            barrel(k, 0, 0)
    return k


def warehouse_b():
    """Sawtooth-roofed depot: a loading dock on the front and glowing north lights."""
    k = Kit("warehouse_b", Wall=dict(color="#9a6a5a", rough=0.75), Wall2=dict(color="#e9c84f"), Trim=dict(color="#4b4a5a"), LampGlow=dict(color="#ffd9a0", emit="#ffb765", power=4.0))
    W, D, H = 36.0, 22.0, 7.4
    p = rect(W, D, 0.5)
    k.prism("Wall", p, 0, H, cap="")
    with k.tint(0.55):
        k.prism("Wall", offset(p, 0.15), 0, 1.2, b=0.1)
    # sawtooth
    n = 4
    s = W / n
    for i in range(n):
        x0, x1 = -W / 2 + i * s, -W / 2 + (i + 1) * s
        zt = H + 3.6
        with k.tint(0.6, 0.6, 0.7):
            k.face("Wall", [(x0, -D / 2, H + .2), (x1, -D / 2, zt), (x1, D / 2, zt), (x0, D / 2, H + .2)])
        with k.at(x1, 0, 0, rz=90):  # glazing faces +x
            k.quad("Windows", -D / 2 + 0.4, H + 0.2, D / 2 - 0.4, zt - 0.1, 0, (i * 3, 4, i * 3 + 7, 5))
            k.box("Wall", -D / 2, -0.35, zt - 0.25, D / 2, 0.2, zt + 0.12, skip="")
            for j in range(8):
                x = -D / 2 + 0.4 + (D - 0.8) * j / 7
                k.box("Trim", x - 0.07, -0.12, H, x + 0.07, 0, zt - 0.1, skip="btd")
        for y, f in ((-D / 2, 1), (D / 2, -1)):
            t = [(x0, y, H), (x1, y, H), (x1, y, zt), (x0, y, H + 0.2)]
            k.face("Wall", t if f > 0 else t[::-1])
    k.prism("Wall", offset(p, 0.18), H - 0.35, H + 0.1, b=0.08, cap="d")
    with k.side(0, W, D):
        # raised dock with canopy
        k.box("Wall", -16.5, -3.2, 0, 10.5, 0, 1.15, b=0.08, skip="bd")
        for j in range(14):
            x = -16.5 + j * 27 / 14
            with k.tint(1 if j % 2 else 0.12):
                k.quad("Wall2", x, 0.8, x + 27 / 14, 1.08, -3.23)
        for j in range(4):
            x = -13.2 + j * 6.7
            _dock_door(k, x, 4.4, 4.0, 1.15, lit=j in (1, 3), number=j + 2, mat="Trim")
            for a in (-1.5, 1.5):
                k.box("Trim", x + a - 0.25, -3.5, 0.45, x + a + 0.25, -3.2, 1.0, skip="b")
        k.face("Trim", [(-17, -4.4, 6.2), (11, -4.4, 6.2), (11, 0, 6.9), (-17, 0, 6.9)])
        k.face("Trim", [(11, -4.4, 6.15), (-17, -4.4, 6.15), (-17, 0, 6.6), (11, 0, 6.6)])
        k.box("Wall2", -17, -4.5, 5.95, 11, -4.38, 6.25)
        for x in (-16.4, -9.8, -3.1, 3.6, 10.3):
            k.beam("Trim", (x, -4.1, 1.0 if x < 10 else 0), (x, -4.1, 6.2), 0.2)
        for x in (-13.2, -6.5, 0.2, 6.9):
            k.box("LampGlow", x - 0.8, -2.4, 6.1, x + 0.8, -2.1, 6.22, skip="t")
        for i in range(5):  # steps
            k.box("Wall", 10.5 + i * 0.4, -2.2, 0, 10.9 + i * 0.4, -0.2, 1.15 - (i + 1) * 0.2, skip="lbd")
        door(k, 13.8, 1.2, 2.4)
        fascia(k, 11.8, 3.9, 16.8, 5.6, -0.3, seed=2, count=3, neon="LampGlow")
    for i in (1, 3):
        with k.side(i, W, D):
            _cladding(k, D - 1, 1.2, H - 0.3, 2.6)
            pipe(k, [(8, -0.3, 0), (8, -0.3, H + 1)], 0.16)
    with k.side(2, W, D):
        _cladding(k, W - 1, 1.2, H - 0.3, 3.5, skip=((-4, 4),))
        _dock_door(k, 0, 5.5, 5, number=0, mat="Trim")
    for x, y in ((14.5, -5), (14.5, 3)):
        with k.at(x - 9, y, H + 2.4):
            k.cyl("Trim", 0.5, 0, 1.6, 8, caps="")
            k.lathe("Trim", [(0.9, 1.5), (0.6, 1.95), (0, 2.2)], 8)
    return k


def factory_a():
    """Foundry: glowing pour bay, blast furnace, two stacks and too many pipes."""
    k = Kit("factory_a", Wall=dict(color="#8a5a4c", rough=0.8), Trim=dict(color="#35313c"), Metal=dict(color="#a08a80", rough=0.5), LampGlow=HOT)
    k.grime_top = 14
    # casting hall
    W, D, H = 24.0, 26.0, 13.0
    with k.at(-7, 1):
        p = rect(W, D, 0.8)
        with k.tint(0.6):
            k.prism("Wall", offset(p, 0.3), 0, 2.0, b=0.2)
        k.prism("Wall", p, 0, H, cap="")
        k.cap(p, H, H + 1.0, out=0.3, t=0.4, b=0.2)
        for i in range(4):
            L = D if i % 2 else W
            with k.side(i, W, D):
                n = 5
                for j in range(n + 1):
                    x = -L / 2 + 1 + (L - 2) * j / n
                    if i == 0 and abs(x) < 7.5:  # keep the pour bay clear
                        k.box("Wall", x - 0.45, -0.6, 7.8, x + 0.45, 0, H - 0.4, b=0.12, skip="bdt")
                        continue
                    k.box("Wall", x - 0.45, -0.6, 0, x + 0.45, 0, H - 0.4, b=0.12, skip="bdt")
                for j in range(n):
                    x = -L / 2 + 1 + (L - 2) * (j + 0.5) / n
                    if i:
                        k.quad("Windows", x - 1.3, 6.4, x + 1.3, 11.4, -0.05, (j + i * 3, i, j + i * 3 + 1, i + 2))
                    else:
                        k.quad("Windows", x - 1.3, 8.8, x + 1.3, 11.4, -0.05, (j + 5, 6, j + 6, 7))
        with k.side(0, W, D):  # the pour bay
            k.quad("LampGlow", -6.0, 0.1, 6.0, 6.4, -0.05)
            for x in (-6.6, 6.6):
                k.box("Trim", x - 0.6, -1.4, 0, x + 0.6, 0, 7.4, b=0.15, skip="bd")
            k.box("Trim", -7.4, -1.6, 6.4, 7.4, 0, 7.8, b=0.2, skip="b")
            for x in (-3.6, 0, 3.6):  # machinery silhouettes against the heat
                k.box("Trim", x - 0.9, -0.9, 0, x + 0.9, -0.1, 1.6 + (x == 0) * 0.9, skip="bd")
                k.beam("Trim", (x + 0.3, -0.4, 1.6), (x + 0.3, -0.4, 6.4), 0.18)
            with k.at(0, -0.8, 4.3):
                k.lathe("Trim", [(0.8, -0.9), (1.25, 0.5), (1.1, 0.5)], 8)
            for j in range(8):
                with k.tint(1 if j % 2 else 0.2):
                    k.quad("Metal", -6 + j * 1.5, 6.75, -4.5 + j * 1.5, 7.4, -1.63)
        # roof monitor glows
        k.box("Wall", -3, -10, H + 0.1, 3, 10, H + 3.2, skip="d")
        k.box("Trim", -3.6, -10.6, H + 3.2, 3.6, 10.6, H + 3.7, b=0.15)
        for s, r in ((-1, -90), (1, 90)):
            with k.at(s * 3.04, 0, 0, rz=r):
                for j in range(5):
                    k.quad("LampGlow", -9.4 + j * 3.9, H + 1.1, -6.2 + j * 3.9, H + 2.6)
    # blast furnace
    with k.at(12.5, 3.5):
        k.cyl("Trim", 4.6, 0, 1.4, 12, b=0.2)
        k.lathe("Metal", [(3.6, 1.4), (3.6, 7), (4.2, 10.5), (3.0, 18), (2.0, 22), (2.0, 25)], 12, caps="t")
        for z, r in ((4.6, 3.75), (10.4, 4.35), (17.8, 3.2)):
            k.lathe("Trim", [(r, z), (r, z + 0.6)], 12, caps="td")
        k.lathe("LampGlow", [(3.72, 6.6), (3.76, 7.1)], 12)
        for a in (-150, -90, -30):
            with k.at(rz=a + 90):
                k.box("LampGlow", -0.5, -3.75, 2.2, 0.5, -3.4, 3.4, skip="b")
        k.lathe("Trim", [(5.4, 13.0), (5.4, 13.25)], 12, caps="td")
        railing(k, [(5.3 * math.cos(math.radians(a)), 5.3 * math.sin(math.radians(a)), 13.25) for a in range(15, 375, 60)], 1.0, posts=9, closed=True)
        # downcomer
        k.tube("Metal", [(0, 0, 25), (0, 0, 27.5), (-3, 0, 28.5), (-9, -3, 20), (-9, -3, H + 0.6)], 0.85, 7)
        k.tube("Metal", [(0, 3.4, 4), (0, 7.5, 4), (0, 7.5, 9), (-8, 7.5, 9)], 0.55, 6)
    # stacks
    for x, y, h, r in ((-14, 8, 37, 1.7), (-8, 9.5, 31, 1.45)):
        with k.at(x, y):
            k.lathe("Wall", [(r * 1.5, H), (r * 1.35, H + 2), (r, h - 2), (r * 1.12, h - 1.6), (r * 1.12, h)], 10)
            k.lathe("Trim", [(r * 1.12, h), (r * 0.8, h), (r * 0.8, h - 1.2)], 10)
            k.lathe("LampGlow", [(r * 0.8, h - 1.0), (0, h - 1.0)], 10)
            for f in (0.45, 0.7):
                z = H + (h - H) * f
                rr = r * (1.35 - 0.35 * (z - H) / (h - H)) + 0.12
                with k.tint(0.5):
                    k.lathe("Wall", [(rr, z), (rr, z + 1.0)], 10)
            ladder(k, 0, -r * 1.42, H, h - 2, 0.6, step=2.4)
    # pipe rack along the front
    for i, z in enumerate((3.6, 4.3, 5.0)):
        k.tube("Metal", [(6.2, -8.0 - i * 0.7, 0.4), (6.2, -8.0 - i * 0.7, z), (18.5, -8.0 - i * 0.7, z), (18.5, 0, z), (16.6, 1.0, z)], 0.26, 6)
    for x in (8.5, 13, 17.4):
        for y in (-7.6, -9.8):
            k.beam("Trim", (x, y, 0), (x, y, 5.4), 0.25)
        k.beam("Trim", (x, -7.4, 5.4), (x, -10, 5.4), 0.25)
        k.beam("Trim", (x, -7.4, 3.2), (x, -10, 3.2), 0.2)
    # tank and slag bins
    with k.at(15.5, -4.2):
        k.lathe("Metal", [(2.1, 0), (2.1, 5.6), (1.5, 6.4), (0, 6.7)], 10, crease=60)
        ladder(k, 0, -2.2, 0, 5.6)
    for x in (7.4, 9.9):
        k.prism("Trim", rect(1.7, 1.6, 0.2, x, -4.8), 0, 1.4, cap="", top=rect(2.1, 2.0, 0.2, x, -4.8))
        k.face("LampGlow", [(px, py, 1.25) for px, py in rect(2.0, 1.9, 0.2, x, -4.8)])
    return k


def silo():
    """Pair of grain-and-ore silos with a headhouse."""
    k = Kit("silo", Metal=dict(color="#9fa6b8", rough=0.42), Wall2=dict(color="#d8543f"))
    k.prism("Wall", rect(15, 8, 0.8), 0, 0.6, b=0.15)
    for x in (-3.6, 3.6):
        with k.at(x, 0):
            for a in range(0, 360, 60):
                with k.at(rz=a):
                    k.beam("Trim", (2.7, 0, 0.5), (2.7, 0, 4.2), 0.35)
            k.lathe("Metal", [(0.7, 1.7), (3.1, 4.2)], 14)
            k.lathe("Metal", [(3.1, 4.2), (3.1, 15.0), (2.7, 15.9), (1.2, 16.9), (0.0, 17.2)], 14, crease=62)
            for z in (4.1, 7.6, 11.2, 14.6):
                k.lathe("Trim", [(3.2, z), (3.2, z + 0.3)], 14, caps="")
            k.lathe("Wall2", [(3.14, 12.0), (3.14, 13.8)], 14)
            glyph(k, 7 if x < 0 else 9, -0.9, 8.1, 2.0, y=-3.16, mat="Wall2", t=0.15)
            k.box("Trim", -0.5, -0.5, 0.6, 0.5, 0.5, 1.8, skip="d")
    # walkway, headhouse, conveyor
    k.box("Trim", -5.4, -0.9, 17.1, 5.4, 0.9, 17.35)
    railing(k, [(-5.4, -0.85, 17.35), (5.4, -0.85, 17.35)], 1.0, posts=2.7)
    railing(k, [(5.4, 0.85, 17.35), (-5.4, 0.85, 17.35)], 1.0, posts=2.7)
    k.box("Wall", -1.4, -1.3, 17.3, 1.4, 1.3, 20.4, b=0.15, skip="d")
    k.box("LampGlow", -0.7, -1.36, 18.5, 0.7, -1.28, 19.4, skip="b")
    lattice(k, (0, 0, 0.6), (0, 0, 17.0), 1.5, 9, "Trim", 0.16, 0.09)
    ladder(k, 0, -0.95, 0.6, 17.2, 0.6, "Trim", 1.4)
    duct(k, [(1.2, 0.6, 19.6), (7.2, 0.6, 14.2), (7.2, 0.6, 0.6)], 0.7, "Metal")
    mast(k, -0.9, 0.7, 20.3, 3.6, 0.08, 0)
    for x in (-7.0, 7.0):
        k.box("LampGlow", x - 0.2, -3.7, 0.6, x + 0.2, -3.4, 1.2, skip="d")
    return k


def crane():
    """Quay crane. The boom reaches forward over the edge of the island."""
    k = Kit("crane", Wall=dict(color="#e2643a", rough=0.55), Trim=dict(color="#34333f"), LampGlow=dict(color="#ff5a4a", emit="#ff2a1a", power=5.0))
    k.grime_top = 10
    X, Y0, Y1, HZ = 8.0, -7.0, 7.0, 28.0
    for x in (-X, X):
        for y in (Y0, Y1):
            k.box("Trim", x - 0.9, y - 2.2, 0, x + 0.9, y + 2.2, 1.5, b=0.25, skip="d")
            k.prism("Wall", rect(1.5, 1.5, 0.25, x, y), 1.5, HZ, cap="", top=rect(1.1, 1.1, 0.2, x * 0.86, y))
        k.box("Wall", x - 0.55, Y0, 9.0, x + 0.55, Y1, 10.4, b=0.15, skip="fb")
        k.beam("Wall", (x * 0.95, Y0, 10.2), (x * 0.88, Y1, HZ - 1), 0.6)
    for y in (Y0, Y1):
        k.box("Wall", -X, y - 0.5, 9.0, X, y + 0.5, 10.4, b=0.15, skip="lr")
        k.box("Wall", -X, y - 0.6, HZ - 0.8, X, y + 0.6, HZ + 0.8, b=0.15)
        k.beam("Wall", (-X * 0.9, y, 10.4), (0, y, HZ - 0.8), 0.45)
        k.beam("Wall", (X * 0.9, y, 10.4), (0, y, HZ - 0.8), 0.45)
    # girder pair and boom
    for x in (-2.2, 2.2):
        k.box("Wall", x - 0.4, -36, HZ + 0.8, x + 0.4, 18, HZ + 2.6, b=0.1)
        k.beam("Trim", (x * 1.35, -36, HZ + 3.6), (x * 1.35, 18, HZ + 3.6), 0.08)
        for i in range(10):
            y = -35.6 + i * 5.9
            k.beam("Trim", (x * 1.3, y, HZ + 2.5), (x * 1.35, y, HZ + 3.6), 0.08)
    for i in range(8):
        y = -35 + i * 7.4
        k.box("Trim", -1.8, y - 0.3, HZ + 1.0, 1.8, y + 0.3, HZ + 1.6, skip="lr")
    # A-frame and stays
    ap = 45.0
    for x in (-X * 0.86, X * 0.86):
        k.beam("Wall", (x, Y0, HZ + 0.8), (x * 0.35, Y0 + 1, ap), 0.8)
        k.beam("Wall", (x, Y1, HZ + 0.8), (x * 0.35, Y0 + 1.4, ap), 0.55)
    k.box("Wall", -3.2, Y0 + 0.4, ap - 0.6, 3.2, Y0 + 1.6, ap + 0.5, b=0.15)
    for x in (-2.0, 2.0):
        k.beam("Trim", (x, Y0 + 1, ap), (x, -34, HZ + 2.6), 0.22)
        k.beam("Trim", (x, Y0 + 1, ap), (x, -20, HZ + 2.6), 0.22)
        k.beam("Trim", (x, Y0 + 1, ap), (x, 16.5, HZ + 2.6), 0.22)
    # machinery house
    k.box("Wall2", -3.4, 8.5, HZ + 2.6, 3.4, 16.5, HZ + 6.4, b=0.2)
    k.quad("LampGlow", -2.4, HZ + 4.6, 2.4, HZ + 5.2, 8.46)
    # trolley, cab, spreader and box
    ty = -19.0
    k.box("Trim", -2.9, ty - 2, HZ + 0.1, 2.9, ty + 2, HZ + 0.9, b=0.1)
    k.box("Wall2", 1.2, ty + 2.2, HZ - 2.6, 3.4, ty + 4.8, HZ + 0.2, b=0.2)
    k.quad("LampGlow", 1.45, HZ - 2.2, 3.15, HZ - 0.9, ty + 2.16)
    for x in (-1.0, 1.0):
        for y in (-2.4, 2.4):
            k.tube("Trim", [(x, ty + y * 0.6, HZ), (x, ty + y, 17.0)], 0.05, 3)
    k.box("Wall", -1.1, ty - 3.0, 16.6, 1.1, ty + 3.0, 17.0)
    with k.tint(0.45, 1, 1):
        k.box("Wall", -1.22, ty - 3.05, 13.9, 1.22, ty + 3.05, 16.5, b=0.08)
    # lights, access tower
    for x, y, z in ((-2.2, -36, HZ + 2.8), (2.2, -36, HZ + 2.8), (0, Y0 + 1, ap + 0.7), (0, 18, HZ + 2.8)):
        with k.at(x, y, z):
            k.lathe("LampGlow", [(0.3, 0), (0.3, 0.4), (0, 0.6)], 6)
    ladder(k, X + 0.95, Y1 - 0.6, 1.5, 9.4, 0.7, step=1.2)
    return k


def gantry():
    """Portal on rubber feet, wide enough to straddle a 20 m road, with a hoist and a lit sign beam."""
    k = Kit("gantry", Wall=dict(color="#e0a93a", rough=0.55), Trim=dict(color="#32313c"), LampGlow=dict(color="#ffe0b0", emit="#ffc070", power=5.0))
    X, H = 13.0, 11.0
    for s in (-1, 1):
        k.box("Trim", s * X - 0.8, -4.6, 0, s * X + 0.8, 4.6, 1.3, b=0.2, skip="d")
        for j in range(6):
            with k.tint(1 if j % 2 else 0.12):
                k.quad("Wall", s * X - 0.7 + j * 0.234, 0.15, s * X - 0.7 + (j + 1) * 0.234, 1.0, -4.63)
        for y in (-3.4, 3.4):
            k.prism("Wall", rect(1.1, 1.3, 0.2, s * X, y), 1.3, H, cap="", top=rect(1.1, 1.3, 0.2, s * X, y * 0.55))
        k.beam("Wall", (s * X, -3.0, 4.6), (s * X, 3.0, 4.6), 0.5)
        ladder(k, s * (X + 0.75), 0, 1.3, H, 0.6, step=1.4)
    for y in (-1.9, 1.9):
        k.box("Wall", -X - 0.9, y - 0.5, H, X + 0.9, y + 0.5, H + 1.9, b=0.15)
        for i in range(9):
            x = -X + 1.6 + i * (2 * X - 3.2) / 8
            with k.at(0, y - 0.52 if y < 0 else y + 0.52, 0, rz=0 if y < 0 else 180):
                with k.tint(0.55):
                    ribbon(k, "Wall", [(x - 1.2, H + 0.35), (x, H + 1.55), (x + 1.2, H + 0.35)], 0.16)
    k.box("Trim", -X, -2.9, H + 1.9, X, 2.9, H + 2.05)
    for y in (-2.8, 2.8):
        railing(k, [(-X, y, H + 2.05), (X, y, H + 2.05)], 1.0, posts=3.3)
    # hoist
    k.box("Trim", 2.4, -1.7, H + 0.2, 5.6, 1.7, H + 1.4, b=0.15)
    k.box("Wall", 5.8, -2.6, H - 2.6, 7.8, -0.4, H - 0.1, b=0.2)
    k.quad("LampGlow", 6.0, H - 2.1, 7.6, H - 1.0, -2.63)
    k.beam("Trim", (6.8, -1.5, H - 0.1), (6.8, -1.5, H + 0.4), 0.3)
    for x in (3.6, 4.4):
        k.tube("Trim", [(x, 0, H + 0.3), (x, 0, H - 1.7)], 0.05, 3)
    k.box("Wall", 3.4, -0.3, H - 2.3, 4.6, 0.3, H - 1.6, b=0.1)
    k.tube("Metal", [(4, 0, H - 2.3), (4, 0, H - 2.8), (4.35, 0, H - 3.1), (4.1, 0, H - 3.45), (3.7, 0, H - 3.2)], 0.1, 5)
    # lane lights: a downward wash and two arrows
    for x in (-8, -2.7, 9.6):
        k.box("LampGlow", x - 1.0, -1.3, H - 0.12, x + 1.0, 1.3, H + 0.02, skip="t")
    for x, g in ((-9.5, 7), (-6.5, 7), (0.2, 4)):
        for r in (0, 180):
            with k.at(x, 0, 0, rz=r):
                k.box("Trim", -1.1, -3.1, H + 2.1, 1.1, -2.9, H + 4.1, b=0.0, skip="b")
                glyph(k, g, -0.7, H + 2.4, 1.4, y=-3.13, t=0.16, mat="LampGlow")
    for s in (-1, 1):
        with k.at(s * (X + 0.4), 0, H + 2.05):
            k.lathe("LampGlow", [(0.25, 0), (0.25, 0.35), (0, 0.5)], 6)
    return k
