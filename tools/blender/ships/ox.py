"""Ox, 24 m armed hauler. An honest truck with bull shoulders: two big engines carried high, two more down at the front, a slatted
tailgate you can see the car through, open ribs along the hold, and a lump of lift rock slung in a gantry on the roof."""
from shipkit import *


def prof(w, zt, zb, deck=0.7, belly=0.8, ch=0.72):
    h = zt - zb
    return [(0, zt), (w * deck, zt), (w, zb + h * ch), (w, zb + h * 0.22), (w * belly, zb), (0, zb)]


EX, EZ = 3.85, 2.45      # shoulder engines
FX, FZ = 3.75, -0.55     # fore engines
FLOOR, CEIL, HW = -1.62, 1.72, 1.86


def nacelle(r, y0, y1, ring=0.8, sides=16, power=2.6):
    c = lambda y, k, rake=0.0: [v + Vector((0, -rake * v.z, 0)) for v in circle((0, y, 0), r * k, sides, None, power)]
    l = y0 - y1
    n = loft([c(y0 - r * 0.9, 0.6), c(y0 - 0.1, 0.76, 0.2), c(y0, 0.86, 0.2), c(y0 - 0.12, 0.94, 0.2), c(y0 - l * 0.16, 1.0), c(y0 - l * 0.6, 1.04), c(y0 - l * 0.74, 1.04), c(y1 + 0.1, 0.92), c(y1, 0.7)],
             lambda s, k: ["Rubber", "Metal", "Metal", "Paint2", "Paint", "Paint2", "Paint", "Trim"][s], capmat="Trim")
    n.bevel(0.05, 1, 32)
    q = sides // 4
    for a in range(4):
        n.panel(lambda s, k, f: s == 4 and a * q <= k < (a + 1) * q, 0.06, -0.035)
    n.panel(lambda s, k, f: s == 6, 0.045, -0.03, "Trim", each=True)
    return n


