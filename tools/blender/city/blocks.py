"""Street walls: midrises 25-45 m and lowrises."""
import math
import random

from kit import Kit, offset, ngon, rect
from parts import *

SHOP = dict(color="#ffffff", rough=0.15, emit="#ffffff", power=1.5, tex="shops")


def midrise_a():
    """Brick walk-up: noodle bar below, fire escape, heavy cornice, water tank."""
    k = Kit("midrise_a", Wall=dict(color="#94675f"), Trim=dict(color="#3a3a4a"), Glass=SHOP, Neon=dict(color="#ff5a3d", emit="#ff3b26"))
    W, D = 18.0, 16.0
    g = 4.6
    p = rect(W, D)
    # shop floor
    with k.tint(0.62, 0.72, 0.8):
        k.prism("Wall", rect(W + 0.3, D + 0.3), 0, 0.5, cap="t")
    with k.side(0, W, D):
        with k.tint(0.55, 0.62, 0.72):
            for x in (-8.55, -2.2, 4.3, 8.55):
                k.box("Wall", x - 0.45, -0.2, 0, x + 0.45, 0.8, g, b=0.08, skip="bdt")
            k.box("Wall", -W / 2, -0.35, g - 1.0, W / 2, 0.8, g, b=0.1, skip="b")
        k.shop(-8.1, 0.5, -2.65, g - 1.0, 0.5, "noodle")
        k.shop(4.75, 0.5, 8.1, g - 1.0, 0.5, "laundry")
        k.quad("Trim", -1.75, 0, 3.85, g - 1.0, 0.7)
        with k.at(1.0, 0.6):
            door(k, 0, 1.5, 2.6, lamp=None)
            k.quad("Neon", -0.9, 2.95, 0.9, 3.1, -0.1)
        awning(k, -8.7, -2.1, g - 0.75, 1.7, 0.7, 0.35, -0.3, 6, dark=0.45)
        fascia(k, -7.6, g - 0.1, -2.9, g + 1.0, -0.65, seed=1, count=4)
    for i in (1, 2, 3):
        L = D if i % 2 else W
        with k.side(i, W, D):
            k.quad("Wall", -L / 2, 0, L / 2, g)
    with k.side(2, W, D):
        with k.at(3, 0):
            door(k, 0, lamp=None)
        shutter(k, -7, 0.1, -3, 3.4, -0.05, "Trim", 5)
    # brick floors: deep punched windows
    fl = 8
    zt = k.walls(p, g, fl, ins=0.35, post=1.5, pier=1.1, pier_d=0.35, sp=1.15, sp_d=0.32, sp_skip="d", seed=3, solid=(3,))
    with k.tint(1.0, 0.95, 0.85):
        for i in range(3):
            L = D if i % 2 else W
            with k.side(i, W, D):
                k.box("Wall", -L / 2 - 0.1, -0.16, g, L / 2 + 0.1, 0, g + 0.3, skip="blr")
                k.box("Wall", -L / 2 - 0.1, -0.16, zt - 3.1, L / 2 + 0.1, 0, zt - 2.8, skip="blr")
        # cornice on brackets
        o = offset(p, 0.9)
        k.prism("Wall", offset(p, 0.45), zt, zt + 0.5, cap="d")
        k.prism("Wall", o, zt + 0.5, zt + 1.0, b=0.15, cap="d")
        for i in range(3):
            L = D if i % 2 else W
            with k.side(i, W, D):
                n = 5
                for j in range(n):
                    x = -L / 2 + 0.6 + (L - 1.2) * j / (n - 1)
                    k.box("Wall", x - 0.2, -0.8, zt - 0.6, x + 0.2, 0, zt + 0.5, skip="bt")
    k.cap(p, zt + 1.0, zt + 1.9, out=0.0, t=0.4, b=0.1, roof_z=zt + 1.02)
    # wall junk on the blank side
    with k.side(3, W, D):
        pipe(k, [(5.5, -0.2, 0), (5.5, -0.2, zt - 4), (4.2, -0.2, zt - 3), (4.2, -0.2, zt + 1.5)], 0.16)
        pipe(k, [(-6, -0.18, 1), (-6, -0.18, zt - 1)], 0.1, n=4)
        with k.tint(0.62, 0.66, 0.78):  # ghost sign on the blank wall
            for i, g in enumerate((9, 2)):
                glyph(k, g, -3.6, 16.5 - i * 9.5, 6.4, 7.5, y=-0.02, mat="Wall", t=0.12)
        wall_ac(k, 5.2, 9)
    with k.side(0, W, D):
        fire_escape(k, -3.0, g + 3.0, fl - 3)
        blade(k, 7.6, g + 1.6, g + 11.5, 1.7, seed=3)
        for x, z in ((3.7, g + 7), (6.3, g + 19)):
            wall_ac(k, x, z + 0.55, 0.05)
    water_tank(k, 4.6, 3.2, zt + 1.0, 1.9, 3.2, 2.2)
    bulkhead(k, -5, 3.5, zt + 1.0, lamp=None)
    ac(k, -1, -4, zt + 1.0)
    ac(k, 1.6, -4, zt + 1.0)
    dish(k, 6.5, -5.8, zt + 1.0, 0.8, rz=20)
    return k


