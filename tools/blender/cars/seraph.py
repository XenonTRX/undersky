"""Seraph: mid-engined hypercar. Teardrop cabin pushed forward, high haunches, three feathers of light at each corner."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cars_common import *

Y = [1.98, 1.82, 1.62, 1.34, 1.06, .84, .42, .02, -.36, -.74, -1.08, -1.42, -1.82, -2.10]
AX = (1.34, -1.36)


def spec():
    k = lambda v: list(zip(Y, v))
    return Spec(
        Y,
        x={"under": k([.60, .70, .78, .80, .80, .80, .80, .80, .80, .81, .83, .84, .80, .72]),
           "sill": k([.76, .86, .905, .915, .895, .875, .865, .865, .875, .905, .945, .955, .915, .85]),
           "low": k([.79, .885, .93, .935, .905, .875, .855, .85, .865, .91, .965, .98, .945, .885]),
           "mid": k([.785, .885, .932, .938, .905, .875, .855, .85, .87, .925, .98, .992, .955, .895]),
           "shoulder": k([.765, .87, .92, .928, .90, .88, .868, .868, .885, .93, .978, .99, .952, .895]),
           "belt": k([.70, .79, .835, .845, .825, .805, .795, .795, .805, .83, .865, .875, .845, .80]),
           "rail": k([.44, .49, .52, .54, .585, .645, .585, .515, .475, .465, .485, .52, .55, .55]),
           "top": k([.23, .265, .29, .30, .32, .345, .315, .285, .26, .25, .25, .26, .275, .275])},
        z={"under": k([.15, .13, .13, .13, .13, .13, .13, .13, .13, .13, .14, .155, .185, .22]),
           "sill": k([.165, .145, .145, .145, .145, .145, .145, .145, .145, .145, .155, .17, .20, .24]),
           "low": k([.28, .29, .30, .31, .31, .31, .31, .31, .32, .33, .35, .36, .37, .39]),
           "mid": k([.40, .44, .48, .50, .49, .48, .48, .49, .50, .52, .55, .57, .57, .57]),
           "shoulder": k([.49, .575, .655, .69, .67, .655, .655, .665, .685, .725, .77, .785, .775, .75]),
           "belt": k([.535, .635, .725, .765, .755, .745, .748, .76, .785, .83, .875, .885, .87, .84]),
           "rail": k([.55, .612, .668, .698, .715, .745, .905, 1.005, 1.03, .995, .93, .88, .85, .83]),
           "top": k([.553, .608, .655, .685, .712, .765, .95, 1.055, 1.078, 1.04, .965, .895, .855, .832]),
           "centre": k([.554, .608, .653, .685, .716, .772, .96, 1.065, 1.088, 1.05, .975, .90, .858, .834])},
        nose={"under": (2.13, 1.93), "sill": (2.20, 1.975), "low": (2.235, 2.0), "mid": (2.22, 2.0), "shoulder": (2.18, 1.995)},
        tail={"under": (-2.10, -2.03), "sill": (-2.13, -2.06), "low": (-2.19, -2.11), "mid": (-2.215, -2.13), "shoulder": (-2.20, -2.125)},
        bow=[(1.98, .16), (1.62, .15), (1.06, .19), (.84, .22), (.42, .16), (.02, .08), (-.36, .02), (-.74, 0), (-1.08, 0), (-1.42, -.03), (-1.82, -.06), (-2.10, -.08)],
        crease=[("belt", 0, 13, .75), ("shoulder", 0, 13, .7), ("rail", 5, 13, .5), ("rail", 0, 5, .5), ("sill", 0, 13, .6)],
        fcrease=[("N", "belt", .7), ("T", "belt", .9), ("N", "sill", .6), ("T", "sill", .4)],
        round_nose=2.0, round_tail=3.0,
    )


def wings(place, k):
    """Badge: a pair of folded wings (this is the right one)."""
    return [prism([(a * k, b * k) for a, b in p], place, .016, .0015, "Metal") for p in ([(.004, .022), (.060, .036), (.044, .016), (.004, .004)], [(.004, -.002), (.040, .009), (.028, -.008), (.004, -.018)], [(.004, -.024), (.024, -.015), (.014, -.030), (.004, -.040)])]


def feathers(s, base, step, lean, proj, sel, tag, n=3):
    """Three slim blades fanned above each other."""
    for q in range(n):
        s.imprint([(u + step[0] * q * (1 + lean * i), z + step[1] * q) for i, (u, z) in enumerate(base)], proj, sel, tag)


def front(car, base, i):
    v = base.copy()
    node = "front_%d" % i
    keep = away(car, 0, .33, .455)
    if i:
        push = (0, .04, .06)[i]
        v.move(lambda p: (push * .5 * keep(p) * min(1, p.x / .8), push * keep(p) * (1 - smooth(.6, .95, p.x) * .5), -.015 * keep(p) * (1 - smooth(.15, .25, p.z))))
    ray = Ray(v)
    out = []
    # Two tall corner intakes with a blade nose between; the kits open them up.
    duct = [[(.30, .185), (.62, .20), (.70, .30), (.66, .375), (.36, .30)],
            [(.24, .175), (.64, .185), (.735, .30), (.69, .405), (.32, .33)],
            [(.14, .165), (.66, .175), (.76, .30), (.70, .425), (.20, .375)]][i]
    dr = rounded(duct, .025)
    v.imprint(dr, FACE, lambda f: v.normal(f).y > .15, "duct")
    carve(v, "duct", .12, (-.12, -1, 0), .006)
    if i < 2:
        lip = rounded([(-1, .185), (.17, .185), (.21, .24), (-1, .24)], [0, .012, .012, 0])
        v.imprint(lip, FACE, lambda f: f.t == "front" and v.normal(f).y > .3, "mouth")
        carve(v, "mouth", .06, (0, -1, 0), .005)
    if i == 0:
        out.append(slats(ray, dr, [.25, .31], .05, .05, .010, n=4))
        out.append(blade(plan(ray, .155, 1.66, 90, 4, 14), .132, .018, .10, .014, "Trim"))
    elif i == 1:
        out.append(lattice(ray, dr, .045, .05))
        out.append(blade(plan(ray, .155, 1.66, 90, 4, 16), .112, lambda t: .05 + .03 * bump(t, .6, .5), .14, .014, "Trim"))
        for x in (.36, .50):
            p = ray.front(x, .26)
            out.append(fin(rounded([(p.y - .10, .16), (p.y + .015, .16), (p.y + .0, .33 + .05 * (x - .3)), (p.y - .10, .33)], .008), x, .009))
    else:
        out.append(lattice(ray, dr, .055, .06, .007))
        line = plan(ray, .155, 1.66, 90, 4, 18)
        out.append(blade(line, .092, lambda t: .09 + .05 * bump(t, .62, .5), .18, .014, "Trim", "Paint2"))
        e = line[-2][0]
        out.append(fin(rounded([(e.y - .03, .10), (e.y + .22, .10), (e.y + .15, .23), (e.y - .03, .27)], .02), e.x + .065, .008))
        p = ray.front(.08, .20)
        out.append(fin(rounded([(p.y - .02, .10), (p.y + .075, .10), (p.y - .01, .23)], .006), .08, .008))
        for z, l in ((.33, .10), (.415, .075)):
            ps = [ray.side(y, z + s) for y, s in ((1.76, .045), (1.84, .018), (1.91, .0))]
            out.append(canard(ray, [p for p in ps if p], [l * .7, l, l * .75]))
    car.close(v)
    car.add(node, v, *out)


def rear(car, base, i):
    v = base.copy()
    node = "rear_%d" % i
    keep = away(car, 1, .42, .575)
    if i:
        push = (0, .03, .045)[i]
        v.move(lambda p: (push * .7 * keep(p) * min(1, p.x / .8), -push * keep(p) * (1 - smooth(.6, .95, p.x) * .5), 0))
    ray = Ray(v)
    out = []
    # Open mesh between body and diffuser, plate hung in the middle of it.
    vent = rounded([(-1, .445), (.60, .445), (.76, .47), (.74, .545), (-1, .545)], [0, .03, .02, .02, 0])
    v.imprint(vent, FACE, lambda f: v.normal(f).y < -.2, "mesh")
    carve(v, "mesh", .07, (0, 1, 0), .005)
    out.append(lattice(ray, vent, .036, .012, .006, rear=True))
    dif = [[(-1, .08), (.58, .08), (.54, .33), (-1, .33)], [(-1, .08), (.66, .08), (.60, .365), (-1, .365)], [(-1, .08), (.74, .08), (.66, .40), (-1, .40)]][i]
    v.imprint(rounded(dif, [0, 0, .03, 0]), FACE, lambda f: f.t == "rear" and (v.normal(f).y < -.2 or v.centre(f).z < .28), "dif")
    v.remove(lambda f: f.t == "dif")
    y1 = diffuser(car, node, ray, dif, [[0, .15, .30, .44], [0, .12, .24, .36, .50], [0, .11, .22, .33, .45, .58]][i], -1.76, .125, (.0, .04, .09)[i], .135 - .012 * i)
    car.add(node, plate(ray.back(.1, .425).y - .008, .496, w=.38, h=.09), whole=True)
    # Titanium pair, high and central.
    z = .395 if i == 0 else .42
    ex = [(.115, y1 - .035, .275)] if i == 0 else [(.12, y1 - .065, .285)] if i == 1 else [(.095, y1 - .10, .30), (.225, y1 - .10, .30)]
    for p in ex:
        out.append(exhaust(p, (.055, .068, .055)[i], .24, flare_=(1, 1.08, 1.1)[i], ry=(.055, .056, .055)[i]))
    if i == 0:
        out.append(box((.115, y1 + .03, .275), (.15, .04, .13), .02, "Trim"))
    if i == 2:
        out.append(blade(plan(ray, .36, -1.75, -90, -30, 8), .110, .05, .10, .014, "Trim", "Paint2"))
    # Corner slashes venting the arches.
    sl = [[(-1.27, .33), (-1.13, .33), (-1.10, .47), (-1.24, .47)], [(-1.31, .30), (-1.12, .30), (-1.08, .50), (-1.27, .50)], [(-1.36, .27), (-1.10, .27), (-1.05, .53), (-1.31, .53)]][i]
    v.imprint(rounded(sl, .02), TAIL, lambda f: f.t == "rear", "vent")
    carve(v, "vent", .05, (-.6, .8, 0), .004)
    car.close(v)
    car.add(node, v, *out)


def skirt(car, base, i):
    v = base.copy()
    node = "skirt_%d" % i
    out = []
    y0, y1 = AX[0] - car.arch, AX[1] + car.arch
    if i:
        w = (0, .04, .06)[i]
        v.move(lambda p: (w * (1 - smooth(.17, .285, p.z)) * smooth(0, .12, y0 - p.y) * smooth(0, .12, p.y - y1), 0, 0))
    ray = Ray(v)
    edge = lambda z, a=.03: [p for p in (ray.side(lerp(y0 - a, y1 + a, q / 9), z) for q in range(10)) if p]
    ps = edge(.17)
    if i == 0:
        out.append(sweep([p + Vector((-.006, 0, -.032)) for p in ps], slab(.07, .014, .003), m="Trim"))
    if i == 1:
        out.append(sweep([p + Vector((.018 + .03 * q / 9, 0, -.05)) for q, p in enumerate(ps)], slab(.13, .014, .004), m="Trim"))
        out.append(fin(rounded([(-.55, .115), (-.93, .115), (-.93, .30), (-.84, .30)], .015), ray.side(-.85, .20).x + .05, .009))
    if i == 2:
        out.append(sweep([p + Vector((.035 + .04 * q / 9, 0, -.06)) for q, p in enumerate(ps)], slab(.18, .012, .004), m="Trim"))
        out.append(sweep([p + Vector((.125 + .04 * q / 9, 0, -.06)) for q, p in enumerate(ps)], slab(.008, .017, .002), m="Paint2"))
        out.append(fin(rounded([(-.42, .115), (-.93, .115), (-.93, .38), (-.80, .37)], .02), ray.side(-.85, .20).x + .09, .010, "Paint"))
        out.append(fin(rounded([(.90, .115), (.62, .115), (.72, .25), (.90, .27)], .02), ray.side(.80, .20).x + .055, .009))
        for ax in (0, 1):
            out += overfender(car, ax, .045, .075, rivet=False)
    car.close(v)
    car.add(node, v, *out)


def hood(car, base, i):
    v = base.copy()
    node = "hood_%d" % i
    out = []
    ray0 = Ray(base)
    if i:
        # Air from the nose exits through the lid.
        a = [None, rounded([(.13, 1.36), (.40, 1.30), (.44, 1.44), (.13, 1.54)], .02), rounded([(.05, 1.22), (.44, 1.12), (.49, 1.42), (.05, 1.60)], .025)][i]
        v.move(lambda p: (0, 0, (.012 if i == 1 else .026) * bump(p.y, 1.22 if i == 1 else 1.08, .20) * (1 - smooth(.36, .52, abs(p.x)))))
        v.imprint(a, TOP, None, "vent")
        carve(v, "vent", .06, (0, .5, -1), .005)
        for q in range(2 if i == 1 else 3):
            y = (1.40, 1.23)[i - 1] + q * (.06, .10)[i - 1]
            x0, x1 = (.15, .39) if i == 1 else (.07, .45)
            zz = [ray0.down(x, y).z - .022 for x in (x0, (x0 + x1) / 2, x1)]
            out.append(sweep([(x, y, z) for x, z in zip((x0, (x0 + x1) / 2, x1), zz)], [(-.028, .010), (.028, -.010), (.028, -.004), (-.028, .016)], m="Trim"))
    if i == 2:
        # Spine blade up the middle.
        ray = Ray(v)
        pts = [(1.74, ray.down(0, 1.74).z - .01), (1.14, ray.down(0, 1.14).z - .01), (1.14, ray.down(0, 1.14).z + .05), (1.26, ray.down(0, 1.26).z + .05)]
        car.add(node, fin(rounded(pts, [0, 0, .01, .02]), 0, .010, "Paint2"), whole=True)
    car.close(v)
    car.add(node, v, *out)


def spoiler(car, i):
    ray = car.ray
    n = "spoiler_%d" % i
    ty = lambda x: -2.10 + car.sp.fbow(-2.10) * (1 - (x / .80) ** 2)
    rz = lambda x, y: ray.down(x, y).z
    if i < 2:
        xs = [0, .22, .44, .62, .76]
        a, h, bk = [(.08, .022, -.018), (.26, .10, -.075)][i]
        rings = []
        for x in xs:
            y = ty(x) + .02
            z = rz(x, y + .02)
            k = 1 - smooth(.60, .78, x) * .65
            rings.append([(x, y + a, rz(x, y + a) - .004), (x, y + a * .4, z + h * .30 * k), (x, y + bk * .6, z + h * k), (x, y + bk, z + (h - .007) * k), (x, y + bk * .7, z + h * .55 * k), (x, y - .006, z - .02)])
        car.add(n, seamless(loft(rings, "Paint", True, True, 40)))
    if i == 2:
        # Active wing on two swan struts, tips turned down to the haunches.
        zt = 1.06
        car.add(n, wing([(0, -1.93, zt, .30, .030, .020, 9), (.50, -1.94, zt, .30, .030, .020, 9), (.76, -1.97, zt - .03, .28, .028, .016, 10), (.86, -2.01, zt - .10, .24, .022, .010, 12)]))
        z0, z1 = rz(.40, -1.80), rz(.40, -1.98)
        car.add(n, fin(rounded([(-1.78, z0 - .012), (-1.98, z1 - .012), (-2.12, zt + .01), (-2.0, zt - .005)], [0, 0, .01, .01]), .40, .014, "Trim"))
        car.add(n, sweep([(x, -2.228, zt + .032) for x in (0, .25, .48)], slab(.010, .010), m="LightRear"))
    if i == 3:
        zt = 1.22
        car.add(n, wing([(0, -1.98, zt, .33, .036, .024, 8), (.55, -1.98, zt, .33, .036, .024, 8), (.98, -1.93, zt - .03, .30, .032, .02, 12)], "Trim"))
        car.add(n, wing([(0, -2.29, zt + .09, .11, .018, .009, 30), (.98, -2.21, zt + .065, .11, .018, .009, 32)], "Paint2"))
        car.add(n, fin(rounded([(-1.82, zt - .30), (-2.20, zt - .26), (-2.37, zt + .14), (-2.08, zt + .11), (-1.82, zt + .02)], .04), .985, .010, "Paint2"))
        z0, z1 = rz(.36, -1.66), rz(.36, -1.90)
        car.add(n, fin(rounded([(-1.66, z0 - .012), (-1.90, z1 - .012), (-1.97, 1.10), (-1.99, zt + .045), (-2.13, zt + .055), (-2.13, zt + .030), (-2.03, zt + .02), (-2.05, 1.10)][:2] + [(-2.02, 1.05), (-2.20, zt + .03), (-2.17, zt + .062), (-2.00, zt + .052), (-1.90, 1.08)], [0, 0, .06, .01, .01, .04, .06]), .36, .012, "Metal"))
        # Shark fin down the engine cover.
        pts = [(-.80, rz(0, -.80) - .01), (-2.02, rz(0, -2.02) - .01), (-2.06, zt - .02), (-1.92, zt - .02), (-1.60, 1.08)]
        car.add(n, fin(rounded(pts, [0, 0, .02, .02, .25], 4), 0, .010, "Paint"), whole=True)


def build():
    car = Car("seraph", spec(), AX, (.825, .855), arch=.375)
    car.arch_x = .74
    car.flare(0, .018, .16)
    car.flare(1, .022, .20)
    # Scallop that feeds the side intake: the flank is pulled in behind the door.
    def scallop(p):
        k = bump(p.y, -.62, .46) * bump(p.z, .50, .205) * smooth(-1.02, -.86, p.y)
        return (-.085 * k if p.x > .6 else 0, 0, 0)
    car.skin.move(scallop)
    car.freeze()
    car.cut_arches()
    s = car.skin
    body = lambda f: f.t == "body"
    side = lambda f: body(f) and s.normal(f).x > .2
    car.split(lambda p: p.z - .455, lambda f: s.centre(f).y > AX[0] + .2, "front")
    car.split(lambda p: p.z - .59, lambda f: s.centre(f).y < AX[1] - .2, "rear")
    car.split(lambda p: p.z - .285, lambda f: abs(s.centre(f).y) < 1.0 and s.centre(f).x > .5, "skirt")
    s.imprint(rounded([(.70, 5.95), (4.72, 5.80), (4.86, 6.4), (4.86, 8.6), (.70, 8.6)], [.12, .10, .10, 0, 0]), CAGE, lambda f: body(f) and s.centre(f).y > .8 and s.normal(f).z > .4, "hood")
    parts = {t: s.take(lambda f: f.t == t) for t in ("front", "rear", "skirt", "hood")}
    cab = lambda f: body(f) and s.centre(f).z > .70
    car.glaze([
        (rounded([(5.06, 6.16), (6.94, 6.18), (6.94, 8.6), (5.06, 8.6)], [.08, .12, 0, 0]), cab),
        (rounded([(5.45, 5.14), (8.15, 5.14), (8.75, 5.40), (8.30, 5.82), (6.95, 5.87)], [.03, .06, .10, .10, .10]), cab),
        # Window onto the engine.
        (rounded([(9.15, 6.55), (11.35, 6.65), (11.35, 8.6), (9.15, 8.6)], [.12, .12, 0, 0]), cab),
    ])
    door = rounded([(.70, .295), (.76, .50), (.66, .728), (.40, .735), (-.28, .765), (-.50, .60), (-.36, .295)], [.05, .3, .06, 0, .10, .2, .05], 4)
    car.groove(door, SIDE, side)
    # Side intake at the back of the scallop.
    s.imprint(rounded([(-.74, .36), (-.90, .38), (-.93, .66), (-.70, .70), (-.62, .54)], .035), SIDE, side, "scoop")
    carve(s, "scoop", .12, (-.7, -1, 0), .006)
    car.add("Body", sweep([car.ray.side(-.80, z) + Vector((-.02, 0, 0)) for z in (.38, .47, .56, .67)], slab(.09, .010, .002), up=(1, 0, 0), m="Paint2"))
    # Engine cover: louvres either side of the glass, shut line round the lot.
    car.line([(9.02, 8.6), (9.02, 6.20), (9.4, 6.08), (12.5, 6.05), (12.86, 6.3), (12.86, 8.6)], CAGE, lambda f: body(f) and s.normal(f).z > .3)
    for q in range(4):
        y = -1.62 - q * .085
        s.imprint(rounded([(-1, y), (.37, y + .015), (.37, y - .035), (-1, y - .05)], [0, .012, .012, 0], 2), TOP, lambda f: body(f) and s.normal(f).z > .5, "vent")
    carve(s, "vent", .035, (0, .4, -1), .004)
    # Front fender louvres.
    for q in range(3):
        y = 1.46 - q * .075
        s.imprint(rounded([(.70, y), (.80, y - .012), (.80, y - .042), (.70, y - .034)], .006, 1), TOP, lambda f: body(f) and s.normal(f).z > .5, "vent2")
    carve(s, "vent2", .025, (0, .4, -1), .003)
    # Front lamps: a raked dark blade, three feathers of light and one projector.
    s.imprint(rounded([(-1.44, .492), (-1.18, .488), (-.86, .590), (-.76, .668), (-.92, .655), (-1.20, .560), (-1.42, .520)], [.01, .04, .04, .012, .04, .04, .01]), NOSE, lambda f: body(f) and s.centre(f).y > 1.4, "lamp")
    carve(s, "lamp", .035, (-.1, -1, 0), .004, "Trim", "Trim", new="lampfloor")
    for q in range(3):
        u = -1.30 + .135 * q
        z = .497 + .030 * q + .010 * q * q
        s.imprint([(u, z), (u + .235, z + .047 + .012 * q), (u + .242, z + .056 + .012 * q), (u + .015, z + .010)], NOSE, lambda f: f.t == "lampfloor", "drl")
    emboss(s, "drl", .020, .0015, "LightFront", "LightFront")
    p = car.ray.front(.60, .520)
    car.add("Body", ring_lamp(p + Vector((0, -.016, 0)), .019, (.15, 1, 0), seg=12))
    # Tail: razor line across, three feathers a side.
    s.imprint(rounded([(-3, .618), (-1.52, .618), (-1.14, .605), (-1.12, .790), (-1.42, .775), (-3, .765)], [0, .04, .02, .02, .04, 0]), TAIL, lambda f: body(f) and s.centre(f).y < -1.75 and s.normal(f).z < .6, "lamp")
    carve(s, "lamp", .040, (0, 1, 0), .004, "Trim", "Trim", new="lampfloor")
    lf = lambda f: f.t == "lampfloor"
    s.imprint([(-3, .738), (-1.72, .738), (-1.72, .748), (-3, .748)], TAIL, lf, "bar")
    for q in range(3):
        z = .752 - q * .043
        u = -1.72 + q * .11
        s.imprint([(u, z - .014), (u + .24, z - .024), (-1.14 - .012 * q, z + .012), (-1.14 - .012 * q, z + .020), (u + .24, z - .010), (u, z - .004)], TAIL, lf, "bar")
    emboss(s, "bar", .024, .0015, "LightRear", "LightRear")
    yb = car.ray.back(.02, .69).y
    car.add("Body", wings(lambda u, w, d: (u, yb + .024 + d, .682 + w), 1.1))
    car.close(s, True, True)
    car.add("Body", s)
    car.add("Body", mirror((.83, .60, .785), (1.0, .60, .87), (.20, .10, .085)))
    car.add("Body", wiper(car, -.30, .34, length=.5), whole=True)
    # What you see through the engine window: plenum, two cam covers, a cross brace.
    car.add("Body", box((0, -1.12, .80), (.34, .52, .10), .03, "Metal"), [box((sx * .23, -1.12, .765), (.10, .54, .09), .025, "Paint2") for sx in (-1, 1)],
            [box((0, -.96 - .11 * q, .855), (.30, .035, .02), .006, "Trim") for q in range(4)], box((0, -1.12, .70), (.96, .80, .02), 0, "Trim"), whole=True)
    car.add("Body", tube([(.42, -.84, .83), (0, -1.38, .845)], .011, 6, "Metal"))
    y0 = car.ray.down(0, -.30)
    car.add("Body", loft([[Vector((x * k, y, y0.z - .01 + z * k)) for x, z in ((.07, 0), (.055, .055), (-.055, .055), (-.07, 0))] for y, k in ((-.20, .85), (-.26, 1.0), (-.52, .55), (-.62, .2))], "Paint", True, True, 40), whole=True)
    th = box((0, -.199, y0.z + .013), (.085, .006, .026), .0, "Trim")
    car.add("Body", th, whole=True)
    car.wells(.62)
    car.floor(inner=.62)
    car.cabin(.62, -.66, ((-.12, .33),), z_floor=.17, shelf=-.78, seat_scale=.92)
    neon(car, .105, .14)
    for i in range(3):
        front(car, parts["front"], i)
        rear(car, parts["rear"], i)
        skirt(car, parts["skirt"], i)
        hood(car, parts["hood"], i)
    for i in range(4):
        spoiler(car, i)
    car.mark2("light_f", car.ray.front(.60, .53) + Vector((0, .02, 0)))
    car.mark2("light_r", car.ray.back(.60, .70) - Vector((0, .02, 0)))
    car.mark("exhaust_0", (-.12, -2.22, .28))
    car.mark("exhaust_1", (.12, -2.22, .28))
    return car


if __name__ == "__main__":
    main(build)