def build():
    m = Model("ox", 24.0)
    body = m.part("Body")

    # head: cab and engine room
    h = hull([(10.7, prof(1.55, 0.55, -1.2)), (9.5, prof(2.05, 1.1, -1.62)), (8.7, prof(2.2, 1.35, -1.7)), (7.3, prof(2.3, 2.75, -1.78, 0.62)), (6.6, prof(2.45, 3.0, -1.8, 0.66)), (4.2, prof(2.6, 3.0, -1.85, 0.66)),
              (1.6, prof(2.45, 2.5, -1.9, 0.72)), (0.2, prof(2.3, 2.3, -1.9, 0.74))], lambda s, k: "Glass" if s == 2 and k in (0, 1) else ("Paint2" if s == 4 or k == 4 else "Paint"), capmat="Trim")
    h.bevel(0.09, 1, 22)
    h.panel(lambda s, k, f: s == 2 and k == 0, 0.09, -0.05, "Trim", each=True)
    h.panel(lambda s, k, f: s == 2 and k == 1, 0.09, -0.05, "Trim")
    for sel in (lambda s, k, f: s in (0, 1) and k == 0, lambda s, k, f: s in (1, 2) and k in (2, 3), lambda s, k, f: s == 5 and k in (0,), lambda s, k, f: s == 5 and k == 2,
                lambda s, k, f: s in (3,) and k == 1, lambda s, k, f: s == 6 and k in (0, 1), lambda s, k, f: s in (5, 6) and k == 4, lambda s, k, f: s == 6 and k == 2):
        h.panel(sel, 0.07, -0.04)
    body.add(h)
    U, S, D = (0, 0, -1), (-1, 0, 0), (0, 0, 1)
    dress(body, h, [((1.2, 9.2, 6), U, vent(0.9, 0.7, 5, 0.07)), ((9, 9.0, 0.1), S, hatch(0.7, 0.8)), ((9, 3.0, 1.0), S, hatch(0.9, 1.3)), ((9, 3.0, -0.5), S, vent(0.6, 1.2, 5, 0.06)), ((1.0, 2.0, 6), U, hatch(0.9, 1.0)), ((9, 6.3, 0.9), S, grab(0.6, 0.12)),
                    ((9, 1.0, 0.6), S, stripe(0.5, 0.7, skew=0.15)), ((1.2, 5.3, 6), U, hatch(0.8, 0.6))])
    # side windows, brow lamps, door steps
    body.add(on(h.surface((8, 7.35, 1.35), (-1, 0, 0)), lens([(0.42, 0.75), (0.42, -0.6), (-0.4, -0.6), (-0.4, 0.95)], "Glass", 0.07, 0.04)), True)
    body.add(box((3.6, 0.5, 0.26), (0, 7.0, 3.02), "Trim", 0.06, front=(0.95, 0.6)))
    for x in (-1.35, -0.45, 0.45, 1.35):
        body.add(lamp(0.15, depth=0.2).move(x, 7.32, 3.02))
    body.add(on(h.surface((8, 5.2, 0.6), (-1, 0, 0)), slab(1.5, 1.9, 0.1, "Paint2", 0.05, 0.03)), True)
    for i in range(3):
        body.add(box((0.5, 0.7, 0.07), (2.6 - i * 0.05, 5.0 - i * 0.05, -0.75 - i * 0.36), "Trim", 0.02), True)

    # hold: floor, roof, and open ribs you can see the car through
    Y0, Y1 = 0.4, -10.2
    ym, yl = (Y0 + Y1) / 2, Y0 - Y1
    body.add(box((4.5, yl, 0.3), (0, ym, FLOOR - 0.15), "Trim", 0.06))
    body.add(box((3.0, yl - 1, 0.2), (0, ym, FLOOR - 0.34), "Paint2", 0.05))
    r = loft([[Vector((x, y, z)) for x, z in ((1.6, 2.32), (2.28, 1.95), (2.28, CEIL - 0.22), (1.9, CEIL - 0.22), (1.75, CEIL), (-1.75, CEIL), (-1.9, CEIL - 0.22), (-2.28, CEIL - 0.22), (-2.28, 1.95), (-1.6, 2.32))]
              for y in (Y0, Y0 - 2.6, Y0 - 5.3, Y0 - 8.0, Y1)], lambda s, k: "Paint" if k in (0, 1, 7, 8, 9) else "Trim")
    r.bevel(0.06, 1, 24)
    r.panel(lambda s, k, f: k == 9, 0.07, -0.04, each=True)
    r.panel(lambda s, k, f: k in (0, 8), 0.06, -0.03, each=True)
    body.add(r)
    for i in range(5):
        y = Y0 - 0.1 - i * (yl - 0.5) / 4
        last = i == 4
        body.add(box((0.46, 0.5 if not last else 0.7, CEIL - FLOOR + 0.1), (2.1, y - (0.02 if last else 0), (CEIL + FLOOR) / 2), "Paint2" if last else "Trim", 0.07), True)
        if i < 4:
            y2 = y - (yl - 0.5) / 4
            body.add(box((0.24, y - y2, 1.0), (2.12, (y + y2) / 2, FLOOR + 0.48), "Paint", 0.05), True)
            body.add(box((0.06, (y - y2) * 0.62, 0.5), (2.25, (y + y2) / 2, FLOOR + 0.5), "Paint2" if i % 2 else "Paint", 0.02), True)
            body.add(tube([(2.07, y, FLOOR + 0.95), (2.07, y2, CEIL - 0.15)], 0.06, 6), True)
            body.add(tube([(2.15, y2, FLOOR + 0.95), (2.15, y, CEIL - 0.15)], 0.06, 6), True)
    # rear portal: a lit frame
    body.add(box((4.9, 0.6, 0.55), (0, Y1 + 0.05, 2.02), "Paint2", 0.08))
    body.add(slab(2.4, 0.16, 0.03, "Glow", 0.04).rot("X", 90).move(0, Y1 - 0.25, 2.05))
    body.add(slab(0.3, 1.0, 0.05, "LightRear", 0.05, bed=0.2).rot("X", 90).move(2.1, Y1 - 0.2, 0.75), True)
    for x in (-1.0, 1.0):
        body.add(box((0.1, yl - 1.4, 0.05), (x, ym - 0.2, CEIL - 0.01), "LightFront", 0))
    body.add(box((HW * 2, 0.2, CEIL - FLOOR), (0, Y0 - 0.2, (CEIL + FLOOR) / 2), "Metal", 0))
    for sz, at, mt in (((1.3, 1.3, 1.2), (-0.95, -0.7, FLOOR + 0.6), "CargoA"), ((1.1, 1.2, 0.9), (0.6, -0.65, FLOOR + 0.45), "CargoB"), ((0.9, 0.9, 0.7), (0.55, -0.6, FLOOR + 1.24), "CargoC")):
        c = box(sz, at, mt, 0.0)
        c.panel(None, 0.07, -0.04, mt, each=True)
        body.add(c)

    hinge = Vector((0, -10.42, FLOOR + 0.02))
    d = m.part("door", hinge)
    L = 2.5
    for x in (-1.58, 1.58):
        d.add(box((0.24, L, 0.2), (x, -L / 2, 0), "Trim", 0.04))
    for i in range(5):
        d.add(box((3.1, 0.3, 0.14), (0, -0.24 - i * 0.51, 0.015), "Paint2" if i % 2 else "Paint", 0.03))
    for p in [d]:
        bmesh.ops.transform(p.bm, matrix=Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-84), 4, "X"), verts=p.bm.verts[:])

    for x in (1.35, 1.82):
        body.add(lathe([(0.15, -0.2), (0.15, 0.2)], 8, "Metal", (x, hinge.y + 0.12, hinge.z), axis="X"), True)

    # shoulder engines on box pylons
    n = nacelle(1.4, 0.4, -9.6)
    body.add(n.move(EX, 0, EZ), True)
    body.add([p.scale(1.0, 1.0, 1.0).move(EX, -0.5, EZ) for p in fan(1.08, 11)], True)
    body.add(nozzle(1.3, 2.0).move(EX, -11.2, EZ), True)
    for y in (-2.2, -7.2):
        body.add(box((2.0, 1.9, 0.7), (2.5, y, 2.2), "Paint2", 0.1, front=(1, 0.7), back=(1, 0.7)), True)
    for i in range(3):
        body.add(on(n.surface((EX, -1.9 - i * 1.15, 9), (0, 0, -1)), vent(0.9, 0.8, 4, 0.08)), True)
    dress(body, n, [((9, -3.0, EZ - 0.1), S, hatch(0.8, 1.0)), ((EX + 0.75, -3.4, 9), U, stripe(0.14, 3.6)), ((EX - 0.75, -3.4, 9), U, stripe(0.14, 3.6)), ((EX, -4.0, -9), D, blister(0.6, 3.4, 0.24)), ((EX, -1.6, -9), D, hatch(0.8, 0.8))])
    # fore engines
    n2 = nacelle(1.02, 8.2, 3.4)
    body.add(n2.move(FX, 0, FZ), True)
    body.add([p.move(FX, 7.55, FZ) for p in fan(0.8, 9)], True)
    body.add(nozzle(0.92, 1.4).move(FX, 2.2, FZ), True)
    body.add(box((1.2, 2.4, 0.6), (2.75, 5.6, FZ), "Trim", 0.08, front=(1, 0.6), back=(1, 0.6)), True)
    m.pair("engine", 0, (EX, -11.2, EZ))
    m.pair("engine", 2, (FX, 2.2, FZ))

    # gantry and the rock
    SY, SZ = -6.2, 4.0
    m.part("shard", (0, SY, SZ)).add([p.move(0, SY, SZ) for p in shard(4.2, 0.92, 8, 7, 3)])
    for y in (SY + 1.75, SY - 1.75):
        body.add([tube([(1.75, y, 2.1), (1.3, y, 3.9), (0.6, y, 5.0), (-0.6, y, 5.0), (-1.3, y, 3.9), (-1.75, y, 2.1)], 0.14, 6, "Paint2")])
        body.add(box((0.5, 0.6, 0.3), (1.72, y, 2.35), "Trim", 0.05), True)
        body.add(tube([(0, y, 5.0), (0, y * 0.55 + SY * 0.45, 4.55)], 0.07, 6, "Metal"))
    body.add(box((0.24, 4.3, 0.28), (0, SY, 5.05), "Trim", 0.05))
    body.add([p.move(0, SY, SZ) for p in cage(4.3, 1.05, 2, 0, 0.09)])
    for sx in (-1, 1):
        for y in (SY + 1.45, SY - 1.45):
            body.add(tube([(sx * 1.02, y, SZ), (sx * 1.3, y + (0.3 if y > SY else -0.3), SZ - 0.1)], 0.08, 6))
    body.add(box((0.5, 0.5, 0.36), (0, SY + 0.4, 5.25), "Trim", 0.05))
    body.add(lamp(0.12, "Glow", depth=0.2).rot("X", 90).move(0, SY + 0.4, 5.5))

    # guns: two on the chin, two over the fore engines. missiles on the shoulders
    body.add([p.move(2.5, 10.9, -1.2) for p in gun(3.0, 0.13, 2, 0.8, spread=0.32)], True)
    body.add(lathe([(0.55, -0.35), (0.62, 0.0), (0.5, 0.3)], 12, "Trim", (FX, 6.2, FZ + 1.25), axis="Z"), True)
    body.add([p.move(FX, 8.9, FZ + 1.45) for p in gun(3.6, 0.13, 2, 0.75, spread=0.34)], True)
    for i, at in enumerate(((-FX, 8.9, FZ + 1.45), (-2.5, 10.9, -1.2), (2.5, 10.9, -1.2), (FX, 8.9, FZ + 1.45))):
        m.empty("gun_%d" % i, at)
    body.add([p.rot("X", 8).move(2.0, 5.6, 3.3) for p in rack(6, 1.35, 0.85, 2.4)], True)
    m.pair("missile", 0, (2.0, 5.7, 3.3))
    body.add([p.move(1.0, 3.3, 2.85) for p in antenna(1.7, 0.4, 0.05)])
    body.add([p.move(1.35, 3.0, 2.8) for p in antenna(1.1, 0.4, 0.04)])

    g = m.part("gear")
    for y in (4.4, -7.6):
        g.add([tube([(1.9, y, -1.7), (2.5, y - 0.1, -2.3)], [0.34, 0.28], 8, "Trim"), tube([(2.5, y - 0.1, -2.25), (2.6, y - 0.1, -2.8)], 0.17, 8, "Metal"),
               lathe([(0.36, 0.42), (0.62, 0.2), (0.7, 0.1)], 10, "Trim", (2.6, y - 0.1, -3.0), axis="Z"), lathe([(0.64, 0.12), (0.66, 0.0)], 10, "Rubber", (2.6, y - 0.1, -3.0), axis="Z")], True)

    # ---- noses
    def horn(p, path, r):
        p.add(tube(path, [r * (1 - 0.86 * i / (len(path) - 1)) for i in range(len(path))], 8, "Metal"), True)
    n0 = m.part("nose_0")   # horns and a bull bar
    n0.add(hull([(10.5, prof(1.62, 0.62, -1.26)), (11.3, prof(1.5, 0.36, -1.1)), (11.6, prof(1.2, 0.05, -0.85))], lambda s, k: "Paint2" if s else "Paint").bevel(0.07, 1, 24))
    for x in (0.35, 0.95):
        n0.add(tube([(x, 10.6, 0.6), (x, 11.5, 0.45), (x, 11.9, -0.1), (x, 11.8, -0.9), (x, 11.0, -1.3)], 0.08, 6, "Trim"), True)
    for z in (0.12, -0.6):
        n0.add(tube([(-1.5, 11.35, z), (-0.9, 11.88, z), (0.9, 11.88, z), (1.5, 11.35, z)], 0.08, 6, "Trim"))
    n0.add(lamp(0.24, depth=0.2).move(0.65, 11.68, -0.35), True)
    n0.add(box((0.9, 0.9, 0.8), (2.0, 8.7, 1.3), "Trim", 0.08), True)
    horn(n0, [(2.2, 8.7, 1.5), (3.3, 8.9, 1.7), (3.95, 9.7, 2.0), (4.05, 10.9, 2.7), (3.75, 11.9, 3.6)], 0.4)
    n1 = m.part("nose_1")   # snow plough
    pl = loft([[Vector((x, y, z)) for x, y, z in ((s * 2.05, 10.85, 0.5), (s * 2.05, 11.02, 0.5), (s * 2.3, 11.1, -1.95), (s * 2.3, 10.9, -1.95))] if s else
               [Vector((0, 11.55, 0.85)), Vector((0, 11.75, 0.85)), Vector((0, 12.0, -2.15)), Vector((0, 11.78, -2.15))] for s in (-1, 0, 1)], lambda s, k: "Paint2")
    pl.panel(lambda s, k, f: k == 1, 0.16, -0.05, "Trim", each=True)
    n1.add(pl.bevel(0.04, 1, 28))
    n1.add(hull([(10.5, prof(1.62, 0.62, -1.26)), (10.95, prof(1.3, 0.4, -1.1)), (11.3, prof(0.5, 0.2, -0.9))], "Trim").bevel(0.05))
    for z in (0.1, -1.0):
        n1.add(tube([(1.2, 10.3, z), (1.75, 11.0, z)], 0.14, 6), True)
    n1.add([box((0.5, 0.5, 0.5), (1.5, 9.9, 1.0), "Trim", 0.06), lamp(0.22, depth=0.2).move(1.5, 10.2, 1.0)], True)

    # ---- wings
    def skins(tip):
        return lambda s, k: "Paint2" if s >= tip or k in (0, 6, 7) else ("Trim" if k == 3 else "Paint")

    def socket(p):
        p.add(box((0.5, 5.0, 0.9), (EX + 1.42, -4.6, EZ), "Trim", 0.1, front=(0.8, 0.6), back=(0.8, 0.6)), True)
    w = m.part("wing_0")
    socket(w)
    s0 = [((5.4, -2.0, EZ), (5.4, -7.2, EZ), 0.85), ((7.9, -3.4, EZ - 0.1), (7.9, -7.2, EZ - 0.1), 0.6)]
    s1 = [((7.8, -3.2, EZ + 0.55), (7.8, -7.0, EZ + 0.55), 0.3, (1, 0, 0.1)), ((7.95, -3.4, EZ - 0.3), (7.95, -7.5, EZ - 0.3), 0.5, (1, 0, 0.1)), ((8.5, -5.6, EZ - 2.6), (8.5, -8.2, EZ - 2.6), 0.18, (1, 0, 0.1))]
    q = wing(s0, skins(9), flaps=(0,))
    w.add(band(q, s0, 0, 0.6, 0.34) + band(q, s0, 0, 0.78, 0.13), True)
    dress(w, q, [((6.2, -5.9, 9), U, hatch(1.0, 0.7)), ((6.4, -4.6, -9), D, blister(0.5, 2.6, 0.26))])
    w.add([q, edge_glow(s0, r=0.06), wing(s1, skins(1)), edge_glow(s1, r=0.05)], True)
    w = m.part("wing_1")    # radiator sails
    socket(w)
    for i in range(3):
        x = 5.5 + i * 1.75
        z = EZ + 0.1 + i * 0.85
        rad = box((1.62, 5.2 - i * 0.5, 0.14), (0, 0, 0), "Trim", 0.03)
        w.add([q.rot("Y", -26).move(x + 0.78, -4.7 - i * 0.35, z + 0.4) for q in [rad] + [box((1.5, 0.62, 0.2), (0, (j - 2.5) * 0.8 * (1 - i * 0.08), 0), "Paint2" if i == 2 else "Paint", 0.03) for j in range(6)]], True)
    w.add(tube([(5.3, -4.7, EZ), (7.6, -5.1, EZ + 1.15), (10.45, -5.4, EZ + 2.6)], [0.2, 0.15, 0.08], 6, "Metal"), True)
    w.add(strip([(10.55, -3.4, EZ + 2.55), (10.55, -7.5, EZ + 2.55)], 0.12, 0.12), True)
    w = m.part("wing_2")    # saddle tanks in strapped cradles
    socket(w)
    TX, TZ = 6.75, EZ - 0.75
    for y in (-2.7, -6.7):
        w.add(box((1.6, 0.8, 0.5), (5.9, y, EZ - 0.2), "Trim", 0.09), True)
        w.add(lathe([(1.24, -0.2), (1.24, 0.2), (1.1, 0.2), (1.1, -0.2), (1.24, -0.2)], 14, "Trim", (TX, y, TZ), cap=(False, False)), True)
    tk = lathe([(0.35, 1.0), (0.85, 0.75), (1.12, 0.1), (1.14, -2.0), (1.14, -5.4), (1.14, -7.4), (1.12, -9.0), (0.85, -9.7), (0.35, -10.0)], 14,
               lambda s, k: "Paint2" if s in (0, 1, 6, 7) else "Paint", axis="Y")
    tk.panel(lambda s, k, f: s in (2, 4) and k % 7 < 6, 0.07, -0.035)
    w.add(tk.move(TX, 0, TZ), True)
    f = [((TX + 0.9, -6.4, TZ), (TX + 0.9, -9.3, TZ), 0.3), ((TX + 2.3, -8.6, TZ - 0.35), (TX + 2.3, -10.0, TZ - 0.35), 0.12)]
    w.add([wing(f, skins(0)), edge_glow(f, r=0.05)], True)
    w.add(slab(0.5, 0.18, 0.04, "LightRear", 0.04).rot("X", 90).move(TX, -10.0, TZ), True)

    # ---- tails
    t = m.part("tail_0")
    f = [((EX, -5.4, EZ + 1.25), (EX, -9.6, EZ + 1.25), 0.6, (1, 0, 0)), ((EX + 0.25, -8.0, EZ + 3.6), (EX + 0.25, -11.2, EZ + 3.6), 0.4, (1, 0, 0)), ((EX + 0.35, -9.4, EZ + 4.3), (EX + 0.35, -12.0, EZ + 4.3), 0.2, (1, 0, 0))]
    q = wing(f, skins(1), flaps=(0,))
    t.add([q, edge_glow(f, r=0.06)], True)
    for d in (1, -1):
        dress(t, q, [((EX + 3 * d, -7.7, EZ + 1.95), (-d, 0, 0), hatch(0.8, 0.7))])
        t.add(band(q, f, 0, 0.72, 0.3, side=d) + band(q, f, 0, 0.86, 0.12, side=d), True)
    t = m.part("tail_1")    # handlebar plane carried over the gantry
    f = [((EX - 0.3, -6.6, EZ + 1.2), (EX - 0.3, -9.4, EZ + 1.2), 0.5, (1, 0, 0)), ((2.6, -8.9, EZ + 3.4), (2.6, -11.0, EZ + 3.4), 0.36, (1, 0, 0))]
    t.add(wing(f, skins(9)), True)
    f = [((0, -8.7, EZ + 3.5), (0, -11.3, EZ + 3.5), 0.5), ((2.8, -8.9, EZ + 3.45), (2.8, -11.4, EZ + 3.45), 0.44), ((5.8, -10.2, EZ + 2.9), (5.8, -12.0, EZ + 2.9), 0.18)]
    t.add([wing(f, skins(1), flaps=(0,)), edge_glow(f, r=0.06)], True)

    m.empty("cockpit", (0, 6.6, 1.6))
    m.empty("ramp", hinge)
    return m