def midrise_b():
    """Ribbon-window office with rounded corners and a big rooftop sign."""
    k = Kit("midrise_b", Wall=dict(color="#6f86a0", rough=0.6), Trim=dict(color="#2b2d3c"), Glass=SHOP, Neon=dict(color="#38f0d0", emit="#1fe6c0"))
    k.grime_top = 12
    W, D, C = 24.0, 19.0, 3.4

    def round_rect(w, d, c, n=2):
        out = []
        for cx, cy, a in ((w / 2 - c, -d / 2 + c, -90), (w / 2 - c, d / 2 - c, 0), (-w / 2 + c, d / 2 - c, 90), (-w / 2 + c, -d / 2 + c, 180)):
            out += [(cx + c * math.cos(math.radians(a + 90 * i / n)), cy + c * math.sin(math.radians(a + 90 * i / n))) for i in range(n + 1)]
        return out[-1:] + out[:-1]
    p = round_rect(W, D, C)
    inner = offset(p, -0.55)
    n = len(p)
    g = 5.0
    # set-back shop floor on columns
    s = rect(W - 4, D - 4)
    for i, tiles in enumerate((("records", "cafe", "florist"), ("laundry", "shelves"), ("shelves",), ("screens", "fashion"))):
        L = (W if i % 2 == 0 else D) - 4
        with k.side(i, W - 4, D - 4):
            if i == 2:
                k.quad("Trim", -L / 2, 0, L / 2, g)
                shutter(k, -5, 0.1, 0, 3.6, -0.05, "Wall", 5)
                door(k, 5, lamp=None)
                continue
            m = len(tiles)
            for j, t in enumerate(tiles):
                a, b = -L / 2 + L * j / m, -L / 2 + L * (j + 1) / m
                k.shop(a + 0.2, 0.3, b - 0.2, g - 0.8, 0, t)
                k.box("Trim", a - 0.2, -0.2, 0, a + 0.2, 0, g, skip="btd")
            k.box("Trim", -L / 2 - 0.2, -0.2, g - 0.8, L / 2 + 0.2, 0, g, skip="btlr")
            k.box("Trim", -L / 2 - 0.2, -0.2, 0, L / 2 + 0.2, 0, 0.35, skip="bdlr")
    for x in (-9.6, 0, 9.6):
        for y in (-7.4, 7.4):
            with k.at(x, y):
                k.cyl("Wall", 0.55, 0, g, 8, caps="")
    k.prism("Wall", p, g, g + 1.0, cap="d", b=0.0, soft=3)
    k.prism("Neon", offset(p, 0.05), g + 0.3, g + 0.5, cap="", soft=3)
    # floors: continuous glass ribbon between bands
    fl = 11
    fh = 3.2
    z = g + 1.0

    def bands(z, fl, p, inner):
        n = len(p)
        per = 0
        for i in range(n):
            a, b = inner[i], inner[(i + 1) % n]
            c = max(1, round(math.dist(a, b) / 3)) if math.dist(a, b) > 3 else math.dist(a, b) / 3
            k.face("Windows", [(*a, z), (*b, z), (*b, z + fl * fh), (*a, z + fl * fh)], uv=[(per, 0), (per + c, 0), (per + c, fl), (per, fl)])
            per += c
        for f in range(1, fl + 1):
            zz = z + f * fh
            o = p
            k.prism("Wall", o, zz - 0.75, zz + 0.45, cap="", soft=3)
            k.ring("Wall", inner, o, zz + 0.45)
            k.ring("Wall", inner, o, zz - 0.75, down=True)
    bands(z, fl, p, inner)
    zt = z + fl * fh
    for i in (0, 2):  # service fins break up the long faces
        with k.side(i, W, D):
            for x in (-5.4, 5.4):
                k.box("Trim", x - 0.35, -0.55, z, x + 0.35, 0.6, zt + 0.5, skip="bd")
    k.cap(p, zt + 0.4, zt + 1.5, out=0.0, t=0.4, b=0.15, roof_z=zt + 0.45)
    # penthouse and sign
    k.box("Wall", -7, -1, zt + 0.4, 5, 6, zt + 4.0, b=0.3, skip="d")
    k.box("Windows", -7.05, -1.05, zt + 1.4, 5.05, 6.05, zt + 2.9, skip="tdb")
    ac(k, 8.5, 2, zt + 0.5, 2.4, 2, 1.8)
    ac(k, 8.5, 5.2, zt + 0.5, 2.4, 2, 1.8)
    duct(k, [(-9.4, 6, zt + 0.5), (-9.4, 6, zt + 2.6), (-9.4, 1, zt + 2.6), (-7, 1, zt + 2.6)], 0.9)
    zs = zt + 2.6
    for x in (-8, -2.7, 2.7, 8):
        k.beam("Trim", (x, -6.8, zt + 0.4), (x, -6.8, zs + 6), 0.22)
        k.beam("Trim", (x, -3.8, zt + 0.4), (x, -6.7, zs + 4), 0.16)
    for zz in (zs, zs + 5.9):
        k.beam("Trim", (-8.4, -6.8, zz), (8.4, -6.8, zz), 0.2)
    for i, gl in enumerate((0, 6, 11)):
        glyph(k, gl, -7.7 + i * 5.6, zs + 0.75, 4.3, y=-7.1, t=0.14, depth=0.25, back=True)
    ribbon(k, "Neon", [(-8.6, zs - 0.5), (8.6, zs - 0.5)], 0.25, -7.0, depth=0.2, back=True)
    mast(k, 3.5, 4.5, zt + 4, 7, 0.14, 2, tip=None)
    return k


