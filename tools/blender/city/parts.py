"""Reusable pieces: signs, rooftop clutter, stairs, pipes, foliage. All in the kit's front-view coordinates."""
import math
import random

from mathutils import Vector

from kit import arc, ngon, rect

# ---------------------------------------------------------------- signage
# Invented glyphs in a unit square, y up: l = polyline, d = dot (x, y, r), a = arc (x, y, r, from, to).
GLYPHS = [
    [("a", .5, .58, .34, 0, 360), ("d", .5, .58, .1), ("l", .12, .02, .3, .2), ("l", .88, .02, .7, .2)],
    [("l", .15, .1, .55, .9), ("l", .45, .1, .85, .9), ("d", .14, .8, .09), ("d", .86, .2, .09)],
    [("l", .1, .92, .9, .92), ("l", .5, .92, .5, .56), ("a", .5, .3, .24, 0, 360)],
    [("a", .62, .5, .3, -140, 140), ("l", .05, .7, .35, .7), ("l", .05, .3, .35, .3), ("d", .62, .5, .08)],
    [("l", .1, .45, .5, .9, .9, .45), ("l", .25, .15, .5, .42, .75, .15)],
    [("l", .02, .5, .21, .85, .4, .5, .6, .85, .79, .5, .98, .85), ("d", .3, .15, .09), ("d", .7, .15, .09)],
    [("a", .5, .5, .43, 10, 260), ("a", .5, .5, .2, 190, 440)],
    [("l", .1, .8, .5, .48, .9, .8), ("l", .1, .42, .5, .1, .9, .42), ("d", .5, .86, .1)],
    [("a", .5, .3, .43, 0, 180), ("a", .5, .3, .2, 0, 180), ("l", .1, .08, .9, .08), ("d", .5, .92, .08)],
    [("l", .5, .95, .9, .57, .5, .2, .1, .57, .5, .95), ("d", .5, .57, .1), ("l", .2, .03, .8, .03)],
    [("l", .05, .86, .62, .86), ("l", .38, .5, .95, .5), ("l", .05, .14, .62, .14), ("d", .86, .86, .09), ("d", .14, .5, .09)],
    [("a", .5, .5, .42, 25, 155), ("a", .5, .5, .42, 205, 335), ("l", .25, .5, .75, .5)],
]


def ribbon(k, mat, pts, w, y=0.0, closed=False, depth=0.0, back=False):
    """Flat mitred stroke in the facade plane through (x, z) points. depth adds sides back toward the wall,
    back closes the rear for signs that are seen from behind."""
    P = [Vector(p) for p in pts]
    n = len(P)
    lr = []
    for i in range(n):
        a = P[i - 1] if (i or closed) else None
        c = P[(i + 1) % n] if (i < n - 1 or closed) else None
        d0 = (P[i] - a).normalized() if a is not None else None
        d1 = (c - P[i]).normalized() if c is not None else None
        d0, d1 = d0 or d1, d1 or d0
        n0, n1 = Vector((-d0.y, d0.x)), Vector((-d1.y, d1.x))
        m = n0 + n1
        m = m / max(0.5, m.dot(n0)) if m.length > 1e-4 else n0
        lr.append((P[i] + m * w / 2, P[i] - m * w / 2))
    for i in range(n if closed else n - 1):
        (l0, r0), (l1, r1) = lr[i], lr[(i + 1) % n]
        k.face(mat, [(r0.x, y, r0.y), (r1.x, y, r1.y), (l1.x, y, l1.y), (l0.x, y, l0.y)])
        if back:
            yb = y + depth
            k.face(mat, [(r1.x, yb, r1.y), (r0.x, yb, r0.y), (l0.x, yb, l0.y), (l1.x, yb, l1.y)])
        if depth:
            for a, c in ((r1, r0), (l0, l1)):
                k.face(mat, [(a.x, y, a.y), (c.x, y, c.y), (c.x, y + depth, c.y), (a.x, y + depth, a.y)])
    if depth and not closed:
        for (l, r), s in ((lr[0], 1), (lr[-1], -1)):
            p = [(r.x, y, r.y), (l.x, y, l.y), (l.x, y + depth, l.y), (r.x, y + depth, r.y)]
            k.face(mat, p if s > 0 else p[::-1])


