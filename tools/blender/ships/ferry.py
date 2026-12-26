"""Skyferry, 70 m. A river steamer that never comes down: swept prow, two rows of cabins, a lamplit promenade, ducted fans where
the paddle wheels would be, and the lift rock turning in a great gyroscope ring amidships."""
from shipkit import *


def pane(w, l, mat="Windows", rim=0.09, h=0.05):
    a, b = w / 2, l / 2
    return lens([(a, b), (a, -b), (-a, -b), (-a, b)], mat, rim, h, "Trim", 0.12)


def deck(stations, z, t, mat, rail=None):
    """Flat deck slab from [(y, half width)] with rounded ends."""
    p = hull([(y, [(0, z + t), (w, z + t), (w + 0.12, z + t * 0.5), (w, z), (0, z)]) for y, w in stations], lambda s, k: "Trim" if k in (0, 3) else mat, capmat=mat)
    return p


def rail(path, h=1.05, step=2.2):
    """Handrail with stanchions along a deck edge."""
    out = [tube([(x, y, z + h) for x, y, z in path], 0.06, 4, "Metal"), tube([(x, y, z + h * 0.55) for x, y, z in path], 0.035, 4, "Metal")]
    for a, b in zip(path, path[1:]):
        a, b = Vector(a), Vector(b)
        n = max(1, round((b - a).length / step))
        for i in range(n):
            q = a.lerp(b, i / n)
            out.append(box((0.07, 0.07, h + 0.1), (q.x, q.y, q.z + h / 2 - 0.05), "Metal", 0))
    return out


