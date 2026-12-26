"""Skyline: tower_a deco ziggurat, tower_b corporate twin slab, tower_c round balcony stack."""
import math
import random

from kit import Kit, offset, ngon, rect
from parts import *

SHOP = dict(color="#ffffff", rough=0.15, emit="#ffffff", power=1.5, tex="shops")


def tower_a():
    k = Kit("tower_a", Wall=dict(color="#7d6c8c"), Glass=SHOP, Neon=dict(color="#ff4fa3", emit="#ff2f92"))
    k.grime_top = 40
    # podium: lit lobbies between buttresses
    pod = rect(31, 31, 2.6)
    k.walls(pod, 6.6, 1, fh=3.4, ins=0.7, post=1.6, pier=0.7, pier_d=0.7, sp=0.5, sp_d=0.5, seed=1)
    k.prism("Wall", offset(pod, 0.35), 0, 0.7, cap="", b=0.1)
    for i in range(4):
        with k.side(i, 31, 31):
            k.quad("Trim", -12.9, 0.7, 12.9, 6.6, 0.75)
            for x in (-12.0, -8.0, 8.0, 12.0) if i == 0 else (-12.0, -6.0, 0.0, 6.0, 12.0):
                k.box("Wall", x - 0.75, -0.25, 0, x + 0.75, 0.8, 6.6, b=0.18 if i == 0 else 0, skip="btd")
            if i == 0:
                k.shop(-7.2, 0.3, 0.0, 5.6, 0.7, "lobby")
                k.shop(0.0, 0.3, 7.2, 5.6, 0.7, "lobby")
                # stepped portal
                for s in range(3):
                    o = 0.55 * (2 - s)
                    e = 0.5 * s
                    ribbon(k, "Wall" if s != 1 else "Neon", [(-7.0 + e, 0), (-7.0 + e, 6.4 - e), (-4.5 + e * 0.5, 8.6 - e), (4.5 - e * 0.5, 8.6 - e), (7.0 - e, 6.4 - e), (7.0 - e, 0)], 0.5 if s != 1 else 0.16, -0.35 - o, depth=0.6 + o)
            else:
                for x, t in ((-9.0, "fashion"), (-3.0, "florist"), (3.0, "cafe"), (9.0, "records")):
                    k.shop(x - 2.25, 0.7, x + 2.25, 5.2, 0.7, t)
    for i, p in enumerate(pod):  # chamfer corners of the ground floor
        if i % 2:
            q = pod[(i + 1) % 8]
            k.face("Wall", [(*p, 0), (*q, 0), (*q, 6.6), (*p, 6.6)])
    k.cap(pod, 10.0, 11.4, out=0.4, t=0.5, b=0.25, roof_z=10.8)

    def tier(w, c, z, fl, bay_post, zc):
        p = rect(w, w, c)
        t = k.walls(p, z, fl, ins=0.75, post=bay_post, pier=0.55, pier_d=1.0, sp=0.95, sp_d=0.3, sp_skip="td", seed=int(z), soft=5.0)
        # chamfer faces carry a deep central fin that runs past the parapet
        for i in range(1, 8, 2):
            a, b = p[i], p[(i + 1) % 8]
            with k.edge(a, b):
                k.box("Wall", -0.55, -0.6, z, 0.55, 0, t + zc + 1.8, b=0.2, skip="d")
        k.cap(p, t, t + zc, out=0.3, t=0.4, b=0.2)
        for s in range(4):
            with k.side(s, w, w):
                for x in (-w * 0.17, w * 0.17):
                    k.box("Wall", x - 0.5, -0.7, t - 3.2, x + 0.5, 0.1, t + zc + 0.9, skip="db")
        return t + zc
    z = tier(26.5, 3.2, 10.8, 13, 1.4, 1.6)
    z2 = tier(20.0, 2.6, z - 1.0, 11, 1.3, 1.5)
    # crown: glowing lantern between fins, spire
    p = rect(13.5, 13.5, 2.2)
    z3 = k.walls(p, z2 - 1.0, 4, fh=3.4, ins=0.6, post=1.0, pier=0.5, pier_d=0.9, sp=0.5, sp_d=0.2, seed=9, soft=4)
    k.cap(p, z3, z3 + 1.2, out=0.5, b=0.25)
    q = rect(9.0, 9.0, 1.6)
    k.prism("Neon", q, z3 + 0.4, z3 + 4.4, cap="")
    for i in range(4):
        with k.side(i, 9, 9):
            for x in (-2.9, -1.0, 1.0, 2.9):
                k.box("Wall", x - 0.3, -0.5, z3 + 0.3, x + 0.3, 0.1, z3 + 5.2, skip="bd")
    k.prism("Wall", offset(q, 0.7), z3 + 4.4, z3 + 5.6, b=0.3, cap="t")
    k.prism("Wall", rect(6, 6, 1.2), z3 + 5.6, z3 + 8.6, top=rect(3.0, 3.0, 0.6), b=0.0)
    k.prism("Trim", rect(1.6, 1.6, 0.4), z3 + 8.6, z3 + 19, top=rect(0.3, 0.3, 0.1))
    for zz, r in ((z3 + 9.6, 1.5), (z3 + 11.6, 1.05)):
        k.cyl("Neon", r, zz, zz + 0.3, 8, caps="td")
    # neon up the front fins and round the setbacks
    for zz, w, c in ((z - 1.6, 27.1, 3.2), (z2 - 1.5, 20.6, 2.6)):
        pts = rect(w + 0.25, w + 0.25, c)
        k.prism("Neon", pts, zz + 0.05, zz + 0.55, cap="")
    ac(k, 11.2, 4, z - 1.5, 2.2, 1.6, 1.5, rz=90)
    ac(k, -11.2, -4, z - 1.5, 2.2, 1.6, 1.5, rz=90)
    return k


