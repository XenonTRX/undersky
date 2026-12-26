"""Corner shops and the neon that sells them."""
import math

from kit import Kit, offset, ngon, rect
from parts import *

SHOP = dict(color="#ffffff", rough=0.15, emit="#ffffff", power=1.6, tex="shops")


def shop_a():
    """Noodle bar with a giant steaming bowl on the roof."""
    k = Kit("shop_a", Wall=dict(color="#d0705c"), Trim=dict(color="#3a3342"), Glass=SHOP, Neon=dict(color="#ff4a9a", emit="#ff2c86"), LampGlow=dict(color="#ffc98a", emit="#ff9f45", power=3.5))
    W, D, H = 13.0, 9.0, 4.6
    k.box("Wall", -W / 2 - 0.3, -D / 2 - 0.9, 0, W / 2 + 0.3, D / 2 + 0.2, 0.18, b=0.05, skip="d")
    with k.tint(0.62, 0.6, 0.72):
        k.prism("Wall", rect(W, D, 0.35), 0.18, H, cap="")
    with k.side(0, W, D):
        k.shop(-5.9, 0.95, 1.9, 3.5, -0.03, "noodle")
        k.box("Trim", -6.05, -0.75, 0.18, 2.05, 0, 0.95, b=0.06, skip="bd")  # counter
        k.box("Wall", -6.15, -0.95, 0.95, 2.15, 0, 1.07, skip="b")
        for i in range(6):  # stools
            with k.at(-5.4 + i * 1.35, -1.35, 0.18):
                k.tube("Trim", [(0, 0, 0), (0, 0, 0.62)], 0.05, 3)
                k.cyl("Wall", 0.22, 0.6, 0.72, 7)
        door(k, 4.0, 1.5, 2.5, z=0.18, lamp=None)
        with k.tint(0.55, 0.6, 0.8):  # split door curtain
            for x in (3.28, 3.78, 4.28):
                k.quad("Wall", x, 1.7, x + 0.44, 2.65, -0.2)
        awning(k, -6.3, 2.3, 3.95, 1.9, 0.6, 0.35, 0, 8, dark=0.3)
        for i in range(5):
            lantern(k, -5.6 + i * 1.75, -2.0, 2.5, 0.27, cord=0.25)
        fascia(k, -6.3, 4.1, 2.4, 5.5, -0.5, seed=0, count=5, dep=0.6)
        blade(k, 5.7, 2.9, 7.4, 1.5, 0.35, 0.3, seed=3)
    k.cap(rect(W, D, 0.35), H, H + 0.9, out=0.2, t=0.3, b=0.12)
    # the bowl
    with k.at(-2.2, 0.4, H + 0.1):
        for a in (45, 135, 225, 315):
            c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
            k.beam("Trim", (c * 1.7, s * 1.7, 0), (c * 1.0, s * 1.0, 1.2), 0.18)
        k.lathe("Wall", [(0.9, 1.0), (1.0, 1.35), (1.9, 1.7), (2.55, 2.4), (2.8, 3.2)], 14)
        with k.tint(0.35, 0.4, 0.5):
            k.lathe("Wall", [(2.82, 2.75), (2.86, 2.98)], 14)
        k.lathe("Wall", [(2.8, 3.2), (2.6, 3.2)], 14)
        k.lathe("LampGlow", [(2.6, 3.05), (0, 3.05)], 14)
        for i, (x, y) in enumerate(((-0.9, 0.5), (0.7, 0.9), (0.2, -0.9))):  # dumplings
            with k.at(x, y, 3.0):
                k.lathe("Wall", [(0.75, 0), (0.6, 0.35), (0, 0.6)], 8)
        for s in (0, 0.35):
            k.beam("Trim", (0.6 + s, 0.4, 3.1), (3.4 + s, -0.6 + s, 5.6), 0.13)
        for i, x in enumerate((-1.5, -0.3, 0.9)):  # neon steam
            pts = [(x + 0.3 * math.sin(j * 1.25 + i), -0.2, 3.9 + j * 0.42 + (i == 1) * 0.35) for j in range(7)]
            k.tube("Neon", pts, 0.09, 4)
    ac(k, 3.6, 2.4, H + 0.1, 1.7, 1.2, 1.2)
    duct(k, [(4.8, -1.2, H), (4.8, -1.2, H + 2.6), (4.8, 0.2, H + 2.6)], 0.8)
    with k.side(1, W, D):
        k.shop(-3.4, 1.0, 0.6, 3.2, -0.03, "noodle")
        frame(k, "Trim", -3.5, 0.9, 0.7, 3.3, 0.2, -0.08, 0.08)
        wall_ac(k, 2.6, 2.6)
    with k.side(2, W, D):
        door(k, 3.5, z=0.18, lamp=None)
        pipe(k, [(-4, -0.2, 0), (-4, -0.2, H + 1.4)], 0.18)
        k.box("Trim", -2.6, -1.3, 0, 0.4, -0.1, 1.3, b=0.08, skip="d")
    return k


