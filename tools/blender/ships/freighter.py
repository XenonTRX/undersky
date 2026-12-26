"""Bulk Freighter, 90 m. A spine with a face at one end, four furnaces at the other and forty boxes in between. The lift rock
stands upright in a caged well amidships, because nothing else would hold this much up."""
from shipkit import *

RND = random.Random(12)


def container(at, mat, l=11.62, w=2.7, h=2.85):
    p = loft([[Vector((x * w / 2, y, z * h / 2)) for x, z in ((1, 1), (1, -1), (-1, -1), (-1, 1))] for y in (l / 2, l / 6, -l / 6, -l / 2)], mat)
    p.panel(None, 0.13, -0.09, mat, each=True)
    out = [p]
    for y in (l / 3, 0, -l / 3):   # pressed ribs down both long sides
        for x in (-w / 2, w / 2):
            out.append(box((0.1, 0.3, h * 0.8), (x * 0.985, y, 0), mat, 0))
    for x in (-0.62, 0.62):
        out.append(box((0.12, 0.1, h * 0.8), (x, -l / 2 + 0.04, 0), "Metal", 0))
    return [q.move(*at) for q in out]


def tank(at, r=2.72, l=11.0):
    """Pressure tank lying along the spine."""
    p = lathe([(r * 0.3, l / 2), (r * 0.78, l * 0.46), (r, l * 0.36), (r, l * 0.12), (r, -l * 0.12), (r, -l * 0.36), (r * 0.78, -l * 0.46), (r * 0.3, -l / 2)], 14,
              lambda s, k: "Paint2" if s == 3 else "Paint")
    p.panel(lambda s, k, f: s in (2, 4), 0.09, -0.05, "Trim", each=False)
    out = [p] + [lathe([(r * 1.05, -0.2), (r * 1.05, 0.2), (r * 0.95, 0.2), (r * 0.95, -0.2), (r * 1.05, -0.2)], 14, "Trim", (0, y, 0), cap=(False, False)) for y in (l * 0.3, -l * 0.3)]
    out.append(tube([(0, l * 0.3, r), (0, l * 0.3, r + 0.35), (0, -l * 0.3, r + 0.35), (0, -l * 0.3, r)], 0.12, 6, "Metal"))
    return [q.move(*at) for q in out]


