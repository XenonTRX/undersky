"""Undertow Hulk, 26 m. A salvage barge that learned to bite: digger jaw for a bow, bridge tower off to port, heavy turret to starboard,
one engine from a freighter and two from anything, and a raw boulder of lift rock chained on the back."""
from shipkit import *
from dart import patch

RND = random.Random(9)


def build():
    m = Model("hulk", 26.0, {"Paint": "8a5a42", "Paint2": "a6e62e", "Glow": "ff8a2a", "Metal": "857d75", "Trim": "2a2625"})
    body = m.part("Body")

    def sec(y, l, r, zt, zb):   # lopsided slab: l and r are the half widths
        return [Vector(v) for v in ((r * 0.75, y, zt), (r, y, zt - 0.6), (r, y, zb + 0.9), (r * 0.7, y, zb), (-l * 0.7, y, zb), (-l, y, zb + 0.9), (-l, y, zt - 0.6), (-l * 0.75, y, zt))]
    h = loft([sec(8.2, 2.3, 2.3, 1.2, -1.6), sec(5.5, 2.9, 2.8, 1.7, -2.0), sec(1.0, 3.2, 2.9, 1.8, -2.2), sec(-4.0, 3.2, 2.6, 1.7, -2.2), sec(-8.2, 2.9, 2.4, 1.4, -1.9), sec(-9.2, 2.5, 2.0, 1.0, -1.5)],
             lambda s, k: "Paint" if k not in (3,) else "Trim", capmat="Trim")
    h.bevel(0.08, 1, 24)
    for s in range(4):
        for k in ((0, 1), (5, 6), (7,)):
            if RND.random() < 0.85:
                h.panel(lambda a, b, f: a == s and b in k, 0.07, -0.05)
    body.add(h)

    # jaw: a bucket below, a ram plate above, a furnace between
    def jaw(y, w, zt, zb):
        return [Vector(v) for v in ((w, y, zt), (w, y, zb + 0.4), (w * 0.8, y, zb), (-w * 0.8, y, zb), (-w, y, zb + 0.4), (-w, y, zt))]
    lo = loft([jaw(7.6, 2.5, -0.5, -2.1), jaw(9.6, 2.7, -0.75, -2.9), jaw(11.6, 2.8, -1.5, -3.0), jaw(12.3, 2.7, -2.1, -2.7)], lambda s, k: "Paint2" if s == 2 else "Paint", capmat=("Trim", "Metal"))
    lo.bevel(0.06, 1, 24)
    lo.panel(lambda s, k, f: s == 1 and k in (0, 4, 2), 0.08, -0.04)
    lo.panel(lambda s, k, f: s in (0, 1) and k == 5, 0.14, -0.4, "Trim", mat="Rubber")
    for y in (9.3, 10.1, 10.9):
        body.add(box((4.4, 0.16, 0.5), (0, y, -1.35 - (y - 9.3) * 0.36), "Metal", 0.03))
    body.add(lo)
    for i in range(6):
        x = -2.35 + i * 0.94
        l = 1.0 if i != 3 else 0.55
        body.add(box((0.5, l, 0.34), (x, 12.2 + l / 2 - 0.2, -2.3), "Metal", 0.04, front=(0.35, 0.2), shift=(0, 0.28)))
    up = loft([jaw(7.8, 2.4, 1.3, 0.1), jaw(9.8, 2.2, 1.35, 0.25), jaw(11.3, 1.7, 1.05, 0.45), jaw(11.8, 1.3, 0.8, 0.55)], lambda s, k: "Paint2" if s >= 1 and k == 5 else "Paint", capmat="Metal")
    up.bevel(0.06, 1, 24)
    up.panel(lambda s, k, f: s in (0, 1) and k in (0, 4), 0.07, -0.04)
    body.add(up)
    for i, x in enumerate((-1.5, -0.75, 0.2, 0.95, 1.6)):
        body.add(claw([(x, 11.0 - abs(x) * 0.3, 0.6), (x, 11.5 - abs(x) * 0.3, 0.2), (x * 0.98, 11.7 - abs(x) * 0.3, -0.55 + 0.1 * (i % 2))], 0.2, "Metal", 0.8))
    body.add(box((3.6, 0.5, 1.4), (0, 8.3, -0.3), "Glow", 0))
    for x in (-1.2, -0.4, 0.4, 1.2):
        body.add(box((0.16, 0.4, 1.6), (x, 8.62, -0.25), "Trim", 0.02))
    for sx in (-1, 1):    # rams that work the jaw
        body.add([tube([(sx * 2.75, 5.8, 0.3), (sx * 2.9, 8.4, -0.35)], 0.22, 8, "Trim"), tube([(sx * 2.9, 8.2, -0.3), (sx * 2.85, 10.3, -1.2)], 0.13, 8, "Metal")])

    # bridge tower, to port
    BX = -1.55
    body.add(box((2.4, 4.6, 1.5), (BX, 1.2, 2.35), "Paint", 0.1, front=(0.9, 0.8), top=(0.92, 0.92)))
    b2 = box((2.7, 3.0, 1.2), (BX - 0.1, 1.5, 3.65), "Trim", 0.08, front=(1, 1), top=(0.9, 0.86))
    body.add(b2)
    for x in (-0.85, -0.28, 0.28, 0.85):
        body.add(slab(0.46, 0.5, 0.05, "Windows", 0.05, 0.05).rot("X", -96).move(BX - 0.1 + x, 2.97, 3.72))
    for y in (0.7, 1.4, 2.1):
        body.add(slab(0.5, 0.46, 0.05, "Windows", 0.05, 0.05).rot("Y", 90).rot("X", 0).move(BX + 1.2, y, 3.72))
        body.add(slab(0.5, 0.46, 0.05, "Windows", 0.05, 0.05).rot("Y", -90).move(BX - 1.4, y, 3.72))
    body.add(box((3.1, 3.4, 0.22), (BX - 0.1, 1.45, 4.32), "Paint2", 0.05).rot("X", -3, (BX, 1.5, 4.3)))
    body.add([p.move(BX - 0.7, 0.4, 4.4) for p in antenna(2.6, 0.15, 0.06)] + [p.move(BX + 0.6, 0.2, 4.4) for p in antenna(1.5, 0.4, 0.05)])
    body.add(tube([(BX - 1.5, 0.2, 5.7), (BX - 0.7, 0.24, 5.74), (BX + 0.2, 0.2, 5.8)], 0.04, 5))
    body.add(lathe([(0.7, 0), (0.62, 0.12), (0.1, 0.28)], 10, "Metal", (BX + 0.7, 2.2, 4.4), axis="Z").rot("X", 28, (BX + 0.7, 2.2, 4.4)))
    m.empty("cockpit", (BX, 2.6, 3.7))

    # turret, to starboard
    TX, TY, TZ = 3.5, 2.2, 0.9
    body.add(box((2.0, 3.8, 1.7), (3.3, 1.9, -0.5), "Paint", 0.12, front=(0.7, 0.6), back=(0.7, 0.6)))
    body.add(lathe([(1.15, -0.8), (1.25, -0.2), (1.15, 0.0)], 14, "Trim", (TX, TY, TZ - 0.3), axis="Z"))
    tr = box((1.9, 2.4, 1.0), (TX, TY + 0.1, TZ + 0.2), "Paint", 0.12, front=(0.7, 0.55), top=(0.7, 0.7))
    body.add(tr)
    body.add(patch(tr.surface((TX, TY, 6), (0, 0, -1)), 0.8, 1.0, "Paint2", 0.07))
    body.add([p.move(TX, 6.6, TZ + 0.15) for p in gun(4.6, 0.19, 2, 1.0, "Trim", 0.62)])
    m.empty("gun_0", (TX - 0.31, 6.6, TZ + 0.15))
    m.empty("gun_1", (TX + 0.31, 6.6, TZ + 0.15))
    for i, (x, z) in enumerate(((-3.3, -1.2), (2.6, -2.35))):
        body.add([p.move(x, 7.2, z) for p in gun(3.4, 0.14, 2, 0.75, "Trim", 0.34)])
        m.empty("gun_%d" % (i + 2), (x, 7.2, z))
    body.add(box((0.8, 1.6, 0.7), (-3.05, 4.6, -1.1), "Trim", 0.06))
    body.add(box((0.8, 1.6, 0.7), (2.3, 4.6, -2.05), "Trim", 0.06))

    # missile crates, chained to port
    body.add([p.move(-3.75, 0.8, 0.55) for p in rack(6, 1.3, 1.0, 3.0, "Metal")])
    body.add(box((0.8, 1.6, 0.4), (-3.3, -0.8, 0.0), "Trim", 0.05))
    m.empty("missile_0", (-3.75, 0.9, 0.55))
    body.add([p.move(-3.7, -3.3, 0.35) for p in rack(4, 1.1, 0.9, 2.4, "Paint")])
    body.add(box((0.8, 1.4, 0.4), (-3.2, -4.4, -0.1), "Trim", 0.05))
    m.empty("missile_1", (-3.7, -3.2, 0.35))

    # engines: one enormous, two mismatched
    AX, AZ = -1.75, -0.7
    c = lambda y, r: circle((AX, y, AZ), r, 18)
    e = loft([c(-3.5, 1.4), c(-5.0, 1.95), c(-8.4, 2.05), c(-8.6, 1.85), c(-9.4, 1.85), c(-9.6, 2.0), c(-10.6, 1.8), c(-10.7, 1.2)], lambda s, k: ["Paint", "Paint", "Trim", "Metal", "Trim", "Paint", "Trim"][s], capmat="Trim")
    e.panel(lambda s, k, f: s == 1 and k % 6 < 4, 0.07, -0.05)
    e.bevel(0.05, 1, 40)
    body.add(e)
    body.add(nozzle(1.85, 2.6, 18).move(AX, -12.6, AZ))
    m.empty("engine_0", (AX, -12.6, AZ))
    body.add(patch(e.surface((AX - 6, -6.8, AZ + 0.2), (1, 0, 0)), 1.5, 1.7, "Paint2", 0.08))
    for i, (x, z, r, n) in enumerate(((1.75, 0.45, 0.95, 8), (2.0, -1.45, 0.75, 12))):
        body.add(lathe([(r * 0.8, -7.5), (r * 1.1, -8.4), (r * 1.12, -10.2), (r, -10.8)], n, lambda s, k: "Paint2" if s == 0 and i else "Metal", (x, 0, z)))
        body.add(nozzle(r, 1.4, n).move(x, -12.0 + i * 0.5, z))
        m.empty("engine_%d" % (i + 1), (x, -12.0 + i * 0.5, z))
    for i in range(4):   # smoke stacks
        x, y = 2.35 - 0.1 * i, -1.2 - i * 0.95
        body.add(tube([(x - 0.5, y, 1.3), (x, y - 0.05, 1.9), (x + 0.1, y - 0.35, 3.1 + 0.35 * (i % 2)), (x + 0.15, y - 0.8, 3.6 + 0.35 * (i % 2))], [0.26, 0.24, 0.22, 0.27], 9, "Metal"))
        body.add(lathe([(0.17, 0), (0.17, 0.06)], 9, "Glow", (x + 0.15, y - 0.8, 3.6 + 0.35 * (i % 2)), axis="Y").move(0, -0.09, 0.02))

    # the boulder, chained down under a crane
    SX, SY, SZ = -0.5, -6.0, 3.0
    m.part("shard", (SX, SY, SZ)).add([p.rot("Z", -12).rot("X", 6).move(SX, SY, SZ) for p in shard(5.6, 1.3, 41, 7, 5)])
    body.add(box((3.6, 5.6, 0.5), (SX, SY, 1.6), "Trim", 0.08))
    for i, y in enumerate((-4.2, -6.0, -7.8)):
        r = 1.75 - 0.12 * i
        body.add(tube([(SX - r, y, 1.6), (SX - r * 1.02, y, 3.2), (SX - r * 0.55, y + 0.1, 4.55), (SX + r * 0.5, y - 0.1, 4.6), (SX + r, y, 3.3), (SX + r, y, 1.6)], 0.12, 6, "Paint2" if i == 1 else "Metal"))
    body.add(tube([(SX - 1.75, -3.6, 2.6), (SX - 1.6, -8.2, 2.7)], 0.09, 6, "Trim"))
    body.add(tube([(SX + 1.75, -3.6, 2.9), (SX + 1.55, -8.2, 2.7)], 0.09, 6, "Trim"))
    body.add([box((0.5, 0.6, 3.2), (1.55, -7.7, 2.9), "Paint", 0.07), box((0.4, 4.6, 0.45), (1.4, -6.0, 4.6), "Paint", 0.07, front=(0.7, 0.5)).rot("Z", 17, (1.55, -7.7, 4.9)).rot("X", 7, (1.55, -7.7, 4.9)),
              tube([(1.55, -7.7, 3.4), (1.0, -5.9, 4.95)], 0.09, 6)])

    # hull plates, all different
    for i in range(16):
        s = RND.choice((-1, 1))
        y = RND.uniform(-7.4, 5.0)
        if s > 0 and -0.4 < y < 4.4:
            y -= 5.2
        try:
            f = h.surface((s * 9, y, RND.uniform(-1.0, 0.6)), (-s, 0, 0))
        except ValueError:
            continue
        body.add(patch(f @ Matrix.Rotation(RND.uniform(-0.2, 0.2), 4, "Z"), RND.uniform(1.0, 1.7), RND.uniform(1.0, 2.2), RND.choice(("Metal", "Paint", "Trim", "Paint", "Paint2")), 0.07 + 0.012 * i))
    # fins: a stolen one and half of another
    f = [((-3.0, -4.6, -0.9), (-3.0, -8.6, -0.9), 0.5), ((-5.6, -6.6, -1.7), (-5.6, -9.2, -1.7), 0.32), ((-6.8, -8.4, -2.1), (-6.8, -10.0, -2.1), 0.12)]
    body.add([wing(f, lambda s, k: "Paint2" if s and k in (1, 5, 0, 6, 7) else ("Trim" if k == 3 else "Paint"), flaps=(0,)), edge_glow(f, r=0.07)])
    # someone else's container, clamped to the flank
    hx = min(h.surface((9, y, -0.1), (-1, 0, 0)).translation.x for y in (-7.4, -6.2, -5.0))
    cx = hx + 0.8
    body.add(box((1.9, 3.0, 0.22), (hx + 0.55, -6.2, -0.9), "Trim", 0.04))
    for y in (-7.1, -5.3):
        body.add([box((1.7, 0.3, 0.2), (hx + 0.55, y, 0.66), "Paint2", 0.04), box((0.2, 0.3, 1.76), (cx + 0.66, y, -0.12), "Paint2", 0.04),
                  prism([(hx - 0.2, -1.0), (hx + 1.3, -1.0), (hx - 0.2, -1.8)], 0.2, (0, y, 0), "Metal", 0.03, "Y")])
    crate = box((1.1, 3.4, 1.3), (cx, -6.2, -0.16), "CargoB", 0.0)
    crate.panel(None, 0.1, -0.05, "CargoB", each=True)
    body.add(crate)
    f = [((1.9, -7.0, 1.0), (1.9, -9.4, 1.0), 0.3, (1, 0, 0)), ((2.4, -9.8, 3.6), (2.4, -11.4, 3.3), 0.16, (1, 0, 0)), ((2.45, -11.4, 4.2), (2.45, -13.0, 4.4), 0.06, (1, 0, 0))]
    body.add([wing(f, lambda s, k: "Paint2" if s else ("Trim" if k == 3 else "Paint")), edge_glow(f, r=0.06)])
    body.add([lamp(0.3, depth=0.3).move(-1.9, 8.4, 1.5), box((0.7, 0.7, 0.5), (-1.9, 8.0, 1.3), "Trim", 0.05), lamp(0.2, depth=0.3).move(1.4, 8.9, 1.55), box((0.4, 0.8, 0.4), (1.4, 8.4, 1.4), "Trim", 0.05)])
    m.empty("ramp", (0, -6.0, -2.2))
    return m