def shop_b():
    """Pawn and arcade: an all-seeing neon eye over a wall of screens."""
    k = Kit("shop_b", Wall=dict(color="#7b72b0"), Trim=dict(color="#34323f"), Glass=SHOP, Neon=dict(color="#3df0ff", emit="#18dcff"), LampGlow=dict(color="#ffd27a", emit="#ffb43a", power=3.0))
    W, D, H = 12.0, 10.0, 5.0
    k.box("Wall", -W / 2 - 0.2, -D / 2 - 0.5, 0, W / 2 + 0.2, D / 2 + 0.2, 0.16, skip="d")
    k.prism("Wall", rect(W, D, 0.3), 0.16, H, cap="")
    k.cap(rect(W, D, 0.3), H, H + 0.7, out=0.12, t=0.3, b=0.1)
    with k.side(0, W, D):
        # stepped false front
        prof = [(-6.1, 0.16), (6.1, 0.16), (6.1, 6.2), (4.6, 6.2), (4.6, 7.4), (3.0, 7.4), (3.0, 8.4), (-3.0, 8.4), (-3.0, 7.4), (-4.6, 7.4), (-4.6, 6.2), (-6.1, 6.2)]
        for (ax, az), (bx, bz) in zip(prof, prof[1:] + prof[:1]):
            k.face("Wall", [(ax, 0, az), (ax, -0.6, az), (bx, -0.6, bz), (bx, 0, bz)])
        for y, r in ((-0.6, 1), (0, -1)):
            for x0, x1, z0, z1 in ((-6.1, 6.1, 3.9 if r > 0 else H, 6.2), (-4.6, 4.6, 6.2, 7.4), (-3, 3, 7.4, 8.4)):
                q = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]
                k.face("Wall", q if r > 0 else q[::-1])
        for x0, x1 in ((-6.1, -5.6), (0.55, 1.0), (3.0, 3.4), (5.7, 6.1)):
            k.quad("Wall", x0, 0.16, x1, 3.9, -0.6)
        with k.at(0, -0.35):
            k.shop(-5.6, 0.5, 0.55, 3.9, 0, "screens")
            k.box("Trim", -5.6, -0.2, 0.16, 0.55, 0, 0.6, skip="bd")
            k.quad("Trim", 1.0, 0.16, 3.0, 3.9, 0)
            door(k, 2.0, 1.4, 2.5, z=0.16, lamp=None)
            shutter(k, 3.4, 2.2, 5.7, 3.9, 0, "Trim", 4)
            k.shop(3.4, 0.16, 5.7, 2.2, 0.0, "arcade")
        ribbon(k, "Neon", [(-6.0, 4.05), (6.0, 4.05)], 0.12, -0.72, depth=0.1)
        ribbon(k, "Neon", [(p[0] * 0.97, p[1] - 0.15) for p in prof[2:]], 0.1, -0.68, depth=0.08)
        # the eye
        with k.at(0, -0.75, 6.35):
            up = [(2.45 * math.cos(math.radians(a)), 1.25 * math.sin(math.radians(a))) for a in range(0, 360, 30)]
            up[0], up[6] = (2.9, 0), (-2.9, 0)
            ribbon(k, "Neon", up, 0.17, 0, True, 0.12)
            disc(k, "Neon", 0, 0, 0.95, 0, 12, 0.72)
            disc(k, "LampGlow", 0, 0, 0.5, -0.02, 10)
            for a in (50, 90, 130):
                c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
                ribbon(k, "Neon", [(c * 2.0, 0.15 + s * 1.45), (c * 2.35, 0.15 + s * 1.95)], 0.15, 0)
        for i, g in enumerate((1, 9, 5)):
            glyph(k, g, -5.4 + i * 1.1, 4.45, 0.85, y=-0.66, t=0.14)
            glyph(k, g + 5, 3.0 + i * 0.95, 4.5, 0.72, y=-0.66, t=0.14)
        # three gold drops on a bracket: the old sign for a pawnshop is balls, this is teeth
        k.beam("Trim", (6.0, -0.6, 5.6), (6.0, -2.4, 5.6), 0.1)
        for j, y in enumerate((-1.1, -1.7, -2.3)):
            with k.at(6.0, y, 5.0):
                k.lathe("LampGlow", [(0, -0.75), (0.2, -0.1), (0.14, 0.25), (0, 0.32)], 6)
        # vending machines
        for x, c in ((-7.0, (1, 0.6, 0.6)),):
            with k.tint(*c):
                k.box("Wall", x - 0.55, -0.9, 0, x + 0.55, 0.1, 2.1, b=0.08, skip="d")
            k.shop(x - 0.45, 0.7, x + 0.2, 1.9, -0.93, "bar")
    with k.side(3, W, D):
        k.shop(-3, 1.0, 2.0, 3.2, -0.03, "arcade")
        frame(k, "Trim", -3.1, 0.9, 2.1, 3.3, 0.2, -0.08, 0.08)
    with k.side(1, W, D):
        wall_ac(k, -2, 3.2)
        wall_ac(k, 1.4, 3.2)
        pipe(k, [(3.8, -0.15, 0), (3.8, -0.15, H + 1)], 0.12)
        glyph(k, 6, -3.2, 0.9, 1.9, y=-0.03, mat="Trim")
    with k.side(2, W, D):
        door(k, 2, z=0.16, lamp=None)
    ac(k, 2.8, 2.6, H + 0.1, 2.0, 1.4, 1.3)
    ac(k, -1.0, 2.6, H + 0.1)
    dish(k, -4.4, 2, H + 0.1, 1.0, rz=30)
    dish(k, -3.0, 3.6, H + 0.1, 0.7, rz=80)
    mast(k, 4.8, -2.5, H, 5.0, 0.09, 3, tip=None)
    return k