def midrise_c():
    """Capsule stack: pods plugged into a service core, pipes, laundry, somebody's balcony garden."""
    k = Kit("midrise_c", Wall=dict(color="#c9b9b4"), Trim=dict(color="#4a4656"), Glass=SHOP, Neon=dict(color="#b45cff", emit="#9a3dff"))
    rng = random.Random(12)
    k.box("Trim", -4, -3.5, 0, 4, 5, 33.5, b=0.3, skip="d")
    # base: arcade
    k.box("Wall", -9, -8, 0, 9, 8, 0.4, skip="d")
    with k.at():
        with k.tint(0.5, 0.45, 0.62):
            k.box("Wall", -8.4, -7, 0.4, 8.4, 7.4, 4.4, b=0.15, skip="d")
    k.shop(-7.6, 0.6, -0.6, 3.6, -7.05, "arcade")
    k.shop(1.2, 0.6, 7.6, 3.6, -7.05, "screens")
    with k.at(0.3, -7):
        door(k, 0, 1.2, 2.4, lamp=None)
    fascia(k, -8.2, 4.1, 0.4, 5.5, -7.7, seed=2, count=4, dep=0.7)
    for i in (1, 3):
        with k.side(i, 16.8, 14.4, 0.2):
            k.shop(-5.5, 0.8, -0.5, 3.4, -0.05, "shelves" if i == 1 else "bar")
            door(k, 3, lamp=None)
    with k.side(2, 16.8, 14.8):
        shutter(k, -6, 0.5, -1, 3.8, -0.1, "Trim", 5)
        door(k, 3, lamp=None)
    # pods
    tones = [(1, 1, 1), (0.62, 0.72, 0.85), (0.86, 0.6, 0.55), (0.8, 0.85, 0.7), (0.55, 0.5, 0.66)]
    z = 5.0
    lv = 0
    while z < 31:
        for si, (sx, sy) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
            if (lv * 3 + si) % 7 == 5:
                continue
            w, d, h = 7.0, 6.0, 3.9
            ox = sx * (4.4 + rng.uniform(0, 1.2))
            oy = sy * 3.7 + 0.4 + (rng.uniform(-1.3, 0.2) if sy < 0 else 0)
            zz = z + (0.0 if (sx > 0) == (lv % 2 == 0) else 0.7)
            with k.tint(*rng.choice(tones)):
                if sy < 0:
                    k.box("Wall", ox - w / 2, oy - d / 2, zz, ox + w / 2, oy + d / 2, zz + h, b=0.3, skip="b")
                else:
                    k.prism("Wall", rect(w, d, 0.3, ox, oy), zz, zz + h, cap="td")
            u, v = rng.randint(0, 15), rng.randint(0, 15)
            for face in ((0, 1) if sx > 0 else (0, 3)) if sy < 0 else ((2, 1) if sx > 0 else (2, 3)):
                L = w if face % 2 == 0 else d
                with k.at(ox, oy, zz):
                    with k.side(face, w, d):
                        if sy > 0:
                            k.quad("Windows", -L / 2 + 0.9, 0.85, L / 2 - 0.9, 3.05, -0.04, (u, v, u + 2, v + 1))
                        elif face % 2 == 0 or rng.random() < 0.4:
                            k.quad("Windows", -L / 2 + 0.7, 0.85, L / 2 - 0.7, 3.05, -0.04, (u, v, u + 2, v + 1))
                            k.face("Trim", [(-L / 2 + 0.5, -0.6, 2.95), (L / 2 - 0.5, -0.6, 2.95), (L / 2 - 0.5, 0, 3.25), (-L / 2 + 0.5, 0, 3.25)])
                            k.face("Trim", [(L / 2 - 0.5, -0.6, 2.95), (-L / 2 + 0.5, -0.6, 2.95), (-L / 2 + 0.5, 0, 2.95), (L / 2 - 0.5, 0, 2.95)])
                        else:
                            frame(k, "Trim", -1.15, 0.65, 1.15, 2.95, 0.25, -0.06)
                            k.quad("Windows", -1.05, 0.75, 1.05, 2.85, -0.04, (u + 3, v, u + 4, v + 1))
                            k.box("Trim", 1.7, -0.42, 0.8, 2.6, 0, 1.45, skip="b")
                        u += 5
            if sy < 0 and rng.random() < 0.3:
                k.box("Trim", ox - 1.8, oy - d / 2 - 1.1, zz + 0.1, ox + 1.8, oy - d / 2, zz + 0.8, skip="b")
        z += 4.75
        lv += 1
    # pipes up the front of the core, sign, laundry
    for x, r in ((-0.5, 0.2), (0.0, 0.14), (0.45, 0.24)):
        pipe(k, [(x, -4.2, 4), (x, -4.2, 33), (x, 0, 34.4)], r, n=4)
    blade(k, 0, 10.5, 18, 1.9, 0.4, 3.9, seed=6)
    for z0, x0, x1 in ((21.4, -3.2, 3),):
        k.beam("Trim", (x0, -6.4, z0), (x1, -6.6, z0 + 0.3), 0.04)
        for i in range(4):
            x = x0 + 0.7 + i * 1.4
            with k.tint(*rng.choice(tones)):
                for f in (0, 1):
                    p = [(x, -6.45, z0 - 1.1), (x + 0.8, -6.45, z0 - 1.1), (x + 0.8, -6.45, z0 + 0.1), (x, -6.45, z0 + 0.1)]
                    k.face("Wall", p if f == 0 else p[::-1])
    k.box("Trim", -4.6, -4, 33.4, 4.6, 5.6, 34.0, b=0.15)
    water_tank(k, -1.5, 2.6, 34, 1.7, 3.0, 1.2)
    with k.at(0):
        ac(k, 2.8, 3, 34, 1.8, 1.3, 1.3)
    mast(k, 3.3, -2.5, 34, 7, 0.12, 2, tip="Neon", n=3)
    dish(k, 1, -2.6, 34, 1.0, rz=-30)
    return k