def disc(k, mat, x, z, r, y=0.0, n=8, r0=0.0):
    """Disc (or ring, with inner radius r0) facing the viewer."""
    o = [(p[0], y, p[2]) for p in arc(r, 0, 360, n, x, z)][:-1]
    if not r0:
        k.face(mat, o)
        return
    i = [(p[0], y, p[2]) for p in arc(r0, 0, 360, n, x, z)][:-1]
    for a in range(n):
        b = (a + 1) % n
        k.face(mat, [o[a], o[b], i[b], i[a]])


def glyph(k, i, x, z, w, h=None, y=0.0, t=0.13, mat="Neon", depth=0.0, back=False):
    """Glyph i with its lower left corner at x, z. t = stroke width relative to w."""
    h = h or w
    for g in GLYPHS[i % len(GLYPHS)]:
        if g[0] == "l":
            v = [(x + g[a] * w, z + g[a + 1] * h) for a in range(1, len(g), 2)]
            ribbon(k, mat, v, t * w, y, depth=depth, back=back)
        elif g[0] == "d":
            disc(k, mat, x + g[1] * w, z + g[2] * h, g[3] * w, y, 6)
            if back:
                with k.at(x + g[1] * w, y + depth, z + g[2] * h, rz=180):
                    disc(k, mat, 0, 0, g[3] * w, 0, 6)
        else:
            v = arc(g[3], g[4], g[5], max(4, int(abs(g[5] - g[4]) / 40)), g[1], g[2])
            ribbon(k, mat, [(x + p[0] * w, z + p[2] * h) for p in v], t * w, y, depth=depth, back=back)


def frame(k, mat, x0, z0, x1, z1, w=0.1, y=0.0, depth=0.0):
    ribbon(k, mat, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], w, y, True, depth)


def fascia(k, x0, z0, x1, z1, y, seed=0, count=3, board="Trim", neon="Neon", dep=0.25, border=True, icon=None):
    """Sign board with a row of glyphs. Sticks out of the wall by dep, its face at y."""
    k.box(board, x0, y, z0, x1, y + dep, z1, b=0.05, skip="b")
    h = z1 - z0
    m = h * 0.22
    s = h - 2 * m
    if border:
        frame(k, neon, x0 + 0.08, z0 + 0.08, x1 - 0.08, z1 - 0.08, 0.07, y - 0.03)
    step = s * 1.25
    x = (x0 + x1) / 2 - step * count / 2 + (step - s) / 2
    for i in range(count):
        glyph(k, seed + i * 5, x + i * step, z0 + m, s, y=y - 0.03, mat=neon)


def blade(k, x, z0, z1, out=1.5, th=0.35, gap=0.5, seed=0, neon="Neon", board="Trim", cap=True):
    """Vertical sign standing off the wall (y=0), readable from both sides."""
    y0, y1 = -gap - out, -gap
    k.box(board, x - th / 2, y0, z0, x + th / 2, y1, z1, b=0.06)
    for z in (z0 + 0.5, z1 - 0.6):
        k.box(board, x - 0.06, y1, z, x + 0.06, 0, z + 0.12, skip="bf")
    s = out * 0.62
    n = max(1, int((z1 - z0 - 0.4) / (s * 1.25)))
    st = (z1 - z0) / n
    for f in (0, 1):
        with k.at(x, (y0 + y1) / 2, 0, rz=90 if f else -90):
            y = -th / 2 - 0.03
            frame(k, neon, -out / 2 + 0.09, z0 + 0.09, out / 2 - 0.09, z1 - 0.09, 0.07, y)
            for i in range(n):
                glyph(k, seed + i * 7, -s / 2, z1 - st * (i + 0.5) - s / 2, s, y=y)