def build():
    m = Model("ferry", 70.0, {"Paint": "f0e4cf", "Paint2": "1e7a80", "Glow": "ff9ad0", "Metal": "c9a36a", "Trim": "2c3040"})
    body = m.part("Body")

    def st(y, w, keel, top, rake=0.0):
        return (y, [(0, top), (w, top), (w * 1.03, top - 1.1), (w * 0.98, top - 1.35), (w * 0.93, min(top - 2.9, keel * 0.52)), (w * 0.68, keel * 0.78), (w * 0.24, keel), (0, keel)] if not rake else
                [(0, top), (w, top), (w * 1.03, top - 1.1, -rake * 0.2), (w * 0.98, top - 1.35, -rake * 0.25), (w * 0.93, min(top - 2.9, keel * 0.52), -rake * 0.5), (w * 0.68, keel * 0.78, -rake * 0.8), (w * 0.24, keel, -rake), (0, keel, -rake)])
    h = hull([st(-33.0, 3.5, -3.6, 0.5, -3.0), st(-27, 4.9, -5.4, 0.1), st(-12, 5.6, -6.4, 0.0), st(8, 5.6, -6.4, 0.0), st(19, 4.7, -6.0, 0.25), st(28, 2.7, -4.9, 1.1, 1.0), st(35, 0.18, -3.0, 2.6, 5.5)],
             lambda s, k: ["Trim", "Paint2", "Metal", "Paint", "Paint", "Paint2", "Trim"][k], capmat="Paint", smooth=1)
    h.bevel(0.1, 1, 30)
    body.add(h)
    # cabins and portholes
    for i in range(22):
        y = -26.5 + i * 2.2
        body.add(on(h.surface((14, y, -2.15), (-1, 0, 0)), pane(1.0, 1.25)), True)
    for i in range(20):
        y = -24.5 + i * 2.2
        body.add(on(h.surface((14, y, -4.05), (-1, 0, 0.12)), slab(0.8, 0.8, 0.22, "Windows", 0.1, 0.06, bed=0.12)), True)
    seam = [h.surface((14, y, -3.12), (-1, 0, 0)).translation for y in range(-26, 24, 5)]
    body.add(tube(seam, 0.1, 4, "Glow"), True)

    # promenade: a lamplit house behind a colonnade
    def house(st, z0, z1, mat="Paint"):
        p = hull([(y, [(0, z1), (w, z1), (w, z0), (0, z0)]) for y, w in st], mat)
        return p.bevel(0.08, 1, 40)
    h1 = house([(-24.5, 2.6), (-23.5, 3.5), (15.5, 3.5), (18.0, 1.9)], -0.1, 3.3)
    body.add(h1)
    for i in range(18):
        body.add(on(h1.surface((9, -22.3 + i * 2.15, 1.65), (-1, 0, 0)), pane(1.6, 1.8)), True)
    d1 = deck([(-29.5, 1.6), (-28, 3.6), (-24, 4.9), (12, 5.2), (19, 3.9), (21.5, 1.4)], 3.2, 0.34, "Paint2")
    body.add(d1.bevel(0.06, 1, 40))
    edge1 = [(3.5, -27.8, 3.2), (4.75, -24, 3.2), (5.05, 12, 3.2), (3.75, 19, 3.2)]
    body.add(tube([(x + 0.02, y, z - 0.03) for x, y, z in edge1], 0.075, 4, "Glow"), True)
    for i in range(11):
        y = -25 + i * 4.1
        x = 4.85 if y < 14 else 4.2
        body.add([tube([(x, y, -0.06), (x, y, 3.28)], 0.11, 6, "Paint"), lathe([(0.24, 0), (0.12, 0.35)], 6, "Paint2", (x, y, 2.9), axis="Z")], True)
    body.add(rail([(3.3, -31.5, 0.35), (4.75, -26.5, 0.05), (5.4, -12, 0.0), (5.4, 8, 0.0), (4.55, 19, 0.25), (2.6, 28, 1.1), (0.3, 34.4, 2.5)], 1.1, 2.6), True)
    body.add(rail([(3.4, -27.8, 3.5), (4.65, -24, 3.5), (4.95, 12, 3.5), (3.6, 19, 3.5)], 0.95, 3.2), True)

    # second storey, split by the shard well
    for st2, n, y0 in (([(-22.5, 2.2), (-21.8, 2.9), (-10.8, 2.9), (-10.3, 2.4)], 5, -20.2), ([(0.4, 2.4), (0.9, 2.9), (12.0, 2.9), (14.2, 1.6)], 5, 2.4)):
        hs = house(st2, 3.4, 6.0)
        body.add(hs)
        for i in range(n):
            body.add(on(hs.surface((9, y0 + i * 2.15, 4.85), (-1, 0, 0)), pane(1.25, 1.7)), True)
        y1, y2 = st2[0][0], st2[-1][0]
        dk = deck([(y1 - 1.0, 1.8), (y1 + 0.4, 3.3), (y2 - 1.2, 3.3), (y2 + 0.7, 1.9)], 5.95, 0.26, "Paint2")
        body.add(dk.bevel(0.05, 1, 40))
    # wheelhouse
    wh = hull([(5.8, [(0, 8.5), (1.7, 8.5), (2.0, 6.1), (0, 6.1)]), (9.9, [(0, 8.7), (1.9, 8.7), (2.2, 6.1), (0, 6.1)]), (11.9, [(0, 8.7, 0.5), (1.1, 8.7, 0.5), (1.3, 6.1), (0, 6.1)])], "Paint").bevel(0.06, 1, 30)
    body.add(wh)
    for y in (7.0, 8.6):
        body.add(on(wh.surface((8, y, 7.6), (-1, 0, 0)), pane(1.1, 1.25)), True)
    body.add(on(wh.surface((0, 20, 7.65), (0, -1, 0)), pane(1.7, 1.1)))
    body.add(on(wh.surface((1.65, 20, 7.65), (0, -1, 0)), pane(0.9, 1.1)), True)
    body.add(deck([(4.9, 1.6), (6, 2.3), (10, 2.5), (13.2, 1.4)], 8.6, 0.24, "Paint2").bevel(0.05, 1, 40))
    body.add([p.move(0.9, 6.0, 8.86) for p in antenna(2.6, 0.1, 0.06)])
    body.add([lathe([(0.2, 0), (0.2, 0.5)], 6, "Trim", (-0.6, 7.6, 8.8), axis="Z"), box((2.2, 0.24, 0.3), (-0.6, 7.6, 9.4), "Metal", 0.04)])
    body.add(lamp(0.32, depth=0.4).move(1.2, 11.6, 9.1), True)
    body.add(box((0.3, 0.4, 0.4), (1.2, 11.2, 8.9), "Trim", 0.03), True)
    m.empty("cockpit", (0, 10.0, 7.6))

    # the gyroscope and the rock
    SY, SZ, R = -4.9, 9.0, 5.3
    m.part("shard", (0, SY, SZ)).add([p.move(0, SY, SZ) for p in shard(8.2, 1.7, 17, 8, 5, "Z")])

    def hoop(r, w, t, n=28, mat="Metal"):
        prof = [(r - t, -w), (r + t, -w * 0.7), (r + t, w * 0.7), (r - t, w)]
        rings = [[Vector((math.cos(a) * q, y, math.sin(a) * q)) for q, y in prof] for a in (math.tau * i / n for i in range(n))]
        return loft(rings + [rings[0]], mat, (False, False)).bevel(0.05, 1, 40)
    body.add(hoop(R, 0.55, 0.22).move(0, SY, SZ))
    body.add(hoop(R * 0.88, 0.32, 0.14, 24, "Paint2").rot("Z", 58).rot("X", 14).move(0, SY, SZ))
    body.add(hoop(R + 0.24, 0.12, 0.05, 28, "Glow").move(0, SY, SZ))
    for s in (-1, 1):
        body.add([tube([(s * R, SY, SZ), (s * 1.5, SY, SZ)], [0.26, 0.16], 6, "Metal"), tube([(0, SY, SZ + s * R), (0, SY, SZ + s * 3.7)], [0.3, 0.2], 6, "Metal"),
                  lathe([(0.9, 0), (0.7, 0.5), (0.3, 0.8)], 8, "Trim", (0, SY, SZ + s * 3.4 if s > 0 else SZ - 4.2), axis="Z")])
        body.add(box((1.5, 2.0, 1.8), (s * 3.55, SY, 4.3), "Paint2", 0.15, top=(0.6, 0.6)))
    body.add(box((3.2, 3.0, 0.8), (0, SY, 3.7), "Trim", 0.1, top=(0.7, 0.7)))

    # side fans where the paddles would be
    FX, FY, FZ, FR = 9.7, -4.9, -1.7, 3.4
    duct = lathe([(FR, 1.5), (FR * 1.03, 1.75), (FR * 1.13, 1.6), (FR * 1.2, 0.6), (FR * 1.16, -1.2), (FR * 1.05, -1.9), (FR * 1.0, -1.9), (FR * 0.97, 0.0), (FR, 1.5)], 24,
                 lambda s, k: ["Metal", "Metal", "Paint", "Paint2", "Paint", "Trim", "Trim", "Trim"][s], cap=(False, False))
    duct.panel(lambda s, k, f: s in (2, 4) and k % 4 != 0, 0.08, -0.04)
    body.add(duct.move(FX, FY, FZ), True)
    body.add([p.move(FX, FY + 0.2, FZ) for p in fan(FR * 0.99, 10, 0.24, "Metal", 40, 0.26)], True)
    body.add(lathe([(0.8, 0.3), (0.82, -1.6), (0.5, -2.6), (0.45, -2.6), (0.4, -2.2)], 12, lambda s, k: "Paint2" if s < 2 else "Trim", (FX, FY, FZ), capmat=("Trim", "Glow")), True)
    for a in (30, 150, 270):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        body.add(tube([(FX + c * 0.6, FY - 1.3, FZ + s * 0.6), (FX + c * FR, FY - 1.3, FZ + s * FR)], 0.13, 6, "Trim"), True)
    body.add(lathe([(FR * 0.985, -1.92), (FR * 1.035, -1.96), (FR * 1.035, -1.9)], 24, "Glow", (FX, FY, FZ), cap=(False, False)), True)
    body.add(wing([((5.0, -2.8, -0.9), (5.0, -7.4, -0.9), 1.0), ((FX - FR * 1.1, -3.8, -1.2), (FX - FR * 1.1, -6.4, -1.2), 0.6)], edge="Paint2"), True)
    body.add(wing([((4.6, -3.0, -4.3), (4.6, -7.2, -4.3), 0.8), ((FX - FR * 0.72, -3.9, -3.75), (FX - FR * 0.72, -6.4, -3.75), 0.4)], edge="Paint2"), True)
    m.pair("engine", 0, (FX, FY - 2.6, FZ))

    # stern: gallery, screws, rudder and tail planes
    for x in (-2.0, 0.0, 2.0):
        body.add(on(h.surface((x, -45, -0.9), (0, 1, 0)), pane(1.3, 1.2)))
    body.add(nozzle(1.25, 2.6, 14).move(1.75, -34.2, -2.9), True)
    body.add(lathe([(0.7, -27), (1.25, -28.5), (1.3, -31.6), (1.2, -32)], 14, lambda s, k: "Paint2" if s == 1 else "Trim", (1.75, 0, -2.9)), True)
    m.pair("engine", 2, (1.75, -34.2, -2.9))
    X = (1, 0, 0)
    f = [((0, -22, -5.6), (0, -29.5, -5.2), 0.9, X), ((0, -26, -8.4), (0, -32.4, -8.4), 0.5, X), ((0, -29.5, -9.8), (0, -33.6, -9.8), 0.2, X)]
    body.add([wing(f, lambda s, k: "Paint2" if s or k in (0, 6, 7) else ("Trim" if k == 3 else "Paint"), flaps=(0,)), edge_glow(f, r=0.1)])
    f = [((3.0, -27.5, -1.8), (3.0, -32.6, -1.8), 0.7), ((9.2, -31.6, -0.6), (9.2, -34.4, -0.6), 0.2)]
    body.add([wing(f, flaps=(0,)), edge_glow(f, r=0.09)], True)
    f = [((9.1, -31.4, -2.2), (9.1, -34.0, -2.2), 0.16, X), ((9.2, -31.2, -0.6), (9.2, -34.6, -0.6), 0.3, X), ((9.2, -32.8, 1.8), (9.2, -34.95, 1.8), 0.12, X)]
    body.add(wing(f, "Paint2"), True)
    body.add(slab(0.8, 0.3, 0.06, "LightRear", 0.06, bed=0.5).rot("X", 90).move(3.0, -33.0, -0.4), True)

    # prow lamp, bow vane, masts and a string of lights end to end
    body.add(lamp(0.42, depth=0.6).move(0, 34.4, 3.3))
    body.add(tube([(0, 34.0, 2.4), (0, 34.05, 3.3)], 0.13, 6, "Metal"))
    f = [((0, 26, -4.6), (0, 21, -5.6), 0.5, X), ((0, 24.5, -8.0), (0, 22.6, -8.0), 0.16, X)]
    body.add(wing(f, "Paint2"))
    body.add([tube([(0, 23.5, 0.6), (0, 23.2, 7.4)], [0.2, 0.09], 6, "Metal"), tube([(0, -28.2, 0.2), (0, -28.6, 9.4)], [0.22, 0.09], 6, "Metal"), tube([(-1.4, 23.3, 5.6), (1.4, 23.3, 5.6)], 0.06, 5, "Metal")])
    line = [Vector(p) for p in ((0, 34.3, 3.6), (0, 23.2, 7.3), (0, 11.5, 8.9), (0, SY + 0.3, SZ + R + 0.2), (0, -28.6, 9.3), (0, -32.8, 0.6))]
    for a, b in zip(line, line[1:]):
        n = max(5, int((b - a).length / 1.9))
        pts = [a.lerp(b, i / n) - Vector((0, 0, math.sin(math.pi * i / n) * (b - a).length * 0.07)) for i in range(n + 1)]
        body.add(tube(pts, 0.035, 3, "Trim"))
        for p in pts[1:-1]:
            body.add(lathe([(0.02, 0.16), (0.16, 0.0), (0.02, -0.16)], 5, "Windows", (p.x, p.y, p.z - 0.14), axis="Z"))
    for i in range(3):   # lifeboats
        body.add([hull([(1.5, [(0, 0.3), (0.1, 0.3), (0.05, -0.1), (0, -0.2)]), (0.7, [(0, 0.42), (0.55, 0.3), (0.45, -0.3), (0, -0.5)]), (-1.0, [(0, 0.42), (0.55, 0.3), (0.45, -0.3), (0, -0.5)]), (-1.5, [(0, 0.3), (0.3, 0.3), (0.25, -0.1), (0, -0.3)])],
                       lambda s, k: "Paint2" if k == 0 else "LightRear" if k == 9 else "Paint").move(4.0, -20 + i * 3.6, 4.5),
                  tube([(3.1, -20.6 + i * 3.6, 3.5), (3.3, -20.6 + i * 3.6, 5.3), (4.0, -20.6 + i * 3.6, 5.4), (4.0, -20.6 + i * 3.6, 4.7)], 0.06, 5)], True)
    m.empty("ramp", (0, -26.0, -5.0))
    return m