def neon_sign_a():
    """Kerbside pylon: tall blade of glyphs on a post."""
    k = Kit("neon_sign_a", Neon=dict(color="#ff3d9a", emit="#ff2388"), Trim=dict(color="#2c2a38"))
    k.prism("Wall2", rect(1.7, 1.2, 0.2), 0, 0.5, b=0.08)
    k.beam("Metal", (-0.35, 0, 0.5), (-0.35, 0, 9.4), 0.18)
    k.beam("Metal", (0.35, 0, 0.5), (0.35, 0, 9.4), 0.18)
    k.box("Trim", -1.0, -0.22, 2.7, 1.0, 0.22, 9.2, b=0.1)
    for f in (0, 180):
        with k.at(rz=f):
            frame(k, "Neon", -0.84, 2.86, 0.84, 9.04, 0.09, -0.26, 0.05)
            for i, g in enumerate((0, 7, 10, 4)):
                glyph(k, g, -0.55, 7.5 - i * 1.48, 1.1, y=-0.26, t=0.13)
    # crest: a rising crescent
    for f in (0, 180):
        with k.at(0, 0, 9.9, rz=f):
            ribbon(k, "Neon", [(q[0], q[2]) for q in arc(0.8, 200, 340, 7)], 0.16, -0.1, depth=0.2)
            disc(k, "Neon", 0, 0.15, 0.28, -0.1, 8)
    return k


def neon_sign_b():
    """Round sign on a crooked post with an arrow swooping to the kerb."""
    k = Kit("neon_sign_b", Neon=dict(color="#3df0ff", emit="#14dcff"), Trim=dict(color="#2c2a38"), LampGlow=dict(color="#ffd27a", emit="#ffb43a", power=3.0))
    k.prism("Wall2", ngon(0.7, 8), 0, 0.35, b=0.08)
    k.tube("Metal", [(0, 0, 0.3), (0, 0, 3.4), (0.5, 0, 4.2)], 0.14, 6)
    with k.at(0.5, 0, 5.4):
        with k.at(rx=90):
            k.lathe("Trim", [(1.5, -0.2), (1.5, 0.2)], 16, caps="td")
        for f in (0, 180):
            with k.at(rz=f):
                disc(k, "Neon", 0, 0, 1.42, -0.24, 16, 1.28)
                glyph(k, 9, -0.75, -0.75, 1.5, y=-0.24, t=0.11, depth=0.04)
    # arrow with bulbs
    pts = [(2.35, 6.9), (2.75, 5.6), (2.45, 4.2), (1.4, 3.2), (0.2, 2.75)]
    for f in (0, 180):
        with k.at(rz=f):
            q = pts if f == 0 else [(-x, z) for x, z in pts][::-1]
            ribbon(k, "Trim", q, 0.55, -0.1, depth=0.1)
            ribbon(k, "Neon", q, 0.12, -0.14)
            for x, z in q[:-1] if f == 0 else q[1:]:
                disc(k, "LampGlow", x, z, 0.15, -0.17, 6)
            s = 1 if f == 0 else -1
            t = [(s * -1.0, -0.2, 2.6), (s * 0.3, -0.2, 2.0), (s * 0.15, -0.2, 3.4)]
            k.face("Neon", t if s > 0 else t[::-1])
    k.beam("Metal", (0.5, 0, 5.4), (2.6, 0, 5.6), 0.12)
    return k


