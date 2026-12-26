"""Undertow Dart, 11 m. Somebody else's engine with teeth welded round the intake, a cockpit bolted to one side to balance it, one wing
cut from a dead ship and one from a fence. Nothing matches. Built to be asymmetric from every angle."""
from shipkit import *

RND = random.Random(5)


def patch(m, w, l, mat="Metal", h=0.05, skin=None):
    """Welded plate with bolts, laid on a surface. Pass skin to bend it over a round one."""
    a, b = w / 2, l / 2
    j = lambda: RND.uniform(-0.12, 0.12) * min(w, l)
    pts = [(a + j(), b + j()), (a + j(), -b + j()), (-a + j(), -b + j()), (-a + j(), b + j())]
    if skin:
        rings = []
        for i in range(8):   # strips across the curve, or the skin pokes through the middle
            t = i / 7
            lo, hi = Vector(pts[2]).lerp(Vector(pts[1]), t), Vector(pts[3]).lerp(Vector(pts[0]), t)
            rings.append([Vector((q.x, q.y, z)) for q, z in ((lo, -h * 0.3), (hi, -h * 0.3), (hi, h * 0.7), (lo, h * 0.7))])
        out = [loft(rings, mat)]
    else:
        out = [prism(pts, h, (0, 0, h * 0.2), mat, 0.012, "Z")]
    for x, y in pts:
        out.append(lathe([(0.035, 0), (0.03, 0.03)], 5, "Trim", (x * 0.78, y * 0.78, h * 0.65), axis="Z"))
    if not skin:
        return on(m, out)
    if not all([wrap(skin, m, p) for p in out]):   # wrap leaves the pieces in ship space
        print("OVERHANG patch at", tuple(round(v, 2) for v in m.translation))
    return out