# ---------------------------------------------------------------- rooftop clutter
def ac(k, x, y, z, w=1.6, d=1.1, h=1.0, rz=0.0, mat="Trim", fan=True):
    with k.at(x, y, z, rz=rz):
        with k.tint(1.0):
            k.box(mat, -w / 2, -d / 2, 0.12, w / 2, d / 2, h, skip="d", b=0.0)
        if fan:
            with k.tint(0.45):
                k.lathe(mat, [(0.38 * min(w, d), h + 0.1), (0, h + 0.1)], 8, False)
                k.lathe(mat, [(0.42 * min(w, d), h), (0.38 * min(w, d), h + 0.1)], 8)


def wall_ac(k, x, z, y=0.0, mat="Trim"):
    """Window unit on a wall at y, with a grille."""
    k.box(mat, x - 0.45, y - 0.42, z, x + 0.45, y, z + 0.62, skip="b")
    with k.tint(0.4):
        disc(k, mat, x - 0.12, z + 0.31, 0.24, y - 0.435, 6)


def water_tank(k, x, y, z, r=1.6, h=2.8, leg=1.8, mat="Wall", metal="Trim"):
    with k.at(x, y, z):
        for a in (45, 135, 225, 315):
            c, s = math.cos(math.radians(a)) * r * 0.8, math.sin(math.radians(a)) * r * 0.8
            k.tube(metal, [(c * 1.1, s * 1.1, 0), (c, s, leg)], 0.12, 3, smooth=False)
        k.cyl(metal, r * 1.08, leg, leg + 0.15, 10, caps="td")
        k.cyl(mat, r, leg + 0.15, leg + h, 10, caps="")
        with k.tint(0.75):
            for f in (0.3, 0.7):
                k.cyl(metal, r * 1.03, leg + h * f, leg + h * f + 0.1, 10, caps="")
            k.lathe(metal, [(r * 1.12, leg + h), (0, leg + h + r * 0.75)], 10, False)


def mast(k, x, y, z, h, r=0.12, arms=2, mat="Trim", tip="LampGlow", n=4):
    with k.at(x, y, z):
        k.tube(mat, [(0, 0, 0), (0, 0, h * 0.55), (0, 0, h)], r, n, r1=r * 0.35)
        for i in range(arms):
            w = 1.3 - i * 0.35
            zz = h * (0.5 + 0.18 * i)
            with k.at(rz=i * 55):
                k.beam(mat, (-w, 0, zz), (w, 0, zz), 0.07)
        if tip:
            k.lathe(tip, [(0, h - 0.05), (0.2, h + 0.17), (0, h + 0.4)], 5, False)


def dish(k, x, y, z, r=0.8, rz=0.0, tilt=50, mat="Trim", n=9):
    with k.at(x, y, z, rz=rz):
        k.beam(mat, (0, 0, 0), (0, 0, r * 1.2), 0.1)
        with k.at(0, 0, r * 1.2, rx=tilt):
            prof = [(0, 0), (r * 0.6, r * 0.12), (r, r * 0.38)]
            k.lathe(mat, prof, n)
            for i in range(2):  # inside faces
                (r0, z0), (r1, z1) = prof[i], prof[i + 1]
                k.lathe(mat, [(r1, z1 + 0.02), (r0, z0 + 0.02)], n)
            k.beam(mat, (0, 0, 0), (0, 0, r * 0.75), 0.05)


def bulkhead(k, x, y, z, w=3.0, d=3.4, h=2.7, mat="Wall", lamp="LampGlow", rz=0.0):
    """Stair head with a door and a lamp over it."""
    with k.at(x, y, z, rz=rz):
        k.box(mat, -w / 2, -d / 2, 0, w / 2, d / 2, h, skip="d", b=0.12)
        with k.tint(0.4):
            k.quad(mat, -0.5, 0, 0.5, 2.1, -d / 2 - 0.02)
        if lamp:
            k.box(lamp, -0.3, -d / 2 - 0.16, 2.25, 0.3, -d / 2, 2.4, skip="b")


