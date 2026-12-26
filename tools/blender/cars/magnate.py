"""Magnate: wide, long-bonnet muscle car. Brow over a dark full-width grille, hips over the rear wheels."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cars_common import *

Y = [2.24, 2.06, 1.80, 1.42, 1.04, .56, .18, -.20, -.62, -1.02, -1.42, -1.78, -2.08, -2.30]
AX = (1.42, -1.42)


def spec():
    k = lambda v: list(zip(Y, v))
    return Spec(
        Y,
        x={"under": k([.66, .74, .80, .82, .82, .82, .82, .82, .82, .83, .84, .84, .80, .74]),
           "sill": k([.81, .875, .915, .93, .92, .905, .90, .90, .905, .925, .95, .95, .915, .86]),
           "low": k([.845, .905, .94, .95, .935, .915, .905, .905, .915, .94, .97, .97, .94, .885]),
           "mid": k([.85, .91, .945, .957, .942, .918, .908, .908, .922, .953, .985, .985, .95, .895]),
           "shoulder": k([.85, .91, .945, .957, .942, .92, .91, .912, .93, .965, .997, .995, .955, .90]),
           "belt": k([.82, .87, .90, .907, .89, .865, .85, .845, .852, .882, .915, .918, .888, .845]),
           "rail": k([.56, .61, .645, .67, .69, .715, .665, .62, .60, .60, .635, .69, .715, .70]),
           "top": k([.28, .31, .33, .35, .36, .375, .355, .335, .32, .32, .335, .355, .36, .35])},
        z={"under": k([.19, .165, .16, .16, .16, .16, .16, .16, .16, .16, .17, .185, .21, .235]),
           "sill": k([.205, .18, .175, .175, .175, .175, .175, .175, .175, .175, .185, .20, .225, .25]),
           "low": k([.37, .36, .36, .36, .355, .35, .35, .35, .35, .36, .37, .38, .39, .40]),
           "mid": k([.56, .56, .56, .565, .565, .56, .56, .56, .565, .58, .60, .605, .605, .605]),
           "shoulder": k([.735, .752, .768, .782, .785, .785, .785, .79, .802, .832, .862, .868, .862, .85]),
           "belt": k([.812, .832, .852, .866, .875, .888, .895, .902, .915, .95, .982, .985, .972, .955]),
           "rail": k([.828, .852, .876, .896, .912, .932, 1.095, 1.205, 1.232, 1.195, 1.098, 1.008, .985, .968]),
           "top": k([.834, .860, .886, .908, .926, .948, 1.125, 1.252, 1.283, 1.245, 1.135, 1.022, .993, .975]),
           "centre": k([.836, .863, .890, .912, .930, .956, 1.135, 1.262, 1.293, 1.255, 1.143, 1.027, .997, .978])},
        nose={"under": (2.27, 2.14), "sill": (2.34, 2.20), "low": (2.385, 2.245), "mid": (2.39, 2.255), "shoulder": (2.405, 2.265)},
        tail={"under": (-2.28, -2.20), "sill": (-2.35, -2.26), "low": (-2.41, -2.325), "mid": (-2.405, -2.325), "shoulder": (-2.385, -2.315)},
        bow=[(2.24, .15), (1.80, .14), (1.04, .15), (.56, .16), (.18, .11), (-.20, .06), (-.62, 0), (-1.02, -.05), (-1.42, -.08), (-1.78, -.09), (-2.08, -.08), (-2.30, -.08)],
        crease=[("belt", 0, 13, .9), ("shoulder", 0, 13, .85), ("rail", 5, 11, .5), ("rail", 0, 5, .8), ("sill", 0, 13, .5)],
        fcrease=[("N", "belt", .8), ("T", "belt", .85), ("N", "shoulder", .5), ("T", "shoulder", .4), ("N", "sill", .4), ("T", "sill", .4)],
        round_nose=3.2, round_tail=3.2,
    )


def crown(place, k):
    """Badge: three rising bars."""
    return [prism([(a * k, b * k) for a, b in p], place, .02, .002, "Metal") for p in ([(0, .040), (.012, .030), (.012, -.030), (0, -.030)], [(.018, .018), (.034, .004), (.034, -.030), (.018, -.030)], [(.040, -.006), (.062, -.022), (.062, -.030), (.040, -.030)])]


def front(car, base, i):
    v = base.copy()
    node = "front_%d" % i
    keep = away(car, 0, .42, .57)
    if i:
        push = (0, .05, .075)[i]
        v.move(lambda p: (push * .35 * keep(p) * min(1, p.x / .8), push * keep(p) * (1 - smooth(.6, .95, p.x) * .5), -.02 * keep(p) * (1 - smooth(.2, .3, p.z))))
    ray = Ray(v)
    out = []
    mouth = [[(-1, .235), (.50, .235), (.56, .28), (.54, .40), (-1, .40)],
             [(-1, .215), (.56, .215), (.62, .27), (.56, .47), (-1, .47)],
             [(-1, .20), (.62, .20), (.70, .27), (.64, .505), (-1, .505)]][i]
    duct = [[(-1.52, .27), (-1.26, .28), (-1.24, .375), (-1.50, .39)], [(-1.42, .235), (-1.15, .25), (-1.13, .45), (-1.40, .46)], [(-1.35, .22), (-1.02, .23), (-1.00, .49), (-1.32, .51)]][i]
    mr = rounded(mouth, [0, .03, .03, .035, 0])
    v.imprint(mr, FACE, lambda f: v.normal(f).y > .3, "mouth")
    v.imprint(rounded(duct, .025), NOSE, lambda f: f.t == "front", "duct")
    carve(v, "duct", .06 if i == 0 else .09, (-.3, -1, 0), .006)
    carve(v, "mouth", .11, (0, -1, 0), .006)
    if i == 0:
        out.append(slats(ray, mr, [.285, .335], .03, .03, .016))
        p = ray.near(Vector((.735, 2.30, .33)))
        out.append(ring_lamp(p + Vector((-.02, -.02, 0)), .045, (.25, 1, 0), seg=14))
        out.append(blade(plan(ray, .20, 1.80, 90, 4, 12), .185, .012, .08, .02, "Trim"))
        # Bright blade bumper.
        out.append(sweep([ray.front(x, .455) + Vector((0, .008, 0)) for x in (0, .2, .4, .56, .68)] + [ray.near(Vector((x, y, .455))) + Vector((.006, .004, 0)) for x, y in ((.80, 2.28), (.86, 2.18), (.90, 2.02))], slab(.035, .035, .008), m="Metal"))
    elif i == 1:
        out.append(lattice(ray, mr, .05, .04, .008))
        out.append(blade(plan(ray, .195, 1.80, 90, 4, 14), .150, lambda t: .06 + .02 * bump(t, .6, .5), .12, .02, "Trim"))
        out.append(slats(ray, mr, [.345], .015, .03, .025, "Paint"))
    else:
        out.append(lattice(ray, mr, .055, .025, .007))
        car.add(node, box((0, 2.22, .35), (1.04, .05, .22), .008, "Metal"), [box((0, 2.248, .26 + .0225 * q), (1.02, .012, .010), 0, "Trim") for q in range(9)], whole=True)
        line = plan(ray, .19, 1.80, 90, 4, 16)
        out.append(blade(line, .118, lambda t: .11 + .03 * bump(t, .6, .5), .16, .018, "Trim", "Paint2"))
        for a in (.20, .42):
            p = ray.front(a, .23)
            out.append(tube([p + Vector((0, -.01, .02)), Vector((a, p.y + .095, .132))], .006, 6, "Metal"))
        e = line[-2][0]
        out.append(fin(rounded([(e.y - .02, .125), (e.y + .24, .125), (e.y + .16, .26), (e.y - .02, .30)], .02), e.x + .06, .009))
        # Tow points.
        car.add(node, [box((sx * .40, ray.front(.40, .24).y + .01, .245), (.016, .08, .05), .006, "Paint2") for sx in (-1, 1)], whole=True)
    car.close(v)
    car.add(node, v, *out)


def rear(car, base, i):
    v = base.copy()
    node = "rear_%d" % i
    keep = away(car, 1, .42, .60)
    if i:
        push = (0, .035, .06)[i]
        v.move(lambda p: (push * .6 * keep(p) * min(1, p.x / .8), -push * keep(p) * (1 - smooth(.6, .95, p.x) * .5), 0))
    ray = Ray(v)
    out = []
    pl = [(-1, .470), (.255, .470), (.27, .485), (.27, .59), (.255, .605), (-1, .605)]
    v.imprint(pl, FACE, lambda f: v.normal(f).y < -.3, "plate")
    carve(v, "plate", .018, (0, 1, 0), .003)
    car.add(node, plate(ray.back(.2, .455).y + .012, .537), whole=True)
    v.imprint(rounded([(-1.56, .36), (-1.32, .36), (-1.32, .385), (-1.54, .385)], .008, 1), TAIL, lambda f: f.t == "rear", "refl")
    carve(v, "refl", .006, None, .002, "Trim", "LightRear")
    dif = [[(-1, .10), (.42, .10), (.40, .27), (-1, .27)], [(-1, .10), (.48, .10), (.44, .345), (-1, .345)], [(-1, .10), (.72, .10), (.64, .40), (-1, .40)]][i]
    v.imprint(rounded(dif, [0, 0, .03, 0]), FACE, lambda f: f.t == "rear" and (v.normal(f).y < -.2 or v.centre(f).z < .3), "dif")
    v.remove(lambda f: f.t == "dif")
    y1 = diffuser(car, node, ray, dif, [[0, .22], [0, .14, .28], [0, .13, .26, .39]][i], -1.92, .165, (0, .02, .06)[i], .165 - .015 * i)
    if i == 0:
        # Chrome blade and a pair of square-shouldered tips.
        out.append(sweep([ray.back(x, .435) + Vector((0, -.008, 0)) for x in (0, .2, .4, .6, .74)] + [ray.near(Vector((x, y, .435))) + Vector((.006, -.004, 0)) for x, y in ((.86, -2.34), (.92, -2.24), (.955, -2.08))], slab(.035, .035, .008), m="Metal"))
        out.append(exhaust((.58, -2.41, .275), .062, .24, ry=.042))
    elif i == 1:
        out += [exhaust((x, -2.45, .285), .050, .24) for x in (.555, .67)]
    else:
        out += [exhaust((x, -2.50, .285), .060, .28, flare_=1.12, tilt=-5) for x in (.52, .665)]
        out.append(blade(plan(ray, .32, -1.90, -90, -34, 8), .150, .035, .10, .016, "Trim", "Paint2"))
    if i:
        side = [[(-1.24, .33), (-1.10, .33), (-1.10, .49), (-1.26, .49)], [(-1.30, .30), (-1.08, .30), (-1.08, .54), (-1.34, .54)]][i - 1]
        v.imprint(rounded(side, .02), TAIL, lambda f: f.t == "rear" and v.normal(f).x > .2, "vent")
        carve(v, "vent", .05, (-1, .5, 0), .004)
        for z in ([.385, .435] if i == 1 else [.36, .42, .48]):
            ps = [ray.side(y, z) for y in (-1.98, -2.07, -2.16)]
            ps = [p - Vector((.012, 0, 0)) for p in ps if p]
            if len(ps) > 1:
                out.append(sweep(ps, slab(.03, .009), m="Trim"))
    car.close(v)
    car.add(node, v, *out)


def skirt(car, base, i):
    v = base.copy()
    node = "skirt_%d" % i
    out = []
    y0, y1 = AX[0] - car.arch, AX[1] + car.arch
    if i:
        w = (0, .045, .07)[i]
        v.move(lambda p: (w * (1 - smooth(.20, .335, p.z)) * smooth(0, .12, y0 - p.y) * smooth(0, .12, p.y - y1), 0, -.012 * (1 - smooth(.17, .25, p.z))))
    ray = Ray(v)
    edge = lambda z, a=.03: [p for p in (ray.side(lerp(y0 - a, y1 + a, q / 8), z) for q in range(9)) if p]
    if i == 0:
        out.append(sweep([p + Vector((-.012, 0, -.028)) for p in edge(.20)], slab(.045, .018, .003), m="Trim"))
    else:
        # Side pipes: the car's party piece.
        big = i == 2
        r = .034 if big else .026
        rows = [(.215, .045)] if not big else [(.255, .045), (.185, .048)]
        for z, o in rows:
            ps = [ray.side(y, max(z, .21)) for y in (.86, .5, 0, -.5, -.86)]
            path = [Vector((p.x + o * .3, p.y, z + .01)) if q == 0 else Vector((p.x + o * .55, p.y, z)) for q, p in enumerate(ps)]
            path.append(Vector((path[-1].x + .035, -.955, z)))
            out.append(tube(path[:-1], r, 10, "Metal"))
            tip = exhaust((0, 0, 0), r * 1.12, .16, seg=12)
            tip.xform(Matrix.Rotation(math.radians(28), 4, "Z"))
            out.append(tip.shift(path[-2].x + .045, -.945, z))
            for y in (.62, .20, -.22, -.64):
                q = ray.side(y, max(z, .21))
                out.append(box((q.x + o * .35, y, z), (.05, .03, r * 2.25), .006, "Trim"))
        if big:
            out.append(sweep([p + Vector((.01, 0, -.075)) for p in edge(.205)], slab(.15, .014, .004), m="Trim"))
            for ax in (0, 1):
                out += overfender(car, ax, .055, .095)
    car.close(v)
    car.add(node, v, *out)


def hood(car, base, i):
    v = base.copy()
    node = "hood_%d" % i
    out = []
    ray0 = Ray(base)
    if i == 0:
        # Twin nostrils.
        v.imprint(rounded([(.18, 1.62), (.36, 1.56), (.36, 1.64), (.18, 1.72)], .014, 2), TOP, None, "vent")
        carve(v, "vent", .03, (0, -.4, -1), .004)
    if i == 1:
        # Cowl-induction dome: opens toward the windscreen.
        v.move(lambda p: (0, 0, .062 * (1 - smooth(.24, .33, abs(p.x))) * smooth(2.05, 1.35, p.y) * smooth(.70, .78, p.y)))
        ray = Ray(v)
        out.append(slats(ray, [(0, .2), (.01, .2), (.01, .21), (0, .21)], [], 0))
        for x in (.09, .17):        # stripes of louvres on the dome
            for q in range(5):
                y = 1.05 + q * .075
                p = ray.down(x + .02, y)
                out.append(box(p + Vector((0, 0, .002)), (.06, .030, .010), .003, "Trim", Matrix.Rotation(math.radians(12), 3, "X")))
        out.append(hood_pin(ray, .58, 2.02))
    if i == 2:
        # Supercharger through the bonnet.
        ray = Ray(v)
        z = ray.down(.1, 1.22).z
        v.imprint(rounded([(-1, .92), (.225, .92), (.225, 1.56), (-1, 1.56)], [0, .03, .03, 0]), TOP, None, "vent")
        carve(v, "vent", .06, (0, 0, -1), .005)
        car.add(node, box((0, 1.22, z - .01), (.36, .56, .10), .02, "Trim"),                          # manifold
                box((0, 1.21, z + .085), (.25, .50, .13), .035, "Metal"),                                # blower case
                [box((0, 1.00 + .055 * q, z + .085), (.262, .014, .138), .005, "Metal") for q in range(8)],   # ribs
                box((0, 1.19, z + .17), (.21, .36, .05), .012, "Trim"), whole=True)
        # Hat with three throats.
        hat = loft([[Vector((x, y, z + h)) for x, y in rounded([(-w, a), (w, a), (w, b), (-w, b)], .03, 2)] for h, w, a, b in ((.185, .115, 1.02, 1.36), (.235, .135, 1.00, 1.40), (.285, .135, 1.00, 1.42), (.30, .12, 1.03, 1.40))], "Paint2", True, True, 35)
        car.add(node, hat, whole=True)
        for x in (-.085, 0, .085):
            car.add(node, lathe([(.036, -.02), (.036, .012), (.032, .016), (.028, .010), (.026, -.03, "Trim"), (0, -.03, "Trim")], (x, 1.415, z + .262), (0, 1, 0), 10, "Metal", 30), whole=True)
        # Belt drive.
        car.add(node, lathe([(.055, -.02), (.055, .02), (.045, .022), (.012, .022), (.010, .03), (0, .03)], (0, 1.52, z + .075), (0, 1, 0), 14, "Metal", 30),
                lathe([(.036, -.02), (.036, .02), (.026, .022), (0, .022)], (.07, 1.52, z - .03), (0, 1, 0), 10, "Metal", 30),
                box((0, 1.52, z + .02), (.095, .032, .11), .01, "Rubber"), whole=True)
        out.append(hood_pin(ray, .58, 2.02))
    car.close(v)
    car.add(node, v, *[o for o in out if o.F])


def spoiler(car, i):
    ray = car.ray
    n = "spoiler_%d" % i
    ty = lambda x: -2.30 + car.sp.fbow(-2.30) * (1 - (x / .845) ** 2)
    rz = lambda x, y: ray.down(x, y).z
    if i < 2:
        xs = [0, .25, .5, .68, .81]
        a, h, bk = [(.09, .028, -.012), (.24, .115, -.05)][i]
        rings = []
        for x in xs:
            y = ty(x) + .02
            z = rz(x, y + .02)
            k = 1 - smooth(.66, .83, x) * (.6 if i == 0 else .7)
            rings.append([(x, y + a, rz(x, y + a) - .004), (x, y + a * .4, z + h * .32 * k), (x, y + bk * .6, z + h * k), (x, y + bk, z + (h - .008) * k), (x, y + bk * .7, z + h * .55 * k), (x, y - .006, z - .02)])
        car.add(n, seamless(loft(rings, "Paint", True, True, 40)))
        if i:
            car.add(n, sweep([(x, ty(x) + .02 + bk - .001, rz(x, ty(x) + .04) + h * .80) for x in (0, .2, .4, .6)], slab(.010, .008), m="LightRear"))
    if i == 2:
        # Pedestal wing with a drooped span, straight off the superspeedway.
        zt = 1.24
        car.add(n, wing([(0, -2.05, zt, .30, .034, .018, 7), (.60, -2.05, zt, .30, .034, .018, 7), (.80, -2.07, zt - .015, .28, .032, .016, 7)]))
        pts = [(-1.95, rz(.78, -1.95) - .012), (-2.24, rz(.76, -2.22) - .02), (-2.37, zt + .06), (-2.06, zt + .03)]
        car.add(n, fin(rounded(pts, [0, 0, .03, .03]), .79, .028, "Paint", .008))
        car.add(n, sweep([(x, -2.342, zt + .022) for x in (0, .4, .77)], slab(.012, .012), m="LightRear"))
    if i == 3:
        zt = 1.40
        car.add(n, wing([(0, -2.16, zt, .34, .038, .024, 9), (.55, -2.16, zt, .34, .038, .024, 9), (.98, -2.11, zt - .03, .31, .034, .02, 13)], "Trim"))
        car.add(n, wing([(0, -2.48, zt + .10, .11, .018, .009, 30), (.98, -2.40, zt + .075, .11, .018, .009, 32)], "Paint2"))
        car.add(n, fin(rounded([(-2.00, zt - .24), (-2.42, zt - .18), (-2.56, zt + .15), (-2.24, zt + .12), (-2.00, zt + .02)], .03), .985, .012, "Paint2"))
        z0, z1 = rz(.45, -1.90), rz(.45, -2.12)
        car.add(n, fin(rounded([(-1.90, z0 - .012), (-2.12, z1 - .012), (-2.36, zt + .035), (-2.22, zt + .01)], [0, 0, .01, .01]), .45, .014, "Metal"))
        car.add(n, box((.45, -2.01, (z0 + z1) / 2 + .002), (.07, .30, .014), .003, "Trim", Matrix.Rotation(math.atan2(z0 - z1, .22), 3, "X")))
        car.add(n, tube([(.45, -1.80, rz(.45, -1.80) - .005), (.45, -2.24, zt - .06)], .010, 6, "Metal"))


def build():
    car = Car("magnate", spec(), AX, (.838, .865), arch=.385)
    car.flare(0, .022, .18)
    car.flare(1, .030, .22)
    car.freeze()
    car.cut_arches()
    s = car.skin
    body = lambda f: f.t == "body"
    side = lambda f: body(f) and s.normal(f).x > .2
    car.split(lambda p: p.z - .575, lambda f: s.centre(f).y > AX[0] + .2, "front")
    car.split(lambda p: p.z - .625, lambda f: s.centre(f).y < AX[1] - .2, "rear")
    car.split(lambda p: p.z - .335, lambda f: abs(s.centre(f).y) < 1.1 and s.centre(f).x > .5, "skirt")
    s.imprint(rounded([(.22, 5.35), (4.86, 5.30), (4.86, 8.6), (.22, 8.6)], [.10, .10, 0, 0]), CAGE, lambda f: body(f) and s.centre(f).y > .4 and s.normal(f).z > .5, "hood")
    parts = {t: s.take(lambda f: f.t == t) for t in ("front", "rear", "skirt", "hood")}
    cab = lambda f: body(f) and s.centre(f).z > .84
    car.glaze([
        (rounded([(5.10, 6.20), (6.92, 6.20), (6.92, 8.6), (5.10, 8.6)], [.08, .12, 0, 0]), cab),
        (rounded([(9.16, 6.20), (10.86, 6.22), (10.86, 8.6), (9.16, 8.6)], [.14, .10, 0, 0]), cab),
        (rounded([(5.60, 5.14), (8.50, 5.14), (8.62, 5.84), (6.96, 5.87)], [.03, .04, .05, .10]), cab),
        (rounded([(8.68, 5.14), (9.70, 5.17), (9.25, 5.78), (8.80, 5.84)], [.04, .04, .05, .05]), cab),
    ])
    # Black B-post panel makes the side glass read as one hardtop opening.
    s.imprint([(8.44, 5.10), (8.74, 5.10), (8.86, 5.90), (8.56, 5.90)], CAGE, cab, "post", "Trim")
    door = rounded([(.60, .345), (.62, .60), (.61, .87), (.40, .882), (-.80, .915), (-.84, .60), (-.76, .345)], [.05, .3, .03, 0, .04, .3, .05], 4)
    car.groove(door, SIDE, side)
    car.line([(11.10, 8.6), (11.10, 5.9), (11.30, 5.60), (12.90, 5.60), (12.97, 5.8), (12.97, 8.6)], CAGE, lambda f: body(f) and s.normal(f).z > .4)
    s.imprint(rounded([(-.72, .715), (-.53, .708), (-.53, .752), (-.72, .759)], .014), SIDE, side, "pocket")
    carve(s, "pocket", .022, None, .003)
    hp = [car.ray.side(y, .735) + Vector((.005, 0, 0)) for y in (-.715, -.67, -.58, -.535)]
    hp[0].x -= .014
    hp[-1].x -= .014
    car.add("Body", sweep(hp, slab(.014, .024, .005), m="Metal"))
    # Gills behind the front wheel, scoop ahead of the rear.
    for q in range(3):
        y = .93 - q * .062
        s.imprint(rounded([(y, .52), (y - .034, .52), (y - .052, .70), (y - .018, .70)], .008, 1), SIDE, side, "vent")
    carve(s, "vent", .03, (-1, .4, 0), .003)
    s.imprint(rounded([(-.90, .60), (-1.03, .665), (-1.03, .79), (-.92, .79)], .018), SIDE, side, "scoop")
    carve(s, "scoop", .05, (-.6, -1, 0), .004)
    # Face: one dark opening under the brow holds grille and lamps.
    s.imprint(rounded([(-3, .600), (-1.66, .600), (-1.42, .625), (-1.40, .735), (-1.62, .775), (-3, .775)], [0, .02, .025, .025, .02, 0]), NOSE, lambda f: body(f) and s.centre(f).y > 1.9, "face")
    carve(s, "face", .085, (0, -1, 0), .007, "Trim", "Trim", new="facefloor")
    gp = [(-1, .604), (.36, .604), (.36, .770), (-1, .770)]
    car.add("Body", slats(car.ray, gp, [.628, .658, .688, .718, .748], .035, .03, .010, "Trim"))
    car.add("Body", slats(car.ray, gp, [.688], .016, .012, .010, "Metal"))
    for x in (.455, .605):
        p = car.ray.front(x, .688)
        car.add("Body", ring_lamp((x, p.y - .032, .688), .062, (.03, 1, 0), "LightFront", "Metal", 18))
    s.imprint([(-1.62, .615), (-1.45, .637), (-1.43, .720), (-1.475, .728), (-1.485, .655), (-1.62, .637)], NOSE, lambda f: f.t == "facefloor", "drl")
    emboss(s, "drl", .055, .004, "LightFront", "LightFront")
    yf = car.ray.front(.02, .688).y
    car.add("Body", crown(lambda u, w, d: (u, yf - .008 - d, .688 + w), .85))
    # Tail: full-width trough with hexagon cells.
    s.imprint(rounded([(-3, .665), (-1.52, .665), (-1.32, .685), (-1.33, .845), (-1.54, .865), (-3, .865)], [0, .02, .03, .03, .02, 0]), TAIL, lambda f: body(f) and s.centre(f).y < -1.9, "lamp")
    carve(s, "lamp", .045, (0, 1, 0), .005, "Trim", "Trim", new="lampfloor")
    lf = lambda f: f.t == "lampfloor"
    for q in range(5):
        u = -2.10 + q * .152
        hx = lambda r: [(u + r * .86 * a, .765 + r * b) for a, b in ((-.5, -1), (.5, -1), (1, 0), (.5, 1), (-.5, 1), (-1, 0))]
        s.imprint(rounded(hx(.074), .006, 1), TAIL, lf, "bar")
        s.imprint(hx(.055), TAIL, lambda f: f.t == "bar", "lampfloor")
        s.imprint(hx(.030), TAIL, lf, "bar")
    emboss(s, "bar", .030, .003, "LightRear", "LightRear")
    yb = car.ray.back(.02, .765).y
    car.add("Body", box((0, yb + .034, .765), (.36, .03, .12), .008, "Trim"), whole=True)
    car.add("Body", crown(lambda u, w, d: (u, yb + .012 + d, .765 + w), 1.15))
    car.close(s, True, True)
    car.add("Body", s)
    car.add("Body", mirror((.855, .36, .925), (.99, .35, .995), (.21, .09, .125)))
    car.add("Body", wiper(car, -.56, .02), wiper(car, .06, .60), whole=True)
    car.add("Body", box((0, -1.17, 1.215), (.30, .018, .010), 0, "LightRear"), whole=True)
    car.add("Body", lathe([(.052, -.004), (.050, .006), (.040, .008), (.036, .004), (0, .005)], car.ray.side(-1.66, .775), (1, 0, .05), 14, "Metal", 30))
    car.wells(.46)
    car.floor(inner=.46)
    car.cabin(.36, -1.02, ((-.40, .38),), z_floor=.28, shelf=-1.72, rear_bench=-.92)
    neon(car, .135)
    for i in range(3):
        front(car, parts["front"], i)
        rear(car, parts["rear"], i)
        skirt(car, parts["skirt"], i)
        hood(car, parts["hood"], i)
    for i in range(4):
        spoiler(car, i)
    car.mark2("light_f", car.ray.front(.53, .688) + Vector((0, .02, 0)))
    car.mark2("light_r", car.ray.back(.60, .765) - Vector((0, .02, 0)))
    car.mark("exhaust_0", (-.60, -2.44, .28))
    car.mark("exhaust_1", (.60, -2.44, .28))
    return car


if __name__ == "__main__":
    main(build)