def neon_sign_c():
    """Wide roof or lot sign on a braced frame: three big glyphs and a comet."""
    k = Kit("neon_sign_c", Neon=dict(color="#ffb02e", emit="#ff9a14"), Trim=dict(color="#2c2a38"))
    for x in (-5.4, -1.8, 1.8, 5.4):
        k.box("Wall2", x - 0.4, -0.5, 0, x + 0.4, 2.0, 0.3, skip="d")
        k.beam("Metal", (x, 0, 0.2), (x, 0, 6.1), 0.18)
        k.beam("Metal", (x, 1.7, 0.2), (x, 0, 4.6), 0.13)
    for z in (1.2, 3.6, 6.0):
        k.beam("Metal", (-6.1, 0, z), (6.1, 0, z), 0.14)
    for i, g in enumerate((3, 6, 5)):
        with k.at(-4.6 + i * 3.5, -0.3, 1.75):
            k.box("Trim", -1.45, -0.05, -0.15, 1.45, 0.25, 3.35, b=0.08)
            glyph(k, g, -1.15, 0.2, 2.3, 2.7, y=-0.16, t=0.13, depth=0.1)
            with k.at(0, 0.2, rz=180):
                glyph(k, g, -1.15, 0.2, 2.3, 2.7, y=-0.1, t=0.09)
    # comet underline
    ribbon(k, "Neon", [(-6.0, 0.95), (3.4, 0.95), (5.6, 2.2), (5.9, 4.4)], 0.18, -0.35, depth=0.12, back=True)
    with k.at(5.85, -0.35, 5.2):
        star = []
        for i in range(8):
            r = 1.0 if i % 2 == 0 else 0.4
            star.append((r * math.cos(math.radians(i * 45 + 90)), r * math.sin(math.radians(i * 45 + 90))))
        for i in range(8):
            a, b = star[i], star[(i + 1) % 8]
            k.face("Neon", [(0, -0.15, 0), (a[0], 0, a[1]), (b[0], 0, b[1])])
            k.face("Neon", [(0, 0.15, 0), (b[0], 0, b[1]), (a[0], 0, a[1])])
    return k