def duct(k, pts, w=0.7, mat="Trim"):
    """Square ducting along axis-aligned points."""
    k.tube(mat, pts, w * 0.7071, 4, smooth=False, caps=True)


def pipe(k, pts, r=0.12, mat="Trim", n=5):
    k.tube(mat, pts, r, n)


def railing(k, pts, h=1.05, mat="Trim", posts=2.0, mid=True, w=0.07, closed=False):
    P = [Vector(p) for p in pts]
    seg = list(zip(P, P[1:] + ([P[0]] if closed else [])))
    for a, b in seg if closed else seg[:len(P) - 1]:
        k.beam(mat, a + Vector((0, 0, h)), b + Vector((0, 0, h)), w)
        if mid:
            k.beam(mat, a + Vector((0, 0, h * 0.5)), b + Vector((0, 0, h * 0.5)), w * 0.6)
        n = max(1, round((b - a).length / posts))
        for i in range(n + (0 if closed else 1)):
            p = a.lerp(b, i / n)
            k.beam(mat, p, p + Vector((0, 0, h)), w)


def ladder(k, x, y, z0, z1, w=0.5, mat="Trim", step=1.0):
    for s in (-1, 1):
        k.beam(mat, (x + s * w / 2, y, z0), (x + s * w / 2, y, z1), 0.06)
    n = int((z1 - z0) / step)
    for i in range(1, n):
        z = z0 + (z1 - z0) * i / n
        k.quad(mat, x - w / 2, z, x + w / 2, z + 0.07, y - 0.02)