def lowrise_a():
    """Three-storey terrace house over an arcade, roof garden with lanterns."""
    k = Kit("lowrise_a", Wall=dict(color="#c98f7a"), Trim=dict(color="#3b3444"), Glass=SHOP, LampGlow=dict(color="#ffcf8f", emit="#ffb65e", power=3.0))
    W, D = 14.0, 12.0
    p = rect(W, D)
    g = 4.2
    # arcade: arches in front of a recessed shop
    k.box("Wall", -W / 2 - 0.3, -D / 2 - 0.3, 0, W / 2 + 0.3, D / 2 + 0.3, 0.25, skip="d")
    with k.side(0, W, D):
        k.shop(-6.4, 0.25, -0.4, 3.6, 2.2, "florist")
        k.shop(0.4, 0.25, 6.4, 3.6, 2.2, "cafe")
        k.quad("Trim", -7, 0.25, 7, g, 2.25)
        k.floor("Trim", -7, 0, 7, 2.3, g, down=True)
        n = 3
        for i in range(n):  # arch faces
            x0, x1 = -7 + 14 * i / n, -7 + 14 * (i + 1) / n
            cx, r = (x0 + x1) / 2, (x1 - x0) / 2 - 0.45
            a = [(q[0], q[2]) for q in arc(r, 180, 0, 6, cx, g - 0.55 - r)]
            for (ax, az), (bx, bz) in zip(a, a[1:]):
                k.face("Wall", [(ax, 0, az), (bx, 0, bz), (bx, 0, g), (ax, 0, g)])
                k.face("Wall", [(ax, 0.6, az), (bx, 0.6, bz), (bx, 0, bz), (ax, 0, az)])
            for xa, xb in ((x0, x0 + 0.45), (x1 - 0.45, x1)):
                k.quad("Wall", xa, 0.25, xb, g)
            k.box("Wall", x0 + 0.44, 0, 0.25, x0 + 0.45, 0.6, a[0][1], skip="fbtdl")
            k.box("Wall", x1 - 0.45, 0, 0.25, x1 - 0.44, 0.6, a[0][1], skip="fbtdr")
            lantern(k, cx, 0.9, 3.0, 0.24, cord=0.5)
    for i in (1, 2, 3):
        L = D if i % 2 else W
        with k.side(i, W, D):
            k.quad("Wall", -L / 2, 0.25, L / 2, g)
            if i == 2:
                door(k, 3, lamp=None)
    zt = k.walls(p, g, 2, fh=3.2, ins=0.35, post=1.3, pier=1.2, pier_d=0.35, sp=0.9, sp_d=0.33, seed=5, solid=(3,))
    with k.tint(0.8, 0.95, 1.0):
        k.box("Wall", -W / 2 - 0.15, -D / 2 - 0.2, g - 0.12, W / 2 + 0.15, -D / 2, g + 0.2, b=0.06, skip="b")
    with k.side(0, W, D):
        balcony(k, -3.4, g + 0.25, 5.4, 1.3)
        balcony(k, 4.0, g + 3.45, 4.0, 1.3)
        awning(k, 1.4, 6.4, g + 2.95, 1.0, 0.5, 0.25, 0, 5, dark=0.5)
        for x in (-5.4, -1.5):  # pots
            k.box("Wall", x, -1.1, g + 0.25, x + 0.5, -0.6, g + 0.7, skip="d")
    # tiled eaves on the front, terrace behind
    with k.tint(0.42, 0.5, 0.62):
        k.face("Wall", [(-7.5, -7.2, zt + 0.1), (7.5, -7.2, zt + 0.1), (7.5, -4.6, zt + 1.9), (-7.5, -4.6, zt + 1.9)])
        k.face("Wall", [(-7.5, -4.6, zt + 1.9), (7.5, -4.6, zt + 1.9), (7.5, -4.2, zt + 0.1), (-7.5, -4.2, zt + 0.1)])
        for s in (-1, 1):
            t = [(s * 7.5, -7.2, zt + 0.1), (s * 7.5, -4.2, zt + 0.1), (s * 7.5, -4.6, zt + 1.9)]
            k.face("Wall", t if s > 0 else t[::-1])
        for i in range(11):
            x = -7.2 + 14.4 * i / 10
            k.beam("Wall", (x, -7.25, zt + 0.12), (x, -4.6, zt + 1.95), 0.16)
    k.floor("Wall", -7.5, -7.2, 7.5, -6, zt + 0.1, down=True)
    k.cap(p, zt, zt + 1.0, out=0.1, t=0.3, b=0.08, roof_z=zt + 0.05)
    # pergola
    for x in (-5.5, 0, 5.5):
        for y in (-2.5, 4.5):
            k.beam("Trim", (x, y, zt), (x, y, zt + 2.7), 0.16)
        k.beam("Trim", (x, -3.2, zt + 2.7), (x, 5.2, zt + 2.7), 0.18)
    for y in (-2.6, -0.8, 1.0, 2.8, 4.6):
        k.beam("Trim", (-6.2, y, zt + 2.88), (6.2, y, zt + 2.88), 0.12)
    for x, y in ((-2.8, -2.5), (2.8, -2.5), (-2.8, 4.5), (2.8, 4.5), (0, 1)):
        lantern(k, x, y, zt + 2.2, 0.26, cord=0.45)
    return k


