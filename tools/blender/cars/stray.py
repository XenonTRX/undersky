"""Stray: scrappy three-door hot hatch from the boxy years, one panel short of a full set."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cars_common import *

Y = [1.80, 1.66, 1.48, 1.23, .98, .74, .46, .14, -.30, -.80, -1.36, -1.57, -1.74, -1.85]
AX = (1.23, -1.23)


def spec():
    k = lambda v: list(zip(Y, v))
    return Spec(
        Y,
        x={"under": k([.56, .63, .69, .71, .71, .71, .71, .71, .71, .71, .71, .70, .68, .64]),
           "sill": k([.69, .755, .79, .80, .80, .80, .80, .80, .80, .80, .80, .79, .77, .73]),
           "low": k([.725, .785, .815, .825, .82, .815, .815, .815, .815, .82, .83, .825, .805, .765]),
           "mid": k([.725, .79, .82, .83, .825, .82, .82, .82, .82, .83, .84, .835, .81, .77]),
           "shoulder": k([.715, .78, .812, .826, .822, .818, .818, .818, .819, .83, .84, .833, .81, .77]),
           "belt": k([.675, .735, .762, .775, .772, .768, .765, .763, .763, .768, .775, .772, .757, .725]),
           "rail": k([.46, .51, .55, .58, .605, .645, .622, .595, .585, .585, .585, .61, .63, .618]),
           "top": k([.23, .26, .28, .30, .315, .33, .32, .305, .30, .30, .30, .31, .32, .315])},
        z={"under": k([.17, .155, .155, .155, .155, .155, .155, .155, .155, .155, .16, .17, .185, .20]),
           "sill": k([.185, .17, .17, .17, .17, .17, .17, .17, .17, .17, .175, .185, .20, .215]),
           "low": k([.35] * 14),
           "mid": k([.53, .53, .53, .535, .54, .54, .54, .54, .54, .545, .55, .55, .55, .55]),
           "shoulder": k([.655, .685, .71, .735, .745, .755, .762, .77, .778, .788, .80, .805, .80, .79]),
           "belt": k([.722, .762, .80, .823, .84, .855, .865, .873, .88, .89, .90, .905, .90, .88]),
           "rail": k([.745, .79, .828, .852, .872, .90, 1.085, 1.225, 1.258, 1.25, 1.215, 1.055, .94, .888]),
           "top": k([.752, .80, .84, .866, .888, .922, 1.115, 1.275, 1.312, 1.305, 1.262, 1.085, .952, .893]),
           "centre": k([.755, .803, .844, .87, .893, .93, 1.125, 1.285, 1.322, 1.315, 1.272, 1.09, .955, .896])},
        nose={"under": (1.84, 1.73), "sill": (1.90, 1.785), "low": (1.955, 1.825), "mid": (1.945, 1.822), "shoulder": (1.925, 1.812)},
        tail={"under": (-1.84, -1.78), "sill": (-1.90, -1.83), "low": (-1.955, -1.885), "mid": (-1.95, -1.885), "shoulder": (-1.93, -1.872)},
        bow=[(1.80, .115), (1.48, .11), (.98, .12), (.74, .14), (.46, .10), (.14, .06), (-.30, 0), (-.80, -.02), (-1.36, -.05), (-1.57, -.055), (-1.74, -.06), (-1.85, -.065)],
        crease=[("belt", 0, 13, .9), ("shoulder", 0, 13, .75), ("rail", 5, 13, .6), ("rail", 0, 5, .7), ("sill", 0, 13, .5)],
        xcrease=[(10, "rail", "centre", .55), (7, "rail", "centre", .3)],
        fcrease=[("N", "belt", .8), ("T", "belt", .5), ("N", "shoulder", .3), ("N", "sill", .5), ("T", "sill", .5), ("T", "low", .3)],
        round_nose=2.8, round_tail=3.0,
    )


def fangs(place, k):
    """Badge: two eye teeth under a brow."""
    return [prism([(a * k, b * k) for a, b in p], place, .02, .002, "Metal") for p in ([(.008, .030), (.050, .038), (.046, .022), (.008, .014)], [(.012, .006), (.036, .014), (.020, -.036)])]


def front(car, base, i):
    v = base.copy()
    node = "front_%d" % i
    keep = away(car, 0, .40, .55)
    if i:
        push = (0, .05, .075)[i]
        v.move(lambda p: (push * .45 * keep(p) * min(1, p.x / .7), push * keep(p) * (1 - smooth(.5, .82, p.x) * .5), -.02 * keep(p) * (1 - smooth(.2, .3, p.z))))
    ray = Ray(v)
    out = []
    mouth = [[(-1, .20), (.44, .20), (.48, .235), (.47, .345), (-1, .345)],
             [(-1, .20), (.38, .20), (.45, .26), (.40, .47), (-1, .47)],
             [(-1, .185), (.50, .185), (.55, .24), (.50, .49), (-1, .49)]][i]
    duct = [None, [(-1.40, .22), (-1.05, .23), (-1.03, .38), (-1.36, .40)], [(-1.30, .20), (-.98, .21), (-.96, .46), (-1.27, .48)]][i]
    mr = rounded(mouth, [0, .03, .03, .035, 0])
    v.imprint(mr, FACE, lambda f: v.normal(f).y > .3, "mouth")
    if duct:
        v.imprint(rounded(duct, .03), NOSE, lambda f: f.t == "front", "duct")
        carve(v, "duct", .08, (-.3, -1, 0), .006)
    if i == 0:
        # Unpainted lower half with a rub strip, as it left the factory.
        v.cut(lambda p, q: p.z - .455)
        v.paint("Trim", lambda f: f.t == "front" and v.centre(f).z < .455)
    carve(v, "mouth", .09, (0, -1, 0), .006, edge="Trim" if i == 0 else "Paint")
    if i == 0:
        out.append(slats(ray, mr, [.245, .295], .02, .03, .012))
        # One fog lamp left. The other socket has a bung in it.
        for sx in (1, -1):
            p = ray.front(.60, .30)
            lamp = ring_lamp((0, 0, 0), .052, (.0, 1, 0), "LightFront" if sx > 0 else "Trim", "Metal" if sx > 0 else "Trim", 14)
            car.add(node, lamp.shift(sx * p.x, p.y + .018, p.z), whole=True)
        tow = [(.30, 1.93, .262), (.30, 2.0, .262), (.30, 2.025, .235), (.30, 2.0, .208), (.30, 1.93, .208)]
        car.add(node, tube(tow, .008, 6, "Glow"), whole=True)
        car.add(node, box((-.02, ray.front(0, .40).y + .012, .40), (.42, .010, .10), .003, "Trim"), box((-.02, ray.front(0, .40).y + .019, .40), (.39, .006, .072), .002, "Metal"), whole=True)
    elif i == 1:
        out.append(lattice(ray, mr, .045, .035))
        out.append(blade(plan(ray, .18, 1.45, 90, 4, 12), .135, lambda t: .05, .10, .018, "Trim"))
        out.append(ring_lamp(ray.near(Vector((.655, 1.86, .31))) + Vector((-.01, .004, 0)), .05, (.3, 1, 0), seg=14))
    else:
        out.append(lattice(ray, mr, .052, .02, .006))
        car.add(node, box((0, 1.86, .335), (.86, .05, .22), .008, "Metal"), [box((0, 1.888, .245 + .0225 * q), (.84, .012, .010), 0, "Trim") for q in range(9)], whole=True)
        line = plan(ray, .18, 1.45, 90, 4, 14)
        out.append(blade(line, .112, lambda t: .10 + .03 * bump(t, .6, .5), .16, .016, "Trim", "Paint2"))
        for a in (.18, .36):
            p = ray.front(a, .20)
            out.append(tube([p + Vector((0, -.01, .02)), Vector((a, p.y + .085, .126))], .005, 6, "Metal"))
        e = line[-2][0]
        out.append(fin(rounded([(e.y - .02, .12), (e.y + .18, .12), (e.y + .12, .23), (e.y - .02, .26)], .02), e.x + .055, .008))
        for z, l in ((.40, .085), (.49, .065)):
            ps = [ray.side(y, z + s) for y, s in ((1.62, .040), (1.69, .016), (1.76, 0))]
            out.append(canard(ray, [p for p in ps if p], [l * .7, l, l * .75]))
    car.close(v)
    car.add(node, v, *out)


def rear(car, base, i):
    v = base.copy()
    node = "rear_%d" % i
    keep = away(car, 1, .40, .55)
    if i:
        push = (0, .035, .06)[i]
        v.move(lambda p: (push * .7 * keep(p) * min(1, p.x / .7), -push * keep(p) * (1 - smooth(.5, .82, p.x) * .5), 0))
    ray = Ray(v)
    out = []
    pl = [(-1, .425), (.245, .425), (.26, .44), (.26, .535), (.245, .55), (-1, .55)]
    v.imprint(pl, FACE, lambda f: v.normal(f).y < -.3, "plate")
    carve(v, "plate", .018, (0, 1, 0), .003)
    yb = ray.back(.2, .56).y
    car.add(node, plate(yb + .012, .488), whole=True)
    if i == 0:
        v.cut(lambda p, q: p.z - .41)
        v.paint("Trim", lambda f: f.t == "rear" and v.centre(f).z < .41)
        # Pea-shooters: both on show, one slightly bent.
        for sx, t in ((1, 0), (-1, 5)):
            car.add(node, exhaust((sx * .46, -1.985, .205), .032, .24, tilt=t, seg=12), whole=True)
        out.append(sweep([ray.back(x, .355) + Vector((0, -.004, 0)) for x in (.30, .45, .58)], slab(.012, .035, .003), m="LightRear"))
    else:
        dif = [None, [(-1, .10), (.38, .10), (.34, .31), (-1, .31)], [(-1, .10), (.60, .10), (.52, .37), (-1, .37)]][i]
        v.imprint(rounded(dif, [0, 0, .03, 0]), FACE, lambda f: f.t == "rear" and (v.normal(f).y < -.2 or v.centre(f).z < .3), "dif")
        v.remove(lambda f: f.t == "dif")
        y1 = diffuser(car, node, ray, dif, [[], [0, .13, .26], [0, .11, .22, .33]][i], -1.62, .145, (0, .02, .06)[i], .15)
        if i == 1:
            out += [exhaust((.46, y1 - .09, .225), .055, .24, tilt=-4)]
        else:
            out += [exhaust((.46, y1 - .13, .235), .072, .28, flare_=1.14, tilt=-8)]
            out.append(blade(plan(ray, .30, -1.45, -90, -36, 8), .140, .035, .10, .014, "Trim", "Paint2"))
        side = [[(-1.02, .30), (-.90, .30), (-.90, .45), (-1.04, .45)], [(-1.06, .28), (-.88, .28), (-.88, .50), (-1.10, .50)]][i - 1]
        v.imprint(rounded(side, .02), TAIL, lambda f: f.t == "rear" and v.normal(f).x > .2, "vent")
        carve(v, "vent", .05, (-1, .5, 0), .004)
        for z in ([.35, .40] if i == 1 else [.335, .39, .445]):
            ps = [ray.side(y, z) for y in (-1.67, -1.75, -1.83)]
            ps = [p - Vector((.012, 0, 0)) for p in ps if p]
            if len(ps) > 1:
                out.append(sweep(ps, slab(.03, .008), m="Trim"))
    car.close(v)
    car.add(node, v, *out)


def skirt(car, base, i):
    v = base.copy()
    node = "skirt_%d" % i
    out = []
    y0, y1 = AX[0] - car.arch, AX[1] + car.arch
    if i:
        w = (0, .05, .08)[i]
        v.move(lambda p: (w * (1 - smooth(.20, .325, p.z)) * smooth(0, .12, y0 - p.y) * smooth(0, .12, p.y - y1), 0, -.012 * (1 - smooth(.17, .25, p.z))))
    ray = Ray(v)
    edge = lambda z, a=.03: [p for p in (ray.side(lerp(y0 - a, y1 + a, q / 8), z) for q in range(9)) if p]
    if i == 0:
        v.cut(lambda p, q: p.z - .25)
        v.paint("Trim", lambda f: f.t == "skirt" and v.centre(f).z < .25)
    if i == 1:
        out.append(sweep([p + Vector((.012, 0, -.045)) for p in edge(.195)], slab(.10, .016, .004), m="Trim"))
        out.append(fin(rounded([(.80, .14), (.52, .14), (.62, .285), (.80, .29)], .015), ray.side(.70, .22).x + .018, .01))
        out.append(fin(rounded([(-.60, .14), (-.84, .14), (-.84, .30), (-.76, .29)], .015), ray.side(-.75, .22).x + .02, .01))
    if i == 2:
        ps = edge(.195)
        out.append(sweep([p + Vector((.03, 0, -.055)) for p in ps], slab(.16, .014, .004), m="Trim"))
        out.append(sweep([p + Vector((.111, 0, -.055)) for p in ps], slab(.008, .018, .002), m="Paint2"))
        for y in (.66, .33, 0, -.33, -.66):
            q = ray.side(y, .23)
            out.append(tube([q + Vector((-.01, 0, .01)), (q.x + .08, y, .148)], .005, 6, "Metal"))
        for ax in (0, 1):
            out += overfender(car, ax, .062, .095, lip=.0)
    car.close(v)
    car.add(node, v, *out)


def hood(car, base, i):
    v = base.copy()
    node = "hood_%d" % i
    out = []
    ray0 = Ray(base)
    if i == 0:
        out += [hood_pin(ray0, .50, 1.66)]
    if i == 1:
        v.move(lambda p: (0, 0, .024 * (1 - smooth(.20, .32, abs(p.x))) * smooth(.75, 1.0, p.y) * (1 - smooth(1.45, 1.75, p.y))))
        # A row of slots cut across each side.
        for q in range(4):
            y = 1.02 + q * .095
            v.imprint(rounded([(.35, y), (.54, y - .02), (.54, y + .035), (.35, y + .055)], .012, 2), TOP, None, "vent")
        carve(v, "vent", .03, (0, .3, -1), .004)
        out.append(hood_pin(Ray(v), .50, 1.66))
    if i == 2:
        ray = Ray(v)
        # Off-the-shelf letterbox scoop, bolted on and proud of it.
        rings = []
        for t, w, h in ((0, .30, .085), (.10, .298, .084), (.45, .28, .064), (.8, .25, .030), (1.0, .235, -.006)):
            y = lerp(1.62, 1.0, t)
            rings.append([Vector((x, y, ray.down(min(abs(x), .34), y).z + z)) for x, z in ((w + .025, -.02), (w, h * .75), (w - .03, h), (0, h * 1.05), (-w + .03, h), (-w, h * .75), (-w - .025, -.02))])
        sc = loft(rings, "Paint2", False, False, 40)
        if sc.normal(next(iter(sc.F.values()))).x < 0:
            sc.flip()
        r0 = rings[0]
        th = Mesh()
        th.face([th.vert(p + Vector((0, -.12, -.004))) for p in r0], None, "", "Trim")
        if th.normal(th.F[1]).y < 0:
            th.flip()
        car.add(node, sc, sweep([p + Vector((0, .004, 0)) for p in r0], slab(.03, .012, .003), up=(0, 1, 0), m="Trim"), th, lattice_flat([(p.x, p.z - .004) for p in r0], 1.57, .034), whole=True)
        for y, x in ((1.55, .345), (1.25, .325), (1.05, .30)):
            p = ray.down(x, y)
            out.append(lathe([(.009, -.004), (.009, .004), (.006, .007), (0, .007)], p, (0, 0, 1), 6, "Metal", 30))
        out.append(hood_pin(ray, .52, 1.66))
    car.close(v)
    car.add(node, v, *out)


def spoiler(car, i):
    ray = car.ray
    n = "spoiler_%d" % i
    xs = [0, .15, .30, .44, .54]
    # The roof edge: walk back until the skin falls away.
    ry = lambda x: -1.36 - .05 * (1 - (x / .775) ** 2)
    rz = lambda x, y: ray.down(x, y).z
    if i < 3:
        reach, lift, th = [(.075, -.012, .020), (.20, .012, .034), (.30, .055, .040)][i]
        rings = []
        for x in xs + ([.60] if i else []):
            y = ry(min(x, .54))
            z = rz(min(x, .52), y + .10) - (0 if x < .55 else .03)
            z1 = rz(min(x, .52), y + .01) - (0 if x < .55 else .03)
            k = 1 - smooth(.42, .62, x) * .35
            rings.append([(x, y + .12, z + .002), (x, y + .03, z1 + .016 + lift * .3), (x, y - reach * k, z1 + lift + .004), (x, y - reach * k - .006, z1 + lift - .006), (x, y - reach * k + .004, z1 + lift - th * .55), (x, y - .01, z1 - th - .01), (x, y + .06, z1 - .02)])
        car.add(n, seamless(loft(rings, "Paint", True, True, 38)))
        if i:
            car.add(n, sweep([(x, ry(x) - reach - .002, rz(min(x, .52), ry(x) + .01) + lift - .012) for x in (0, .12, .22)], slab(.010, .010), m="LightRear"))
        if i == 1:
            z = rz(.52, ry(.5) + .01)
            car.add(n, fin(rounded([(-1.40, z - .015), (-1.62, z + .012), (-1.60, z - .03), (-1.47, z - .09)], .01), .605, .012, "Paint"))
        if i == 2:
            # Second element on standoffs above the first.
            z = rz(.3, -1.38)
            car.add(n, wing([(0, -1.52, z + .135, .17, .022, .012, 12), (.40, -1.515, z + .13, .17, .022, .012, 12), (.61, -1.49, z + .115, .155, .02, .01, 12)], "Trim"))
            car.add(n, fin(rounded([(-1.36, z - .01), (-1.60, z - .03), (-1.73, z + .06), (-1.72, z + .185), (-1.50, z + .16)], .025), .617, .012, "Paint2"))
            car.add(n, fin([(-1.50, z + .02), (-1.62, z + .035), (-1.63, z + .14), (-1.55, z + .13)], .28, .010, "Trim"))
    else:
        # Full time-attack wing carried off the tailgate.
        zt = 1.46
        car.add(n, wing([(0, -1.74, zt, .30, .034, .022, 8), (.45, -1.74, zt, .30, .034, .022, 8), (.84, -1.71, zt - .022, .28, .03, .018, 11)], "Trim"))
        car.add(n, wing([(0, -2.02, zt + .08, .10, .016, .008, 30), (.84, -1.98, zt + .062, .10, .016, .008, 32)], "Paint2"))
        car.add(n, fin(rounded([(-1.62, zt - .17), (-2.02, zt - .13), (-2.11, zt + .12), (-1.82, zt + .10), (-1.62, zt + .02)], .03), .846, .010, "Paint2"))
        for y0, y1 in ((-1.66, -1.76),):
            za, zb = rz(.42, y0), rz(.42, y1)
            pl = rounded([(y0, za - .012), (y1, zb - .012), (-1.90, zt + .025), (-1.80, zt + .008)], [0, 0, .01, .01])
            car.add(n, fin(pl, .42, .012, "Metal"))
            p, q = ray.down(.42, -1.68), ray.down(.42, -1.75)
            car.add(n, sweep([p + Vector((0, .03, .024)), q + Vector((0, -.02, -.004))], slab(.06, .012, .003), m="Trim"))
        car.add(n, tube([(.42, -1.46, rz(.42, -1.46) - .005), (.42, -1.80, zt - .03)], .009, 6, "Metal"))


def build():
    car = Car("stray", spec(), AX, (.722, .73), arch=.375)
    # Boxed arches of the period.
    car.flare(0, .026, .13)
    car.flare(1, .030, .14)
    # The dent: someone found a bollard with the left rear quarter. Applied after mirroring, see below.
    car.freeze()
    car.cut_arches()
    s = car.skin
    body = lambda f: f.t == "body"
    side = lambda f: body(f) and s.normal(f).x > .2
    car.split(lambda p: p.z - .555, lambda f: s.centre(f).y > AX[0] + .2, "front")
    car.split(lambda p: p.z - .575, lambda f: s.centre(f).y < AX[1] - .2, "rear")
    car.split(lambda p: p.z - .325, lambda f: abs(s.centre(f).y) < .95 and s.centre(f).x > .5, "skirt")
    s.imprint(rounded([(.18, 5.35), (4.85, 5.30), (4.85, 8.6), (.18, 8.6)], [.10, .10, 0, 0]), CAGE, lambda f: body(f) and s.centre(f).y > .6 and s.normal(f).z > .5, "hood")
    parts = {t: s.take(lambda f: f.t == t) for t in ("front", "rear", "skirt", "hood")}
    cab = lambda f: body(f) and s.centre(f).z > .80
    car.glaze([
        (rounded([(5.10, 6.20), (6.90, 6.20), (6.90, 8.6), (5.10, 8.6)], [.08, .12, 0, 0]), cab),
        (rounded([(10.14, 6.16), (11.72, 6.16), (11.72, 8.6), (10.14, 8.6)], [.10, .10, 0, 0]), cab),
        (rounded([(5.55, 5.13), (8.40, 5.13), (8.44, 5.86), (6.98, 5.88)], [.03, .04, .05, .10]), cab),
        (rounded([(8.58, 5.13), (9.95, 5.15), (9.80, 5.84), (8.62, 5.86)], [.04, .06, .10, .05]), cab),
    ])
    door = rounded([(.72, .335), (.72, .60), (.70, .835), (.40, .862), (-.50, .872), (-.52, .60), (-.52, .335)], [.05, .3, .03, 0, .04, .3, .05], 4)
    car.groove(door, SIDE, side)
    # Rub strip and handle.
    s.imprint([(.835, .50), (-.835, .50), (-.835, .555), (.835, .555)], SIDE, side, "strip")
    emboss(s, "strip", .012, .004, "Trim", "Trim")
    s.imprint(rounded([(-.42, .69), (-.24, .686), (-.24, .728), (-.42, .732)], .012), SIDE, side, "pocket")
    carve(s, "pocket", .02, None, .003, "Trim", "Trim")
    hp = [car.ray.side(y, .712) + Vector((.004, 0, 0)) for y in (-.415, -.37, -.29, -.245)]
    hp[0].x -= .012
    hp[-1].x -= .012
    car.add("Body", sweep(hp, slab(.012, .022, .004), m="Trim"))
    # Tailgate and fuel flap.
    car.line([(11.86, 8.6), (11.86, 6.2), (10.2, 5.86), (9.99, 5.92), (9.99, 8.6)], CAGE, lambda f: body(f) and s.centre(f).z > .85)
    # Headlamps: square housing, two round units each, indicator at the corner.
    s.imprint(rounded([(-1.56, .582), (-1.12, .582), (-1.00, .598), (-1.00, .672), (-1.14, .702), (-1.56, .705)], .018, 2), NOSE, lambda f: body(f) and s.centre(f).y > 1.4, "lamp")
    carve(s, "lamp", .05, (-.12, -1, 0), .005, "Trim", "Trim", new="lampfloor")
    for x, r in ((.475, .050), (.605, .050)):
        p = car.ray.front(x, .643)
        car.add("Body", ring_lamp(p + Vector((0, -.010, 0)), r, (.10, 1, 0), seg=16))
    s.imprint(rounded([(-1.10, .590), (-1.01, .604), (-1.01, .668), (-1.10, .684)], .01, 1), NOSE, lambda f: f.t == "lampfloor", "drl")
    emboss(s, "drl", .030, .003, "LightFront", "LightFront")
    # Grille slot between the lamps with a bright strip.
    s.imprint(rounded([(-1, .590), (.375, .590), (.385, .60), (.385, .685), (.375, .695), (-1, .695)], 0), FACE, lambda f: body(f) and s.centre(f).y > 1.7, "slot")
    carve(s, "slot", .05, (0, -1, 0), .004)
    gp = [(-1, .590), (.385, .590), (.385, .695), (-1, .695)]
    car.add("Body", slats(car.ray, gp, [.612, .632, .653, .673], .014, .02, .008, "Trim"))
    car.add("Body", slats(car.ray, gp, [.6425], .004, .010, .006, "Paint2"))
    yf = car.ray.front(.02, .643).y
    car.add("Body", fangs(lambda u, w, d: (u, yf + .012 - d, .643 + w), .8))
    # Tail lamps: tall blocks either side of the tailgate, three stacked cells.
    s.imprint(rounded([(-1.32, .60), (-1.05, .60), (-1.02, .62), (-1.03, .845), (-1.06, .862), (-1.30, .862)], .015, 2), TAIL, lambda f: body(f) and s.centre(f).y < -1.6, "lamp")
    carve(s, "lamp", .035, (-.1, 1, 0), .004, "Trim", "Trim", new="lampfloor")
    lf = lambda f: f.t == "lampfloor"
    for z0, z1 in ((.615, .687), (.700, .762), (.775, .848)):
        cell = [(-1.305, z0), (-1.045, z0), (-1.045, z1), (-1.295, z1)]
        s.imprint(rounded(cell, .012, 1), TAIL, lf, "bar")
        s.imprint(rounded(grown(cell, -.012), .008, 1), TAIL, lambda f: f.t == "bar", "lampfloor")
        if z0 != .700:
            s.imprint(rounded(grown(cell, -.026), .006, 1), TAIL, lf, "bar")
    emboss(s, "bar", .022, .003, "LightRear", "LightRear")
    # Black panel and badge bar between them.
    s.imprint(rounded([(-3, .665), (-1.385, .665), (-1.385, .80), (-3, .80)], [0, .015, .015, 0], 2), TAIL, lambda f: body(f) and s.centre(f).y < -1.7, "panel")
    carve(s, "panel", .010, (0, 1, 0), .004)
    yb = car.ray.back(.02, .73).y
    car.add("Body", fangs(lambda u, w, d: (u, yb - .006 + d, .732 + w), 1.0))
    car.close(s, True, True)
    # Dented on one side only: mirror first, then push the left rear quarter in.
    full = slim.slim(s, .0007, 4.5).mirrored()

    def dent(p):
        d = (p - Vector((-.84, -1.60, .70))).length
        k = max(0, 1 - (d / .20) ** 2)
        return (.022 * k * k, 0, 0)
    full.move(dent)
    car.add("Body", full, whole=True)
    # Mirrors: the right one is the original, the left came off something else.
    mr = mirror((.775, .52, .895), (.905, .50, .96), (.19, .09, .125))
    car.add("Body", mr, whole=True)
    ml = mirror((.775, .52, .895), (.905, .50, .96), (.19, .09, .125), "Paint2")
    car.add("Body", ml.xform(Matrix.Diagonal((-1, 1, 1, 1))), whole=True)
    car.add("Body", wiper(car, -.50, .02), wiper(car, .06, .54), whole=True)
    # Bent aerial and rear wiper.
    z = car.ray.down(.50, .20).z
    car.add("Body", tube([(-.50, .18, z - .01), (-.52, .02, z + .16), (-.56, -.20, z + .30)], [.006, .004, .003], 5, "Metal"), lathe([(.016, 0), (.012, .015), (0, .018)], (-.50, .18, z - .006), (0, 0, 1), 8, "Trim"), whole=True)
    w0, w1 = car.ray.down(.02, -1.745), car.ray.down(.30, -1.665)
    if w0 and w1:
        car.add("Body", sweep([w0 + Vector((-.02, 0, .014)), w1 + Vector((0, 0, .014))], slab(.014, .014), m="Trim"), whole=True)
    car.wells()
    car.floor()
    car.skin = s
    car.cabin(.50, -.98, ((-.12, .34),), z_floor=.26, shelf=-1.60, rear_bench=-.86)
    neon(car, .13)
    for i in range(3):
        front(car, parts["front"], i)
        rear(car, parts["rear"], i)
        skirt(car, parts["skirt"], i)
        hood(car, parts["hood"], i)
    for i in range(4):
        spoiler(car, i)
    car.mark2("light_f", car.ray.front(.54, .643) + Vector((0, .02, 0)))
    car.mark2("light_r", car.ray.back(.66, .73) - Vector((0, .02, 0)))
    car.mark("exhaust_0", (-.46, -2.0, .22))
    car.mark("exhaust_1", (.46, -2.0, .22))
    return car


if __name__ == "__main__":
    main(build)
