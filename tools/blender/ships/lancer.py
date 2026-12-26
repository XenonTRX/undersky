"""Lancer, 13 m Constabulary patrol interceptor. A jousting lance that flies: long spear, flared hand guard, then the
shard in the open grip, one engine and a cross of clean blades. White, blue, polished."""
from shipkit import *


def prof(w, zt, zb):
    return [(0, zt), (w * 0.22, zt - 0.03), (w * 0.8, zt * 0.38), (w, -0.02), (w * 0.72, zb * 0.5), (w * 0.2, zb), (0, zb)]


def build():
    m = Model("lancer", 13.0, {"Paint": "eef2fa", "Paint2": "2f62ff", "Glow": "4d9bff", "Trim": "2b3145"})
    body = m.part("Body")

    def mats(s, k):
        if s in (2, 3) and k == 1: return "Glass"
        return "Paint2" if s == 0 or k == 5 else "Paint"
    h = hull([(6.5, prof(0.03, 0.03, -0.05)), (5.2, prof(0.2, 0.2, -0.28)), (3.4, prof(0.46, 0.46, -0.52)), (1.8, prof(0.74, 0.84, -0.72)), (0.2, prof(0.92, 1.0, -0.84)), (-1.1, prof(0.78, 0.84, -0.74)), (-1.3, prof(0.5, 0.5, -0.5))],
             mats, capmat=("Paint2", "Trim"))
    h.panel(lambda s, k, f: s in (2, 3) and k == 1, 0.045, -0.025, "Trim")
    for sel in (lambda s, k, f: s in (2, 3) and k == 2, lambda s, k, f: s == 1 and k in (1, 2), lambda s, k, f: s in (3, 4) and k == 3, lambda s, k, f: s in (2, 3) and k == 4):
        h.panel(sel, 0.045, -0.025)
    h.bevel(0.035, 1, 20)
    body.add(h)

    # hand guard: four shield plates
    for a0, a1 in ((8, 74), (-74, -8)):
        p = petal(a0, a1, [(1.35, 0.86), (0.2, 1.42), (-0.9, 1.78), (-1.5, 1.86)], 0.12, lambda s, k: "Paint2" if s == 2 else "Paint", 3)
        p.panel(lambda s, k, f: s in (0, 1) and k in (0, 1, 2), 0.06, -0.025)
        body.add(p, True)
        c, s = math.cos(math.radians((a0 + a1) / 2)), math.sin(math.radians((a0 + a1) / 2))
        body.add(tube([(c * 0.4, -0.2, s * 0.4), (c * 1.5, -0.5, s * 1.5)], 0.08, 6), True)
    body.add([p.move(1.62, 2.3, 0) for p in gun(2.5, 0.075, body=0.3, mat="Paint")], True)
    body.add(box((1.1, 0.8, 0.12), (1.1, 0.15, 0), "Trim", 0.03), True)
    m.pair("gun", 0, (1.62, 2.3, 0))

    # open grip with the lift rock
    SY = -2.35
    m.part("shard", (0, SY, 0)).add([p.move(0, SY, 0) for p in shard(2.0, 0.5, 31, 6, 1)])
    for a in (45, 135, 225, 315):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        body.add(tube([(c * 0.45, -1.1, s * 0.45), (c * 0.74, -1.75, s * 0.74), (c * 0.74, -2.95, s * 0.74), (c * 0.6, -3.6, s * 0.6)], 0.085, 6, "Metal"))
    body.add([p.move(0, SY, 0) for p in cage(1.4, 0.74, 1, 0, 0.055, clamp=False)])

    # engine
    e = lathe([(0.45, -3.2), (0.72, -3.3), (0.92, -3.8), (0.96, -4.8), (0.84, -5.4), (0.7, -5.45)], 12, lambda s, k: ["Trim", "Paint", "Paint", "Paint2", "Trim"][s], capmat="Trim")
    e.bevel(0.04, 1, 28)
    e.panel(lambda s, k, f: s == 2 and k % 3 != 2, 0.045, -0.025)
    body.add(e)
    body.add(nozzle(0.82, 1.1, 12).move(0, -6.1, 0))
    m.empty("engine_0", (0, -6.1, 0))
    for a in (45, 135):
        body.add(on(e.surface((3 * math.cos(math.radians(a)), -4.3, 3 * math.sin(math.radians(a))), (-math.cos(math.radians(a)), 0, -math.sin(math.radians(a)))), vent(0.4, 0.7, 4)))

    # blades
    thin = [(0.0, 0.06), (0.14, 0.6), (0.5, 1.0), (1.0, 0.16), (1.0, -0.16), (0.5, -1.0), (0.14, -0.6), (0.0, -0.06)]
    sk = lambda tip: (lambda s, k: "Paint2" if s >= tip or k in (0, 6, 7) else ("Trim" if k == 3 else "Paint"))
    X = (1, 0, 0)
    for secs, mir in (([((0.86, -2.9, 0), (0.86, -5.2, 0), 0.26), ((2.9, -4.0, 0.1), (2.9, -5.3, 0.1), 0.16), ((4.4, -5.6, 0.2), (4.4, -6.1, 0.2), 0.05)], True),
                      ([((0, -3.3, 0.86), (0, -5.3, 0.86), 0.24, X), ((0, -4.6, 2.2), (0, -5.8, 2.2), 0.15, X), ((0, -6.0, 3.3), (0, -6.47, 3.3), 0.05, X)], False),
                      ([((0, -3.5, -0.86), (0, -5.3, -0.86), 0.24, X), ((0, -5.2, -2.3), (0, -5.9, -2.3), 0.06, X)], False)):
        body.add([wing(secs, sk(1), profile=thin, flaps=(0,)), edge_glow(secs, r=0.03)], mir)

    # patrol lights: red one side, blue the other
    for x, mt in ((0.5, "Glow"), (-0.5, "LightRear")):
        body.add(on(h.surface((x, 0.0, 5), (0, 0, -1)), slab(0.2, 0.9, 0.04, mt, 0.04, 0.09)))
    body.add([p.move(0, 0.6, -0.92) for p in rack(1, 0.4, 0.36, 1.6)])
    m.empty("missile_0", (0, 0.7, -0.92))
    U, S, D = (0, 0, -1), (-1, 0, 0), (0, 0, 1)
    dress(body, h, [((5, 3.75, -0.16), S, slab(0.07, 0.55, 0.02, "LightFront", 0.02, 0.02)), ((5, 2.6, -0.2), S, hatch(0.16, 0.5)), ((5, 4.4, -0.08), S, stripe(0.08, 0.8)), ((0.3, -0.75, 5), U, hatch(0.24, 0.4))])
    dress(body, e, [((5, -4.0, -0.42), S, hatch(0.3, 0.6)), ((0.3, -4.0, -5), D, hatch(0.3, 0.5)), ((5, -4.3, 0.36), S, stripe(0.1, 0.7))])
    body.add([p.move(0, -0.6, 0.93) for p in antenna(0.6, 0.8, 0.025)])
    m.empty("cockpit", (0, 1.6, 0.4))
    m.empty("ramp", (0, -1.0, -0.8))
    return m