def tower_b():
    k = Kit("tower_b", Wall=dict(color="#8f97ad", rough=0.45), Trim=dict(color="#2b2f3d"), Glass=SHOP, Neon=dict(color="#4fdcff", emit="#22ccff"))
    k.grime_top = 50
    # plinth and glass lobby on columns
    base = rect(34, 26, 1.2)
    k.prism("Wall", base, 0, 0.6, b=0.15)
    lob = rect(29, 20, 0)
    for i in range(4):
        w, d = 29, 20
        with k.side(i, w, d):
            L = w if i % 2 == 0 else d
            n = 4 if i % 2 == 0 else 3
            for j in range(n):
                a, b = -L / 2 + L * j / n, -L / 2 + L * (j + 1) / n
                k.shop(a, 0.6, b, 7.4, 0, "lobby")
                k.box("Trim", a - 0.12, -0.25, 0.6, a + 0.12, 0, 7.4, skip="btd")
    for x in (-15, -7.5, 7.5, 15):
        for y in (-11, 11):
            with k.at(x, y, 0):
                k.cyl("Wall", 0.6, 0.5, 7.4, 8, caps="")
    k.prism("Wall", rect(33, 25, 1.0), 7.4, 9.0, b=0.25, cap="td")
    k.prism("Neon", rect(33.2, 25.2, 1.0), 7.85, 8.3, cap="")
    # canopy
    k.box("Wall", -5, -17.5, 5.2, 5, -9.9, 5.6, b=0.12, skip="b")
    k.box("Neon", -4.8, -17.62, 5.32, 4.8, -17.45, 5.48, skip="b")
    for x in (-4.4, 4.4):
        k.beam("Trim", (x, -17, 0), (x, -17, 5.2), 0.25)

    def slab(x, y, w, d, z0, fls, seed):
        z = z0
        p = rect(w, d, 0.9, x, y)
        for n, fl in enumerate(fls):
            z = k.walls(p, z, fl, ins=0.3, post=0.7, pier=0.16, pier_d=0.75, sp=0.28, sp_d=0.18, sp_skip="td", seed=seed + n, soft=2)
            # mechanical floor
            q = offset(p, -0.5)
            k.prism("Trim", q, z, z + 1.6, cap="")
            k.ring("Trim", q, p, z)
            k.ring("Trim", q, p, z + 1.6, down=True)
            z += 1.6
        return z, p
    za, pa = slab(-6.2, 0, 14, 23, 9.0, (13, 14, 11), 2)
    zb, pb = slab(8.0, 2.0, 12, 17, 9.0, (13, 14), 6)
    # raked crown on the tall slab
    lo, hi = za + 1.0, za + 11
    f = [(-13.2, -11.5), (0.8, -11.5), (0.8, 11.5), (-13.2, 11.5)]
    zc = [lo, lo, hi, hi]
    P = [(*f[i], zc[i]) for i in range(4)]
    B = [(*f[i], za) for i in range(4)]
    for i in range(4):
        j = (i + 1) % 4
        k.face("Wall", [B[i], B[j], P[j], P[i]])
    k.face("Trim", P)
    for i in range(6):  # solar louvres on the slope
        t0, t1 = 0.08 + i * 0.15, 0.17 + i * 0.15
        a = [(-12, -11.5 + 23 * t0, lo + 10 * t0 + 0.5), (-0.4, -11.5 + 23 * t0, lo + 10 * t0 + 0.5), (-0.4, -11.5 + 23 * t1, lo + 10 * t1 + 0.25), (-12, -11.5 + 23 * t1, lo + 10 * t1 + 0.25)]
        k.face("Wall", a)
        k.face("Wall", [a[1], a[0], (-12, a[0][1], a[0][2] - 0.6), (-0.4, a[0][1], a[0][2] - 0.6)])
    for x in (-13.25, 0.85):
        k.tube("Neon", [(x, -11.6, za - 40), (x, -11.6, lo), (x, 11.5, hi + 0.1)], 0.28, 4)
    k.tube("Neon", [(-13.25, 11.5, hi + 0.1), (0.85, 11.5, hi + 0.1)], 0.28, 4)
    mast(k, -11.5, 9.5, hi - 1, 16, 0.22, 3, tip="Neon")
    # low slab: roof terrace and plant
    k.cap(pb, zb, zb + 1.3, out=0.15, b=0.2)
    k.box("Trim", 4, 0, zb, 9, 8, zb + 3.4, b=0.2, skip="d")
    ac(k, 11.3, -2.5, zb + 0.1, 2.6, 2.0, 1.8)
    ac(k, 11.3, 1.2, zb + 0.1, 2.6, 2.0, 1.8)
    dish(k, 5, -4, zb, 1.5, rz=200)
    # recessed core with a light seam, and two bridges tying the slabs
    k.box("Trim", 0.0, -5.5, 9, 2.6, 9, zb + 4, skip="d")
    k.box("Neon", 1.1, -5.72, 9, 1.7, -5.45, zb + 3.6, skip="bd")
    for z in (34.0, 62.0):
        k.box("Wall", 0.4, -8.6, z, 2.6, -5.4, z + 3.4, b=0.0, skip="b")
        k.quad("Neon", 0.6, z + 0.3, 2.4, z + 0.42, -8.65)
    return k