def build():
    m = Model("freighter", 90.0, {"Paint": "d8d2c4", "Paint2": "e0641f", "Glow": "ffb347", "Trim": "2a2e3a"})
    body = m.part("Body")
    P2 = lambda *ks: (lambda s, k: "Paint2" if k in ks else "Paint")

    def sect(w, zt, zb, ch=1.0):
        return [(0, zt), (w - ch, zt), (w, zt - ch), (w, zb + ch * 1.4), (w - ch * 1.4, zb), (0, zb)]
    # head: a blunt whale of a bow with a wrap of glass
    h = hull([(45, sect(2.9, 0.6, -1.9, 0.6)), (43.6, sect(4.4, 2.0, -2.9, 0.9)), (40.6, sect(5.9, 3.2, -3.7, 1.1)), (38.6, sect(6.4, 5.4, -4.0, 1.2)), (33, sect(6.6, 5.6, -4.0, 1.2)), (31, sect(6.2, 5.0, -3.6, 1.2))],
             lambda s, k: "Glass" if s == 2 and k in (0, 1) else ("Paint2" if s in (0, 3) else "Paint"), capmat=("Trim", "Trim"))
    h.bevel(0.14, 1, 22)
    h.panel(lambda s, k, f: s == 2 and k in (0, 1), 0.16, -0.08, "Trim")
    for sel in (lambda s, k, f: s == 1 and k == 0, lambda s, k, f: s in (1, 2) and k == 2, lambda s, k, f: s in (1, 2) and k == 3, lambda s, k, f: s == 3 and k == 2):
        h.panel(sel, 0.14, -0.08)
    body.add(h)
    for i in range(5):
        body.add(on(h.surface((20, 32.2 + i * 1.5, 2.4), (-1, 0, 0)), slab(0.9, 1.1, 0.12, "Windows", 0.1, 0.07, bed=0.12)), True)
        body.add(on(h.surface((20, 32.2 + i * 1.5, 0.2), (-1, 0, 0)), slab(0.7, 0.8, 0.12, "Windows", 0.1, 0.07, bed=0.12)), True)
    body.add(lamp(0.5, depth=0.5).move(1.7, 45.02, -0.6), True)
    body.add(box((4.6, 0.5, 1.2), (0, 44.7, -0.6), "Trim", 0.05))
    body.add(slab(5.6, 0.35, 0.08, "Glow", 0.08).rot("X", -90).move(0, 45.0, 0.25))
    # bridge deck with wings, like any proper ship
    br = hull([(37.4, sect(8.6, 8.3, 6.2, 0.4)), (36.6, sect(9.4, 8.5, 6.0, 0.4)), (33.8, sect(9.4, 8.5, 6.0, 0.4)), (33.2, sect(8.8, 8.3, 6.2, 0.4))], lambda s, k: "Paint2" if k in (0, 1) else "Paint").bevel(0.08)
    body.add(br)
    body.add(box((9.0, 3.4, 1.4), (0, 35.2, 5.9), "Trim", 0.12))
    for i in range(9):
        body.add(on(br.surface((-7.4 + i * 1.85, 50, 7.35), (0, -1, 0)), slab(1.45, 1.1, 0.1, "Windows", 0.09, 0.07, bed=0.14)))
    for i in range(9):
        body.add(on(br.surface((-7.4 + i * 1.85, 10, 7.35), (0, 1, 0)), slab(1.2, 0.8, 0.1, "Windows", 0.09, 0.07, bed=0.14)))
    body.add([p.move(3.0, 34.6, 8.4) for p in antenna(4.2, 0.1, 0.1)] + [p.move(-4.0, 34.6, 8.4) for p in antenna(2.8, 0.2, 0.08)])
    body.add([lathe([(0.3, 0), (0.3, 1.0)], 6, "Trim", (-1.0, 35, 8.4), axis="Z"), box((3.4, 0.4, 0.5), (-1.0, 35, 9.5), "Metal", 0.06)])
    m.empty("cockpit", (0, 36.4, 7.4))

    # spine: box beams with truss bracing, opening round the shard well
    for y0, y1 in ((31.5, 6.2), (-6.2, -31.5)):
        body.add(box((2.4, y0 - y1, 1.1), (0, (y0 + y1) / 2, 1.15), "Trim", 0.12))
        body.add(box((2.0, y0 - y1, 0.9), (0, (y0 + y1) / 2, -2.3), "Trim", 0.12))
        n = 8
        for i in range(n):
            a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
            body.add(tube([(0.8, a, 0.8 if i % 2 else -2.1), (0.8, b, -2.1 if i % 2 else 0.8)], 0.16, 5, "Metal"), True)
    WX = 4.3
    for s in (-1, 1):
        body.add(tube([(s * 0.9, 8.6, -0.5), (s * WX, 5.0, -0.5), (s * WX, -5.0, -0.5), (s * 0.9, -8.6, -0.5)], 0.72, 8, "Paint2"))
        body.add(tube([(s * (WX + 0.74), 4.4, -0.5), (s * (WX + 0.74), -4.4, -0.5)], 0.09, 4, "Glow"))
    # the rock, upright in its well
    SZ = 0.9
    m.part("shard", (0, 0, SZ)).add([p.move(0, 0, SZ) for p in shard(14.5, 2.5, 29, 8, 5, "Z")])
    body.add([p.move(0, 0, SZ) for p in cage(13.0, 3.5, 3, 6, 0.2, axis="Z", clamp=False)])
    for z in (SZ + 6.0, SZ - 6.0):
        body.add(lathe([(1.7, -0.3), (1.9, 0), (1.7, 0.3), (1.0, 0.3), (1.0, -0.3), (1.7, -0.3)], 10, "Trim", (0, 0, z), axis="Z", cap=(False, False)))
    for s in (-1, 1):
        for sy in (-1, 1):
            body.add(tube([(s * 2.4, sy * 2.5, SZ), (s * WX, sy * 3.2, -0.3)], 0.22, 6), )
            body.add(tube([(s * 1.4, sy * 2.0, SZ + 5.0), (s * 1.0, sy * 6.8, 1.5)], 0.16, 6, "Paint2"))

    # racks and boxes
    cargo = ["CargoA", "CargoB", "CargoC", "Paint2", "Metal", "CargoA", "CargoB"]
    for yc in (24.9, 12.6, -12.6, -24.9):
        for yy in (yc + 5.95, yc - 5.95):
            body.add(box((14.6, 0.46, 0.7), (0, yy, 0.1), "Trim", 0.05))
            for x in (4.45, 7.3):
                body.add(box((0.32, 0.36, 6.4), (x, yy, 0.02), "Trim", 0.04), True)
            body.add(box((14.6, 0.3, 0.3), (0, yy, -3.1), "Trim", 0.04))
        body.add(box((14.9, 0.5, 0.3), (0, yc, -3.08), "Metal", 0))
        if yc == -12.6:    # one bay carries tanks
            body.add(tank((4.55, yc, 0.1)) + tank((-4.55, yc, 0.1)))
            for x in (4.55, -4.55):
                body.add(box((0.6, 11.7, 0.4), (x, yc, -2.75), "Trim", 0.05))
            continue
        for x in (2.92, 5.86):
            for sx in (-1, 1):
                for z in (1.72, -1.52):
                    if RND.random() < 0.9:
                        body.add(container((sx * x, yc, z), RND.choice(cargo)))
        for x in (-1.45, 1.45):
            if RND.random() < 0.8:
                body.add(container((x, yc, 3.2), RND.choice(cargo)))
        if RND.random() < 0.6:
            body.add(container((RND.choice((-1, 1)) * 4.4, yc, 4.58), RND.choice(cargo)))

    # travelling crane straddling the boxes
    GY = 16.0
    for x in (-7.9, 7.9):
        body.add([box((0.7, 3.0, 0.6), (x, GY, -0.1), "Trim", 0.08), tube([(x, GY + 1.2, 0.0), (x * 0.97, GY + 0.2, 7.0)], 0.24, 6, "Paint2"), tube([(x, GY - 1.2, 0.0), (x * 0.97, GY - 0.2, 7.0)], 0.24, 6, "Paint2")])
    body.add([box((16.6, 0.9, 0.9), (0, GY, 7.2), "Paint2", 0.12), box((1.8, 1.9, 1.1), (2.2, GY, 7.1), "Trim", 0.12), box((2.2, 4.4, 0.24), (2.2, GY, 6.25), "Metal", 0.03), lamp(0.3, "Glow", depth=0.3).rot("X", 90).move(-8.0, GY, 7.85), lamp(0.3, "Glow", depth=0.3).rot("X", 90).move(8.0, GY, 7.85)])
    for x in (-7.62, 7.62):
        for y0, y1 in ((31.0, 6.4), (-6.4, -31.0)):
            body.add(box((0.3, y0 - y1, 0.35), (x, (y0 + y1) / 2, -0.35), "Trim", 0.05))

    # engines: four furnaces in a block
    e = hull([(-30.5, sect(5.4, 4.4, -3.6, 1.2)), (-32.5, sect(6.9, 6.0, -4.6, 1.6)), (-38.5, sect(6.9, 6.0, -4.6, 1.6)), (-40.6, sect(6.0, 5.2, -3.9, 1.6))], lambda s, k: "Paint2" if s == 0 else "Paint", capmat=("Trim", "Trim"))
    e.bevel(0.14, 1, 22)
    for k0 in (0, 2, 4):
        e.panel(lambda s, k, f: s == 1 and k == k0, 0.16, -0.1)
    body.add(e)
    i = 0
    for z in (3.0, -1.6):
        body.add(nozzle(2.15, 4.4, 16).move(3.05, -45.0, z), True)
        m.pair("engine", i, (3.05, -45.0, z))
        i += 2
    for y in (-34.2, -36.9):
        body.add(on(e.surface((20, y, 0.6), (-1, 0, 0)), vent(3.2, 1.7, 6, 0.16)), True)
        body.add([p.move(0, y, 5.98) for p in vent(4.4, 1.7, 6, 0.16)])
    f = [((6.4, -32.4, 0.6), (6.4, -39.4, 0.6), 1.0), ((12.6, -36.8, 1.6), (12.6, -40.8, 1.6), 0.4)]
    body.add([wing(f, flaps=(0,)), edge_glow(f, r=0.12)], True)
    X = (1, 0, 0)
    f = [((12.5, -36.4, 0.2), (12.5, -40.8, 0.2), 0.3, X), ((12.6, -36.2, 1.6), (12.6, -41.2, 1.6), 0.5, X), ((12.9, -39.0, 5.4), (12.9, -42.0, 5.4), 0.2, X)]
    body.add([wing(f, "Paint2"), edge_glow(f, 1, r=0.1)], True)
    f = [((0, -32.0, -4.4), (0, -38.5, -4.4), 0.8, X), ((0, -37.0, -8.2), (0, -40.5, -8.2), 0.25, X)]
    body.add([wing(f, flaps=(0,)), edge_glow(f, r=0.12)])
    body.add(slab(0.5, 2.2, 0.1, "LightRear", 0.1).rot("X", 90).move(5.3, -40.62, 0.7), True)

    # self defence, technically
    for i, (y, z, d) in enumerate(((39.8, 5.4, 1), (-33.0, 6.0, 1))):
        if i == 0:
            z = 5.45
            y = 38.0
        body.add([lathe([(1.0, -0.4), (1.1, 0.25), (0.9, 0.5)], 12, "Trim", (0, y, z), axis="Z"), box((1.4, 1.8, 0.8), (0, y, z + 0.8), "Paint2", 0.1, front=(0.7, 0.6))])
        body.add([p.move(0, y + 4.0, z + 0.9) for p in gun(3.9, 0.17, 2, 0.8, spread=0.5)])
        m.empty("gun_%d" % i, (0, y + 4.0, z + 0.9))
    m.empty("ramp", (0, -20.0, -3.2))
    return m
