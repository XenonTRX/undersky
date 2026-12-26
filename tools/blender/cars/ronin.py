"""Ronin: low, long-bonnet drift coupe with a kicked-up tail."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cars_common import *

Y = [1.99, 1.80, 1.56, 1.28, .98, .66, .32, -.02, -.40, -.80, -1.15, -1.48, -1.80, -2.04]
AX = (1.28, -1.28)


LOW = .025         # ride height taken out of the whole body


def spec():
    k = lambda v: list(zip(Y, v))
    zk = lambda v: [(y, q - LOW * smooth(.15, .4, q)) for y, q in zip(Y, v)]
    return Spec(
        Y,
        x={"under": k([.58, .66, .72, .74, .74, .74, .74, .74, .74, .75, .76, .75, .70, .62]),
           "sill": k([.69, .78, .835, .855, .85, .845, .84, .84, .845, .86, .87, .87, .83, .75]),
           "low": k([.72, .81, .855, .87, .86, .85, .845, .845, .85, .87, .885, .885, .85, .78]),
           "mid": k([.72, .81, .86, .875, .862, .85, .848, .848, .857, .882, .90, .90, .86, .79]),
           "shoulder": k([.70, .79, .85, .87, .86, .855, .855, .857, .867, .89, .91, .908, .865, .79]),
           "belt": k([.64, .725, .775, .79, .785, .775, .768, .765, .768, .785, .805, .805, .775, .715]),
           "rail": k([.44, .50, .55, .58, .61, .645, .585, .53, .51, .52, .565, .61, .615, .575]),
           "top": k([.22, .26, .28, .30, .31, .34, .315, .285, .27, .275, .30, .32, .32, .30])},
        z={"under": zk([.18, .16, .16, .16, .16, .16, .16, .16, .16, .16, .17, .18, .20, .23]),
           "sill": zk([.19, .175, .175, .18, .18, .18, .18, .18, .18, .18, .19, .20, .22, .25]),
           "low": zk([.33, .33, .34, .35, .34, .34, .34, .34, .34, .35, .37, .38, .39, .40]),
           "mid": zk([.46, .48, .50, .52, .53, .53, .53, .535, .54, .55, .57, .58, .58, .58]),
           "shoulder": zk([.575, .625, .675, .705, .705, .71, .72, .73, .745, .765, .79, .80, .80, .79]),
           "belt": zk([.640, .692, .748, .778, .790, .82, .835, .845, .857, .875, .897, .908, .905, .895]),
           "rail": zk([.668, .722, .774, .804, .826, .86, 1.015, 1.128, 1.158, 1.112, .995, .918, .912, .91]),
           "top": zk([.680, .732, .784, .815, .842, .876, 1.045, 1.175, 1.205, 1.158, 1.03, .928, .918, .918]),
           "centre": zk([.684, .736, .788, .819, .848, .885, 1.055, 1.185, 1.215, 1.168, 1.035, .933, .922, .922])},
        nose={"under": (2.10, 1.93), "sill": (2.15, 1.97), "low": (2.19, 2.01), "mid": (2.18, 2.01), "shoulder": (2.165, 2.0)},
        tail={"under": (-2.10, -1.98), "sill": (-2.14, -2.01), "low": (-2.19, -2.06), "mid": (-2.18, -2.065), "shoulder": (-2.155, -2.06)},
        bow=[(1.99, .15), (1.56, .13), (.98, .15), (.66, .17), (.32, .12), (-.02, .07), (-.40, 0), (-.80, -.05), (-1.15, -.09), (-1.48, -.10), (-1.80, -.10), (-2.04, -.12)],
        crease=[("belt", 0, 13, .85), ("shoulder", 1, 13, .85), ("rail", 5, 11, .5), ("rail", 0, 5, .85), ("sill", 0, 13, .5)],
        fcrease=[("N", "belt", .6), ("T", "belt", .8), ("N", "sill", .4), ("T", "sill", .4)],
    )


def crescent(place, k):
    """Badge: a blade standing in an open ring."""
    ring = circle((0, 0), .040, 10, -70, 62) + circle((0, 0), .030, 10, -70, 62)[::-1]
    return [prism([(a * k, b * k) for a, b in ring], place, .02, .0015, "Metal"), prism([(0, .034 * k), (.006 * k, .020 * k), (.006 * k, -.050 * k), (0, -.056 * k)], place, .02, .0, "Metal")]


def front(car, base, i):
    v = base.copy()
    keep = away(car, 0, .42, .555)
    if i:
        push = (0, .045, .07)[i]
        v.move(lambda p: (push * .45 * keep(p) * min(1, p.x / .7), push * keep(p) * (1 - smooth(.5, .85, p.x) * .6), -.02 * keep(p) * (1 - smooth(.2, .3, p.z))))
    ray = Ray(v)
    out = []
    if i == 0:
        mouth = [(-1, .215), (.42, .215), (.51, .29), (.47, .425), (-1, .425)]
        lamp = [(-1.30, .27), (-1.14, .28), (-1.12, .39), (-1.27, .40)]
    elif i == 1:
        mouth = [(-1, .215), (.42, .215), (.50, .27), (.42, .455), (-1, .455)]
        lamp = [(-1.42, .235), (-1.12, .25), (-1.10, .43), (-1.36, .44), (-1.47, .30)]
    else:
        mouth = [(-1, .20), (.47, .20), (.53, .25), (.47, .50), (-1, .50)]
        lamp = [(-1.40, .22), (-1.05, .23), (-1.03, .47), (-1.38, .50)]
    mr = rounded(mouth, [0, .03, .03, .04, 0], 3)
    v.imprint(mr, FACE, lambda f: v.normal(f).y > .3, "mouth")
    v.imprint(rounded(lamp, .025, 3), NOSE, lambda f: f.t != "mouth", "duct")
    carve(v, "mouth", .11, (0, -1, 0), .006, "Trim", "Trim")
    carve(v, "duct", .05 if i == 0 else .09, (-.35, -1, 0), .005, "Trim", "Trim")
    if i == 0:
        out.append(slats(ray, mr, [.27, .32, .37], .035, .02, .012))
        p = ray.front(.60, .335)
        out.append(ring_lamp(p + Vector((.0, -.028, 0)), .042, (.25, 1, 0)))
        out.append(blade(plan(ray, .185, 1.60, 90, 4, 12), .170, .012, .08, .02, "Trim"))
    elif i == 1:
        out.append(lattice(ray, mr, .042, .05))
        out.append(blade(plan(ray, .185, 1.60, 90, 4, 14), .148, lambda t: .05 + .02 * bump(t, .55, .5), .10, .018, "Trim"))
        for z in (.30, .37):
            out.append(sweep([ray.near(Vector((x, 2.1, z))) - Vector((.01, .03, 0)) for x in (.55, .62, .69)], slab(.03, .008), m="Trim"))
    else:
        out.append(lattice(ray, mr, .05, .025, .006))
        core = box((0, 2.03, .345), (.82, .05, .21), .008, "Metal")
        bars = [box((0, 2.058, .255 + .0225 * k), (.80, .012, .010), 0, "Trim") for k in range(9)]
        tanks = [box((s * .44, 2.03, .345), (.07, .075, .23), .02, "Metal") for s in (-1, 1)]
        car.add("front_2", core, bars, tanks, whole=True)
        line = plan(ray, .185, 1.60, 90, 4, 16)
        out.append(blade(line, .118, lambda t: .10 + .03 * bump(t, .6, .5), .16, .016, "Trim", "Paint2"))
        for a in (.16, .30):
            p = ray.front(a, .23)
            out.append(tube([p + Vector((0, -.01, .02)), Vector((a, p.y + .085, .132))], .005, 6, "Metal"))
        # Fence at the splitter end and two dive planes.
        e = line[-2][0]
        out.append(fin(rounded([(e.y - .02, .125), (e.y + .20, .125), (e.y + .13, .24), (e.y - .02, .27)], .02), e.x + .055, .008))
        for z, l in ((.36, .10), (.47, .075)):
            ps = [ray.side(y, z + s) for y, s in ((1.76, .045), (1.84, .018), (1.92, .0))]
            out.append(canard(ray, [p for p in ps if p], [l * .7, l, l * .75]))
    car.close(v)
    car.add("front_%d" % i, v, *out)


def rear(car, base, i):
    v = base.copy()
    keep = away(car, 1, .40, .56)
    if i:
        push = (0, .03, .055)[i]
        v.move(lambda p: (push * .7 * keep(p) * min(1, p.x / .7), -push * keep(p) * (1 - smooth(.5, .85, p.x) * .6), 0))
    ray = Ray(v)
    out = []
    # Plate recess.
    pl = rounded([(-1, .455), (.25, .455), (.265, .47), (.265, .575), (.25, .59), (-1, .59)], 0)
    dif = [[(-1, .10), (.34, .10), (.37, .235), (.34, .262), (-1, .262)],
           [(-1, .10), (.56, .10), (.50, .345), (-1, .345)],
           [(-1, .10), (.62, .10), (.54, .40), (-1, .40)]][i]
    v.imprint(pl, FACE, lambda f: v.normal(f).y < -.3, "plate")
    v.imprint(rounded(dif, [0, 0, .03, .03, 0][:len(dif)], 3), FACE, lambda f: v.normal(f).y < -.2 or v.centre(f).z < .3, "dif")
    carve(v, "plate", .018, (0, 1, 0), .003, "Trim", "Trim")
    v.imprint(rounded([(-1.47, .335), (-1.17, .335), (-1.17, .36), (-1.45, .36)], .008, 1), TAIL, lambda f: f.t == "rear", "refl")
    carve(v, "refl", .006, None, .002, "Trim", "LightRear")
    if i == 0:
        v.cut(lambda p, q: p.z - .272)
        v.paint("Trim", lambda f: f.t == "rear" and v.centre(f).z < .272)
    v.remove(lambda f: f.t == "dif")
    yb = ray.back(.2, .52).y
    car.add("rear_%d" % i, plate(yb + .012, .522), whole=True)
    y1 = diffuser(car, "rear_%d" % i, ray, dif, [[0, .20], [0, .12, .24, .36], [0, .11, .22, .33]][i], -1.70, .15 if i else .17, (0, .02, .06)[i], .165 - .02 * i)
    ex = Vector((.50, min(-2.17, y1 - .03), .255))
    if i == 0:
        out.append(exhaust(ex, .046, .2))
    elif i == 1:
        out += [exhaust(ex + Vector((-.045, 0, 0)), .042, .2), exhaust(ex + Vector((.05, 0, 0)), .042, .2)]
    else:
        out.append(exhaust(ex + Vector((0, -.05, .015)), .068, .26, flare_=1.12, tilt=-7))
        out.append(blade(plan(ray, .30, -1.70, -90, -38, 8), .150, .035, .10, .014, "Trim", "Paint2"))
    if i:
        # Slot vents behind the wheels.
        side = [[(-.98, .36), (-.90, .36), (-.90, .47), (-1.0, .47)], [(-1.06, .30), (-.90, .30), (-.90, .50), (-1.10, .50)]][i - 1]
        v.imprint(rounded(side, .02), TAIL, lambda f: v.normal(f).x > .2, "vent")
        carve(v, "vent", .05, (-1, .5, 0), .004, "Trim", "Trim")
        zs = [.39, .43] if i == 1 else [.35, .40, .45]
        for z in zs:
            ps = [ray.side(y, z) for y in (-1.78, -1.86, -1.94)]
            ps = [p - Vector((.012, 0, 0)) for p in ps if p]
            if len(ps) > 1:
                out.append(sweep(ps, slab(.03, .008), m="Trim"))
    car.close(v)
    car.add("rear_%d" % i, v, *out)


def skirt(car, base, i):
    v = base.copy()
    out = []
    y0, y1 = AX[0] - car.arch, AX[1] + car.arch
    if i:
        w = (0, .045, .075)[i]
        v.move(lambda p: (w * (1 - smooth(.20, .335, p.z)) * smooth(0, .12, y0 - p.y) * smooth(0, .12, p.y - y1), 0, -.012 * (1 - smooth(.17, .25, p.z))))
    ray = Ray(v)
    ys = [lerp(y0 - .03, y1 + .03, k / 8) for k in range(9)]
    def edge(z):
        return [p for p in (ray.side(y, z) for y in ys) if p]
    if i == 0:
        out.append(sweep([p + Vector((-.012, 0, -.03)) for p in edge(.195)], slab(.045, .016, .003), m="Trim"))
    if i == 1:
        out.append(sweep([p + Vector((.012, 0, -.045)) for p in edge(.20)], slab(.10, .016, .004), m="Trim"))
        out.append(fin(rounded([(-.62, .145), (-.90, .145), (-.90, .30), (-.80, .29)], .015), ray.side(-.8, .22).x + .02, .01))
    if i == 2:
        ps = edge(.20)
        out.append(sweep([p + Vector((.035, 0, -.055)) for p in ps], slab(.17, .014, .004), m="Trim"))
        out.append(sweep([p + Vector((.121, 0, -.055)) for p in ps], slab(.008, .018, .002), m="Paint2"))
        for y in (.72, .36, 0, -.36, -.72):
            q = ray.side(y, .23)
            out.append(tube([q + Vector((-.01, 0, .01)), (q.x + .09, y, .152)], .005, 6, "Metal"))
        # Scoop feeding the rear brakes.
        out.append(fin(rounded([(-.50, .15), (-.90, .15), (-.90, .36), (-.78, .35)], .02), ray.side(-.8, .22).x + .055, .010, "Paint"))
        # Bolt-on arches.
        for ax in (0, 1):
            out += overfender(car, ax, .055, .085)
    car.close(v)
    car.add("skirt_%d" % i, v, *out)


def hood(car, base, i):
    v = base.copy()
    out = []
    ray0 = Ray(base)
    if i == 1:
        # Power bulge with two slashed vents.
        v.move(lambda p: (0, 0, .028 * (1 - smooth(.14, .27, abs(p.x))) * smooth(.62, .95, p.y) * (1 - smooth(1.55, 1.95, p.y))))
        v.imprint(rounded([(.30, 1.02), (.43, .92), (.47, 1.26), (.36, 1.40)], .025), TOP, None, "vent")
        carve(v, "vent", .045, (0, 0, -1), .005)
        ray = Ray(v)
        for k in range(4):
            y = 1.05 + k * .085
            z = ray0.down(.38, y).z
            out.append(box((.385 + .008 * k, y, z - .018), (.17, .055, .006), 0, "Trim", Matrix.Rotation(math.radians(28), 3, "X")))
    if i == 2:
        # Forward-facing scoop feeding the turbo.
        v.move(lambda p: (0, 0, .014 * (1 - smooth(.34, .44, abs(p.x))) * smooth(.62, .85, p.y) * (1 - smooth(1.6, 1.95, p.y))))
        ray = Ray(v)
        rings = []
        for t, w, h in ((0, .235, .088), (.12, .232, .086), (.45, .215, .066), (.8, .19, .030), (1.0, .175, -.006)):
            y = lerp(1.45, .93, t)
            rings.append([Vector((x, y, ray.down(min(abs(x), .3), y).z + z)) for x, z in ((w + .02, -.02), (w, h * .72), (w - .035, h), (0, h * 1.10), (-w + .035, h), (-w, h * .72), (-w - .02, -.02))])
        sc = loft(rings, "Paint", False, False, 40)
        if sc.normal(next(iter(sc.F.values()))).x < 0:
            sc.flip()
        car.add("hood_2", sc, whole=True)
        # Mouth: lip, dark throat.
        r0 = rings[0]
        car.add("hood_2", sweep([p + Vector((0, .004, 0)) for p in r0], slab(.03, .014, .003), up=(0, 1, 0), m="Trim"), whole=True)
        th = Mesh()
        ids = [th.vert(p + Vector((0, -.16, -.004))) for p in r0]
        th.face(ids, None, "", "Trim")
        if th.normal(th.F[1]).y < 0:
            th.flip()
        car.add("hood_2", th, lattice_flat([(p.x, p.z - .004) for p in r0], 1.36, .035), whole=True)
        for y in (1.62, ):
            out.append(hood_pin(ray, .50, y))
        v.imprint(rounded([(.33, .82), (.50, .78), (.52, .98), (.36, 1.02)], .02), TOP, None, "vent")
        carve(v, "vent", .04, (0, 0, -1), .004)
        for k in range(3):
            y = .835 + k * .06
            out.append(box((.43, y, ray0.down(.43, y).z - .012), (.18, .045, .006), 0, "Trim", Matrix.Rotation(math.radians(28), 3, "X")))
    car.close(v)
    car.add("hood_%d" % i, v, *out)


def spoiler(car, i):
    ray = car.ray
    n = "spoiler_%d" % i
    xs = [0, .2, .4, .56, .68]
    ty = lambda x: car.sp.fbow(-2.04) * (1 - (x / .715) ** 2) - 2.04
    if i == 0:
        # Moulded lip riding the edge of the boot.
        rings = []
        for x in xs:
            y = ty(x) + .02
            z = ray.down(x + 1e-3, y + .02).z
            k = 1 - smooth(.5, .69, x) * .6
            rings.append([(x, y + .075, z - .004), (x, y + .02, z + .010 * k), (x, y - .018, z + .024 * k), (x, y - .026, z + .018 * k), (x, y - .012, z - .02)])
        car.add(n, seamless(loft(rings, "Paint", True, True, 40)))
    if i == 1:
        rings = []
        for x in xs:
            y = ty(x) + .02
            z = ray.down(x + 1e-3, y + .02).z
            k = 1 - smooth(.55, .70, x) * .75
            rings.append([(x, y + .20, z - .004), (x, y + .09, z + .030 * k), (x, y - .035, z + .095 * k), (x, y - .055, z + .092 * k), (x, y - .035, z + .055 * k), (x, y - .005, z - .02)])
        car.add(n, seamless(loft(rings, "Paint", True, True, 40)))
        car.add(n, sweep([(x, ty(x) - .032, ray.down(x + 1e-3, ty(x) + .04).z + .078 * (1 - smooth(.55, .70, x) * .75)) for x in xs], slab(.012, .006), m="LightRear"))
    if i == 2:
        zt = 1.17
        w = wing([(0, -1.86, zt, .27, .030, .016, 9), (.45, -1.85, zt - .006, .27, .030, .016, 9), (.74, -1.83, zt - .012, .25, .026, .014, 9)])
        car.add(n, w)
        car.add(n, fin(rounded([(-1.80, zt - .055), (-2.12, zt - .055), (-2.13, zt + .075), (-1.82, zt + .035)], .025), .745, .010, "Paint2"))
        car.add(n, wing_stand(ray, .40, -1.76, -1.90, zt - .004, .16, .13, -1.90, -2.02))
        car.add(n, wing([(0, -2.075, zt + .066, .075, .014, .005, 26), (.739, -2.055, zt + .054, .07, .012, .005, 26)], "Trim"))
    if i == 3:
        # Swan-neck time attack wing, wider than the car.
        zt = 1.30
        car.add(n, wing([(0, -2.02, zt, .30, .034, .022, 8), (.5, -2.02, zt, .30, .034, .022, 8), (.70, -2.0, zt - .018, .29, .032, .02, 10), (.86, -1.97, zt - .03, .28, .030, .018, 13)], "Trim"))
        car.add(n, wing([(0, -2.30, zt + .085, .10, .016, .008, 30), (.86, -2.255, zt + .062, .10, .016, .008, 32)], "Paint"))
        car.add(n, fin(rounded([(-1.90, zt - .20), (-2.30, zt - .16), (-2.40, zt + .12), (-2.10, zt + .10), (-1.90, zt + .02)], .03), .865, .010, "Paint2"))
        for x in (.36,):
            z0 = ray.down(x, -1.72).z
            pts = rounded([(-1.60, z0 - .01), (-1.86, z0 - .012), (-1.93, 1.18), (-2.0, zt + .055), (-2.13, zt + .065), (-2.15, zt + .040), (-2.05, zt + .028), (-2.0, 1.17)], [0, 0, .05, .04, .01, .01, .02, .04])
            car.add(n, fin(pts, x, .012, "Metal"))
            car.add(n, box((x, -1.73, z0 + .0), (.07, .28, .012), .003, "Trim"))


def build():
    car = Car("ronin", spec(), AX, (.772, .79), arch=.372)
    s = car.skin
    car.flare(0, .022, .17)
    car.flare(1, .030, .20)
    car.freeze()
    car.cut_arches()
    s = car.skin
    body = lambda f: f.t == "body"
    # Kit regions.
    car.split(lambda p: p.z - lerp(.545, .60, smooth(1.55, .95, p.y - p.x)), lambda f: s.centre(f).y > AX[0] + .2, "front")
    car.split(lambda p: p.z - .582, lambda f: s.centre(f).y < AX[1] - .2, "rear")
    car.split(lambda p: p.z - .335, lambda f: abs(s.centre(f).y) < .95 and s.centre(f).x > .5, "skirt")
    s.imprint(rounded([(.35, 5.38), (4.86, 5.30), (4.86, 8.6), (.35, 8.6)], [.12, .10, 0, 0]), CAGE, lambda f: body(f) and s.centre(f).y > .5 and s.normal(f).z > .5, "hood")
    parts = {}
    for t in ("front", "rear", "skirt", "hood"):
        parts[t] = s.take(lambda f: f.t == t)
    # Glass.
    cab = lambda f: f.t == "body" and s.centre(f).z > .78
    car.glaze([
        (rounded([(5.10, 6.20), (6.93, 6.20), (6.93, 8.6), (5.10, 8.6)], [.08, .12, 0, 0]), cab),
        (rounded([(9.12, 6.20), (10.80, 6.22), (10.80, 8.6), (9.12, 8.6)], [.14, .10, 0, 0]), cab),
        (rounded([(5.62, 5.14), (8.42, 5.14), (8.62, 5.84), (6.95, 5.87)], [.03, .04, .05, .10]), cab),
        (rounded([(8.60, 5.14), (10.05, 5.18), (9.05, 5.80), (8.80, 5.84)], [.04, .03, .05, .05]), cab),
    ])
    # Shut lines.
    door = rounded([(.60, .345), (.66, .60), (.655, .802), (.40, .826), (-.62, .853), (-.66, .60), (-.56, .345)], [.05, .3, .03, 0, .04, .3, .05], 4)
    car.groove(door, SIDE, lambda f: body(f) and s.normal(f).x > .2)
    car.line([(11.12, 8.6), (11.12, 5.9), (11.35, 5.62), (12.97, 5.62)], CAGE, lambda f: body(f) and s.normal(f).z > .4)
    car.groove(circle((-1.40, .665+.05), .05, 12), SIDE, lambda f: body(f) and s.normal(f).x > .2, .005)
    # Door handle: pocket and bar.
    s.imprint(rounded([(-.56, .672), (-.37, .667), (-.37, .705), (-.56, .71)], .012), SIDE, lambda f: body(f) and s.normal(f).x > .2, "pocket")
    carve(s, "pocket", .02, None, .003, "Trim", "Trim")
    hp = [car.ray.side(y, .694) + Vector((.004, 0, 0)) for y in (-.555, -.51, -.42, -.375)]
    hp[0].x -= .012
    hp[-1].x -= .012
    car.add("Body", sweep(hp, slab(.012, .022, .004), m="Paint"))
    # Side intake behind the front wheel.
    s.imprint(rounded([(.86, .47), (.74, .455), (.71, .60), (.83, .64)], .015), SIDE, lambda f: body(f) and s.normal(f).x > .2, "vent")
    carve(s, "vent", .035, (-1, .3, 0), .004, "Trim", "Trim")
    for z in (.50, .54, .58):
        p = [car.ray.side(y, z) - Vector((.012, 0, 0)) for y in (.84, .72)]
        car.add("Body", sweep(p, slab(.02, .007), m="Trim"))
    # Front lamps: slim wedge with a daylight blade over two projectors.
    s.imprint(rounded([(-1.70, .572), (-1.28, .566), (-1.02, .605), (-1.06, .655), (-1.30, .645), (-1.68, .628)], [.012, .02, .02, .02, .02, .012]), NOSE, lambda f: body(f) and s.centre(f).y > 1.5, "lamp")
    carve(s, "lamp", .045, (-.15, -1, 0), .004, "Trim", "Trim", new="lampfloor")
    s.imprint([(-1.67, .574), (-1.28, .568), (-1.05, .604), (-1.06, .616), (-1.29, .580), (-1.67, .586)], NOSE, lambda f: f.t == "lampfloor", "drl")
    emboss(s, "drl", .028, .002, "LightFront", "LightFront")
    for x, r in ((.50, .026), (.575, .026)):
        p = car.ray.front(x, .614)
        car.add("Body", ring_lamp(p + Vector((0, -.012, 0)), r, (.12, 1, 0), seg=12))
    s.imprint(rounded([(-1, .578), (.36, .578), (.385, .60), (.36, .622), (-1, .622)], .008), FACE, lambda f: body(f) and s.centre(f).y > 1.9, "slot")
    carve(s, "slot", .05, (0, -1, 0), .004, "Trim", "Trim")
    car.add("Body", slats(car.ray, [(-1, .578), (.37, .578), (.37, .622), (-1, .622)], [.60], .012, .012, .008, "Metal"))
    # Tail: dark full-width panel, three raked bars a side.
    s.imprint(rounded([(-3, .632), (-1.36, .632), (-1.03, .662), (-1.05, .775), (-1.36, .797), (-3, .797)], [0, .02, .02, .02, .02, 0]), TAIL, lambda f: body(f) and s.centre(f).y < -1.7, "lamp")
    carve(s, "lamp", .035, (0, 1, 0), .004, "Trim", "Trim", new="lampfloor")
    lf = lambda f: f.t == "lampfloor"
    for a, b in ((-1.80, -1.64), (-1.605, -1.445), (-1.41, -1.13)):
        cell = [(a, .655), (b, .655), (b + .03, .772), (a + .03, .772)]
        s.imprint(rounded(cell, .016, 2), TAIL, lf, "bar")
        s.imprint(rounded(grown(cell, -.013), .010, 2), TAIL, lambda f: f.t == "bar", "lampfloor")
        s.imprint(rounded(grown(cell, -.034), .008, 1), TAIL, lf, "bar")
    s.imprint([(-3, .708), (-1.90, .708), (-1.90, .718), (-3, .718)], TAIL, lf, "bar")
    emboss(s, "bar", .020, .003, "LightRear", "LightRear")
    for _ in (0,):
        yb = car.ray.back(.02, .713).y
        car.add("Body", *crescent(lambda u, v, w: (u, yb - .006 + w, .713 + v), 1.0))
        yf = car.ray.front(.02, .648).y
        car.add("Body", *crescent(lambda u, v, w: (u, yf + .008 - w, .640 + v), .62))
    car.close(s, True, True)
    car.add("Body", s)
    # Mirrors, wipers, aerial.
    car.add("Body", mirror((.78, .47, .855), (.915, .46, .925)))
    car.add("Body", wiper(car, -.52, .02), wiper(car, .06, .56), whole=True)
    car.add("Body", box((0, -.70, 1.178), (.022, .12, .05), .009, "Paint", Matrix.Rotation(math.radians(14), 3, "X")), box((0, -.93, 1.085), (.26, .018, .010), 0, "LightRear"), whole=True)
    car.wells()
    car.floor()
    car.cabin(.46, -.86, ((-.26, .35),), z_floor=.24, shelf=-1.42, rear_bench=-.74, seat_scale=.94)
    neon(car)
    # Kit.
    for i in range(3):
        front(car, parts["front"], i)
        rear(car, parts["rear"], i)
        skirt(car, parts["skirt"], i)
        hood(car, parts["hood"], i)
    for i in range(4):
        spoiler(car, i)
    car.mark2("light_f", car.ray.front(.55, .61) + Vector((0, .02, 0)))
    car.mark2("light_r", car.ray.back(.55, .74) - Vector((0, .02, 0)))
    car.mark("exhaust_0", (-.50, -2.20, .255))
    car.mark("exhaust_1", (.50, -2.20, .255))
    return car


if __name__ == "__main__":
    main(build)
