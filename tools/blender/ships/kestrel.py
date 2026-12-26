"""Kestrel, 13 m light courier. A falcon with a chest big enough for a car: hooked beak, bubble eyes, gull wings that
make an M from behind, and its lift rock slung in the fork of the tail where whoever follows can see it."""
from shipkit import *


def prof(w, zt, zb, deck=0.46, belly=0.55, hi=0.60, mid=0.44, lo=0.18):
    h = zt - zb
    return [(0, zt), (w * deck, zt - 0.03 * h), (w * 0.93, zb + h * hi), (w, zb + h * mid), (w * 0.9, zb + h * lo), (w * belly, zb + 0.02 * h), (0, zb)]


NX, NZ = 2.02, 0.2  # nacelle axis


def build():
    m = Model("kestrel", 13.0)
    body = m.part("Body")

    # fuselage with a hollow hold: the last stations fold back inside
    rear = [(0, 0.98), (0.66, 0.94, 0.0), (1.28, 0.2, 0.45), (1.36, -0.12, 0.75), (1.26, -1.05, 1.45), (0.8, -1.44, 1.75), (0, -1.46, 1.75)]
    lip = [(0, 0.44), (0.6, 0.44), (1.0, 0.34, 0.3), (1.08, -0.1, 0.75), (1.06, -1.0, 1.42), (0.9, -1.2, 1.6), (0, -1.2, 1.6)]
    deep = [(p[0], p[1]) for p in lip]
    end = [(0, 0.40), (0.5, 0.40), (0.84, 0.3), (0.9, -0.1), (0.84, -0.85), (0.6, -1.16), (0, -1.16)]
    st = [(4.15, prof(0.6, 0.40, -0.62)), (3.3, prof(0.92, 0.76, -0.98)), (2.1, prof(1.24, 0.98, -1.34)), (0.6, prof(1.42, 1.1, -1.5)),
          (-1.5, prof(1.45, 1.12, -1.5)), (-3.95, rear), (-3.9, lip), (0.7, deep), (2.2, end)]
    h = hull(st, lambda s, k: "Trim" if s >= 5 else ("Paint2" if k >= 4 and s < 4 else "Paint"), capmat=("Trim", "Trim"))
    h.bevel(0.06, 1, 20)
    for sel in (lambda s, k, f: s == 1 and k in (1, 2), lambda s, k, f: s == 2 and k in (2, 3), lambda s, k, f: s == 3 and k == 1,
                lambda s, k, f: s == 4 and k == 1, lambda s, k, f: s == 4 and k in (2, 3), lambda s, k, f: s in (3, 4) and k == 5):
        h.panel(sel, 0.05, -0.03)
    body.add(h)

    U, S, D = (0, 0, -1), (-1, 0, 0), (0, 0, 1)
    dress(body, h, [((5, 1.55, -0.92), S, vent(0.22, 0.8, 5, 0.04)), ((5, 0.1, -0.95), S, hatch(0.42, 0.9)), ((5, -1.3, -0.95), S, hatch(0.42, 1.2)),
                    ((0.62, 3.05, 5), U, stripe(0.16, 0.9)), ((5, 3.35, -0.3), S, grab(0.3)), ((1.02, -2.9, 5), U, hatch(0.3, 0.9)), ((0.6, 1.6, -5), D, hatch(0.4, 0.7))])

    # canopy: a bubble that runs into a spine fairing
    c = lambda w, zt, zb: [(0, zt), (w * 0.55, zt - (zt - zb) * 0.12), (w * 0.92, zt - (zt - zb) * 0.48), (w, zb), (w * 0.8, zb - 0.3)]
    can = hull([(3.62, c(0.22, 0.66, 0.6)), (3.0, c(0.56, 1.18, 0.66)), (2.1, c(0.72, 1.6, 0.8)), (1.05, c(0.72, 1.7, 0.92)), (0.1, c(0.6, 1.52, 0.98)),
                (-1.6, c(0.42, 1.26, 1.0)), (-3.1, c(0.22, 1.08, 0.95))], lambda s, k: "Glass" if s < 4 and k < 3 else ("Paint" if s >= 4 else "Trim"))
    can.panel(lambda s, k, f: s < 4 and k < 3, 0.045, -0.02, "Trim")
    can.panel(lambda s, k, f: s == 4 and k in (0, 1), 0.05, -0.02, "Trim")
    can.bevel(0.03, 1, 30)
    body.add(can)
    for y, w, zt, zb, r, mt in ((2.1, 0.72, 1.6, 0.8, 0.045, "Trim"), (0.1, 0.6, 1.52, 0.98, 0.07, "Paint2")):
        q = c(w + 0.03, zt + 0.03, zb)[:4]
        body.add(tube([(-x, y, z) for x, z in reversed(q)] + [(x, y, z) for x, z in q[1:]], r, 4, mt))

    # nacelles: raked intakes with a fan in the throat
    sect = lambda y, r, rake=0.0: [v + Vector((0, -rake * v.z, 0)) for v in circle((0, y, 0), r, 16, r * 0.94, 2.8)]
    nac = loft([sect(0.9, 0.42), sect(1.95, 0.52, 0.45), sect(2.1, 0.58, 0.45), sect(1.95, 0.66, 0.45), sect(1.0, 0.74), sect(-1.5, 0.76), sect(-2.1, 0.76), sect(-3.0, 0.66), sect(-3.1, 0.5)],
               lambda s, k: ["Rubber", "Metal", "Metal", "Paint", "Paint", "Paint2", "Paint2", "Trim"][s], capmat="Trim")
    nac.panel(lambda s, k, f: s == 4 and k in (2, 3, 4, 5), 0.05, -0.03)
    nac.panel(lambda s, k, f: s == 4 and k in (9, 10, 11, 12, 13), 0.05, -0.03)
    nac.panel(lambda s, k, f: s == 6, 0.03, -0.02, "Trim", each=True)
    nac.bevel(0.03, 1, 40)
    body.add(nac.move(NX, 0, NZ), True)
    body.add([p.scale(0.46, 0.46, 0.46).move(NX, 1.25, NZ) for p in fan(1.0, 9)], True)
    body.add(nozzle(0.66, 1.15).move(NX, -4.0, NZ), True)
    body.add(slab(0.09, 1.5, 0, "Glow", 0.02).rot("Y", 90).move(NX + 0.76, -0.4, NZ - 0.32), True)
    dress(body, nac, [((NX + 0.12, 0.45, 5), U, stripe(0.16, 1.5)), ((NX - 0.12, 0.45, 5), U, stripe(0.06, 1.5)), ((NX + 0.1, -0.85, 5), U, hatch(0.44, 0.7)), ((NX, -0.4, -5), D, blister(0.3, 1.3, 0.12)),
                      ((NX + 5, 1.2, NZ + 0.1), S, vent(0.3, 0.5, 4, 0.04)), ((NX, 0.9, -5), D, hatch(0.4, 0.5))])
    # shoulder that ties nacelle to chest, louvred
    body.add(wing([((0.9, 1.5, 0.35), (0.9, -3.0, 0.35), 0.9), ((2.0, 1.2, 0.35), (2.0, -2.6, 0.35), 0.75)], edge="Trim", bevel=0.04), True)
    for i in range(2):
        body.add(on(h.surface((1.0, -0.1 - i * 1.15, 5), (0, 0, -1)), vent(0.5, 0.8, 4)), True)
    # wing sockets: every wing kit plugs into the same block
    body.add(box((0.34, 3.0, 0.5), (NX + 0.62, -0.45, 0.3), "Trim", 0.06, front=(0.8, 0.6), back=(0.8, 0.6)), True)
    for y in (0.5, -1.4):
        body.add(lathe([(0.17, -0.2), (0.17, 0.2)], 10, "Metal", (NX + 0.72, y, 0.52)), True)

    # tail booms, and the lift rock slung between them
    SY, SZ = -4.75, 1.0
    body.add(box((0.36, 4.7, 0.46), (1.16, -3.4, 0.84), "Paint", 0.06, front=(0.6, 0.3), back=(0.9, 0.85), shift=(0, -0.05)), True)
    body.add(box((0.44, 0.62, 0.56), (1.16, -5.45, 0.84), "Trim", 0.05), True)
    body.add(slab(0.2, 0.2, 0, "LightRear", 0.03).rot("X", 90).move(1.16, -5.76, 0.86), True)
    m.part("shard", (0, SY, SZ)).add([p.move(0, SY, SZ) for p in shard(2.35, 0.5, 5)])
    body.add([p.move(0, SY, SZ) for p in cage(2.3, 0.74, 2, 4, 0.05, phase=0)])
    for y in (SY + 0.83, SY - 0.83):
        body.add(tube([(0.62, y, SZ), (1.16, y, 0.88)], 0.075, 6, "Trim"), True)
    body.add(box((0.5, 0.7, 0.4), (0, -3.7, 0.92), "Trim", 0.05, back=(0.8, 0.8)))

    # guns, missile, lights, aerials
    body.add([p.move(1.14, 3.6, -0.7) for p in gun(2.0, 0.09, body=0.5)], True)
    m.pair("gun", 0, (1.14, 3.6, -0.7))
    body.add([p.move(0, 2.4, -1.42) for p in rack(2, 0.66, 0.36, 1.7)])
    m.empty("missile_0", (0, 2.5, -1.42))
    body.add(on(h.surface((0.45, -0.6, -5), (0, 0, 1)), slab(0.12, 1.8, 0, "Glow")), True)
    body.add([p.move(0.0, -1.9, 1.2) for p in antenna(0.8, 0.7)])
    body.add(slab(0.16, 0.34, 0, "LightRear", 0.03).rot("X", 90).rot("Y", 24).move(1.17, -3.42, 0.02), True)
    for x in (-0.5, 0.5):
        body.add(box((0.07, 2.4, 0.03), (x, -1.2, 0.43), "LightFront", 0))

    # ramp: closed pose slants from the hold floor up to the tail
    d = m.part("door", (0, -2.3, -1.28))
    top = Vector((0, -3.86, 0.40)) - Vector((0, -2.3, -1.28))
    d.add([p.rot("X", -math.degrees(math.atan2(top.z, -top.y))).move(0, -2.3, -1.28) for p in door(1.94, top.length, 0.1)])

    # talons
    g = m.part("gear")
    g.add(leg((0, 2.9, -0.95), (0, 3.2, -3.0), 0.13, 0.6, knee=(0, -0.25, 0)))
    g.add(leg((1.15, -1.0, -1.1), (1.75, -1.2, -3.0), 0.15, 0.7, knee=(0.15, -0.35, 0)), True)

    # ---- noses
    b0 = m.part("nose_0")
    q = hull([(3.98, prof(0.68, 0.48, -0.42)), (4.9, prof(0.52, 0.3, -0.4)), (5.8, prof(0.29, 0.02, -0.4)), (6.35, prof(0.13, -0.24, -0.5)), (6.5, prof(0.04, -0.44, -0.54))],
             lambda s, k: "Paint2")
    q.panel(lambda s, k, f: s == 0 and k in (0, 1), 0.045, -0.02)
    q.bevel(0.03, 1, 26)
    b0.add(q)
    j = hull([(3.98, prof(0.6, -0.38, -0.74)), (4.9, prof(0.42, -0.42, -0.7)), (5.75, prof(0.17, -0.44, -0.58))], "Trim").bevel(0.03, 1, 26)
    b0.add(j)
    eye = [(-0.08, 0.42), (0.16, 0.1), (0.14, -0.4), (0.0, -0.46), (-0.1, -0.1)]
    b0.add(on(q.surface((4, 4.62, 0.12), (-1, 0, 0)), lens(eye, "LightFront", 0.035)), True)

    b1 = m.part("nose_1")
    q = hull([(3.98, prof(0.7, 0.5, -0.72)), (5.0, prof(0.66, 0.2, -0.6)), (5.9, prof(0.56, -0.08, -0.48)), (6.5, prof(0.42, -0.24, -0.38))],
             lambda s, k: "Paint" if s < 2 else "Paint2")
    q.panel(lambda s, k, f: s == 0 and k in (0, 1), 0.045, -0.02)
    q.bevel(0.03, 1, 26)
    b1.add(q)
    cs = [((0.45, 5.5, -0.1), (0.45, 4.2, -0.1), 0.18), ((2.1, 4.3, 0.28), (2.1, 3.8, 0.28), 0.07)]
    b1.add([wing(cs), edge_glow(cs, r=0.025)], True)
    b1.add(slab(0.24, 0.1, 0, "LightFront", 0.025).rot("X", -90).move(0.22, 6.5, -0.31), True)

    # ---- wings
    def skins(tip):
        return lambda s, k: "Paint2" if s >= tip or k in (0, 6, 7) else ("Trim" if k == 3 else "Paint")

    def tip_light(p, mat="Glow"):
        return box((0.07, 0.5, 0.09), p, mat, 0.02)
    s0 = [((2.5, 1.25, 0.3), (2.5, -2.1, 0.3), 0.52), ((3.7, 1.0, 1.05), (3.7, -1.9, 1.05), 0.38), ((5.1, -0.35, 1.0), (5.1, -2.3, 1.0), 0.24), ((6.5, -2.2, 0.4), (6.5, -3.05, 0.4), 0.09)]
    w0 = m.part("wing_0")
    q = wing(s0, skins(2), flaps=(0, 1))
    w0.add([q, edge_glow(s0, 1), tip_light((6.5, -2.65, 0.4))], True)
    w0.add(band(q, s0, 1, 0.5, 0.2) + band(q, s0, 1, 0.68, 0.09), True)
    dress(w0, q, [((3.1, 0.35, 5), U, hatch(0.5, 0.6)), ((3.2, -1.65, 5), U, hatch(0.6, 0.36)), ((5.0, -1.2, 5), U, blister(0.14, 0.9, 0.07)),
                  ((3.75, -0.3, -5), D, blister(0.2, 1.5, 0.16))])
    for x, y, z in ((3.7, -1.5, 0.95), (5.05, -1.9, 0.92)):  # flap actuators
        w0.add(box((0.14, 1.1, 0.2), (x, y, z), "Trim", 0.03, front=(0.5, 0.4), back=(0.5, 0.3)), True)

    s1 = [((2.5, 0.9, 0.3), (2.5, -1.7, 0.3), 0.52), ((5.0, 0.4, 0.55), (5.0, -1.4, 0.55), 0.32), ((7.3, -0.4, 0.75), (7.3, -1.5, 0.75), 0.18)]
    s1t = [((7.25, -0.4, 0.72), (7.25, -1.55, 0.72), 0.2, (-1, 0, 0.4)), ((7.85, -1.15, 2.0), (7.85, -2.0, 2.0), 0.07, (-1, 0, 0.4))]
    w1 = m.part("wing_1")
    q = wing(s1, skins(9), flaps=(0, 1))
    w1.add(band(q, s1, 1, 0.55, 0.34) + band(q, s1, 1, 0.75, 0.12), True)
    dress(w1, q, [((3.6, 0.1, 5), U, hatch(0.6, 0.6)), ((4.4, 0.0, 5), U, hatch(0.3, 0.5))])
    w1.add([q, edge_glow(s1), wing(s1t, skins(0)), edge_glow(s1t)], True)
    w1.add(box((0.2, 1.5, 0.26), (5.0, -0.7, 0.38), "Trim", 0.04, front=(0.4, 0.4), back=(0.5, 0.4)), True)

    s2 = [((2.5, 1.3, 0.3), (2.5, -2.3, 0.3), 0.52), ((4.3, 1.5, 0.5), (4.3, -1.5, 0.5), 0.3)]
    w2 = m.part("wing_2")
    q = wing(s2, skins(9), flaps=(0,))
    w2.add(q, True)
    dress(w2, q, [((3.3, 0.35, 5), U, hatch(0.7, 0.7)), ])
    w2.add(band(q, s2, 0, 0.8, 0.18), True)
    for i in range(4):
        y = 1.45 - i * 0.76
        f = [((4.15, y, 0.5), (4.15, y - 0.68, 0.5), 0.24), ((6.1 - i * 0.26, y + 0.35 - i * 0.55, 1.05 - i * 0.24), (6.1 - i * 0.26, y - 0.03 - i * 0.55, 1.05 - i * 0.24), 0.08)]
        w2.add([wing(f, skins(0)), edge_glow(f, r=0.022)], True)

    # ---- tails
    t0 = m.part("tail_0")
    f0 = [((1.2, -4.0, 0.95), (1.2, -5.6, 0.95), 0.26, (1, 0, -0.6)), ((2.55, -5.3, 2.75), (2.55, -6.3, 2.75), 0.1, (1, 0, -0.6))]
    f1 = [((1.25, -4.7, 0.76), (1.25, -5.6, 0.76), 0.2), ((2.6, -6.05, 0.42), (2.6, -6.5, 0.42), 0.07)]
    q = wing(f0, skins(9), flaps=(0,))
    for k in (1, -1):
        t0.add(band(q, f0, 0, 0.62, 0.22, side=k) + band(q, f0, 0, 0.78, 0.1, side=k), True)
    t0.add([q, edge_glow(f0), wing(f1, skins(0)), edge_glow(f1, r=0.025)], True)
    t1 = m.part("tail_1")
    f2 = [((1.2, -4.1, 0.95), (1.2, -5.7, 0.95), 0.26, (1, 0, 0)), ((1.5, -5.2, 2.6), (1.5, -6.3, 2.6), 0.18, (1, 0, 0))]
    f3 = [((0, -4.9, 2.78), (0, -6.2, 2.78), 0.22), ((1.5, -5.2, 2.62), (1.5, -6.3, 2.62), 0.18), ((2.6, -6.0, 2.2), (2.6, -6.5, 2.2), 0.07)]
    t1.add([wing(f2, skins(9), flaps=(0,)), wing(f3, skins(1)), edge_glow(f3)], True)

    m.pair("engine", 0, (NX, -4.0, NZ))
    m.empty("cockpit", (0, 1.7, 1.1))
    m.empty("ramp", (0, -2.3, -1.28))
    return m