def build():
    m = Model("dart", 11.0, {"Paint": "94583c", "Paint2": "a6e62e", "Glow": "ff8a2a", "Metal": "8d857c", "Trim": "2b2726"})
    body = m.part("Body")
    EX, EZ = 0.62, 0.0

    # the barrel
    c = lambda y, r: circle((EX, y, EZ), r, 14)
    br = loft([c(1.2, 0.6), c(3.1, 0.78), c(3.25, 0.88), c(3.05, 0.98), c(2.2, 1.0), c(0.4, 1.06), c(0.3, 0.96), c(-0.5, 0.96), c(-0.6, 1.08), c(-2.6, 1.02), c(-3.3, 0.86), c(-3.35, 0.6)],
              lambda s, k: ["Rubber", "Metal", "Metal", "Paint2", "Paint", "Trim", "Metal", "Trim", "Paint", "Paint", "Trim"][s], capmat="Trim")
    br.panel(lambda s, k, f: s == 4 and k % 5 != 0, 0.045, -0.03)
    br.panel(lambda s, k, f: s == 8 and k % 7 < 5, 0.045, -0.03)
    br.bevel(0.025, 1, 40)
    body.add(br)
    body.add([p.scale(0.74, 0.74, 0.74).move(EX, 1.7, EZ) for p in fan(1.0, 7)])
    body.add(nozzle(0.98, 1.6, 14).move(EX, -4.7, EZ))
    m.empty("engine_0", (EX, -4.7, EZ))
    for i in range(11):   # teeth
        a = math.tau * (i + 0.5) / 11
        l = 0.55 if i % 3 else 0.8
        body.add(claw([(EX + math.cos(a) * 0.93, 3.0, EZ + math.sin(a) * 0.93), (EX + math.cos(a) * 0.86, 3.0 + l * 0.7, EZ + math.sin(a) * 0.86), (EX + math.cos(a) * 0.6, 3.0 + l * 1.25, EZ + math.sin(a) * 0.6)], 0.15, "Metal", 0.6))
    for i, a in enumerate((-20, 10)):   # stolen ribs strapped round the outside
        body.add(tube([(EX + math.cos(math.radians(t)) * 1.1, -1.2 - i * 0.9, EZ + math.sin(math.radians(t)) * 1.1) for t in range(-90 + a, 200 + a, 32)], 0.07, 5, "Metal"))

    # cockpit pod on outriggers
    CX, CZ = -1.25, 0.12

    def pod(y, w, zt, zb):
        h = zt - zb
        return [Vector((CX + x * w, y, CZ + z)) for x, z in ((0.5, zt), (1, zb + h * 0.62), (0.9, zb + h * 0.25), (0.45, zb), (-0.45, zb), (-0.9, zb + h * 0.25), (-1, zb + h * 0.62), (-0.5, zt))]
    pd = loft([pod(5.0, 0.12, 0.02, -0.2), pod(4.2, 0.34, 0.2, -0.42), pod(3.2, 0.52, 0.62, -0.52), pod(2.0, 0.6, 0.86, -0.6), pod(0.9, 0.58, 0.7, -0.6), pod(-0.8, 0.46, 0.4, -0.44), pod(-1.0, 0.3, 0.28, -0.3)],
              lambda s, k: "Glass" if s in (1, 2, 3) and k in (0, 6, 7) else ("Paint2" if s in (0, 4) else "Paint"), capmat="Trim")
    pd.panel(lambda s, k, f: s in (1, 2, 3) and k in (0, 6, 7), 0.05, -0.025, "Trim", each=True)
    pd.panel(lambda s, k, f: s in (2, 3) and k in (1, 5), 0.04, -0.02)
    pd.bevel(0.03, 1, 25)
    body.add(pd)
    for x in (-0.34, 0.0, 0.34):  # roll cage
        body.add(tube([(CX + x, 3.9, CZ + 0.3), (CX + x, 3.0, CZ + 0.82), (CX + x, 1.8, CZ + 0.98), (CX + x, 0.5, CZ + 0.62)], 0.04, 5, "Metal"))
    for y, z in ((2.2, 0.05), (0.1, -0.05), (2.2, -0.35)):
        body.add(box((1.5, 0.26, 0.2), (-0.4, y, z), "Metal", 0.03).rot("Y", RND.uniform(-6, 6), (-0.4, y, z)))
    m.empty("cockpit", (CX, 2.2, 0.4))
    body.add(tube([(CX + 0.1, 5.6, 0.0), (CX + 0.05, 4.7, -0.02), (CX, 4.0, 0)], [0.02, 0.05, 0.06], 5, "Metal"))
    body.add(lamp(0.13, depth=0.2).move(CX - 0.52, 3.55, -0.18))
    body.add(tube([(CX - 0.52, 3.42, -0.18), (CX - 0.45, 3.1, -0.15)], 0.05, 5))

    # left wing: a slab off a bigger ship, still wearing its paint
    pl = prism([(-1.5, 1.2), (-3.0, 0.6), (-4.9, -0.9), (-5.35, -1.5), (-4.7, -1.75), (-5.1, -2.5), (-3.9, -2.35), (-3.5, -2.9), (-1.5, -2.2)], 0.18, (0, 0, 0), "Paint", 0.03, "Z")
    pl.panel(lambda s, k, f: k in (CAP0, CAP1), 0.16, -0.04, "Trim")
    pl.rot("Y", 9, (-1.5, 0, 0)).move(0, 0, 0.1)
    body.add(pl)
    body.add(patch(pl.surface((-2.6, -0.3, 6), (0, 0, -1)), 1.0, 1.3, "Paint2"))
    body.add(patch(pl.surface((-3.9, -1.2, 6), (0, 0, -1)), 0.7, 0.8, "Metal"))
    body.add(patch(pl.surface((-2.3, -1.7, 6), (0, 0, -1)), 0.8, 0.55, "Trim"))
    for x in (-1.9, -3.1, -4.3):
        body.add(tube([(x, 0.9 + (x + 1.9) * 0.55, 0.22 + (x + 1.5) * -0.158), (x, -2.3, 0.22 + (x + 1.5) * -0.158)], 0.05, 5, "Metal"))
    body.add(edge_glow([((-1.6, 0, 0.12), (-1.6, -2.25, 0.12), 0), ((-3.45, 0, 0.41), (-3.45, -2.92, 0.41), 0)], r=0.045))
    body.add(tube([(-0.6, -1.4, 0.1), (-1.9, -1.4, -0.02), (-2.5, -1.4, -0.12)], 0.12, 6, "Metal"))
    # second hand booster under the left wing
    body.add(lathe([(0.2, 0.6), (0.36, 0.35), (0.38, -1.4), (0.3, -1.7)], 10, lambda s, k: "Paint2" if s == 0 else "Metal", (-2.5, -1.0, -0.22)))
    body.add(nozzle(0.36, 0.7, 10).move(-2.5, -3.25, -0.22))
    m.empty("engine_1", (-2.5, -3.25, -0.22))

    # right side: a short blade of fence and saw teeth
    body.add(prism([(1.5, 0.9), (3.1, -0.7), (3.3, -2.4), (2.7, -2.0), (2.6, -2.7), (2.0, -2.2), (1.9, -2.9), (1.4, -2.4)], 0.14, (0, 0, 0), "Metal", 0.02, "Z").rot("Y", -24, (1.5, 0, 0)))
    body.add(tube([(1.4, 0.2, 0.1), (2.6, -0.6, 0.62), (3.3, -1.8, 0.9)], 0.07, 5, "Paint2"))
    body.add(tube([(1.4, -1.6, 0.05), (3.1, -1.6, 0.75)], 0.06, 5, "Trim"))

    # shard lashed on top with bar and chain
    SX, SY, SZ = -0.3, -1.9, 1.12
    m.part("shard", (SX, SY, SZ)).add([p.rot("Z", 14).rot("X", 8).move(SX, SY, SZ) for p in shard(2.3, 0.46, 77, 5, 3)])
    for y, r in ((-1.2, 0.6), (-2.0, 0.66), (-2.8, 0.58)):
        body.add(tube([(SX - 0.62, y, 0.2), (SX - r, y, 1.0), (SX - r * 0.6, y - 0.05, 1.62), (SX + r * 0.5, y + 0.08, 1.66), (SX + r, y, 1.1), (SX + 0.72, y, 0.5)], 0.05, 5, "Metal"))
    body.add(tube([(SX - 0.6, -0.9, 1.05), (SX - 0.64, -3.1, 1.0)], 0.045, 5, "Trim"))
    body.add(tube([(SX + 0.6, -0.8, 1.2), (SX + 0.6, -3.1, 1.1)], 0.045, 5, "Trim"))
    body.add(box((0.9, 2.4, 0.16), (SX - 0.25, -2.0, 0.28), "Trim", 0.03))

    # crooked fin, pipes, guns
    f = [((EX + 0.2, -1.9, 0.9), (EX + 0.2, -3.7, 0.9), 0.2, (1, 0, -0.2)), ((EX + 0.75, -3.6, 2.5), (EX + 0.75, -4.9, 2.4), 0.12, (1, 0, -0.2)), ((EX + 0.8, -4.4, 2.8), (EX + 0.8, -5.4, 3.0), 0.05, (1, 0, -0.2))]
    body.add([wing(f, lambda s, k: "Paint2" if s else ("Trim" if k == 3 else "Paint")), edge_glow(f, r=0.035)])
    for i in range(3):
        a = math.radians(-35 - i * 26)
        x, z = EX + math.cos(a) * 1.05, math.sin(a) * 1.05
        body.add(tube([(x * 0.95, 0.0, z * 0.9), (x + 0.1, -0.4, z * 1.12), (x + 0.12, -2.6 - i * 0.3, z * 1.14), (x + 0.3, -3.1 - i * 0.3, z * 1.32)], [0.09, 0.09, 0.09, 0.12], 7, "Metal"))
    body.add([p.move(-1.15, 4.3, -0.82) for p in gun(2.7, 0.09, 2, 0.42, "Trim")])
    body.add(box((0.3, 0.7, 0.4), (-1.15, 2.2, -0.62), "Trim", 0.03))
    m.empty("gun_0", (-1.15, 4.3, -0.82))
    body.add([p.move(1.85, 3.5, -0.45) for p in gun(3.0, 0.11, 1, 0.46, "Trim")])
    body.add(box((0.7, 0.8, 0.26), (1.55, 1.2, -0.42), "Metal", 0.03))
    m.empty("gun_1", (1.85, 3.5, -0.45))
    body.add(patch(br.surface((EX + 0.3, 1.5, 5), (-0.1, 0, -1)), 0.8, 1.0, "Metal", skin=br))
    body.add(patch(br.surface((5, -1.6, 0.3), (-1, 0, 0)), 0.8, 1.0, "Paint2", skin=br))
    body.add([p.move(CX - 0.2, -0.3, 0.5) for p in antenna(1.3, 0.4, 0.03)])
    body.add([p.move(CX + 0.15, -0.5, 0.45) for p in antenna(0.8, 0.9, 0.025)])
    m.empty("ramp", (0, -2.0, -1.0))
    return m
