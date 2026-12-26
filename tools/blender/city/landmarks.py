"""One-off places: the garage, the law, the bank, the fortress, the landing pad and the road structures."""
import math
import random

from kit import Kit, offset, ngon, rect, tile_rect
from parts import *

SHOP = dict(color="#ffffff", rough=0.15, emit="#ffffff", power=1.5, tex="shops")


def garage_building():
    """The crew's hangout: a tuner garage you can drive into. Doorway 13 x 5.4 m, bay floor at ground level."""
    k = Kit("garage_building", Wall=dict(color="#8b80b8", rough=0.7), Trim=dict(color="#4a4758"), Glass=dict(SHOP, power=1.3),
            Neon=dict(color="#ff3fa0", emit="#ff2590"), LampGlow=dict(color="#fff0d8", emit="#ffe2b8", power=2.5))
    W, D, H = 28.0, 18.0, 8.4
    f, b = -D / 2, D / 2
    dx0, dx1, dz = -4.0, 9.0, 5.4      # doorway
    ix0, ix1, iy1, iz = -5.4, 10.6, 5.5, 6.6  # bay interior
    # shell
    for i in (1, 2, 3):
        L = D if i % 2 else W
        with k.side(i, W, D):
            k.quad("Wall", -L / 2, 0, L / 2, H)
            with k.tint(0.55):
                k.box("Wall", -L / 2 - 0.12, -0.12, 0, L / 2 + 0.12, 0, 1.1, skip="bdlr")
    with k.side(0, W, D):
        k.quad("Wall", -W / 2, 0, dx0, H)
        k.quad("Wall", dx1, 0, W / 2, H)
        k.quad("Wall", dx0, dz, dx1, H)
        with k.tint(0.55):
            k.box("Wall", -W / 2 - 0.12, -0.12, 0, dx0 - 0.9, 0, 1.1, skip="bdl")
            k.box("Wall", dx1 + 0.9, -0.12, 0, W / 2 + 0.12, 0, 1.1, skip="bdr")
    p = rect(W, D)
    k.cap(p, H, H + 1.1, out=0.3, t=0.4, b=0.15)
    # interior
    y0 = f
    with k.tint(0.5, 0.5, 0.6):
        k.floor("Wall", dx0, y0, dx1, y0 + 0.6, 0.02)

    def bay(tile, pts):
        """Interior surface with its light painted in, so the doorway glows without any lamps."""
        u0, v0, u1, v1 = tile_rect(tile)
        k.face("Glass", pts, uv=[(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    ya = y0 + 0.6
    bay("bay_floor", [(ix0, ya, 0.02), (ix1, ya, 0.02), (ix1, iy1, 0.02), (ix0, iy1, 0.02)])
    bay("bay_ceiling", [(ix0, iy1, iz), (ix1, iy1, iz), (ix1, ya, iz), (ix0, ya, iz)])
    bay("bay_back", [(ix0, iy1, 0), (ix1, iy1, 0), (ix1, iy1, iz), (ix0, iy1, iz)])
    bay("bay_side", [(ix0, ya, 0), (ix0, iy1, 0), (ix0, iy1, iz), (ix0, ya, iz)])
    bay("bay_side", [(ix1, iy1, 0), (ix1, ya, 0), (ix1, ya, iz), (ix1, iy1, iz)])
    with k.tint(0.35):
        k.face("Wall", [(ix0, y0 + .6, dz), (ix1, y0 + .6, dz), (ix1, y0 + .6, iz), (ix0, y0 + .6, iz)][::-1])
        k.face("Wall", [(ix0, y0 + .6, 0), (dx0, y0 + .6, 0), (dx0, y0 + .6, dz), (ix0, y0 + .6, dz)][::-1])
        k.face("Wall", [(dx1, y0 + .6, 0), (ix1, y0 + .6, 0), (ix1, y0 + .6, dz), (dx1, y0 + .6, dz)][::-1])
    k.face("Wall", [(dx0, y0, 0), (dx0, y0 + .6, 0), (dx0, y0 + .6, dz), (dx0, y0, dz)])
    k.face("Wall", [(dx1, y0 + .6, 0), (dx1, y0, 0), (dx1, y0, dz), (dx1, y0 + .6, dz)])
    k.floor("Wall", dx0, y0, dx1, y0 + 0.6, dz, down=True)
    # bay back wall: workshop mural, tyre racks, cabinets, bench
    k.shop(-1.6, 1.3, 6.8, 5.6, iy1 - 0.04, "workshop")
    frame(k, "Trim", -1.75, 1.15, 6.95, 5.75, 0.3, iy1 - 0.14, 0.14)
    for j in range(4):
        with k.tint(1, 0.35, 0.35):
            k.box("Trim", -1.4 + j * 2.1, iy1 - 0.9, 0.1, 0.5 + j * 2.1, iy1, 1.1, b=0.05, skip="bd")
        with k.tint(0.4):
            for zz in (0.4, 0.75):
                k.quad("Trim", -1.25 + j * 2.1, zz, 0.35 + j * 2.1, zz + 0.05, iy1 - 0.92)
    k.box("Wall", -1.6, iy1 - 1.0, 1.1, 7.2, iy1, 1.22, skip="bd")
    for i in range(3):      # tyre rack on the left wall
        z = 0.5 + i * 1.5
        k.box("Trim", ix0, -4.6, z - 0.12, ix0 + 1.0, 3.8, z, skip="l")
        for j in range(4 if i else 3):
            tire(k, ix0 + 0.55, -3.9 + j * 1.9 + (i % 2) * 0.3, z + 0.52, 0.52, 0.4, rx=90, rz=0 if j % 2 else 12, n=12)
    # two-post lift
    for x in (4.6, 8.6):
        with k.tint(1, 0.85, 0.4):
            k.box("Wall", x - 0.22, -1.6, 0.02, x + 0.22, -1.1, 4.2, b=0.06, skip="d")
            s = 1 if x < 6 else -1
            k.box("Wall", min(x, x + s * 1.3), -2.0, 1.7, max(x, x + s * 1.3), -1.8, 1.86)
            k.box("Wall", min(x, x + s * 1.3), -0.9, 1.7, max(x, x + s * 1.3), -0.7, 1.86)
    with k.tint(1, 0.85, 0.4):
        k.box("Wall", 4.4, -1.5, 4.2, 8.8, -1.2, 4.45)
    # a shell of a car up on it
    with k.at(6.6, -1.35, 1.86):
        with k.tint(0.55, 0.95, 1.0):
            k.box("Wall", -0.88, -2.1, 0.12, 0.88, 2.1, 0.68, b=0.16)
            q0, q1 = rect(1.6, 2.4, 0.1, 0, 0.25), rect(1.25, 1.45, 0.1, 0, 0.35)
            k.prism("Wall", q0, 0.66, 1.12, top=q1)
        with k.tint(0.35):
            k.prism("Trim", offset(q0, 0.02), 0.74, 1.04, top=offset(rect(1.32, 1.65, 0.1, 0, 0.33), 0.02), cap="")
        for x in (-0.86, 0.62):
            for y in (-1.35, 1.35):
                tire(k, x, y, 0.2, 0.33, 0.24, rx=90, rz=90, n=12)
        for s in (-0.6, 0.6):
            k.box("LampGlow", s - 0.2, -2.13, 0.42, s + 0.2, -2.05, 0.54, skip="b")
    # ceiling strips
    for x in (-3.0, 1.0, 5.0, 8.8):
        k.box("LampGlow", x - 0.12, y0 + 1.6, iz - 0.22, x + 0.12, iy1 - 1.0, iz - 0.1, skip="t")
    # painted guides on the floor
    for x in (-1.6, 2.2):
        with k.tint(1, 0.85, 0.35):
            k.floor("Wall", x - 0.07, y0 + 0.1, x + 0.07, iy1 - 1.4, 0.035)
    # doorway: chunky frame, hazard edge, rolled shutter, neon
    k.box("Trim", dx0 - 0.9, f - 0.5, 0, dx0, f, dz + 0.9, b=0.12, skip="bd")
    k.box("Trim", dx1, f - 0.5, 0, dx1 + 0.9, f, dz + 0.9, b=0.12, skip="bd")
    k.box("Trim", dx0, f - 0.5, dz, dx1, f, dz + 0.9, b=0.12, skip="blr")
    with k.at((dx0 + dx1) / 2, f + 0.3, dz + 0.02):
        with k.at(ry=90):
            k.lathe("Trim", [(0.42, -6.4), (0.42, 6.4)], 8)
    shutter(k, dx0, dz - 0.6, dx1, dz, f + 0.25, "Trim", 2)
    ribbon(k, "Neon", [(dx0 - 0.45, 0.15), (dx0 - 0.45, dz + 0.45), (dx1 + 0.45, dz + 0.45), (dx1 + 0.45, 0.15)], 0.13, f - 0.56, depth=0.06)
    for x in (dx0 - 0.45, dx1 + 0.45):
        for j in range(5):
            with k.tint(1 if j % 2 else 0.2, 0.85 if j % 2 else 0.2, 0.3):
                k.box("Wall", x - 0.55, f - 1.0, 0.2 * j, x + 0.55, f - 0.5, 0.2 * j + 0.2, skip="bd" + ("" if j == 4 else "t"))
    # left wing: office with a lit window, door, stair to the flat above
    with k.side(0, W, D):
        k.shop(-13.0, 1.0, -8.6, 3.6, -0.03, "bar")
        frame(k, "Trim", -13.1, 0.9, -8.5, 3.7, 0.25, -0.12, 0.12)
        with k.at(-6.7, 0):
            door(k, 0, 1.3, 2.5, lamp=None)
        awning(k, -13.4, -5.6, 4.5, 1.5, 0.55, 0.3, 0, 7, dark=0.4)
        for x in (-12.6, -10.0, -7.4):
            k.shop(x - 0.95, 5.6, x + 0.95, 7.3, -0.03, "lobby" if x > -11 else "fashion")
            frame(k, "Trim", x - 1.0, 5.55, x + 1.0, 7.35, 0.18, -0.08, 0.08)
        wall_ac(k, -8.7, 4.75)
        fascia(k, 10.4, 5.0, 13.7, 7.9, -0.35, seed=1, count=1)
        # wrench and piston crest on the big roof sign
    zs = H + 1.1
    for x in (-3.4, 0.6, 4.6, 8.6):
        k.beam("Trim", (x, f + 1.2, H + 0.1), (x, f + 1.2, zs + 5.2), 0.2)
        k.beam("Trim", (x, f + 4.4, H + 0.1), (x, f + 1.3, zs + 3.6), 0.14)
    for zz in (zs + 0.6, zs + 5.0):
        k.beam("Trim", (-4.2, f + 1.2, zz), (9.4, f + 1.2, zz), 0.18)
    ys = f + 0.85
    with k.at(2.6, ys, zs + 2.8):   # gear
        t = 10
        pts = []
        for i in range(t):
            a = 2 * math.pi * i / t
            for da, r in ((-0.2, 2.0), (-0.12, 2.55), (0.12, 2.55), (0.2, 2.0)):
                pts.append((r * math.cos(a + da), r * math.sin(a + da)))
        ribbon(k, "Neon", pts, 0.17, 0, True, 0.18, back=True)
        disc(k, "LampGlow", 0, 0, 1.25, 0, 12, 1.05)
        # piston through the middle
        ribbon(k, "Neon", [(-0.5, 0.15), (0.5, 0.15), (0.5, 0.8), (-0.5, 0.8)], 0.14, -0.02, True, 0.15, back=True)
        ribbon(k, "Neon", [(0, 0.1), (0, -0.75)], 0.22, -0.02, depth=0.15, back=True)
    for i, (gx, g) in enumerate(((-3.0, 4), (-1.2, 1), (5.6, 10), (7.5, 6))):
        glyph(k, g, gx, zs + 1.7, 1.5, 2.2, y=ys, t=0.15, depth=0.18, back=True)
    ribbon(k, "Neon", [(-4.2, zs + 0.9), (0.6, zs + 0.9)], 0.16, ys, depth=0.12)
    ribbon(k, "Neon", [(4.6, zs + 0.9), (9.4, zs + 0.9)], 0.16, ys, depth=0.12)
    # roof: flat, washing line of bulbs, plant
    k.box("Wall", -12.6, -4.5, H + 0.1, -6.4, 4.5, H + 3.4, b=0.2, skip="d")
    with k.at(-9.5, -4.5):
        k.shop(-2.2, H + 0.9, 0.2, H + 2.7, -0.03, "shelves")
        door(k, 1.7, 1.0, 2.1, z=H + 0.1, lamp=None)
    dish(k, -11, 2.5, H + 3.4, 1.1, rz=40)
    mast(k, -7.4, 3.2, H + 3.4, 5.5, 0.1, 3, tip="Neon")
    for i in range(7):
        t = i / 6
        x, y = -6.4 + 8.0 * t, -4.3 + 9.5 * t
        lantern(k, x, y, H + 3.3 - 1.0 * math.sin(math.pi * t), 0.16, cord=0)
    k.tube("Trim", [(-6.4 + 8 * i / 6, -4.3 + 9.5 * i / 6, H + 3.5 - 1.0 * math.sin(math.pi * i / 6)) for i in range(7)], 0.03, 3)
    k.beam("Trim", (1.6, 5.2, H), (1.6, 5.2, H + 3.5), 0.12)
    ac(k, 10, 4, H + 0.1, 2.2, 1.6, 1.5)
    ac(k, 7, 4, H + 0.1, 2.2, 1.6, 1.5)
    duct(k, [(12, 0, H), (12, 0, H + 3.4), (12, 1.6, H + 3.4)], 0.9)
    # yard clutter
    for i in range(4):
        tire(k, 12.4, f - 1.1, i * 0.26, 0.42, 0.25, n=9)
    for i in range(2):
        tire(k, 13.4, f - 0.9, i * 0.26, 0.42, 0.25, n=9)
    tire(k, 11.35, f - 0.75, 0.42, 0.42, 0.25, rx=72, n=12)
    with k.tint(0.5, 0.8, 0.9):
        barrel(k, -14.0 + 0.4, f - 0.7, mat="Wall")
        barrel(k, -14.0 + 1.1, f - 0.6, mat="Wall")
    with k.side(1, W, D):
        pipe(k, [(5, -0.25, 0), (5, -0.25, H + 2.2)], 0.22, n=6)
        shutter(k, -5, 0, -1, 3.6, -0.05, "Trim", 5)
        frame(k, "Trim", -5.1, 0.1, -0.9, 3.7, 0.25, -0.15, 0.15)
    with k.side(3, W, D):
        k.shop(-3, 1.2, 1.6, 3.6, -0.03, "bar")
        frame(k, "Trim", -3.1, 1.1, 1.7, 3.7, 0.25, -0.12, 0.12)
        glyph(k, 0, 3.6, 2.2, 3.2, y=-0.04, mat="Trim", t=0.12)
    with k.side(2, W, D):
        door(k, 9, lamp=None)
        k.box("Trim", -8, -1.6, 0, -4.5, -0.1, 1.7, b=0.1, skip="d")
        for i in range(2):
            wall_ac(k, i * 2.5, 4)
    return k


def police_station():
    """Constabulary house: battered blue slab, barred light, siren crown, helipad."""
    k = Kit("police_station", Wall=dict(color="#7c8aa8", rough=0.65), Trim=dict(color="#262a3a"), Neon=dict(color="#4d7dff", emit="#2c5cff"), LampGlow=dict(color="#ff5a52", emit="#ff2620", power=3.5))
    k.grime_top = 5
    W, D = 30.0, 20.0
    g = 5.2
    with k.tint(0.55, 0.58, 0.68):
        k.prism("Wall", rect(W + 1.2, D + 1.2, 1.4), 0, 0.5, b=0.12)
        k.prism("Wall", rect(W + 0.6, D + 0.6, 1.2), 0.5, g, cap="t", top=rect(W - 1.0, D - 1.0, 1.2))  # battered base
    p = rect(W - 1.4, D - 1.4, 1.0)
    z = k.walls(p, g, 2, fh=3.4, ins=0.6, post=2.6, pier=0.9, pier_d=0.7, sp=1.3, sp_d=0.5, seed=4)
    k.prism("Neon", offset(p, 0.06), z + 0.35, z + 0.6, cap="")
    k.cap(p, z, z + 1.5, out=0.35, t=0.6, b=0.25, roof_z=z + 0.4)
    # portal: a wedge pushed out of the front
    with k.side(0, W, D, y=-0.0):
        top = 11.4
        for s in (-1, 1):
            x = s * 4.6
            k.box("Wall", x - 0.9, -2.6, 0.5, x + 0.9, 1.0, top, b=0.2, skip="bd")
        k.box("Wall", -3.7, -2.3, 5.2, 3.7, 1.0, top - 0.5, b=0.1, skip="blr")
        k.box("Wall", -5.9, -3.0, top, 5.9, 1.2, top + 0.9, b=0.2)
        k.quad("Trim", -3.7, 0.5, 3.7, 5.2, -0.3)
        for x in (-1.7, 1.7):
            k.quad("Windows", x - 1.5, 0.7, x + 1.5, 4.4, -0.35, (x > 0 and 3 or 0, 9, x > 0 and 4 or 1, 10))
        k.box("Neon", -3.6, -2.42, 4.9, 3.6, -2.2, 5.12, skip="b")
        for i in range(3):
            k.box("Wall", -4.6, -3.4 - 0.5 * (2 - i), 0, 4.6, -2.0, 0.17 * (i + 1), skip="bd")
        # badge: shield with a chevroned eye
        with k.at(0, -2.45, 8.0):
            sh = [(0, -2.35), (1.7, -1.2), (2.0, 1.5), (0, 2.25), (-2.0, 1.5), (-1.7, -1.2)]
            k.face("Trim", [(x, 0, zz) for x, zz in sh])
            ribbon(k, "Neon", [(x * 0.92, zz * 0.92) for x, zz in sh], 0.17, -0.06, True, 0.06)
            disc(k, "Neon", 0, 0.35, 0.78, -0.06, 10, 0.58)
            disc(k, "Neon", 0, 0.35, 0.28, -0.06, 6)
            ribbon(k, "Neon", [(-1.0, -0.65), (0, -1.4), (1.0, -0.65)], 0.17, -0.06)
        for s in (-1, 1):  # vehicle doors
            k.box("Trim", s * 10 - 2.9, -0.5, 0, s * 10 + 2.9, 0.4, 4.6, b=0.1, skip="bd")
            shutter(k, s * 10 - 2.4, 0.5, s * 10 + 2.4, 4.0, -0.58, "Trim", 6)
            for j in range(8):
                with k.tint(1 if j % 2 else 0.3):
                    k.quad("Wall", s * 10 - 2.4 + j * 0.6, 4.1, s * 10 - 1.8 + j * 0.6, 4.45, -0.54)
            for x in (s * 10 - 3.4, s * 10 + 3.4):
                k.prism("Trim", ngon(0.28, 6, 0, x, -1.6), 0, 1.0, b=0.06)
    # siren crown on the portal
    for i in range(5):
        x = -4.0 + i * 2.0
        k.box("Neon" if i % 2 == 0 else "LampGlow", x - 0.75, -D / 2 - 2.9, 12.3, x + 0.75, -D / 2 - 2.0, 13.4, b=0.14, skip="d")
    # roof: helipad, comms
    zr = z + 0.4
    k.prism("Trim", ngon(5.6, 8, 22.5, 7.0, 1.0), zr, zr + 1.5, b=0.2)
    for r, w in ((4.6, 0.35),):
        q = ngon(r, 16, 0, 7, 1)
        q2 = ngon(r - w, 16, 0, 7, 1)
        k.ring("Wall", q2, q, zr + 1.53)
    with k.at(7, 1, zr + 1.54, rx=-90):
        glyph(k, 9, -2.0, -2.0, 4.0, mat="Wall", t=0.12)
    for i in range(8):
        a = math.radians(45 * i)
        with k.at(7 + 5.2 * math.cos(a), 1 + 5.2 * math.sin(a), zr + 1.5):
            k.lathe("LampGlow" if i % 2 else "Neon", [(0.16, 0), (0.16, 0.16), (0, 0.22)], 5)
    k.box("Wall", -12.0, -1, zr, -4.5, 6.5, zr + 3.2, b=0.25, skip="d")
    for x, h in ((-11, 10), (-8.6, 7)):
        lattice(k, (x, 5, zr + 3.2), (x, 5, zr + 3.2 + h), 0.7, 5, "Trim", 0.1, 0.07)
        with k.at(x, 5, zr + 3.2 + h):
            k.lathe("LampGlow", [(0.25, 0), (0.25, 0.3), (0, 0.45)], 6)
    dish(k, -6.3, 1.5, zr + 3.2, 1.5, rz=30)
    ac(k, -9, -5.2, zr, 2.2, 1.6, 1.5)
    ac(k, -5.8, -5.2, zr, 2.2, 1.6, 1.5)
    with k.side(2, W, D):
        k.box("Trim", -4, -0.6, 0, 4, 0.4, 4.8, b=0.1, skip="bd")
        shutter(k, -3.4, 0.4, 3.4, 4.2, -0.68, "Trim", 6)
    return k


def vault_building():
    """The bank: columns, steps, and a vault door worn as a crown."""
    k = Kit("vault_building", Wall=dict(color="#a8988c", rough=0.7), Trim=dict(color="#39333f"), Metal=dict(color="#d9ae5c", rough=0.3, metal=0.9), Neon=dict(color="#ffc94a", emit="#ffb320", power=3.5), Glass=SHOP)
    k.grime_top = 4
    W, D = 34.0, 26.0
    for i in range(5):  # plinth and front steps
        k.prism("Wall", rect(W + 2.4 - i * 0.2, D + 6.4 - i * 1.0, 0.5, 0, -1.6 + i * 0.4), i * 0.3, (i + 1) * 0.3, b=0.05)
    z0 = 1.5
    H = 12.0
    # main block
    body = rect(W - 4, D - 4, 0.8, 0, 1.5)
    k.prism("Wall", body, z0, z0 + H, cap="")
    with k.at(0, 1.5):
        for i in (1, 2, 3):
            w, d = W - 4, D - 4
            L = d if i % 2 else w
            with k.side(i, w, d):
                n = 5 if i % 2 else 7
                for j in range(n):
                    x = -L / 2 + 1.6 + (L - 3.2) * j / (n - 1)
                    k.box("Wall", x - 0.7, -0.7, z0, x + 0.7, 0, z0 + H - 0.4, b=0.14, skip="bdt")
                    if j < n - 1 and i != 2:
                        x2 = x + (L - 3.2) / (n - 1) / 2
                        k.shop(x2 - 1.1, z0 + 2.0, x2 + 1.1, z0 + 8.5, -0.04, "lobby")
                        frame(k, "Metal", x2 - 1.1, z0 + 2.0, x2 + 1.1, z0 + 8.5, 0.14, -0.07)
    # portico
    yc = -D / 2 - 0.2
    for i in range(6):
        x = -12.5 + i * 5.0
        with k.at(x, yc):
            k.prism("Wall", rect(2.4, 2.4, 0.2), z0, z0 + 0.7, b=0.1)
            k.lathe("Wall", [(0.95, z0 + 0.7), (0.95, z0 + 1.0), (0.85, z0 + 1.1), (0.78, z0 + H - 1.4), (1.05, z0 + H - 0.9)], 12, crease=25)
            k.box("Wall", -1.2, -1.2, z0 + H - 0.9, 1.2, 1.2, z0 + H, b=0.1, skip="t")
            k.lathe("Neon", [(0.98, z0 + 1.02), (0.98, z0 + 1.14)], 12)
    ze = z0 + H
    k.prism("Wall", rect(W - 1.6, D - 0.2, 0.8, 0, -0.5), ze, ze + 1.5, cap="d", b=0.0)
    k.prism("Wall", rect(W - 0.4, D + 1.0, 0.9, 0, -0.5), ze + 1.5, ze + 2.4, cap="td", b=0.25)
    k.prism("Neon", rect(W - 1.5, D - 0.1, 0.8, 0, -0.5), ze + 0.55, ze + 0.75, cap="")
    # inner front: doors
    with k.at(0, 1.5 - (D - 4) / 2):
        k.shop(-3.2, z0, 3.2, z0 + 6.6, -0.05, "lobby")
        k.box("Trim", -3.9, -0.5, z0, -3.2, 0, z0 + 7.4, b=0.1, skip="bd")
        k.box("Trim", 3.2, -0.5, z0, 3.9, 0, z0 + 7.4, b=0.1, skip="bd")
        k.box("Trim", -3.2, -0.5, z0 + 6.6, 3.2, 0, z0 + 7.4, b=0.1, skip="blr")
        for x in (-10, -5.6, 5.6, 10):
            k.shop(x - 1.2, z0 + 1.6, x + 1.2, z0 + 8.0, -0.04, "lobby")
            frame(k, "Metal", x - 1.25, z0 + 1.55, x + 1.25, z0 + 8.05, 0.18, -0.08)
    # stepped attic carrying the vault door
    za = ze + 2.4
    k.prism("Wall", rect(24, 17, 0.8, 0, -1.5), za, za + 2.0, b=0.2)
    k.prism("Wall", rect(17, 12, 0.8, 0, -3.0), za + 2.0, za + 9.6, b=0.3)
    with k.at(0, -9.0, za + 5.6):
        with k.at(rx=90):
            k.lathe("Trim", [(4.6, 0.0), (4.6, 0.5), (4.2, 0.8)], 20)
            k.lathe("Metal", [(4.2, 0.8), (3.7, 0.8)], 20)
            k.lathe("Trim", [(3.7, 0.8), (3.7, 0.55), (0, 0.55)], 20)
            k.lathe("Metal", [(2.9, 0.55), (2.7, 0.95), (1.3, 1.05), (0, 1.1)], 20, crease=20)
            for i in range(12):
                with k.at(rz=i * 30):
                    k.box("Metal", 3.0, -0.22, 0.5, 3.9, 0.22, 1.0, b=0.05, skip="d")
            for i in range(5):  # spoked wheel
                with k.at(rz=i * 72 + 18):
                    k.beam("Trim", (0, 0, 1.35), (1.9, 0, 1.35), 0.2)
                    with k.at(1.95, 0, 1.35):
                        k.lathe("Trim", [(0, -0.26), (0.26, 0), (0, 0.26)], 6)
            k.lathe("Trim", [(0.55, 1.0), (0.5, 1.6), (0, 1.7)], 10)
        ribbon(k, "Neon", [(5.0 * math.cos(math.radians(a)), 5.0 * math.sin(math.radians(a))) for a in range(0, 360, 18)], 0.17, -0.1, True, 0.1)
    for s in (-1, 1):
        with k.side(0, 17, 12.0):
            pass
        glyph(k, 9, s * 7.0 - 0.6, za + 6.6, 1.2, y=-9.06, t=0.14)
        glyph(k, 4, s * 7.0 - 0.6, za + 3.4, 1.2, y=-9.06, t=0.14)
    # rear skylight, roof plant, lamps
    k.prism("Neon", rect(9, 4, 0.4, 0, 5.2), za + 1.9, za + 2.4, cap="")
    k.prism("Trim", rect(9.4, 4.4, 0.4, 0, 5.2), za + 2.4, za + 4.2, top=rect(5, 0.8, 0.2, 0, 5.2))
    ac(k, -13.6, 8, ze + 2.4, 2.4, 1.8, 1.6)
    ac(k, 13.6, 8, ze + 2.4, 2.4, 1.8, 1.6)
    for x in (-15.6, 15.6):
        with k.at(x, -14.6, 0.3):
            k.prism("Wall", rect(1.5, 1.5, 0.2), 0, 1.7, b=0.12)
            k.tube("Trim", [(0, 0, 1.6), (0, 0, 4.4)], 0.12, 5)
            k.lathe("Neon", [(0.3, 4.3), (0.55, 4.7), (0.45, 5.3), (0, 5.6)], 8)
    with k.at(0, 1.5):
        with k.side(2, W - 4, D - 4):
            shutter(k, -2.4, z0, 2.4, z0 + 4, -0.75, "Trim", 6)
            k.box("Trim", -3, -1.0, z0 + 4, 3, 0, z0 + 4.6, b=0.1, skip="b")
    return k


def fortress_wall():
    """24 m of Palisade rampart, tiles along X. Front is the outside."""
    k = Kit("fortress_wall", Wall=dict(color="#737a94", rough=0.7), Trim=dict(color="#2a2c3c"), Neon=dict(color="#5a7dff", emit="#3560ff"), LampGlow=dict(color="#ff6a5e", emit="#ff2c22", power=4.0))
    L, H = 24.0, 15.0
    # battered section
    prof = [(-4.2, 0), (-3.9, 1.6), (-2.6, 4.2), (-1.9, H - 1.6), (-1.9, H), (3.0, H), (3.0, 0)]
    mats = ["Wall", "Wall", "Wall", "Wall", "Wall", "Wall"]
    for (a, m) in zip(zip(prof, prof[1:]), mats):
        (y0, z0), (y1, z1) = a
        k.face(m, [(-L / 2, y0, z0), (L / 2, y0, z0), (L / 2, y1, z1), (-L / 2, y1, z1)])
    for s in (-1, 1):
        e = [(s * L / 2, y, z) for y, z in prof]
        k.face("Wall", e if s > 0 else e[::-1])
    # buttresses with light slots
    for i in range(3):
        x = -8 + i * 8
        b = [(-5.4, 0), (-5.2, 2.0), (-3.4, 5.4), (-2.9, H - 2.6), (-2.2, H - 1.6)]
        w0, w1 = 1.5, 0.9
        for j in range(4):
            (y0, z0), (y1, z1) = b[j], b[j + 1]
            a0, a1 = w0 + (w1 - w0) * z0 / H, w0 + (w1 - w0) * z1 / H
            k.face("Wall", [(x - a0, y0, z0), (x + a0, y0, z0), (x + a1, y1, z1), (x - a1, y1, z1)])
            for s in (-1, 1):
                q = [(x + s * a0, y0, z0), (x + s * a0, -1.0, z0), (x + s * a1, -1.0, z1), (x + s * a1, y1, z1)]
                k.face("Wall", q if s > 0 else q[::-1])
        k.box("Neon", x - 0.14, -3.32, 6.2, x + 0.14, -2.9, 11.2, skip="b")
    for i in range(4):  # armour plates between buttresses
        x = -12 + i * 8
        x0, x1 = max(-12, x - 2.7), min(12, x + 2.7)
        y = lambda z: -2.6 + 0.7 * (z - 4.2) / (H - 5.8)
        with k.tint(0.72, 0.74, 0.82):
            k.face("Wall", [(x0, y(5.2) - .16, 5.2), (x1, y(5.2) - .16, 5.2), (x1, y(9.6) - .16, 9.6), (x0, y(9.6) - .16, 9.6)])
            k.face("Wall", [(x0, y(9.6) - .16, 9.6), (x1, y(9.6) - .16, 9.6), (x1, y(9.6) + .1, 9.8), (x0, y(9.6) + .1, 9.8)])
    # parapet with crenels, walkway rail, floodlights
    for i in range(6):
        x = -12 + i * 4
        k.box("Wall", x, -2.5, H - 0.4, x + 2.6, -1.3, H + 1.6, b=0.18)
    k.box("Trim", -L / 2, -2.25, H - 1.1, L / 2, -1.9, H - 0.5, skip="blr")
    railing(k, [(12, 2.8, H), (-12, 2.8, H)], 1.1, posts=4)
    for x in (-10, 2, 10):
        k.beam("Trim", (x, -1.6, H + 1.2), (x, -2.9, H + 2.3), 0.14)
        k.box("LampGlow", x - 0.35, -3.1, H + 2.1, x + 0.35, -2.8, H + 2.5)
    # outward-leaning spikes strung with wire
    for i in range(12):
        x = -11 + i * 2
        k.tube("Trim", [(x, -2.2, H + 0.2), (x, -2.5, H + 1.7), (x, -3.3, H + 2.6)], 0.07, 3, r1=0.02)
    for y, z in ((-2.55, H + 1.8), (-2.9, H + 2.15)):
        k.tube("Trim", [(-L / 2, y, z), (L / 2, y, z)], 0.025, 3)
    with k.side(2, L, 6.0):  # inside face: doors and pipes
        for x in (-6, 6):
            door(k, x, 1.3, 2.5)
        for z in (5.0, 5.6):
            k.tube("Trim", [(-12, -0.35, z), (12, -0.35, z)], 0.16, 5)
        k.quad("Neon", -12, 8.0, 12, 8.12, -0.05)
    return k


def fortress_tower():
    """Corner keep with a searchlight cap; swallows the ends of fortress_wall sections."""
    k = Kit("fortress_tower", Wall=dict(color="#737a94", rough=0.7), Trim=dict(color="#2a2c3c"), Neon=dict(color="#5a7dff", emit="#3560ff"), LampGlow=dict(color="#fff0d8", emit="#ffe6bf", power=6.0))
    k.grime_top = 12
    b = ngon(8.4, 8, 22.5)
    m = ngon(6.6, 8, 22.5)
    k.prism("Wall", b, 0, 1.8, cap="", b=0.0)
    k.prism("Wall", b, 1.8, 6.0, cap="", top=ngon(7.2, 8, 22.5))
    k.prism("Wall", ngon(7.2, 8, 22.5), 6.0, 20.0, cap="", top=m)
    for i in range(8):  # ribs on the corners
        a = math.radians(22.5 + 45 * i)
        c, s = math.cos(a), math.sin(a)
        k.beam("Trim", (7.15 * c, 7.15 * s, 5.8), (6.55 * c, 6.55 * s, 20), 0.55)
    # gun-deck head
    k.prism("Wall", m, 20.0, 22.4, cap="", top=ngon(9.0, 8, 22.5))
    h = ngon(9.0, 8, 22.5)
    z = k.walls(h, 22.4, 1, fh=3.0, ins=0.8, post=1.1, pier=0, sp=0, seed=0, soft=1)
    k.data["Trim"] = k.data.get("Trim", []) + k.data.pop("Windows", [])  # firing slits, not windows
    k.prism("Neon", offset(h, 0.05), 22.0, 22.3, cap="")
    k.prism("Wall", offset(h, 0.5), z, z + 1.3, cap="d", b=0.3)
    k.face("Trim", [(*p, z + 1.25) for p in offset(h, 0.3)])
    for i in range(8):
        a, c = h[i], h[(i + 1) % 8]
        with k.edge(a, c):
            k.box("Wall", -1.7, -0.2, z + 1.2, 1.7, 0.9, z + 2.8, b=0.2, skip="d")
            k.box("LampGlow", -1.2, 0.7, 23.6, 1.2, 0.78, 23.9, skip="b")
    # turret with twin searchlights
    k.cyl("Trim", 3.2, z + 1.2, z + 3.4, 10, b=0.3)
    k.cyl("Wall", 2.4, z + 3.4, z + 5.2, 10, b=0.4)
    for s in (-1, 1):
        with k.at(s * 2.0, -1.0, z + 5.0, rx=100):
            k.lathe("Trim", [(0.6, -1.4), (1.0, -0.6), (1.1, 1.2)], 10, caps="d")
            k.lathe("LampGlow", [(1.0, 1.05), (0, 1.05)], 10)
    mast(k, 0, 1.2, z + 5.0, 9, 0.18, 3)
    # light slots and door
    for i in range(8):
        a, c = ngon(6.9, 8, 22.5)[i], ngon(6.9, 8, 22.5)[(i + 1) % 8]
        with k.edge(a, c):
            k.box("Neon", -0.16, -0.32, 9.0, 0.16, 0.2, 16.0, skip="b")
            if i % 2 == 0:
                with k.tint(0.72, 0.74, 0.82):
                    k.box("Wall", -2.2, -0.5, 6.4, 2.2, 0.3, 8.0, b=0.12, skip="b")
    with k.at(0, -7.75):
        k.box("Trim", -1.6, -0.6, 0, 1.6, 0.6, 3.8, b=0.15, skip="bd")
        shutter(k, -1.1, 0, 1.1, 3.0, -0.66, "Trim", 4)
        k.box("LampGlow", -0.8, -0.75, 3.2, 0.8, -0.6, 3.4, skip="b")
    return k


def tunnel_arch():
    """8 m of tunnel for a 20 m road (22.4 m clear, 9 m high). Tiles along Z; both mouths are finished."""
    k = Kit("tunnel_arch", Wall=dict(color="#7a7590", rough=0.75), Wall2=dict(color="#e3a83c"), Neon=dict(color="#4fe0ff", emit="#25ccff"), LampGlow=dict(color="#ffd7a0", emit="#ffba6a", power=4.0))
    k.grime_top = 5
    L = 8.0
    inner = [(11.2, 0), (11.2, 4.4), (9.6, 7.0), (6.4, 8.8), (-6.4, 8.8), (-9.6, 7.0), (-11.2, 4.4), (-11.2, 0)]
    outer = [(14.0, 0), (13.6, 5.4), (11.4, 9.2), (7.4, 11.4), (-7.4, 11.4), (-11.4, 9.2), (-13.6, 5.4), (-14.0, 0)]
    f, b = -L / 2, L / 2
    n = len(inner)
    for i in range(n - 1):
        (x0, z0), (x1, z1) = inner[i], inner[i + 1]
        with k.tint(0.8):
            k.face("Wall", [(x0, b, z0), (x0, f, z0), (x1, f, z1), (x1, b, z1)])
        (x0, z0), (x1, z1) = outer[i], outer[i + 1]
        k.face("Wall", [(x0, f + .5, z0), (x0, b - .5, z0), (x1, b - .5, z1), (x1, f + .5, z1)])
        for y, s in ((f, 1), (b, -1)):
            q = [(inner[i][0], y, inner[i][1]), (outer[i][0], y, outer[i][1]), (outer[i + 1][0], y, outer[i + 1][1]), (inner[i + 1][0], y, inner[i + 1][1])]
            k.face("Wall", q if s > 0 else q[::-1])
            # raised portal ring
            o2 = [(x * 1.05, z * 1.045 + (0.25 if z > 0 else 0)) for x, z in outer]
            q = [(outer[i][0], y, outer[i][1]), (o2[i][0], y, o2[i][1]), (o2[i + 1][0], y, o2[i + 1][1]), (outer[i + 1][0], y, outer[i + 1][1])]
            k.face("Wall", q if s > 0 else q[::-1])
            q = [(o2[i][0], y, o2[i][1]), (o2[i][0], y + s * .9, o2[i][1]), (o2[i + 1][0], y + s * .9, o2[i + 1][1]), (o2[i + 1][0], y, o2[i + 1][1])]
            k.face("Wall", q if s > 0 else q[::-1])
            q = [(o2[i][0], y + s * .9, o2[i][1]), (outer[i][0], y + s * .9, outer[i][1]), (outer[i + 1][0], y + s * .9, outer[i + 1][1]), (o2[i + 1][0], y + s * .9, o2[i + 1][1])]
            k.face("Wall", q if s > 0 else q[::-1])
    for y, r in ((f, 0), (b, 180)):
        with k.at(0, y, 0, rz=r):
            m = [(x * 0.5 + X * 0.5, z * 0.5 + Z * 0.5) for (x, z), (X, Z) in zip(inner, outer)]
            ribbon(k, "Neon", m[::-1], 0.2, -0.12, depth=0.12)
            for s in (-1, 1):  # chevron boards beside the mouth
                for j in range(4):
                    z = 0.5 + j * 0.8
                    ribbon(k, "Wall2", [(s * 12.45 - 0.75, z), (s * 12.45, z + 0.45), (s * 12.45 + 0.75, z)], 0.3, -0.06)
            k.box("Trim", -3.6, -0.5, 9.3, 3.6, 0, 10.9, b=0.12, skip="b")
            for i, g in enumerate((4, 9, 4)):
                glyph(k, g, -2.7 + i * 2.1, 9.55, 1.1, y=-0.53, mat="LampGlow", t=0.15)
    # kerbs, wall stripe, lamps, ribs, duct
    for s in (-1, 1):
        k.box("Wall", min(s * 10.4, s * 11.2), f, 0, max(s * 10.4, s * 11.2), b, 0.35, skip="d")
        with k.at(s * 11.17, 0, 0, rz=-90 if s > 0 else 90):
            k.quad("Wall2", -L / 2, 1.2, L / 2, 1.55, 0)
            for j in range(2):
                k.box("LampGlow", -3.1 + j * 4, -0.12, 3.5, -0.9 + j * 4, 0.02, 3.8, skip="b")
        k.box("LampGlow", s * 4.2 - 0.25, -3, 8.6, s * 4.2 + 0.25, 3, 8.8, skip="t")
    for y in (-2.0, 2.0):
        for i in range(n - 1):
            k.beam("Trim", (inner[i][0] * 0.992, y, inner[i][1]), (inner[i + 1][0] * 0.992, y, inner[i + 1][1]), 0.28)
    k.tube("Trim", [(0, f, 8.2), (0, b, 8.2)], 0.45, 8)
    return k


def bridge_pylon():
    """Suspension pylon: the road (20 m, 23 m clear) passes through at ground level. Cable saddles at the top."""
    k = Kit("bridge_pylon", Wall=dict(color="#8d7f99", rough=0.65), Neon=dict(color="#ff5fae", emit="#ff3a98"), LampGlow=dict(color="#ff5a52", emit="#ff2a20", power=5.0))
    k.grime_top = 14
    X, H = 13.4, 46.0
    top = 0.72
    for s in (-1, 1):
        a = rect(3.4, 5.4, 0.7, s * X, 0)
        with k.tint(0.6):
            k.prism("Wall", offset(a, 0.6), 0, 2.2, b=0.25)
        c1, c2 = rect(2.8, 4.4, 0.6, s * (X - 1.0), 0), rect(2.2, 3.4, 0.5, s * X * top, 0)
        k.prism("Wall", a, 2.2, 16, cap="", top=c1)
        k.prism("Wall", c1, 16, H, cap="", top=c2)
        k.prism("Wall", offset(c2, 0.5), H, H + 1.4, b=0.25, cap="td")
        k.prism("Trim", rect(1.2, 2.6, 0.3, s * X * top, 0), H + 1.4, H + 2.6, b=0.3)
        with k.at(s * X * top, 0, H + 2.6):
            k.tube("Trim", [(0, 0, 0), (0, 0, 2.4)], 0.1, 4)
            k.lathe("LampGlow", [(0.35, 2.4), (0.35, 2.9), (0, 3.2)], 6)
        for y in (-1, 1):  # neon runs up both faces
            k.tube("Neon", [(s * (X - 1.0), y * 2.26, 16.4), (s * X * top, y * 1.78, H - 0.6)], 0.11, 4)
            # cable stubs heading for the deck
            k.tube("Trim", [(s * X * top, y * 1.2, H + 1.9), (s * X * top * 1.02, y * 7.5, H - 1.2)], 0.28, 6, caps=True)
        ladder(k, s * (X + 1.75), 0, 2.2, 15, 0.7, step=1.6)
    # crossbeams
    def cross(z, h, d):
        w = X - 0.9 - (X * (1 - top)) * max(0, z - 10) / (H - 10)
        k.box("Wall", -w, -d / 2, z, w, d / 2, z + h, b=0.25, skip="lr")
        return w
    w = cross(9.4, 2.6, 3.4)
    cross(41.5, 2.4, 2.4)
    for r in (0, 180):
        with k.at(rz=r):
            k.box("Trim", -4.4, -2.0, 9.6, 4.4, -1.6, 11.8, b=0.1, skip="b")
            for i, g in enumerate((7, 0, 7)):
                glyph(k, g, -3.2 + i * 2.4, 9.95, 1.5, y=-2.03, t=0.14)
            for x in (-7.8, 7.8):
                k.box("LampGlow", x - 0.9, -1.78, 9.7, x + 0.9, -1.68, 9.95, skip="b")
    # X bracing
    for z0, z1 in ((13.0, 27.0), (27.0, 41.0)):
        w0 = X - 1.2 - (X * (1 - top)) * max(0, z0 - 12) / (H - 12)
        w1 = X - 1.2 - (X * (1 - top)) * max(0, z1 - 12) / (H - 12)
        k.beam("Wall", (-w0, 0, z0), (w1, 0, z1), 0.9)
        k.beam("Wall", (w0, 0, z0), (-w1, 0, z1), 0.9)
        with k.at(0, 0, z0 + (z1 - z0) * w0 / (w0 + w1), rx=90):
            k.lathe("Trim", [(1.3, -0.7), (1.3, 0.7)], 8, caps="td", smooth=False)
        for y in (-0.72, 0.72):
            with k.at(0, y, z0 + (z1 - z0) * w0 / (w0 + w1), rz=0 if y < 0 else 180):
                disc(k, "Neon", 0, 0, 0.8, 0, 8, 0.55)
    return k


def pad_deck():
    """Landing pad, 28 x 40. Deck surface at 0.12 so cars roll off the back; nose of the ship points to the front."""
    k = Kit("pad_deck", Wall=dict(color="#5b5a6e", rough=0.6), Wall2=dict(color="#f0b93a"), Trim=dict(color="#2c2b38"), Neon=dict(color="#4fe3ff", emit="#25d2ff"), LampGlow=dict(color="#ffd9a0", emit="#ffbe70", power=4.0))
    k.grime = 1.0
    X, Y, Z = 14.0, 20.0, 0.12
    c = 2.4
    base = rect(28, 40, c)
    k.prism("Wall", base, 0, Z, cap="", top=offset(base, -0.3))
    k.face("Wall", [(*p, Z) for p in offset(base, -0.3)])
    # panel seams
    with k.tint(0.72):
        for i in range(-2, 3):
            k.floor("Wall", -X + 0.6, i * 6.4 - 0.05, X - 0.6, i * 6.4 + 0.05, Z + 0.005)
        for x in (-7.0, 7.0):
            k.floor("Wall", x - 0.05, -Y + 0.6, x + 0.05, Y - 0.6, Z + 0.005)
    # hazard border: bars laid round the edge, gap at the back where the car leaves
    e = 0.95
    z = Z + 0.012

    def hazard(x0, y0, x1, y1, n):
        """Slanted bars between two points of the border's centreline."""
        dx, dy = (x1 - x0) / n, (y1 - y0) / n
        ln = math.hypot(dx, dy)
        tx, ty = dx / ln, dy / ln
        nx, ny = ty, -tx
        for i in range(n):
            px, py = x0 + dx * (i + 0.12), y0 + dy * (i + 0.12)
            w = ln * 0.5
            sl = 0.45
            q = [(px + nx * e / 2, py + ny * e / 2), (px + tx * w + nx * e / 2, py + ty * w + ny * e / 2),
                 (px + tx * (w + sl) - nx * e / 2, py + ty * (w + sl) - ny * e / 2), (px + tx * sl - nx * e / 2, py + ty * sl - ny * e / 2)]
            k.face("Wall2", [(*p, z) for p in q])
    a, b = X - 1.15, Y - 1.15
    hazard(-a + 2.2, -b, a - 2.2, -b, 16)
    hazard(a, -b + 2.2, a, b - 2.2, 26)
    hazard(-a, b - 2.2, -a, -b + 2.2, 26)
    hazard(a - 2.2, b, 5.0, b, 4)
    hazard(-5.0, b, -a + 2.2, b, 4)
    # touchdown circle with four ticks, nose arrow and pad mark
    ro, ri = ngon(8.2, 28), ngon(7.7, 28)
    k.ring("Wall2", ri, ro, z)
    for i in range(4):
        with k.at(rz=i * 90):
            k.floor("Wall2", -0.3, 6.2, 0.3, 7.75, z)
    k.face("Wall2", [(0, -14.6, z), (2.4, -11.4, z), (0.95, -11.4, z), (0.95, -9.4, z), (-0.95, -9.4, z), (-0.95, -11.4, z), (-2.4, -11.4, z)][::1])
    with k.at(0, 0, z, rx=-90):
        glyph(k, 7, -2.6, -2.7, 5.2, 5.2, y=0, mat="Wall2", t=0.1)
    # car lane out of the back
    for s in (-1, 1):
        for i in range(5):
            k.floor("Wall2", s * 3.0 - 0.12, 9.6 + i * 2.1, s * 3.0 + 0.12, 10.9 + i * 2.1, z)
    # flush neon ring line and edge lights
    q = offset(base, -2.15)
    k.ring("Neon", offset(q, -0.14), q, z)
    per = [(-X + .4, y) for y in range(-16, 17, 4)] + [(X - .4, y) for y in range(-16, 17, 4)] + [(x, -Y + .4) for x in (-10, -5, 0, 5, 10)]
    for x, y in per:
        with k.at(x, y, Z):
            k.lathe("LampGlow", [(0.2, 0), (0.13, 0.16), (0, 0.18)], 6)
    # corner masts, blast fence at the nose, service gear on the sides
    for sx in (-1, 1):
        for sy in (-1, 1):
            with k.at(sx * (X - 1.0), sy * (Y - 1.0), Z):
                k.prism("Trim", rect(0.9, 0.9, 0.15), 0, 0.5, b=0.08)
                k.tube("Trim", [(0, 0, 0.4), (0, 0, 4.4), (-sx * 0.7, 0, 5.2)], 0.1, 5)
                k.box("LampGlow", -sx * 0.9 - 0.4, -0.22, 4.95, -sx * 0.9 + 0.4, 0.22, 5.07, skip="t")
                k.box("Neon", -0.13, -0.13, 1.2, 0.13, 0.13, 3.8, skip="td")
    for i in range(5):
        x = -7.6 + i * 3.8
        k.face("Wall", [(x - 1.7, -Y + 1.1, Z), (x + 1.7, -Y + 1.1, Z), (x + 1.7, -Y + 0.45, 1.6), (x - 1.7, -Y + 0.45, 1.6)])
        k.face("Trim", [(x + 1.7, -Y + 1.1, Z), (x - 1.7, -Y + 1.1, Z), (x - 1.7, -Y + 0.45, 1.6), (x + 1.7, -Y + 0.45, 1.6)])
        for t0, t1 in ((0.72, 0.94),):  # hazard band along the top, both sides
            y0, z0_, y1, z1_ = -Y + 1.1 - 0.65 * t0, Z + 1.48 * t0, -Y + 1.1 - 0.65 * t1, Z + 1.48 * t1
            for j in range(4):
                a = x - 1.6 + j * 0.82
                q = [(a, y0, z0_), (a + 0.45, y0, z0_), (a + 0.75, y1, z1_), (a + 0.3, y1, z1_)]
                k.face("Wall2", [(px, py + 0.02, pz + 0.01) for px, py, pz in q])
                k.face("Wall2", [(px, py - 0.02, pz - 0.01) for px, py, pz in q][::-1])
        k.face("Trim", [(x + 1.7, -Y + 0.35, Z), (x + 1.7, -Y + 0.45, 1.6), (x + 1.7, -Y + 1.1, Z)][::-1])
    for s in (-1, 1):
        with k.at(s * (X - 1.5), s * 5.0, Z, rz=90 * s):
            k.box("Trim", -1.2, -0.45, 0, 1.2, 0.5, 1.3, b=0.12, skip="d")
            k.quad("Neon", -0.9, 0.75, 0.1, 1.1, -0.47)
            k.tube("Trim", [(0.6, -0.45, 0.5), (0.7, -1.0, 0.1), (1.6, -1.3, 0.08), (2.2, -0.9, 0.08), (2.6, -1.4, 0.08)], 0.09, 4)
    return k


def radar_dish():
    """Tracking station: big dish on a yoke, lit feed horn."""
    k = Kit("radar_dish", Wall=dict(color="#c5c9d8", rough=0.5), Trim=dict(color="#2f3242"), Neon=dict(color="#58ffd2", emit="#2dfbc0"), LampGlow=dict(color="#ff5a52", emit="#ff2a20", power=5.0))
    with k.tint(0.6):
        k.prism("Wall", ngon(5.2, 8, 22.5), 0, 0.8, b=0.15)
    k.prism("Wall", ngon(4.0, 8, 22.5), 0.8, 4.2, cap="", top=ngon(3.2, 8, 22.5))
    k.cyl("Trim", 3.4, 4.2, 5.0, 14, b=0.2)
    k.cyl("Neon", 3.44, 4.45, 4.65, 14, caps="")
    door(k, 0, 1.2, 2.2, y=-3.55, z=0.8)
    with k.at(rz=24):
        for s in (-1, 1):
            k.prism("Wall", rect(0.8, 2.6, 0.15, s * 2.5, 0), 5.0, 9.6, top=rect(0.8, 1.3, 0.15, s * 2.5, 0))
            with k.at(s * 2.5, 0, 9.0, ry=90):
                k.lathe("Trim", [(0.7, -0.6), (0.7, 0.6)], 10, caps="td")
        with k.at(0, 0, 9.0, rx=48):
            k.box("Trim", -2.0, -0.9, -1.6, 2.0, 0.9, 0.6, b=0.2)
            R = 7.4
            prof = [(1.2, 0.5), (3.4, 1.0), (5.6, 2.1), (R, 3.6)]
            k.lathe("Wall", prof, 20)
            k.lathe("Trim", [(R, 3.6), (R + 0.12, 3.75), (R - 0.1, 3.8)], 20)
            with k.tint(0.82, 0.85, 0.95):
                k.lathe("Wall", [(R - 0.1, 3.8), (5.5, 2.3), (3.3, 1.2), (0, 0.75)], 20)
            for i in range(10):
                with k.at(rz=i * 36):
                    k.tube("Trim", [(1.4, 0, 0.3), (3.4, 0, 0.85), (5.6, 0, 1.95), (R, 0, 3.5)], 0.1, 3)
            for i in range(3):
                a = math.radians(120 * i + 90)
                k.tube("Trim", [(5.6 * math.cos(a), 5.6 * math.sin(a), 2.4), (0, 0, 7.0)], 0.1, 4)
            k.lathe("Trim", [(0.25, 6.0), (0.6, 6.4), (0.6, 7.3), (0, 7.6)], 8, caps="d")
            k.lathe("Neon", [(0.63, 6.7), (0.63, 7.0)], 8)
        k.box("Trim", -1.9, 1.0, 5.0, 1.9, 2.8, 7.0, b=0.15, skip="d")
    for a in (70, 190, 310):
        with k.at(4.3 * math.cos(math.radians(a)), 4.3 * math.sin(math.radians(a)), 0.8):
            k.lathe("LampGlow", [(0.18, 0), (0.18, 0.5), (0, 0.65)], 5)
    railing(k, [(3.25 * math.cos(math.radians(a)), 3.25 * math.sin(math.radians(a)), 5.0) for a in range(0, 360, 60)], 0.9, posts=4, closed=True, mid=False)
    return k
