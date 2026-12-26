"""Marlin, 17 m gunship. A long-billed predator: knife-ridged back, glowing gills, drooping pectoral wings that make a
lambda from behind, a sail fin on the spine and the lift rock lying in the trough behind it, between two big octagonal engines."""
from shipkit import *


def prof(w, zt, zb, deck=0.3, belly=0.5, hi=0.66, mid=0.46, lo=0.2):
    h = zt - zb
    return [(0, zt), (w * deck, zt - 0.04 * h), (w * 0.86, zb + h * hi), (w, zb + h * mid), (w * 0.84, zb + h * lo), (w * belly, zb + 0.02 * h), (0, zb)]


EX, EZ = 2.36, 0.5


def build():
    m = Model("marlin", 17.0)
    body = m.part("Body")

    rear = [(0, 1.0), (0.6, 0.94), (1.3, 0.35, 0.5), (1.4, -0.1, 0.9), (1.32, -1.0, 1.75), (0.9, -1.56, 2.2), (0, -1.58, 2.2)]
    lip = [(0, 0.5), (0.6, 0.5), (1.0, 0.38, 0.4), (1.08, -0.1, 0.9), (1.08, -1.15, 1.8), (0.94, -1.32, 2.0), (0, -1.32, 2.0)]
    deep = [(p[0], p[1]) for p in lip]
    st = [(5.3, prof(0.52, 0.18, -0.72)), (3.9, prof(0.95, 0.72, -1.08)), (1.9, prof(1.36, 1.2, -1.42)), (-0.4, prof(1.66, 1.46, -1.6)),
          (-3.0, prof(1.7, 1.38, -1.62)), (-5.7, rear), (-5.65, lip), (0.6, deep)]
    h = hull(st, lambda s, k: "Trim" if s >= 5 else ("Paint2" if k >= 4 else "Paint"), capmat=("Trim", "Trim"))
    h.bevel(0.07, 1, 18)
    for sel in (lambda s, k, f: s == 1 and k == 1, lambda s, k, f: s == 0 and k in (2, 3), lambda s, k, f: s == 1 and k == 3, lambda s, k, f: s == 2 and k in (1,),
                lambda s, k, f: s == 3 and k in (0, 1), lambda s, k, f: s in (2, 3) and k == 5, lambda s, k, f: s == 2 and k == 3):
        h.panel(sel, 0.055, -0.03)
    body.add(h)

    U, S, D = (0, 0, -1), (-1, 0, 0), (0, 0, 1)
    dress(body, h, [((6, 0.6, -0.9), S, hatch(0.4, 0.8)), ((0.95, 0.2, 5), U, vent(0.4, 0.8, 5, 0.05)), ((1.05, 1.7, 5), U, hatch(0.34, 0.7)), ((6, 4.2, -0.55), S, grab(0.34)), ((0.62, 2.4, -5), D, hatch(0.5, 0.9)), ((0.62, 0.9, -5), D, vent(0.5, 0.8, 4, 0.05))])

    # low tandem canopy: a blade of glass sunk into the ridge
    c = lambda w, zt, zb: [(0, zt), (w * 0.38, zt - (zt - zb) * 0.05), (w, zb), (w * 0.8, zb - 0.35)]
    can = hull([(5.0, c(0.24, 0.3, 0.22)), (4.1, c(0.5, 0.92, 0.45)), (3.1, c(0.66, 1.38, 0.74)), (2.0, c(0.68, 1.6, 0.98)), (0.9, c(0.6, 1.66, 1.12)), (-0.9, c(0.34, 1.58, 1.3)), (-2.4, c(0.2, 1.46, 1.2))],
               lambda s, k: "Glass" if s < 4 and k < 2 else ("Paint2" if s >= 4 else "Trim"))
    can.bevel(0.035, 1, 22)
    can.panel(lambda s, k, f: s < 4 and k == 1, 0.045, -0.02, "Trim", each=True)
    can.panel(lambda s, k, f: s < 4 and k == 0, 0.04, -0.02, "Trim", each=False)
    body.add(can)

    # gills
    for i in range(3):
        y = 2.95 - i * 0.62
        f = h.surface((6, y, -0.02), (-1, 0, 0))
        body.add(on(f, slab(0.16, 1.05 - i * 0.12, 0.05, "Glow", 0.045, 0.06).rot("Z", 90).rot("Z", 28)), True)

    # engines: octagonal, slab sided, chin intakes
    def oct(y, r, rake=0.0):
        return [v + Vector((0, -rake * v.z, 0)) for v in circle((0, y, 0), r, 8, r * 1.08)]
    nac = loft([oct(-0.2, 0.6), oct(1.35, 0.74, 0.5), oct(1.5, 0.82, 0.5), oct(1.3, 0.9, 0.5), oct(0.2, 1.02), oct(-3.6, 1.06), oct(-4.4, 1.06), oct(-5.6, 0.98), oct(-5.7, 0.8)],
               lambda s, k: ["Rubber", "Metal", "Metal", "Paint", "Paint", "Paint2", "Paint", "Trim"][s], capmat="Trim")
    nac.bevel(0.07, 1, 28)
    nac.panel(lambda s, k, f: s == 4 and k in (0, 1, 2), 0.06, -0.03, each=True)
    nac.panel(lambda s, k, f: s == 4 and k in (3, 6, 7), 0.06, -0.03, each=True)
    nac.panel(lambda s, k, f: s == 6, 0.06, -0.03, each=True)
    body.add(nac.move(EX, 0, EZ), True)
    dress(body, nac, [((6, 0.55, EZ + 0.05), S, vent(0.5, 0.5, 4, 0.05)), ((6, -1.2, EZ + 0.1), S, stripe(0.2, 1.7)), ((6, -1.35, EZ - 0.16), S, stripe(0.09, 1.7)), ((6, -2.9, EZ), S, hatch(0.5, 0.7)), ((EX, -3.0, 6), U, hatch(0.6, 0.7)),
                      ((EX, -3.0, -6), D, blister(0.4, 2.2, 0.2)), ((EX + 0.72, -5.0, 6), (-0.2, 0, -1), hatch(0.3, 0.6))])
    body.add([p.scale(0.66, 0.66, 0.66).move(EX, 0.1, EZ) for p in fan(1.0, 10)], True)
    body.add(nozzle(1.0, 1.7, 8).move(EX, -7.1, EZ), True)
    body.add(box((1.3, 5.0, 1.1), (1.4, -2.2, 0.35), "Trim", 0.08, front=(1, 0.5), back=(1, 0.6)), True)
    for i in range(2):
        body.add([p.rot("X", 0).move(EX, -0.9 - i * 1.25, EZ + 1.06) for p in vent(0.62, 0.9, 5)], True)

    # the lift rock lies in the trough between the engines
    SY, SZ = -6.0, 1.42
    m.part("shard", (0, SY, SZ)).add([p.move(0, SY, SZ) for p in shard(2.9, 0.6, 11)])
    body.add([p.move(0, SY, SZ) for p in cage(2.9, 0.86, 3, 3, 0.06, arc=(180, 360))])
    body.add(box((0.9, 1.3, 0.5), (0, -5.1, 0.72), "Trim", 0.06, front=(1, 1), back=(0.7, 0.5)))
    for y in (-5.0, -6.0, -7.0):
        body.add(tube([(0.7, y, 1.25), (1.45, y, 0.95), (1.8, y, 0.9)], 0.085, 6, "Metal"), True)
    body.add(box((0.24, 2.7, 0.34), (1.32, -6.1, 0.95), "Trim", 0.05), True)
    body.add(slab(0.09, 2.0, 0, "Glow", 0.02).move(1.32, -6.0, 1.12), True)

    # chin cannon and shoulder sponsons
    body.add([p.move(0, 6.3, -0.95) for p in gun(3.0, 0.15, body=0.62)])
    m.empty("gun_0", (0, 6.3, -0.95))
    body.add(box((0.8, 3.2, 0.72), (1.52, 1.6, -0.72), "Paint", 0.08, front=(0.55, 0.6), back=(0.6, 0.5)), True)
    body.add(slab(0.36, 0.9, 0.06, "Rubber", 0.04).rot("Y", 90).move(1.9, 1.6, -0.72), True)
    body.add([p.move(1.6, 4.4, -0.76) for p in gun(2.3, 0.11, 2, 0.54, spread=0.26)], True)
    m.pair("gun", 1, (1.6, 4.4, -0.76))
    body.add([p.move(EX, 0.2, EZ - 1.2) for p in rack(4, 0.95, 0.62, 2.2)], True)
    m.pair("missile", 0, (EX, 0.3, EZ - 1.2))
    body.add(on(h.surface((0.4, -1.4, -5), (0, 0, 1)), slab(0.14, 2.6, 0, "Glow")), True)
    body.add([p.move(0.55, -3.3, 1.28) for p in antenna(1.0, 0.8)])

    d = m.part("door", (0, -3.55, -1.38))
    top = Vector((0, -5.6, 0.46)) - Vector((0, -3.55, -1.38))
    d.add([p.rot("X", -math.degrees(math.atan2(top.z, -top.y))).move(0, -3.55, -1.38) for p in door(2.04, top.length, 0.12, 4)])
    for x in (-0.55, 0.55):
        body.add(box((0.08, 3.6, 0.03), (x, -2.4, 0.49), "LightFront", 0))
    body.add(slab(0.18, 0.5, 0, "LightRear", 0.035).rot("X", 90).rot("Y", 20).move(1.24, -5.25, 0.1), True)

    m.part("gear").add(skid(2.0, 3.0, -3.9, -3.0, [(1.5, -2.7, -1.0), (1.5, 1.0, -0.9)]), True)

    # ---- noses
    n0 = m.part("nose_0")
    q = hull([(5.1, prof(0.6, 0.28, -0.62)), (6.0, prof(0.4, 0.02, -0.52)), (7.1, prof(0.2, -0.16, -0.42)), (8.5, prof(0.045, -0.27, -0.33))], lambda s, k: "Paint" if s == 0 else "Paint2")
    q.panel(lambda s, k, f: s == 0 and k in (0, 1, 2), 0.045, -0.02)
    n0.add(q.bevel(0.03, 1, 20))
    n0.add(on(q.surface((3, 5.55, -0.16), (-1, 0, 0)), lens([(-0.09, 0.36), (0.12, 0.2), (0.12, -0.42), (-0.04, -0.3)], "LightFront", 0.03)), True)
    n0.add(tube([(0, 7.5, -0.2), (0, 7.1, 0.03), (0, 6.1, 0.0)], [0.02, 0.05, 0.05], 4, "Trim"))
    n1 = m.part("nose_1")
    q = hull([(5.1, prof(0.6, 0.28, -0.72)), (6.1, prof(0.56, 0.1, -0.62)), (7.2, prof(0.5, -0.08, -0.5)), (7.9, prof(0.36, -0.2, -0.4))], "Paint")
    q.panel(lambda s, k, f: s == 0 and k in (0, 1, 2), 0.045, -0.02)
    n1.add(q.bevel(0.03, 1, 20))
    hs = [((0.0, 7.95, -0.28), (0.0, 6.7, -0.28), 0.42), ((1.3, 8.15, -0.2), (1.3, 7.1, -0.2), 0.3), ((1.9, 8.5, -0.12), (1.9, 7.4, -0.12), 0.16)]
    n1.add([wing(hs, lambda s, k: "Trim" if k == 3 else "Paint2"), edge_glow(hs, 1, r=0.03)], True)
    n1.add(slab(0.7, 0.12, 0.03, "LightFront", 0.03).rot("X", -90).rot("Z", 9).move(0.7, 8.03, -0.24), True)

    # ---- wings
    def skins(tip):
        return lambda s, k: "Paint2" if s >= tip or k in (0, 6, 7) else ("Trim" if k == 3 else "Paint")
    def socket(p):
        p.add(box((0.3, 3.6, 0.6), (EX + 1.06, -1.9, 0.25), "Trim", 0.07, front=(0.8, 0.5), back=(0.8, 0.5)), True)
    w = m.part("wing_0")
    socket(w)
    s0 = [((3.45, 0.4, 0.3), (3.45, -4.2, 0.3), 0.6), ((5.1, -1.3, -0.25), (5.1, -4.5, -0.25), 0.4), ((6.6, -3.6, -0.95), (6.6, -5.5, -0.95), 0.24), ((7.5, -5.6, -1.6), (7.5, -6.5, -1.6), 0.09)]
    q = wing(s0, skins(2), flaps=(0, 1))
    w.add([q, edge_glow(s0, r=0.045)], True)
    w.add(band(q, s0, 1, 0.45, 0.28) + band(q, s0, 1, 0.68, 0.11), True)
    dress(w, q, [((4.1, -0.95, 5), U, hatch(0.7, 0.8)), ((4.2, -3.45, 5), U, hatch(0.8, 0.5)), ((4.5, -1.9, -5), D, blister(0.3, 2.2, 0.24))])
    w.add(box((0.2, 1.7, 0.3), (5.1, -3.7, -0.33), "Trim", 0.04, front=(0.4, 0.4), back=(0.5, 0.4)), True)

    w = m.part("wing_1")
    socket(w)
    s1 = [((3.45, 0.9, 0.3), (3.45, -4.0, 0.3), 0.6), ((7.0, -2.4, 0.5), (7.0, -4.2, 0.5), 0.26)]
    q = wing(s1, skins(9), flaps=(0,))
    w.add([q, edge_glow(s1, r=0.045)], True)
    w.add(band(q, s1, 0, 0.7, 0.34) + band(q, s1, 0, 0.82, 0.13), True)
    dress(w, q, [((4.4, -0.8, 5), U, hatch(0.7, 0.7)), ((5.1, -2.9, 5), U, hatch(1.0, 0.4))])
    e1 = [((7.0, -2.5, -0.55), (7.0, -4.2, -0.55), 0.12, (1, 0, 0)), ((7.05, -2.0, 0.5), (7.05, -4.7, 0.5), 0.26, (1, 0, 0)), ((7.0, -3.7, 1.9), (7.0, -5.2, 1.9), 0.1, (1, 0, 0))]
    w.add([wing(e1, lambda s, k: "Trim" if k == 3 else "Paint2"), edge_glow(e1, r=0.03)], True)
    for x in (4.6, 5.8):
        w.add(box((0.16, 2.0, 0.3), (x, -1.9 - (x - 4.6) * 0.8, 0.24), "Trim", 0.04, front=(0.6, 0.4), back=(0.6, 0.5)), True)

    w = m.part("wing_2")
    socket(w)
    # joined wing: two blades that meet at one tip pod, a diamond from behind
    up = [((3.4, 0.6, 0.46), (3.4, -2.6, 0.46), 0.4), ((4.9, -0.9, 1.35), (4.9, -3.2, 1.35), 0.28), ((6.5, -3.0, 0.15), (6.5, -4.4, 0.15), 0.16)]
    lo = [((3.4, -1.2, 0.02), (3.4, -4.0, 0.02), 0.4), ((4.9, -2.4, -1.05), (4.9, -4.2, -1.05), 0.28), ((6.5, -3.4, -0.05), (6.5, -4.6, -0.05), 0.16)]
    w.add([wing(up, skins(1), flaps=(0,)), edge_glow(up, r=0.04), wing(lo, skins(9), flaps=(0,)), edge_glow(lo, r=0.04)], True)
    w.add(box((0.34, 3.0, 0.42), (6.55, -3.9, 0.05), "Paint2", 0.08, front=(0.3, 0.3), back=(0.6, 0.6)), True)
    w.add(slab(0.16, 0.2, 0, "Glow", 0.02).rot("X", 90).move(6.55, -5.4, 0.05), True)

    # ---- tails
    def lunate(p, lean, rise, back):  # crescent tail fin
        f = [((2.5, -4.6, EZ + 0.95), (2.5, -6.9, EZ + 0.95), 0.32, (1, 0, -0.3)), ((2.5 + lean * 0.55, -6.0, EZ + 0.95 + rise * 0.6), (2.5 + lean * 0.55, -7.5, EZ + 0.95 + rise * 0.6), 0.2, (1, 0, -0.3)),
             ((2.5 + lean, back + 0.62, EZ + 0.95 + rise), (2.5 + lean, back, EZ + 0.95 + rise), 0.08, (1, 0, -0.3))]
        p.add([wing(f, skins(1), flaps=(0,)), edge_glow(f, r=0.035)], True)
    t = m.part("tail_0")
    X = (1, 0, 0)
    sail = [((0, 0.9, 1.3), (0, -4.2, 1.2), 0.2, X), ((0, -0.7, 2.5), (0, -4.0, 2.5), 0.15, X), ((0, -1.9, 3.5), (0, -4.2, 3.5), 0.1, X), ((0, -3.5, 4.3), (0, -4.9, 4.3), 0.05, X)]
    t.add([wing(sail, lambda s, k: "Trim" if k == 3 else "Paint2"), edge_glow(sail, r=0.045)])
    t.add(box((0.44, 5.0, 0.4), (0, -1.7, 1.38), "Trim", 0.08, front=(0.4, 0.4), back=(0.6, 0.5)))
    # spines fan out from the root and overshoot the leading edge
    for y0, y1, z1 in ((0.2, -1.05, 2.98), (-0.9, -2.0, 3.72), (-2.0, -3.1, 4.28), (-3.1, -4.05, 4.16)):
        t.add(tube([(0, y0, 1.35), (0, y0 + (y1 - y0) * 0.6, 1.35 + (z1 - 1.35) * 0.64), (0, y1, z1)], [0.15, 0.11, 0.03], 4, "Trim"))
    lunate(t, 0.7, 1.7, -8.5)
    t = m.part("tail_1")
    lunate(t, 2.3, 1.5, -8.5)
    v = [((2.5, -4.6, EZ - 0.95), (2.5, -6.6, EZ - 0.95), 0.28, (1, 0, 0.4)), ((3.2, -6.6, -2.0), (3.2, -7.5, -2.0), 0.08, (1, 0, 0.4))]
    t.add([wing(v, skins(0)), edge_glow(v, r=0.03)], True)
    t.add(hull([(0.6, [(0, 1.5), (0.16, 1.4), (0.2, 1.2)]), (-0.6, [(0, 1.95), (0.2, 1.7), (0.3, 1.2)]), (-3.6, [(0, 1.8), (0.22, 1.55), (0.3, 1.1)]), (-4.4, [(0, 1.5), (0.16, 1.3), (0.2, 1.0)])], "Paint2").bevel(0.04))

    m.pair("engine", 0, (EX, -7.1, EZ))
    m.empty("cockpit", (0, 2.6, 0.9))
    m.empty("ramp", (0, -3.55, -1.38))
    return m
