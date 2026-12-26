"""Wraith, 15 m stolen Constabulary prototype. Everything on it is a blade. From behind the two slanted nozzles are eyes,
the caged shard is the slit pupil between them and the ramp is the mouth. Shares its visor and shield plates with the Lancer."""
from shipkit import *


def prof(w, zt, zm, zb, ridge=0.26):
    return [(0, zt), (w * ridge, zt - 0.05), (w * 0.78, zm + (zt - zm) * 0.42), (w, zm), (w * 0.84, zm + (zb - zm) * 0.5), (w * 0.56, zb), (0, zb)]


EX, EZ, ROLL = 2.55, 0.18, 17


def build():
    m = Model("wraith", 15.0, {"Paint": "3d4460", "Paint2": "7a5cff", "Glow": "ff3b6b"})
    body = m.part("Body")

    rear = [(0, 0.92), (0.5, 0.88), (1.15, 0.45, 0.3), (1.42, 0.0, 0.8), (1.34, -0.75, 1.5), (0.95, -1.36, 2.0), (0, -1.36, 2.0)]
    lip = [(0, 0.46), (0.5, 0.46), (1.0, 0.36, 0.3), (1.08, -0.05, 0.8), (1.06, -0.95, 1.6), (0.92, -1.14, 1.82), (0, -1.14, 1.82)]
    deep = [(p[0], p[1]) for p in lip]
    st = [(5.0, prof(0.42, 0.1, -0.16, -0.42)), (3.4, prof(0.95, 0.62, -0.08, -0.82)), (1.6, prof(1.42, 1.02, 0.0, -1.2)), (-0.6, prof(1.62, 1.2, 0.02, -1.4)),
          (-3.0, prof(1.6, 1.12, 0.02, -1.4)), (-5.3, rear), (-5.25, lip), (0.9, deep)]

    def mats(s, k):
        if s >= 5: return "Trim"
        if s in (0, 1) and k == 1: return "Glass"
        return "Paint2" if (k == 0 and s < 4) else ("Trim" if k == 5 else "Paint")
    h = hull(st, mats, capmat=("Trim", "Trim"))
    h.bevel(0.05, 1, 16)
    h.panel(lambda s, k, f: s in (0, 1) and k == 1, 0.05, -0.03, "Trim")
    for sel in (lambda s, k, f: s == 2 and k == 1, lambda s, k, f: s == 3 and k == 1, lambda s, k, f: s == 4 and k == 1, lambda s, k, f: s in (0, 1) and k == 2,
                lambda s, k, f: s in (0, 1) and k == 3, lambda s, k, f: s in (2, 3) and k == 5, lambda s, k, f: s in (2, 3) and k == 0):
        h.panel(sel, 0.05, -0.03)
    body.add(h)
    body.add(on(h.surface((0.72, 1.75, 5), (0, 0, -1)), slab(0.08, 0.9, 0, "Glow", 0.02)), True)

    # engines: slanted flat ducts with knife intakes
    def duct(y, w, hh, rake=0.0):
        return rrect((0, y, 0), w, hh, hh * 0.3, ROLL, rake)
    nac = loft([duct(-0.8, 1.2, 0.4), duct(1.5, 1.5, 0.52, 1.1), duct(1.75, 1.62, 0.62, 1.1), duct(1.35, 1.8, 0.8, 1.1), duct(-0.4, 2.15, 1.06), duct(-3.4, 2.2, 1.12), duct(-4.3, 2.16, 1.1), duct(-5.2, 2.08, 1.0), duct(-5.3, 1.7, 0.7)],
               lambda s, k: ["Rubber", "Trim", "Paint2", "Paint", "Paint", "Paint2", "Paint", "Trim"][s], capmat="Trim")
    nac.bevel(0.05, 1, 24)
    nac.panel(lambda s, k, f: s == 4 and k in (7, 0, 6), 0.05, -0.03, each=True)
    nac.panel(lambda s, k, f: s == 4 and k in (2, 3, 4), 0.05, -0.03, each=True)
    nac.panel(lambda s, k, f: s == 6, 0.05, -0.03, each=True)
    body.add(nac.move(EX, 0, EZ), True)
    for i in range(5):  # blades deep in the throat
        x = (i - 2) * 0.24
        body.add(box((0.05, 0.5, 0.52), (x, -0.45, x * math.tan(math.radians(ROLL))), "Metal", 0).move(EX, 0, EZ), True)
    U, S, D = (0, 0, -1), (-1, 0, 0), (0, 0, 1)
    dress(body, nac, [((EX + 0.62, -2.0, 5), U, stripe(0.12, 2.2)), ((EX + 0.45, 0.35, 5), U, hatch(0.42, 0.6)), ((EX - 0.4, 0.2, 5), U, hatch(0.4, 0.5)), ((EX + 0.2, -4.75, 5), U, hatch(0.8, 0.4)),
                      ((EX, -1.6, -5), D, hatch(0.9, 0.9)), ((EX + 0.1, -3.0, -5), D, blister(0.4, 1.6, 0.16))])
    dress(body, h, [((1.0, -1.6, 5), U, hatch(0.4, 0.8)), ((0.95, -2.7, 5), U, vent(0.44, 0.6, 4, 0.05)), ((6, 2.6, -0.4), S, hatch(0.3, 0.8)), ((0.6, -1.2, -5), D, hatch(0.5, 1.2))])
    noz = slot_nozzle(2.0, 0.94, 1.5, 0.28, roll=ROLL)
    noz.panel(lambda s, q, f: s == 6 or q == CAP1, 0.03, 0.0, "Rubber")
    body.add(noz.move(EX, -6.6, EZ), True)
    for i in range(4):  # vanes across the slot
        x = (i - 1.5) * 0.42
        body.add(box((0.05, 0.5, 0.66), (x, -6.22, x * math.tan(math.radians(ROLL))), "Metal", 0).move(EX, 0, EZ), True)
    body.add(box((0.9, 4.6, 0.9), (1.5, -2.4, 0.0), "Trim", 0.06, front=(1, 0.4), back=(1, 0.6)), True)
    for i in range(3):
        body.add(on(nac.surface((EX - 0.1, -1.05 - i * 0.78, 5), (0, 0, -1)), vent(1.0, 0.5, 3)), True)

    # shoulder shields, straight off the Lancer line
    sh = petal(2, 44, [(3.0, 1.06), (1.4, 1.5), (-0.5, 1.68)], 0.1, lambda s, k: "Paint", 3)
    sh.panel(lambda s, k, f: k in (0, 1, 2) and s in (0, 1), 0.06, -0.025, "Trim")
    body.add(sh, True)

    # the shard, gripped by four talons
    SY, SZ = -6.15, 0.95
    m.part("shard", (0, SY, SZ)).add([p.move(0, SY, SZ) for p in shard(2.6, 0.46, 23, 5, 3)])
    body.add(box((0.8, 1.3, 0.62), (0, -4.85, 0.86), "Trim", 0.08, front=(0.7, 0.4), back=(0.8, 0.9)))
    for a in (45, 135, 225, 315):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        body.add(claw([(c * 0.32, -5.2, SZ + s * 0.26), (c * 0.72, -5.75, SZ + s * 0.68), (c * 0.74, -6.5, SZ + s * 0.72), (c * 0.42, -7.15, SZ + s * 0.42), (c * 0.1, -7.42, SZ + s * 0.1)], 0.13, "Metal", 0.6))
    # guns in cheek slots, missiles in the belly
    for i, (x, z) in enumerate(((1.62, -0.42), (2.05, -0.36))):
        body.add([p.move(x, 3.2 - i * 0.5, z) for p in gun(2.4, 0.085, body=0.36)], True)
    body.add(box((1.1, 1.9, 0.5), (1.72, 1.0, -0.42), "Trim", 0.07, front=(0.7, 0.6)), True)
    for i, at in enumerate(((-2.05, 2.7, -0.36), (-1.62, 3.2, -0.42), (1.62, 3.2, -0.42), (2.05, 2.7, -0.36))):
        m.empty("gun_%d" % i, at)
    body.add([p.move(1.9, 0.4, -0.78) for p in rack(2, 0.7, 0.34, 2.2)], True)
    m.pair("missile", 0, (1.9, 0.5, -0.78))
    body.add(slab(0.1, 2.2, 0, "Glow", 0.02).rot("X", 180).move(0.55, -0.9, -1.38), True)
    body.add([p.move(0.28, -2.6, 1.1) for p in antenna(0.7, 1.1)], True)

    hinge = Vector((0, -3.42, -1.2))
    top = Vector((0, -5.22, 0.42)) - hinge
    d = m.part("door", hinge)
    d.add([p.rot("X", -math.degrees(math.atan2(top.z, -top.y))).move(*hinge) for p in door(2.0, top.length, 0.1, 3, "Paint", "Paint2")])
    for x in (-0.5, 0.5):
        body.add(box((0.06, 3.4, 0.03), (x, -2.2, 0.45), "LightRear", 0))
    body.add(slab(0.12, 0.7, 0, "LightRear", 0.03).rot("X", 90).rot("Y", 26).move(1.24, -4.72, 0.0), True)

    g = m.part("gear")
    g.add(leg((0, 3.1, -0.7), (0, 3.5, -3.0), 0.12, 0.75, 1, knee=(0, -0.5, 0)))
    g.add(leg((1.5, -1.5, -0.9), (2.1, -1.4, -3.0), 0.14, 0.8, 2, knee=(0.2, -0.5, 0), spread=40), True)

    # ---- noses
    def blade_mats(s, k):
        return "Trim" if k == 3 else "Paint"
    n0 = m.part("nose_0")  # mandibles around a sunken red eye
    for x0, x1, y1 in ((0.95, 0.42, 7.5),):
        q = loft([rrect((x0, 2.6, -0.12), 0.7, 0.62, 0.18), rrect((x0 + 0.16, 4.4, -0.14), 0.52, 0.52, 0.15), rrect((x0 - 0.04, 6.0, -0.2), 0.34, 0.36, 0.1), rrect((x1, y1, -0.3), 0.05, 0.1, 0.02)],
                 lambda s, k: "Paint2" if s == 2 else "Paint")
        q.bevel(0.035, 1, 24)
        q.panel(lambda s, k, f: s == 1 and k in (7, 0, 1), 0.04, -0.02)
        n0.add(q, True)
        n0.add(strip([(x0 - 0.12, 4.4, -0.14), (x0 - 0.21, 6.0, -0.2)], 0.09, 0.09), True)
    n0.add(hull([(4.9, prof(0.46, 0.14, -0.16, -0.46)), (5.5, prof(0.34, 0.0, -0.18, -0.38)), (5.62, prof(0.26, -0.06, -0.18, -0.32))], "Trim").bevel(0.02))
    n0.add(slab(0.42, 0.12, 0.03, "LightRear", 0.03).rot("X", -90).move(0, 5.62, -0.19))
    n1 = m.part("nose_1")  # one long chisel
    q = hull([(4.9, prof(0.47, 0.15, -0.16, -0.47)), (6.0, prof(0.4, -0.04, -0.2, -0.42)), (7.5, prof(0.12, -0.26, -0.3, -0.36))], lambda s, k: "Paint2" if s == 1 or k == 0 else "Paint")
    q.panel(lambda s, k, f: s == 0 and k in (1, 2), 0.04, -0.02)
    n1.add(q.bevel(0.03, 1, 18))
    cs = [((0.4, 6.4, -0.2), (0.4, 4.9, -0.2), 0.18), ((1.7, 4.6, -0.35), (1.7, 4.0, -0.35), 0.06)]
    n1.add([wing(cs, blade_mats), edge_glow(cs, r=0.025)], True)
    n1.add(on(q.surface((3, 5.6, -0.08), (-1, 0, 0)), slab(0.1, 0.7, 0.03, "LightFront", 0.03)), True)

    # ---- wings
    thin = [(0.0, 0.04), (0.16, 0.6), (0.5, 1.0), (1.0, 0.14), (1.0, -0.14), (0.5, -0.8), (0.16, -0.5), (0.0, -0.04)]

    def skins(tip):
        return lambda s, k: "Paint2" if s >= tip else ("Trim" if k in (3, 0, 7) else "Paint")

    def blade(secs, tip=9, flaps=(0,), r=0.035):
        return [wing(secs, skins(tip), profile=thin, flaps=flaps), edge_glow(secs, r=r)]
    UP = (0, 0, -1)
    zr = EZ + 0.33
    def socket(p):
        p.add(box((0.3, 3.8, 0.5), (3.52, -2.0, zr), "Trim", 0.06, front=(0.6, 0.4), back=(0.7, 0.5)), True)
    w = m.part("wing_0")
    socket(w)
    w.add(blade([((3.5, 0.9, zr), (3.5, -4.4, zr), 0.46), ((5.0, -1.4, 0.75), (5.0, -4.3, 0.75), 0.32), ((6.2, -3.7, 0.55), (6.2, -5.4, 0.55), 0.18), ((7.1, -6.6, -0.1), (7.1, -7.2, -0.1), 0.06)], 2, (0, 1)), True)
    s0 = [((3.5, 0.9, zr), (3.5, -4.4, zr), 0.46), ((5.0, -1.4, 0.75), (5.0, -4.3, 0.75), 0.32), ((6.2, -3.7, 0.55), (6.2, -5.4, 0.55), 0.18)]
    sk = wing(s0, profile=thin, flaps=(0, 1))
    w.add(band(sk, s0, 1, 0.45, 0.24) + band(sk, s0, 1, 0.68, 0.1), True)
    dress(w, sk, [((4.2, -1.3, 5), UP, hatch(0.5, 0.6)), ((4.1, -3.4, 5), UP, hatch(0.6, 0.5))])
    w = m.part("wing_1")
    socket(w)
    w.add(blade([((3.5, 0.2, zr), (3.5, -4.6, zr), 0.46), ((5.4, 0.3, 0.8), (5.4, -2.6, 0.8), 0.3), ((7.2, 2.9, 1.15), (7.2, 2.1, 1.15), 0.07)], 1, (0,)), True)
    w = m.part("wing_2")
    socket(w)
    a = [((3.5, 1.4, zr), (3.5, -4.6, zr), 0.46), ((6.0, -1.6, 0.95), (6.0, -4.8, 0.95), 0.26)]
    b = [((5.95, -1.6, 0.98), (5.95, -4.8, 0.98), 0.26, (1, 0, 0.3)), ((6.9, -4.6, -1.7), (6.9, -5.7, -1.7), 0.07, (1, 0, 0.3))]
    w.add(blade(a) + blade(b, 0, ()), True)

    # ---- tails
    t = m.part("tail_0")
    t.add(blade([((2.5, -3.2, 0.72), (2.5, -6.0, 0.72), 0.26, (1, 0, -0.45)), ((3.2, -5.0, 2.1), (3.2, -6.7, 2.1), 0.18, (1, 0, -0.45)), ((3.9, -6.9, 3.4), (3.9, -7.5, 3.4), 0.06, (1, 0, -0.45))], 1), True)
    t = m.part("tail_1")  # a crown of claws closing over the shard
    t.add(blade([((2.5, -3.4, 0.72), (2.5, -6.0, 0.72), 0.28, (1, 0, -0.2)), ((2.75, -4.8, 2.0), (2.75, -6.7, 2.0), 0.2, (1, 0, 0.1)), ((2.1, -6.1, 3.1), (2.1, -7.1, 3.1), 0.12, (1, 0, 0.9)), ((1.0, -7.1, 3.5), (1.0, -7.5, 3.5), 0.05, (0.4, 0, 1))], 2, (0,)), True)
    t.add(blade([((3.2, -4.4, 0.0), (3.2, -6.2, 0.0), 0.2, (1, 0, 0.6)), ((3.7, -6.4, -1.5), (3.7, -7.1, -1.5), 0.06, (1, 0, 0.6))], 0, ()), True)

    m.pair("engine", 0, (EX, -6.6, EZ))
    m.empty("cockpit", (0, 2.4, 0.5))
    m.empty("ramp", hinge)
    return m