def tower_c():
    k = Kit("tower_c", Wall=dict(color="#8a6f7a"), Trim=dict(color="#2c2a38"), Glass=SHOP, Neon=dict(color="#ffb43d", emit="#ff9a1f"))
    k.grime_top = 35
    N, R = 12, 11.0
    # base drum
    b = ngon(13.5, N, 15)
    k.prism("Wall", b, 0, 0.8, cap="t", b=0.1)
    g = ngon(11.8, N, 15)
    tiles = ["noodle", "arcade", "shelves", "bar", "laundry", "records"]
    for i in range(N):
        with k.edge(g[i], g[(i + 1) % N]):
            k.shop(-2.9, 0.8, 2.9, 4.6, 0, tiles[i % 6])
            k.box("Wall", 2.75, -0.7, 0.8, 3.4, 0.2, 4.6, skip="btd")
            with k.tint(1.0 if i % 2 else 0.55):
                k.face("Wall", [(-3.05, -2.4, 4.3), (3.05, -2.4, 4.3), (3.05, 0, 5.0), (-3.05, 0, 5.0)])
                k.quad("Wall", -3.05, 3.9, 3.05, 4.3, -2.4)
    k.prism("Wall", ngon(13.4, N, 15), 4.6, 6.2, cap="t", b=0.3)
    body = ngon(R, N, 15)
    z = 6.2
    rng = random.Random(4)

    def ringslab(z, r, h, mat="Wall", neon=False):
        o = ngon(r, N, 15)
        k.prism(mat, o, z - h, z, cap="")
        k.ring(mat, offset(o, -(r - R) * 0.97), o, z)
        k.ring(mat, offset(o, -(r - R) * 0.97), o, z - h, down=True)
        if neon:
            k.prism("Neon", ngon(r + 0.06, N, 15), z - h * 0.85, z - h * 0.1, cap="")
    # one tall glass drum: the slabs hide the floor lines, ribs sit on the corners
    fl = 20
    for i in range(N):
        a, c = body[i], body[(i + 1) % N]
        with k.edge(a, c):
            h = math.dist(a, c) / 2
            k.quad("Windows", -h, z, h, z + fl * 3, 0, (i * 5, 0, i * 5 + 2, fl))
            k.box("Wall", h - 0.3, -0.45, z, h + 0.3, 0.1, z + fl * 3, skip="btd")
    for s in range(fl // 2):
        zz = z + 6 * (s + 1)
        ringslab(zz, R + (2.1 if s % 3 != 2 else 1.3), 0.5, neon=(s % 3 == 2))
        if s % 3 != 2:  # solid balustrades on some bays, painted differently
            o = ngon(R + 2.1, N, 15)
            for i in range(N):
                if rng.random() < 0.5:
                    with k.edge(o[i], o[(i + 1) % N]), k.tint(rng.choice([0.5, 0.7, 0.9])):
                        k.box("Wall", -2.6, 0, zz, 2.6, 0.18, zz + 1.05, skip="dlr")
    z += fl * 3
    # flared head
    k.lathe("Wall", [(R, z), (R + 4.6, z + 4.2)], N, False)
    zt = z + 4.2
    head = ngon(R + 4.6, N, 15)
    k.prism("Neon", ngon(R + 4.7, N, 15), zt - 0.1, zt + 0.5, cap="")
    t = k.walls(head, zt + 0.35, 1, fh=3.6, ins=0.4, post=0.4, pier=0.25, pier_d=0.4, sp=0, seed=8, soft=1)
    k.cap(head, t, t + 1.0, out=0.6, b=0.3)
    k.cyl("Wall", 6, t, t + 3.2, N, caps="t", b=0.4, smooth=False)
    k.cyl("Neon", 6.1, t + 2.0, t + 2.3, N, caps="")
    mast(k, 0, 0, t + 3, 13, 0.3, 3, tip="Neon")
    for a in (40, 160, 280):
        with k.at(rz=a):
            ac(k, 9.8, 0, t + 0.1, 2.0, 1.6, 1.4, rz=90)
    dish(k, -4, -4.5, t + 0.1, 1.6, rz=150)
    # glass lift shaft up the front
    with k.at(rz=0):
        x0, y0 = -1.7, -R - 2.6
        k.box("Trim", x0, y0, 0, 1.7, -R + 1, zt + 1.5, b=0.25, skip="bd")
        k.quad("Neon", -1.0, 7, -0.55, zt - 1, y0 - 0.04)
        k.quad("Neon", 0.55, 7, 1.0, zt - 1, y0 - 0.04)
        door(k, 0, 1.8, 3.0, y=y0, lamp=None)
    return k