def billboard_a():
    """Roadside board on a single trunk: ringed planet over a road, lit from a catwalk."""
    k = Kit("billboard_a", Wall=dict(color="#4b3a78"), Wall2=dict(color="#e0566f"), Trim=dict(color="#2c2b38"), Neon=dict(color="#4fe3ff", emit="#25d2ff"), LampGlow=dict(color="#ffe2b0", emit="#ffcf8a", power=5.0))
    k.grime_top = 4
    k.prism("Trim", ngon(1.3, 8), 0, 0.6, b=0.12)
    k.cyl("Trim", 0.62, 0.5, 8.2, 10, r1=0.5, caps="")
    k.box("Trim", -6.6, -0.35, 7.6, 6.6, 0.35, 8.2, b=0.08)
    z0, z1, w = 8.2, 14.8, 7.0
    for f in (0, 180):
        with k.at(0, 0, 0, rz=f):
            y = -0.6
            k.quad("Wall", -w, z0, w, z1, y)
            frame(k, "Trim", -w, z0, w, z1, 0.35, y - 0.12, 0.12)
            # layered hills, sun, road
            with k.tint(0.62, 0.7, 1):
                k.face("Wall2", [(-w + .2, y - 0.02, z0 + .2), (w - .2, y - 0.02, z0 + .2), (w - .2, y - 0.02, z0 + 2.1), (3.4, y - 0.02, z0 + 1.3), (0.6, y - 0.02, z0 + 2.3), (-3.2, y - 0.02, z0 + 1.2), (-w + .2, y - 0.02, z0 + 2.4)])
            disc(k, "Wall2", 2.4, z0 + 4.0, 1.75, y - 0.03, 16)
            ring_ = [(2.4 + 2.9 * math.cos(math.radians(a)) * 0.96 - 0.28 * math.sin(math.radians(a)), z0 + 4.0 + 0.62 * math.sin(math.radians(a)) + 0.75 * math.cos(math.radians(a))) for a in range(-205, 26, 23)]
            ribbon(k, "Neon", ring_, 0.17, y - 0.08)
            for i in range(3):
                glyph(k, (4, 0, 11)[i], -5.9 + i * 1.95, z0 + 3.4, 1.55, y=y - 0.06, t=0.14)
            ribbon(k, "Neon", [(-5.9, z0 + 2.75), (-0.6, z0 + 2.75)], 0.13, y - 0.06)
            for x, zz in ((-6, z1 - 0.8), (-2.2, z1 - 0.6), (5.6, z1 - 0.9), (4.9, z0 + 1.9)):
                disc(k, "Wall2", x, zz, 0.12, y - 0.03, 4)
            # catwalk and lamps
            k.box("Trim", -w, y - 1.3, z0 - 0.25, w, y, z0 - 0.12, skip="b")
            k.beam("Trim", (-w, y - 1.25, z0 + 0.6), (w, y - 1.25, z0 + 0.6), 0.06)
            for x in (-5.2, -1.75, 1.75, 5.2):
                k.beam("Trim", (x, y - 1.2, z0 - 0.2), (x, y - 1.6, z0 + 0.35), 0.08)
                with k.at(x, y - 1.6, z0 + 0.4, rx=-35):
                    k.box("Trim", -0.4, -0.15, -0.05, 0.4, 0.15, 0.12, skip="t")
                    k.floor("LampGlow", -0.36, -0.12, 0.36, 0.12, 0.13)
    for s in (-1, 1):  # close the edges
        k.box("Trim", s * w - 0.02, -0.6, z0, s * w + 0.02, 0.6, z1, skip="fb")
    k.box("Trim", -w, -0.6, z1 - 0.02, w, 0.6, z1 + 0.05, skip="fbd")
    return k


def billboard_b():
    """Video totem: a leaning stack of screens in a truss."""
    k = Kit("billboard_b", Glass=dict(SHOP, power=1.9), Trim=dict(color="#2c2b38"), Neon=dict(color="#ff48c4", emit="#ff2cb4"))
    k.prism("Wall2", rect(5.0, 3.2, 0.5), 0, 0.9, b=0.15)
    for x in (-1.9, 1.9):
        for y in (-0.8, 0.8):
            k.beam("Metal", (x, y, 0.8), (x, y, 17.4), 0.22)
    for i in range(5):
        z = 1.2 + i * 3.4
        for y in (-0.8, 0.8):
            k.tube("Metal", [(-1.9, y, z), (1.9, y, z + (3.0 if i % 2 else 0))], 0.08, 3, smooth=False)
        for x in (-1.9, 1.9):
            k.tube("Metal", [(x, -0.8, z), (x, 0.8, z + 3.0)], 0.08, 3, smooth=False)
    for (z0, z1, w, dx, tl, tb) in ((3.2, 7.6, 5.6, 0.35, "fashion", "bar"), (8.0, 11.4, 4.6, -0.5, "screens", "arcade"), (11.8, 17.0, 5.4, 0.2, "bar", "fashion")):
        for f in (0, 180):
            with k.at(rz=f):
                x = dx if f == 0 else -dx
                k.box("Trim", x - w / 2, -1.45, z0, x + w / 2, -0.85, z1, b=0.1, skip="b")
                k.shop(x - w / 2 + 0.2, z0 + 0.2, x + w / 2 - 0.2, z1 - 0.2, -1.47, tl if f == 0 else tb)
                k.box("Trim", x - w / 2, -0.85, z0, x + w / 2, -0.84, z1, skip="ftdlr")
        k.box("Neon", dx - w / 2 - 0.12, -0.12, z0 + 0.2, dx - w / 2 + 0.05, 0.12, z1 - 0.2)
        k.box("Neon", dx + w / 2 - 0.05, -0.12, z0 + 0.2, dx + w / 2 + 0.12, 0.12, z1 - 0.2)
    for f in (0, 180):
        with k.at(rz=f):
            for i in range(3):
                glyph(k, (7, 2, 8)[i], -1.9 + i * 1.35, 17.8, 1.1, y=-0.25, t=0.15)
            ribbon(k, "Trim", [(-2.2, 17.55), (2.2, 17.55)], 0.2, -0.24)
    return k