def lowrise_b():
    """Two-storey corner block: butterfly roof, outside stair, workshop door, dish."""
    k = Kit("lowrise_b", Wall=dict(color="#7fa3a0"), Trim=dict(color="#38394a"), Glass=SHOP, Neon=dict(color="#ffd23f", emit="#ffc21a"))
    W, D = 15.0, 11.0
    g = 3.8
    k.prism("Wall", rect(W + 0.4, D + 0.4), 0, 0.2)
    with k.tint(0.62, 0.55, 0.6):
        k.prism("Wall", rect(W, D, 0.4), 0.2, g, cap="")
    with k.side(0, W, D):
        k.shop(-6.6, 0.5, -1.4, 3.1, -0.03, "workshop")
        frame(k, "Trim", -6.7, 0.4, -1.3, 3.2, 0.25, -0.1, 0.1)
        shutter(k, 0.6, 0.2, 4.8, 3.2, -0.05, "Trim", 6)
        frame(k, "Neon", 0.4, 0.05, 5.0, 3.4, 0.1, -0.12)
        door(k, 6.2, 1.0, 2.2, lamp=None)
    # upper floor overhangs
    with k.at(0, -0.5):
        p = rect(W + 0.6, D + 0.6, 0.0)
        k.floor("Wall", -W / 2 - 0.3, -D / 2 - 0.3, W / 2 + 0.3, D / 2 + 0.3, g, down=True)
        zt = k.walls(p, g, 1, fh=3.6, ins=0.3, post=1.0, pier=0.6, pier_d=0.3, sp=1.1, sp_d=0.28, seed=11)
        # butterfly roof: low valley, high eaves
        for s in (-1, 1):
            a, b = 0.0, s * (W / 2 + 1.3)
            y0, y1 = -D / 2 - 1.3, D / 2 + 1.0
            lo, hi = zt + 0.3, zt + 2.4
            top = [(a, y0, lo + 0.35), (b, y0, hi + 0.35), (b, y1, hi + 0.35), (a, y1, lo + 0.35)]
            bot = [(a, y0, lo), (b, y0, hi), (b, y1, hi), (a, y1, lo)]
            with k.tint(0.5, 0.45, 0.55):
                k.face("Wall", top if s > 0 else top[::-1])
                k.face("Wall", bot[::-1] if s > 0 else bot)
            for i, j in ((0, 1), (1, 2), (2, 3)):
                q = [bot[i], bot[j], top[j], top[i]]
                k.face("Wall", q if s > 0 else q[::-1])
            # gable infill
            e = s * (W / 2 + 0.3)
            for y, f in ((-D / 2 - 0.3, 1), (D / 2 + 0.3, -1)):
                t = [(0, y, zt), (e, y, zt), (e, y, zt + 0.3 + 2.1 * (W / 2 + 0.3) / (W / 2 + 1.3)), (0, y, zt + 0.3)]
                k.face("Wall", t if s * f > 0 else t[::-1])
            q = [(e, -D / 2 - 0.3, zt), (e, D / 2 + 0.3, zt), (e, D / 2 + 0.3, hi - 0.2), (e, -D / 2 - 0.3, hi - 0.2)]
            k.face("Wall", q if s > 0 else q[::-1])
            ribbon(k, "Neon", [(0.0, lo + 0.17), (b, hi + 0.17)] if s > 0 else [(b, hi + 0.17), (0.0, lo + 0.17)], 0.12, y0 - 0.04)
    # outside stair on the right
    x = W / 2 + 0.9
    n = 9
    for i in range(n):
        z = g * (i + 1) / n
        y = 3.6 - 6.4 * i / n
        k.box("Trim", x - 0.55, y - 0.75, z - 0.12, x + 0.55, y, z, skip="b")
    for s in (-0.6, 0.6):
        k.beam("Trim", (x + s, 3.6, 0.1), (x + s, -2.9, g - 0.1), 0.14)
    k.beam("Trim", (x + 0.6, 3.4, 1.4), (x + 0.6, -2.9, g + 1.0), 0.07)
    k.box("Trim", x - 0.6, -4.6, g - 0.14, x + 0.65, -2.8, g, skip="")
    railing(k, [(x + 0.6, -2.9, g), (x + 0.6, -4.5, g), (x - 0.6, -4.5, g)], 1.0)
    with k.side(3, W, D):
        for zz in (1.4, 2.4):
            wall_ac(k, -2 + zz, zz - 0.6)
        pipe(k, [(3.8, -0.15, 0), (3.8, -0.15, 4.2)], 0.12)
    with k.side(2, W, D):
        door(k, -3, lamp=None)
    dish(k, -4.6, 2.5, zt + 1.3, 1.1, rz=160)
    ac(k, 4.8, 2, zt + 1.7, 1.8, 1.2, 1.2)
    with k.side(0, W, D):
        fascia(k, -6.4, 3.45, -1.6, 4.5, -1.15, seed=9, count=3)
        blade(k, 6.9, 4.2, 8.6, 1.3, 0.3, 0.9, seed=2)
    return k