def lattice(k, a, b, w, bays, mat="Metal", bar=0.16, brace=0.1):
    """Square truss between two points: four chords and a zigzag on each side."""
    a, b = Vector(a), Vector(b)
    t = (b - a).normalized()
    u = (Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((0, 1, 0))).cross(t).normalized()
    v = t.cross(u)
    c = [(u * sx + v * sy) * w / 2 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for o in c:
        k.beam(mat, a + o, b + o, bar)
    for f in range(4):
        o0, o1 = c[f], c[(f + 1) % 4]
        for i in range(bays):
            p, q = a.lerp(b, i / bays), a.lerp(b, (i + 1) / bays)
            if i % 2:
                o0, o1 = c[(f + 1) % 4], c[f]
            else:
                o0, o1 = c[f], c[(f + 1) % 4]
            k.tube(mat, [p + o0, q + o1], brace * 0.7, 3, smooth=False)


# ---------------------------------------------------------------- street level
def awning(k, x0, x1, z, out=1.6, drop=0.7, val=0.35, y=0.0, stripes=6, mat="Wall", dark=0.35):
    """Sloped canvas with a valance. Alternate stripes are tinted."""
    for i in range(stripes):
        a, b = x0 + (x1 - x0) * i / stripes, x0 + (x1 - x0) * (i + 1) / stripes
        with k.tint(1.0 if i % 2 == 0 else dark):
            k.face(mat, [(a, y - out, z - drop), (b, y - out, z - drop), (b, y, z), (a, y, z)])
            k.face(mat, [(a, y - out, z - drop - val), (b, y - out, z - drop - val), (b, y - out, z - drop), (a, y - out, z - drop)])
    with k.tint(0.3):
        k.face(mat, [(x0, y, z - 0.03), (x1, y, z - 0.03), (x1, y - out, z - drop - 0.03), (x0, y - out, z - drop - 0.03)])
        for x, s in ((x0, 1), (x1, -1)):
            p = [(x, y, z), (x, y - out, z - drop), (x, y - out, z - drop - val), (x, y, z - drop - val)]
            k.face(mat, p if s > 0 else p[::-1])


def door(k, x, w=1.1, h=2.3, y=-0.03, z=0.0, mat="Trim", lamp="LampGlow"):
    k.box(mat, x - w / 2 - 0.14, y - 0.1, z, x + w / 2 + 0.14, y, z + h + 0.14, skip="bd")
    with k.tint(0.45):
        k.quad(mat, x - w / 2, z, x + w / 2, z + h, y - 0.12)
    if lamp:
        k.box(lamp, x - 0.3, y - 0.3, z + h + 0.3, x + 0.3, y, z + h + 0.42, skip="b")


def shutter(k, x0, z0, x1, z1, y, mat="Metal", ribs=6):
    """Roller door as shallow slats."""
    h = (z1 - z0) / ribs
    for i in range(ribs):
        z = z0 + i * h
        k.face(mat, [(x0, y - 0.12, z), (x1, y - 0.12, z), (x1, y, z + h), (x0, y, z + h)])
        with k.tint(0.5):
            k.face(mat, [(x0, y, z + h), (x1, y, z + h), (x1, y - 0.12, z + h), (x0, y - 0.12, z + h)])


def fire_escape(k, x, z0, floors, fh=3.0, w=4.6, d=1.3, mat="Trim", y=0.0):
    """Zigzag of landings and flights on a wall at y."""
    x0, x1 = x - w / 2, x + w / 2

    def bar(a, b, r=0.045):
        k.tube(mat, [a, b], r, 3, smooth=False)
    for i in range(floors):
        z = z0 + i * fh
        k.box(mat, x0, y - d, z - 0.1, x1, y, z, skip="b")
        for zz in (0.5, 1.0):
            bar((x0, y - d, z + zz), (x1, y - d, z + zz))
        for xx in (x0, x1):
            bar((xx, y - d, z + 1.0), (xx, y, z + 1.0))
        for xx in (x0, x, x1):
            bar((xx, y - d, z), (xx, y - d, z + 1.0))
        if i < floors - 1:
            s = 1 if i % 2 else -1
            a, b = x + s * (w / 2 - 0.5), x - s * (w / 2 - 0.9)
            for yy in (y - d + 0.12, y - d + 0.75):
                bar((a, yy, z), (b, yy, z + fh), 0.07)
            for j in range(1, 5):
                f = j / 5
                xx, zz = a + (b - a) * f, z + fh * f
                k.floor(mat, xx - 0.14, y - d + 0.12, xx + 0.14, y - d + 0.75, zz)
    for xx in (x0 + 0.5, x0 + 1.0):
        bar((xx, y - d + 0.3, z0), (xx, y - d + 0.3, z0 - 2.4), 0.05)


def balcony(k, x, z, w=2.6, d=1.2, y=0.0, slab="Wall", rail="Trim", solid=False):
    k.box(slab, x - w / 2, y - d, z - 0.18, x + w / 2, y, z, skip="b")
    if solid:
        with k.tint(0.8):
            k.box(slab, x - w / 2, y - d, z, x + w / 2, y - d + 0.1, z + 0.95, skip="d")
            for s in (-1, 1):
                xx = x + s * (w / 2 - 0.05)
                k.box(slab, xx - 0.05, y - d + 0.1, z, xx + 0.05, y, z + 0.95, skip="dbf")
    else:
        for zz in (0.45, 0.95):
            k.tube(rail, [(x - w / 2 + 0.05, y, z + zz), (x - w / 2 + 0.05, y - d + 0.05, z + zz), (x + w / 2 - 0.05, y - d + 0.05, z + zz), (x + w / 2 - 0.05, y, z + zz)], 0.045, 4, smooth=False)
        for i in range(5):
            xx = x - w / 2 + 0.05 + (w - 0.1) * i / 4
            k.quad(rail, xx - 0.03, z, xx + 0.03, z + 0.95, y - d + 0.03)


def lantern(k, x, y, z, r=0.22, mat="LampGlow", cap="Trim", cord=0.4):
    with k.at(x, y, z):
        k.lathe(mat, [(r * 0.55, -r), (r, -r * 0.35), (r, r * 0.35), (r * 0.55, r)], 6, caps="td")
        if cord:
            k.beam(cap, (0, 0, r), (0, 0, r + cord), 0.04)


def tire(k, x, y, z, r=0.34, w=0.24, rx=0.0, rz=0.0, mat="Trim", n=9):
    with k.at(x, y, z, rz=rz, rx=rx):
        with k.tint(0.45):
            k.lathe(mat, [(r * 0.55, 0), (r * 0.9, 0), (r, w * 0.25), (r, w * 0.75), (r * 0.9, w), (r * 0.55, w)], n, crease=60)


def barrel(k, x, y, z=0.0, r=0.3, h=0.9, mat="Metal", n=8):
    with k.at(x, y, z):
        k.lathe(mat, [(r, 0), (r, h * 0.32), (r * 1.08, h * 0.35), (r, h * 0.38), (r, h)], n, caps="t")


# ---------------------------------------------------------------- organic shapes
def ico(sub=1):
    t = (1 + 5 ** 0.5) / 2
    V = [Vector(v).normalized() for v in ((-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1))]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        mid, G = {}, []

        def m(a, b):
            e = (min(a, b), max(a, b))
            if e not in mid:
                V.append(((V[a] + V[b]) / 2).normalized())
                mid[e] = len(V) - 1
            return mid[e]
        for a, b, c in F:
            x, y, z = m(a, b), m(b, c), m(c, a)
            G += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        F = G
    return V, F


def blob(k, mat, c, r, rng, sub=1, jitter=0.14, squash=0.8, soft=0.6, floor=None):
    """Lumpy ball. soft blends facet normals toward the sphere (1 = smooth)."""
    V, F = ico(sub)
    c = Vector(c)
    P = []
    for v in V:
        q = v * r * (1 + rng.uniform(-jitter, jitter))
        q = Vector((q.x, q.y, q.z * squash)) + c
        if floor is not None and q.z < floor:
            q.z = floor
        P.append(q)
    for f in F:
        p = [P[i] for i in f]
        n = (p[1] - p[0]).cross(p[2] - p[0])
        if n.length < 1e-6 or (floor is not None and all(q.z <= floor for q in p)):
            continue
        n.normalize()
        # light from above: tint the undersides darker, the crown lighter
        g = sum(V[i].z for i in f) / 3
        with k.tint(0.72 + 0.28 * max(-1, min(1, g + 0.35))):
            k.face(mat, p, [n * (1 - soft) + V[i] * soft for i in f])


def crag(k, x, y, w, d, h, rng, n=8, layers=3, mat="Rock", lean=0.15):
    """Faceted boulder: stacked irregular rings, flat shaded, flat on the ground."""
    ox, oy = rng.uniform(-lean, lean) * w, rng.uniform(-lean, lean) * d
    prof = [(1.0, 0.0)] + [(1.06 - 0.62 * (i / layers) ** 1.6, i / layers * 0.88) for i in range(1, layers + 1)]
    rings = []
    ph = [rng.uniform(-0.25, 0.25) for _ in range(n)]
    rad = [rng.uniform(0.82, 1.18) for _ in range(n)]
    for li, (r, z) in enumerate(prof):
        ring = []
        for i in range(n):
            a = 2 * math.pi * (i + ph[i] + (0.5 if li % 2 else 0) * 0.4) / n
            rr = r * rad[i] * rng.uniform(0.92, 1.08)
            zz = z * h + (rng.uniform(-0.09, 0.09) * h if li else 0)
            ring.append(Vector((x + ox * z + rr * w / 2 * math.cos(a), y + oy * z + rr * d / 2 * math.sin(a), max(0, zz))))
        rings.append(ring)
    top = Vector((x + ox, y + oy, h))
    for li in range(len(rings) - 1):
        A, B = rings[li], rings[li + 1]
        for i in range(n):
            j = (i + 1) % n
            for t in ((A[i], A[j], B[j]), (A[i], B[j], B[i])):
                with k.tint(rng.uniform(0.82, 1.0)):
                    k.face(mat, t)
    for i in range(n):
        with k.tint(rng.uniform(0.9, 1.0)):
            k.face(mat, (rings[-1][i], rings[-1][(i + 1) % n], top))
