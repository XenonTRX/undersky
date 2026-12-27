"""Everyone else on the road: cruiser, bastion, sedan, taxi, van and the bullion truck. One mesh each, no kits.
Usage: tools/blender.sh tools/blender/cars/npc.py -- [name ...]   (default: all)"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cars_common import *
from carparts import split_node

COLOURS = {"cruiser": ((.015, .025, .07), (.75, .78, .82)), "bastion": ((.02, .025, .04), (.55, .58, .62)), "sedan": ((.18, .20, .24), (.4, .4, .42)),
           "taxi": ((.80, .42, .02), (.02, .02, .02)), "van": ((.62, .64, .66), (.05, .30, .42)), "armored": ((.16, .19, .17), (.62, .45, .08))}


def lines(n, t, axles, cowl, head, roof, end, base):
    """Fourteen section positions for a car with these landmarks (all y, nose first)."""
    a, b = axles
    m = lambda p, q: (p + q) / 2
    return [n, n - .16, m(n - .16, a), a, m(a, cowl), cowl, m(cowl, head), head, roof, end, m(end, base), base, m(base, t + .16), t]


def saloon(Y, w, belt, bonnet, roof, rail, boot, lift=0.0, screen=None, nose=.13, tail=.12, crease=.8, rnose=2.8):
    """Three-box shape from a handful of numbers. belt: (front, cowl, rear) heights; bonnet: (front, cowl) centre heights;
    roof: (header, peak, end) centre heights; rail: roof half width; boot: (front, end) centre heights."""
    k = lambda v: list(zip(Y, v))
    hw = lambda d, e: k([w - e, w - d - (e - d) * .45, w - d, w - d, w - d, w - d - .005, w - d - .005, w - d - .005, w - d, w - d, w - d, w - d, w - d - (e - d) * .3, w - e])
    zb = pchip([(Y[0], belt[0]), (Y[5], belt[1]), (Y[11], belt[2]), (Y[13], belt[2] - .012)])
    cz = [bonnet[0], None, None, None, None, bonnet[1], None, roof[0], roof[1], roof[2], None, boot[0], None, boot[1]]
    zc = pchip([(y, v) for y, v in zip(Y, cz) if v is not None])
    c = [zc(y) for y in Y]
    c[6] = lerp(bonnet[1], roof[0], .56)
    c[10] = lerp(roof[2], boot[0], .50)
    b = [zb(y) for y in Y]
    r = [lerp(b[i], c[i], .62) for i in range(14)]
    for i, d in ((6, .055), (7, .062), (8, .055), (9, .062), (10, .055)):
        r[i] = c[i] - d
    rx = [w * .56, w * .62, w * .67, w * .71, w * .74, w * .78, lerp(w * .78, rail, .55), rail + .012, rail, rail, lerp(rail, w * .73, .45), w * .74, w * .76, w * .70]
    s = nose, tail
    return Spec(
        Y,
        x={"under": hw(.12, .26), "sill": hw(.045, .12), "low": hw(.018, .085), "mid": hw(.012, .08), "shoulder": hw(.014, .085), "belt": hw(.075, .15), "rail": k(rx), "top": k([x * .5 for x in rx])},
        z={"under": k([.185 + lift, .17 + lift] + [.165 + lift] * 9 + [.18 + lift, .20 + lift, .22 + lift]), "sill": k([.20 + lift, .185 + lift] + [.18 + lift] * 9 + [.195 + lift, .215 + lift, .235 + lift]),
           "low": k([.36 + lift * .7] * 14), "mid": k([.55 + lift * .4] * 14), "shoulder": k([v - .085 for v in b]), "belt": k(b), "rail": k(r), "top": k([lerp(p, q, .82) for p, q in zip(r, c)]), "centre": k(c)},
        nose={"under": (Y[0] + s[0] - .08, Y[0] - .08), "sill": (Y[0] + s[0] - .01, Y[0] - .02), "low": (Y[0] + s[0] + .04, Y[0] + .02), "mid": (Y[0] + s[0] + .035, Y[0] + .02), "shoulder": (Y[0] + s[0] + .015, Y[0] + .01)},
        tail={"under": (Y[13] - s[1] + .08, Y[13] + .08), "sill": (Y[13] - s[1] + .01, Y[13] + .03), "low": (Y[13] - s[1] - .04, Y[13] - .02), "mid": (Y[13] - s[1] - .035, Y[13] - .025), "shoulder": (Y[13] - s[1] - .015, Y[13] - .015)},
        bow=[(Y[0], nose), (Y[3], nose), (Y[5], screen or .14), (Y[7], .06), (Y[8], 0), (Y[9], -.04), (Y[11], -.07), (Y[13], -tail)],
        crease=[("belt", 0, 13, crease), ("shoulder", 0, 13, crease * .8), ("rail", 5, 11, .5), ("rail", 0, 5, .6), ("sill", 0, 13, .5)],
        fcrease=[("N", "belt", .7), ("T", "belt", .8), ("N", "sill", .4), ("T", "sill", .4)], round_nose=rnose, round_tail=3.0,
    )


def begin(name, sp, axles, hubs, diet=(.0018, 9), **kw):
    car = Car(name, sp, axles, hubs, cheap=True, **kw)
    car.diet = diet
    review.COL["Paint"] = (COLOURS[name][0], .2, .35)
    review.COL["Paint2"] = (COLOURS[name][1], .1, .35)
    return car


def tag(car):
    s = car.skin
    return s, (lambda f: f.t == "body"), (lambda f: f.t == "body" and s.normal(f).x > .25), (lambda f: f.t == "body" and s.normal(f).y > .25), (lambda f: f.t == "body" and s.normal(f).y < -.25)


def finish(car, s, inner=.42, pipes=((.52, .25),), wells=12, mirrors=None):
    car.close(s, False)
    car.add("Body", s)
    car.wells(inner, wells)
    car.floor(inner=inner)
    y = car.tail_y
    for x, z in pipes:
        r = .042
        for sx in (-1, 1):      # whole: the decimator makes a mess of something this small
            car.add("Body", lathe([(r * .9, -.20), (r, 0), (r * .8, 0), (r * .8, -.10, "Trim"), (0, -.10, "Trim")], (sx * x, y - .012, z), (0, -1, 0), 9, "Metal", 40), whole=True)
        car.mark("exhaust_1", (x, y - .01, z))
        car.mark("exhaust_0", (-x, y - .01, z))
    if mirrors:
        r, t = mirrors
        b = box(t, (.17, .08, .115), .022, "Paint")
        car.add("Body", b, box(Vector(t) + Vector((0, -.042, 0)), (.14, .004, .085), 0, "Metal"), box((Vector(r) + Vector(t)) / 2 + Vector((0, .0, -.03)), (abs(t[0] - r[0]), .045, .025), 0, "Trim"))
    return car


def lamps(s, poly, proj, sel, bars, mat, depth=.025, tagname="lamp"):
    tagname += mat[5]           # front and rear must not find each other's panels
    s.imprint(poly, proj, sel, tagname)
    carve(s, tagname, depth, None, 0, "Trim", "Trim", new=tagname + "f")
    for b in bars:
        s.imprint(b, proj, lambda f: f.t == tagname + "f", tagname + "b", mat)


def four_doors(car, s, side, y, z_belt, sill=.27):
    """y: front edge, middle post, rear edge."""
    (a, m, r) = y
    car.groove([(a, sill + .02), (a + .03, .60), (a, z_belt - .012), (m, z_belt - .006), (m, sill)], SIDE, side, .008)
    car.line([(m, sill), (r + .16, sill), (r + .02, .60), (r, z_belt - .004), (m, z_belt - .006)], SIDE, side, .008)
    for q in (m + .10, r + .13):
        p = [car.ray.side(v, z_belt - .115) + Vector((.006, 0, 0)) for v in (q + .17, q)]
        car.add("Body", sweep(p, slab(.014, .026), m="Trim"))


def cabin_cheap(car, y_dash, y_back, shelf, z_floor=.30, bench=None, seats=((-.2, .36),)):
    car.cabin(y_dash, y_back, seats, z_floor=z_floor, shelf=shelf, rear_bench=bench, glow=False, wheel_x=None)


def sedan(name="sedan"):
    ax = (1.36, -1.32)
    Y = lines(2.10, -2.16, ax, .78, .18, -.35, -.86, -1.42)
    car = begin(name, saloon(Y, .885, (.735, .875, .915), (.76, .925), (1.385, 1.43, 1.375), .565, (.955, .945)), ax, (.76, .765), arch=.375)
    car.freeze()
    car.cut_arches()
    s, body, side, nose, tail = tag(car)
    cab = lambda f: body(f) and s.centre(f).z > .84
    car.glaze([([(5.12, 6.2), (6.9, 6.2), (6.9, 8.6), (5.12, 8.6)], cab), ([(9.15, 6.2), (10.82, 6.2), (10.82, 8.6), (9.15, 8.6)], cab),
               ([(5.6, 5.14), (8.0, 5.14), (8.02, 5.85), (6.95, 5.87)], cab), ([(8.2, 5.14), (9.75, 5.16), (9.3, 5.80), (8.2, 5.85)], cab)])
    four_doors(car, s, side, (.74, -.36, -1.02), .885)
    lamps(s, [(-1.62, .60), (-1.05, .605), (-1.0, .70), (-1.6, .705)], NOSE, lambda f: body(f) and s.centre(f).y > 1.6, [[(-1.55, .625), (-1.32, .625), (-1.32, .685), (-1.55, .685)], [(-1.26, .625), (-1.05, .635), (-1.03, .68), (-1.26, .685)]], "LightFront")
    lamps(s, [(-1.62, .64), (-1.02, .65), (-1.03, .815), (-1.60, .81)], TAIL, lambda f: body(f) and s.centre(f).y < -1.7, [[(-1.58, .70), (-1.05, .705), (-1.05, .79), (-1.58, .785)]], "LightRear")
    s.imprint([(-1, .60), (.40, .60), (.40, .70), (-1, .70)], FACE, nose, "slot")
    carve(s, "slot", .03, (0, -1, 0), 0)
    s.imprint([(-1, .25), (.55, .25), (.50, .40), (-1, .40)], FACE, nose, "slot2")
    carve(s, "slot2", .04, (0, -1, 0), 0)
    car.add("Body", slats(car.ray, [(-1, .60), (.40, .60), (.40, .70), (-1, .70)], [.65], .01, .02, .02, "Metal", n=3))
    car.split(lambda p: p.z - .30, lambda f: body(f), "valance")
    s.paint("Trim", lambda f: f.t == "valance")
    s.tag("body", lambda f: f.t == "valance")
    car.add("Body", plate(car.ray.back(.05, .50).y - .002, .50), plate(car.ray.front(.05, .48).y + .002, .48, False), whole=True)
    cabin_cheap(car, .55, -.96, -1.40, .28, -.90)
    finish(car, s, mirrors=((.80, .62, .92), (.93, .60, .96)))
    car.mark2("light_f", (.60, 2.10, .65))
    car.mark2("light_r", (.62, -2.16, .74))
    return car


def taxi():
    """Tall, square-shouldered cab with a checker band and a lit roof sign."""
    ax = (1.36, -1.36)
    Y = lines(2.10, -2.16, ax, .86, .38, -.30, -1.00, -1.46)
    car = begin("taxi", saloon(Y, .90, (.80, .905, .92), (.835, .955), (1.47, 1.515, 1.46), .62, (.965, .95), crease=.9, rnose=4), ax, (.77, .77), arch=.375)
    car.freeze()
    car.cut_arches()
    s, body, side, nose, tail = tag(car)
    cab = lambda f: body(f) and s.centre(f).z > .86
    car.glaze([([(5.12, 6.2), (6.9, 6.2), (6.9, 8.6), (5.12, 8.6)], cab), ([(9.15, 6.2), (10.82, 6.2), (10.82, 8.6), (9.15, 8.6)], cab),
               ([(5.6, 5.14), (7.95, 5.14), (7.98, 5.86), (6.95, 5.88)], cab), ([(8.15, 5.14), (9.75, 5.16), (9.35, 5.82), (8.15, 5.86)], cab)])
    four_doors(car, s, side, (.80, -.30, -1.02), .91)
    # Two rows of checks between the arches.
    for r in range(2):
        for q in range(13):
            y = .90 - q * .14 - r * .07
            z = .60 + r * .062
            s.imprint([(y, z), (y - .07, z), (y - .07, z + .062), (y, z + .062)], SIDE, side, None, "Paint2")
    lamps(s, [(-1.76, .62), (-1.06, .62), (-1.05, .765), (-1.76, .765)], NOSE, lambda f: body(f) and s.centre(f).y > 1.6, [[(-1.10, .64), (-1.07, .64), (-1.07, .745), (-1.10, .745)]], "LightFront")
    p = car.ray.front(.575, .692)
    car.add("Body", ring_lamp(p + Vector((0, .0, 0)), .066, seg=12))
    lamps(s, [(-1.46, .56), (-1.06, .56), (-1.05, .85), (-1.45, .85)], TAIL, lambda f: body(f) and s.centre(f).y < -1.7, [[(-1.42, .60), (-1.09, .60), (-1.09, .69), (-1.42, .69)], [(-1.42, .75), (-1.09, .75), (-1.09, .82), (-1.42, .82)]], "LightRear")
    g = [(-1, .62), (.44, .62), (.44, .765), (-1, .765)]
    s.imprint(g, FACE, nose, "slot")
    carve(s, "slot", .035, (0, -1, 0), 0)
    car.add("Body", slats(car.ray, g, [.655, .692, .73], .006, .02, .014, "Metal", n=3))
    # Big rubber bumpers.
    for z, pts in ((.42, plan(car.ray, .42, 1.6, 90, 12, 7)), (.44, plan(car.ray, .44, -1.6, -90, -12, 7))):
        car.add("Body", sweep([p + d * .012 for p, d in pts], slab(.07, .13, .012), m="Trim"))
    zr = car.ray.down(0, -.05).z
    sign = loft([[Vector((x * k, -.05 + y * j, zr + h)) for x, y in ((.30, .10), (-.30, .10), (-.30, -.10), (.30, -.10))] for h, k, j in ((.02, 1, 1), (.17, .92, .62))], "LightFront", True, True, 20)
    car.add("Body", box((0, -.05, zr + .008), (.68, .26, .03), .008, "Trim"), sign, whole=True)
    for sy in (1, -1):            # T A X I
        for gx, bars in ((-.20, [(0, .035, .085, .018), (0, -.005, .02, .085)]), (-.075, [(-.028, -.01, .018, .085), (.028, -.01, .018, .085), (0, .035, .07, .018), (0, -.01, .05, .016)]), (.075, None), (.19, [(0, 0, .02, .095)])):
            y = lambda h: -.05 + sy * (.10 - .038 * (h - .02) / .15 + .002)
            if bars is None:
                for a in (.62, -.62):
                    car.add("Body", box((-sy * gx, y(.095), zr + .095), (.018, .006, .105), 0, "Trim", Matrix.Rotation(a, 3, "Y")), whole=True)
            else:
                for bx, bz, bw, bh in bars:
                    car.add("Body", box((-sy * (gx + bx), y(.095 + bz), zr + .095 + bz), (bw, .006, bh), 0, "Trim"), whole=True)
    car.add("Body", plate(car.ray.back(.05, .62).y - .002, .62), whole=True)
    cabin_cheap(car, .62, -1.02, -1.44, .30, -.94)
    finish(car, s, mirrors=((.82, .70, .95), (.95, .68, .99)))
    car.mark2("light_f", (.60, 2.12, .69))
    car.mark2("light_r", (.66, -2.2, .72))
    return car


def cruiser():
    """Constabulary interceptor: fast saloon, push bar, two-tone doors, long light bar."""
    ax = (1.42, -1.38)
    Y = lines(2.20, -2.24, ax, .80, .16, -.36, -.92, -1.58)
    car = begin("cruiser", saloon(Y, .945, (.755, .885, .945), (.785, .94), (1.345, 1.39, 1.335), .575, (.985, .975), screen=.17, crease=.9), ax, (.815, .825), diet=(.0014, 7), arch=.385)
    car.flare(0, .018, .16)
    car.flare(1, .024, .18)
    car.freeze()
    s, body, side, nose, tail = tag(car)
    s.imprint([(.86, .10), (.62, .905), (-1.12, .938), (-.98, .10)], SIDE, side, None, "Paint2")
    car.cut_arches()
    # Pale doors with a slashed leading edge; roof to match.
    cab = lambda f: body(f) and s.centre(f).z > .86
    car.glaze([([(5.12, 6.2), (6.9, 6.2), (6.9, 8.6), (5.12, 8.6)], cab), ([(9.15, 6.2), (10.84, 6.2), (10.84, 8.6), (9.15, 8.6)], cab),
               ([(5.6, 5.14), (8.0, 5.14), (8.02, 5.85), (6.95, 5.87)], cab), ([(8.18, 5.14), (9.85, 5.16), (9.3, 5.80), (8.18, 5.85)], cab)])
    four_doors(car, s, side, (.76, -.38, -1.08), .905)
    lamps(s, [(-1.72, .60), (-1.22, .585), (-1.0, .635), (-1.02, .715), (-1.22, .705), (-1.70, .675)], NOSE, lambda f: body(f) and s.centre(f).y > 1.6,
          [[(-1.68, .612), (-1.22, .600), (-1.03, .645), (-1.03, .662), (-1.22, .620), (-1.68, .630)], [(-1.55, .642), (-1.42, .640), (-1.42, .678), (-1.55, .672)], [(-1.36, .638), (-1.23, .638), (-1.23, .688), (-1.36, .682)]], "LightFront")
    lamps(s, [(-3, .70), (-1.35, .70), (-1.02, .72), (-1.03, .85), (-1.35, .855), (-3, .84)], TAIL, lambda f: body(f) and s.centre(f).y < -1.8, [[(-1.98, .80), (-1.35, .812), (-1.06, .808), (-1.06, .826), (-1.35, .832), (-1.98, .82)], [(-1.70, .73), (-1.35, .73), (-1.06, .742), (-1.06, .775), (-1.35, .785), (-1.70, .775)]], "LightRear")
    g = [(-1, .575), (.43, .575), (.46, .67), (-1, .69)]
    s.imprint(g, FACE, nose, "slot")
    carve(s, "slot", .035, (0, -1, 0), 0)
    s.imprint([(-1, .25), (.60, .25), (.66, .30), (.58, .47), (-1, .47)], FACE, nose, "slot2")
    carve(s, "slot2", .05, (0, -1, 0), 0)
    car.add("Body", slats(car.ray, [(-1, .25), (.60, .25), (.58, .47), (-1, .47)], [.32, .39], .015, .02, .02, "Trim", n=3))
    s.cut(lambda p, q: p.z - .285, body)
    s.paint("Trim", lambda f: body(f) and s.centre(f).z < .285)
    # Push bar.
    y = car.nose_y
    for x in (.22,):
        car.add("Body", fin([(y - .06, .27), (y + .06, .27), (y + .10, .40), (y + .085, .70), (y + .05, .70), (y + .05, .42), (y - .06, .36)], x, .035, "Trim", .006))
    car.add("Body", [box((0, y + .085, z), (.62, .035, .05), .010, "Trim") for z in (.37, .53, .69)], whole=True)
    car.add("Body", box((.30, y + .075, .53), (.035, .04, .36), .01, "Trim"))
    # Light bar: two long lenses, dark centre with a white work light.
    zr = car.ray.down(0, -.18).z
    car.add("Body", box((0, -.18, zr + .035), (1.18, .30, .035), .010, "Trim"), box((0, -.18, zr + .095), (.16, .27, .10), .02, "Trim"), box((0, -.035, zr + .10), (.10, .02, .05), 0, "LightFront"), whole=True)
    for sx, m in ((-1, "SirenRed"), (1, "SirenBlue")):
        lens = loft([[Vector((sx * x, -.18 + yy * j, zr + z)) for x, yy in ((.085, .135), (.52, .135), (.61, .07), (.61, -.07), (.52, -.135), (.085, -.135))] for z, j in ((.05, 1.0), (.125, .96), (.155, .70))], m, True, True, 40)
        node = "siren_l" if sx < 0 else "siren_r"
        # Repeaters in the grille and on the parcel shelf, so it reads from the bumper of the car ahead too.
        car.add(node, lens, box((sx * .33, car.ray.front(.33, .63).y - .012, .63), (.15, .02, .045), .004, m), box((sx * .26, -1.47, 1.03), (.22, .05, .05), .006, m), whole=True)
        car.add("Body", [box((sx * x, -.18, zr + .022), (.05, .20, .045), 0, "Trim") for x in (.50,)], whole=True)
    # Roof number block, aerials.
    car.add("Body", tube([(.30, -1.80, 1.0), (.30, -1.86, 1.36)], .004, 4, "Trim"), box((0, -.62, zr - .005), (.10, .10, .05), .015, "Trim"), whole=True)
    car.add("Body", plate(car.ray.back(.05, .56).y - .002, .56), whole=True)
    cabin_cheap(car, .56, -1.02, -1.56, .28, -.96)
    finish(car, s, .46, ((.60, .27),), mirrors=((.86, .64, .93), (.99, .62, .975)))
    car.mark2("light_f", (.62, 2.18, .64))
    car.mark2("light_r", (.66, -2.24, .78))
    return car


def bastion():
    """Armoured response truck: flat plate, slit glass, eight-sided arches and a ram."""
    ax = (1.52, -1.48)
    Y = [2.18, 2.02, 1.94, 1.52, 1.12, .84, .56, .30, -.40, -1.10, -2.00, -2.08, -2.16, -2.24]
    k = lambda v: list(zip(Y, v))
    x = {"under": [.80] * 14, "sill": [.90, .98] + [1.0] * 10 + [.98, .94], "low": [.93, 1.01] + [1.035] * 10 + [1.0, .96], "mid": [.95, 1.03] + [1.055] * 10 + [1.02, .98],
         "shoulder": [.94, 1.02] + [1.045] * 10 + [1.01, .97], "belt": [.86, .93, .95, .955, .955, .955, .955, .955, .955, .955, .955, .955, .94, .92],
         "rail": [.66, .72, .74, .76, .78, .80, .77, .74, .74, .74, .74, .76, .78, .80], "top": [.33, .36, .37, .38, .39, .40, .385, .37, .37, .37, .37, .38, .39, .40]}
    z = {"under": [.46, .42] + [.40] * 10 + [.44, .48], "sill": [.48, .44] + [.42] * 10 + [.46, .50], "low": [.62] * 14, "mid": [.80] * 14,
         "shoulder": [.98, 1.02, 1.03, 1.05, 1.07, 1.09, 1.09, 1.09, 1.10, 1.11, 1.12, 1.12, 1.11, 1.09],
         "belt": [1.06, 1.11, 1.13, 1.16, 1.19, 1.215, 1.22, 1.225, 1.235, 1.245, 1.255, 1.25, 1.24, 1.21],
         "rail": [1.08, 1.14, 1.16, 1.20, 1.235, 1.27, 1.55, 1.82, 1.86, 1.84, 1.80, 1.62, 1.45, 1.28],
         "top": [1.09, 1.15, 1.17, 1.215, 1.25, 1.285, 1.59, 1.88, 1.92, 1.90, 1.86, 1.66, 1.47, 1.29], "centre": [1.09, 1.15, 1.17, 1.215, 1.25, 1.285, 1.59, 1.88, 1.92, 1.90, 1.86, 1.66, 1.47, 1.29]}
    allr = ("under", "sill", "low", "mid", "shoulder", "belt", "rail", "top", "centre")
    sp = Spec(Y, {a: k(b) for a, b in x.items()}, {a: k(b) for a, b in z.items()},
              nose={"under": (2.20, 2.14), "sill": (2.26, 2.18), "low": (2.34, 2.24), "mid": (2.32, 2.22), "shoulder": (2.26, 2.18)},
              tail={"under": (-2.24, -2.24), "sill": (-2.28, -2.27), "low": (-2.34, -2.32), "mid": (-2.34, -2.32), "shoulder": (-2.30, -2.28)},
              bow=[(2.18, .06), (.84, .06), (.30, .03), (-.4, 0), (-2.24, -.02)],
              crease=[(r, 0, 13, 1.0) for r in allr[1:7]], xcrease=[(i, "under", "centre", 1.0) for i in range(14)],
              fcrease=[(e, r, 1.0) for e in "NT" for r in allr[1:6]], round_nose=6, round_tail=8)
    car = begin("bastion", sp, ax, (.87, .87), diet=(.002, 6), arch=.50, wheel=1.24, facet=True)
    car.freeze()
    s, body, side, nose, tail = tag(car)
    s.imprint([(.92, .30), (.76, 1.23), (-.90, 1.25), (-.90, .30)], SIDE, side, None, "Paint2")
    car.cut_arches()
    cab = lambda f: body(f) and s.centre(f).z > 1.22
    car.glaze([([(5.30, 6.16), (6.75, 6.16), (6.75, 7.85), (5.30, 7.85)], cab), ([(10.2, 6.25), (11.0, 6.25), (11.0, 7.7), (10.2, 7.7)], cab),
               ([(5.95, 5.24), (7.90, 5.24), (7.90, 5.80), (6.80, 5.80)], cab), ([(8.12, 5.30), (8.90, 5.30), (8.90, 5.76), (8.12, 5.76)], cab), ([(9.12, 5.30), (9.85, 5.30), (9.78, 5.76), (9.12, 5.76)], cab)])
    car.groove([(.80, .47), (.80, 1.20), (-.10, 1.215), (-.10, .47)], SIDE, side, .012)
    car.line([(-.10, .47), (-.82, .47), (-.82, 1.225), (-.10, 1.215)], SIDE, side, .012)
    # Bolted plate over the doors.
    for a, b in ((.70, -.02), (-.18, -.76)):
        s.imprint([(a, .66), (b, .66), (b, 1.00), (a, 1.00)], SIDE, side, "armor%d" % (a > 0))
        emboss(s, "armor%d" % (a > 0), .028, .008, "Paint", "Trim")
        for y in (a - .05, b + .05):
            for zz in (.71, .95):
                car.add("Body", lathe([(.016, 0), (.012, .010), (0, .010)], car.ray.side(y, zz) + Vector((.028, 0, 0)), (1, 0, 0), 6, "Metal", 20))
    for y in (.02, -.70):
        car.add("Body", box(car.ray.side(y, 1.075) + Vector((.012, 0, 0)), (.035, .15, .035), 0, "Trim"))
    # Face: vertical slats behind the ram, lamps in cages.
    g = [(-1, .72), (.52, .72), (.52, 1.0), (-1, 1.0)]
    s.imprint(g, FACE, nose, "slot")
    carve(s, "slot", .06, (0, -1, 0), 0)
    car.add("Body", [box((x, car.nose_y - .045, .86), (.05, .05, .28), 0, "Trim") for x in (.05, .15, .25, .35, .45)])
    lamps(s, [(.60, .80), (.86, .80), (.86, .96), (.60, .96)], FACE, nose, [[(.62, .905), (.84, .905), (.84, .945), (.62, .945)], [(.62, .82), (.84, .82), (.84, .86), (.62, .86)]], "LightFront", .03)
    y = car.nose_y
    ram = [(y - .10, .40), (y + .10, .44), (y + .24, .62), (y + .10, .80), (y - .06, .74)]
    car.add("Body", prism(ram, lambda u, v, w: (-.86 + w, u, v), 1.72, .02, "Metal", True, True), whole=True)
    car.add("Body", [prism(grown(ram, .025), lambda u, v, w: (x + w, u, v), .06, .006, "Trim", True, True) for x in (.30, .74)], tube([(.80, y + .02, .70), (.72, y + .06, 1.02), (0, y + .06, 1.05)], .032, 6, "Trim"))
    # Tail: blocks of light, barred doors, spare wheel.
    lamps(s, [(.74, .74), (.93, .74), (.93, 1.05), (.74, 1.05)], FACE, tail, [[(.76, .76), (.91, .76), (.91, .87), (.76, .87)], [(.76, .92), (.91, .92), (.91, 1.03), (.76, 1.03)]], "LightRear", .02)
    yt = car.tail_y
    car.add("Body", box((0, yt - .04, .50), (1.84, .16, .16), .02, "Trim"), lathe([(.36, -.10), (.40, -.07), (.40, .07), (.36, .10), (.24, .10), (.22, .06, "Metal"), (0, .06, "Metal")], (0, yt - .09, .98), (0, -1, 0), 14, "Rubber", 30), whole=True)
    car.add("Body", [box((.60, yt - .012, z), (.12, .04, .05), 0, "Trim") for z in (.75, 1.05)])
    # Roof: hatch, rails, full-width bar.
    zr = 1.92
    car.add("Body", box((0, -.95, zr + .0), (.70, .62, .08), .02, "Trim"), whole=True)
    car.add("Body", tube([(.66, .10, 1.86), (.66, .06, 1.95), (.66, -1.90, 1.93), (.66, -1.94, 1.83)], .022, 6, "Trim"))
    car.add("Body", box((0, .12, zr + .03), (1.44, .34, .05), .012, "Trim"), box((0, .12, zr + .11), (.20, .30, .12), .02, "Trim"), [box((x, .285, zr + .11), (.07, .02, .07), 0, "LightFront") for x in (-.05, .05)], whole=True)
    for sx, m, node in ((-1, "SirenRed", "siren_l"), (1, "SirenBlue", "siren_r")):
        lens = loft([[Vector((sx * a, .12 + b * j, zr + c)) for a, b in ((.11, .155), (.66, .155), (.72, .08), (.72, -.08), (.66, -.155), (.11, -.155))] for c, j in ((.055, 1.0), (.155, .96), (.185, .7))], m, True, True, 40)
        car.add(node, lens, box((sx * .30, y - .03, 1.06), (.26, .03, .05), .006, m), box((sx * .52, -1.96, 1.885), (.30, .06, .07), .01, m), whole=True)
    car.add("Body", box((1.17, .66, 1.33), (.20, .10, .26), .03, "Trim"), box((1.04, .68, 1.27), (.16, .05, .05), 0, "Trim"))
    cabin_cheap(car, .52, -1.70, -1.72, .55, -1.2, ((-.25, .42),))
    finish(car, s, .55, ((.60, .46),), 16)
    car.mark2("light_f", (.72, 2.30, .88))
    car.mark2("light_r", (.83, -2.32, .90))
    return car


def van():
    """Short-nosed panel van: sliding side door, barn doors, a stripe for the owner's colours."""
    ax = (1.56, -1.46)
    Y = [2.24, 2.10, 1.86, 1.56, 1.42, 1.28, .92, .56, -.30, -1.20, -2.10, -2.18, -2.24, -2.30]
    k = lambda v: list(zip(Y, v))
    x = {"under": [.66, .78, .84] + [.85] * 9 + [.83, .80], "sill": [.80, .90, .935] + [.94] * 9 + [.93, .90], "low": [.84, .93, .96] + [.965] * 9 + [.955, .925], "mid": [.84, .935, .965] + [.97] * 9 + [.96, .93],
         "shoulder": [.82, .92, .955] + [.965] * 9 + [.955, .925], "belt": [.74, .84, .885, .90, .905, .91, .925, .93, .94, .94, .94, .94, .93, .90],
         "rail": [.50, .58, .64, .70, .73, .76, .76, .76, .775, .78, .78, .78, .79, .80], "top": [.25, .29, .32, .35, .365, .38, .385, .39, .40, .40, .40, .40, .40, .40]}
    z = {"under": [.24, .22] + [.21] * 10 + [.23, .25], "sill": [.255, .235] + [.225] * 10 + [.245, .27], "low": [.42] * 14, "mid": [.64] * 14,
         "shoulder": [.80, .87, .94, .99, 1.0, 1.01, 1.02, 1.03, 1.04, 1.05, 1.05, 1.05, 1.04, 1.02], "belt": [.88, .96, 1.03, 1.08, 1.10, 1.12, 1.15, 1.17, 1.19, 1.20, 1.20, 1.20, 1.19, 1.17],
         "rail": [.90, .985, 1.065, 1.125, 1.155, 1.19, 1.56, 1.86, 1.95, 1.95, 1.92, 1.80, 1.55, 1.25], "top": [.905, .995, 1.08, 1.145, 1.18, 1.22, 1.61, 1.93, 2.01, 2.01, 1.98, 1.84, 1.57, 1.26], "centre": [.906, .996, 1.082, 1.148, 1.184, 1.225, 1.62, 1.94, 2.02, 2.02, 1.99, 1.85, 1.575, 1.26]}
    sp = Spec(Y, {a: k(b) for a, b in x.items()}, {a: k(b) for a, b in z.items()},
              nose={"under": (2.30, 2.16), "sill": (2.38, 2.22), "low": (2.42, 2.26), "mid": (2.41, 2.26), "shoulder": (2.39, 2.25)},
              tail={"under": (-2.30, -2.24), "sill": (-2.35, -2.30), "low": (-2.39, -2.34), "mid": (-2.385, -2.34), "shoulder": (-2.37, -2.33)},
              bow=[(2.24, .13), (1.28, .16), (.56, .08), (-.3, 0), (-2.30, -.04)],
              crease=[("belt", 0, 13, .7), ("shoulder", 0, 13, .5), ("rail", 5, 13, .55), ("sill", 0, 13, .5)], xcrease=[(10, "belt", "centre", .6)],
              fcrease=[("N", "belt", .6), ("T", "belt", .3), ("N", "sill", .4)], round_nose=3, round_tail=5)
    car = begin("van", sp, ax, (.81, .81), arch=.385)
    car.freeze()
    s, body, side, nose, tail = tag(car)
    s.imprint([(1.06, .77), (-2.6, .77), (-2.6, .965), (.95, .965)], SIDE, side, None, "Paint2")
    s.imprint([(.80, .99), (-2.6, .99), (-2.6, 1.015), (.78, 1.015)], SIDE, side, None, "Paint2")
    car.cut_arches()
    cab = lambda f: body(f) and s.centre(f).z > 1.05
    car.glaze([([(5.12, 6.16), (6.9, 6.16), (6.9, 8.6), (5.12, 8.6)], cab), ([(5.65, 5.16), (7.72, 5.16), (7.72, 5.78), (6.9, 5.84)], cab), ([(10.95, 6.2), (12.35, 6.2), (12.35, 7.86), (10.95, 7.86)], cab)])
    car.groove([(1.12, .33), (1.15, .80), (1.06, 1.12), (.20, 1.165), (.20, .33)], SIDE, side, .009)
    car.groove([(.05, .33), (.05, 1.74), (-1.02, 1.74), (-1.02, .33)], SIDE, side, .009)
    s.imprint([(-1.02, 1.04), (-2.05, 1.045), (-2.05, 1.07), (-1.02, 1.065)], SIDE, side, None, "Trim")
    car.line([(0, 2.1), (0, .42)], FACE, tail, .010)
    car.groove([(-1, .42), (.76, .42), (.72, 1.86), (-1, 1.86)], FACE, tail, .009)
    for y, zz in ((.34, 1.03), (-.90, 1.0)):
        p = [car.ray.side(v, zz) + Vector((.008, 0, 0)) for v in (y, y - .16)]
        car.add("Body", sweep(p, slab(.02, .03), m="Trim"))
    car.add("Body", [box(car.ray.back(.745, zz) + Vector((0, -.005, 0)), (.06, .03, .07), 0, "Trim") for zz in (.60, 1.45)], box(car.ray.back(.10, .98) + Vector((0, -.012, 0)), (.16, .03, .035), 0, "Trim"))
    lamps(s, [(-1.72, .72), (-1.18, .72), (-1.05, .82), (-1.10, .95), (-1.35, .885), (-1.72, .81)], NOSE, lambda f: body(f) and s.centre(f).y > 1.7, [[(-1.62, .745), (-1.36, .745), (-1.36, .85), (-1.62, .81)], [(-1.28, .75), (-1.18, .76), (-1.12, .83), (-1.15, .90), (-1.28, .86)]], "LightFront")
    lamps(s, [(-1.42, .66), (-1.36, .66), (-1.36, 1.30), (-1.42, 1.30)], TAIL, lambda f: False, [], "LightRear")
    for za, zb in ((.62, .78), (.84, 1.0), (1.06, 1.22)):
        p = car.ray.back(.855, (za + zb) / 2)
        car.add("Body", box((.865, p.y + .012, (za + zb) / 2), (.095, .05, zb - za), .012, "LightRear"))
    g = [(-1, .70), (.52, .70), (.52, .80), (-1, .82)]
    s.imprint(g, FACE, nose, "slot")
    carve(s, "slot", .035, (0, -1, 0), 0)
    car.add("Body", slats(car.ray, g, [.755], .008, .02, .025, "Metal", n=3))
    low = lambda f: s.centre(f).y > 2.0 or s.centre(f).y < -1.9
    for y in (2.0, -1.9):
        s.cut(lambda p, q: p.y - y, lambda f: body(f) and s.centre(f).z < .7)
    s.cut(lambda p, q: p.z - .56, lambda f: body(f) and low(f))
    s.cut(lambda p, q: p.z - .36, lambda f: body(f) and not low(f))
    s.paint("Trim", lambda f: body(f) and s.centre(f).z < (.56 if low(f) else .36))
    car.add("Body", plate(car.ray.back(.05, .50).y - .002, .50), plate(car.ray.front(.05, .50).y + .002, .50, False), whole=True)
    # Roof bars with a ladder, because there is always a ladder.
    zr = 2.02
    car.add("Body", [box((0, y, zr + .05), (1.36, .05, .035), .008, "Trim") for y in (-.2, -1.0, -1.8)], [box((sx * .62, y, zr + .02), (.05, .06, .07), 0, "Trim") for sx in (-1, 1) for y in (-.2, -1.0, -1.8)],
            [box((x, -1.0, zr + .09), (.035, 2.1, .05), 0, "Metal") for x in (.12, .48)], [box((.30, -.15 - .28 * q, zr + .09), (.36, .03, .03), 0, "Metal") for q in range(7)], whole=True)
    cabin_cheap(car, 1.02, -.10, -.12, .40, None, ((.32, .42),))
    car.add("Body", prism([(-.84, .43), (.84, .43), (.84, 1.12), (.69, 1.86), (-.69, 1.86), (-.84, 1.12)], lambda u, v, w: (u, -.14 + w, v), .02, 0, "Trim", True, True), whole=True)
    finish(car, s, .46, ((.60, .26),), mirrors=((.92, 1.02, 1.22), (1.06, 1.0, 1.30)))
    car.mark2("light_f", (.62, 2.28, .80))
    car.mark2("light_r", (.86, -2.38, .92))
    return car


def armored():
    """Bullion truck: plated cab, strongbox body, twin rear doors you can aim for."""
    W = 1.36
    ax = (2.20, -1.92)
    Y = [3.10, 3.00, 2.80, 2.20, 1.95, 1.80, 1.62, 1.44, 1.28, 1.18, 1.08, 1.04, 1.00, .96]
    k = lambda v: list(zip(Y, v))
    x = {"under": [.84] * 14, "sill": [.94, 1.0] + [1.02] * 12, "low": [.98, 1.05] + [1.07] * 12, "mid": [1.0, 1.07] + [1.09] * 12, "shoulder": [.99, 1.06] + [1.085] * 12,
         "belt": [.92, .98, 1.0, 1.01, 1.02, 1.02, 1.02, 1.02, 1.02, 1.02, 1.02, 1.02, 1.02, 1.02], "rail": [.70, .76, .80, .84, .86, .88, .86, .85, .85, .85, .85, .85, .85, .85], "top": [.35, .38, .40, .42, .43, .44, .43, .425, .425, .425, .425, .425, .425, .425]}
    z = {"under": [.50, .46] + [.44] * 12, "sill": [.52, .48] + [.46] * 12, "low": [.70] * 14, "mid": [.95] * 14, "shoulder": [1.16, 1.20, 1.23, 1.26, 1.28, 1.29, 1.29, 1.30, 1.30, 1.30, 1.30, 1.30, 1.30, 1.30],
         "belt": [1.26, 1.31, 1.35, 1.40, 1.43, 1.45, 1.455, 1.46, 1.46, 1.46, 1.46, 1.46, 1.46, 1.46], "rail": [1.29, 1.34, 1.39, 1.46, 1.49, 1.52, 1.92, 2.22, 2.26, 2.26, 2.26, 2.26, 2.26, 2.26],
         "top": [1.30, 1.35, 1.40, 1.475, 1.51, 1.54, 1.97, 2.30, 2.34, 2.34, 2.34, 2.34, 2.34, 2.34], "centre": [1.30, 1.35, 1.40, 1.475, 1.51, 1.54, 1.97, 2.30, 2.34, 2.34, 2.34, 2.34, 2.34, 2.34]}
    allr = ("under", "sill", "low", "mid", "shoulder", "belt", "rail", "top", "centre")
    sp = Spec(Y, {a: k(b) for a, b in x.items()}, {a: k(b) for a, b in z.items()},
              nose={"under": (3.12, 3.06), "sill": (3.18, 3.10), "low": (3.24, 3.14), "mid": (3.23, 3.13), "shoulder": (3.18, 3.10)}, tail={r: (.95, .955) for r in allr[:5]},
              bow=[(3.10, .06), (1.80, .06), (1.44, .02), (.96, 0)], crease=[(r, 0, 13, 1.0) for r in allr[1:7]], xcrease=[(i, "under", "centre", 1.0) for i in range(14)],
              fcrease=[(e, r, 1.0) for e in "NT" for r in allr[1:6]], round_nose=6, round_tail=8)
    car = begin("armored", sp, (ax[0], ax[0]), (.90, .93), diet=(.002, 6), arch=.56, wheel=W, facet=True)
    car.freeze()
    s, body, side, nose, tail = tag(car)
    s.imprint([(3.4, 1.06), (.5, 1.06), (.5, 1.17), (3.4, 1.17)], SIDE, side, None, "Paint2")
    car.cut_arches()
    s.remove(lambda f: s.normal(f).y < -.9)
    cab = lambda f: body(f) and s.centre(f).z > 1.45
    car.glaze([([(5.22, 6.14), (6.80, 6.14), (6.80, 7.88), (5.22, 7.88)], cab), ([(5.98, 5.24), (8.6, 5.24), (8.6, 5.80), (6.85, 5.80)], cab)])
    car.groove([(1.70, .62), (1.70, 1.42), (1.12, 1.43), (1.12, .62)], SIDE, side, .012)
    car.add("Body", box(car.ray.side(1.22, 1.20) + Vector((.015, 0, 0)), (.04, .14, .04), 0, "Trim"))
    g = [(-1, .84), (.56, .84), (.56, 1.12), (-1, 1.12)]
    s.imprint(g, FACE, nose, "slot")
    carve(s, "slot", .05, (0, -1, 0), 0)
    car.add("Body", slats(car.ray, g, [.90, .98, 1.06], .0, .04, .04, "Metal", n=2))
    lamps(s, [(.64, .88), (.92, .88), (.92, 1.08), (.64, 1.08)], FACE, nose, [[(.67, .91), (.89, .91), (.89, 1.05), (.67, 1.05)]], "LightFront", .03)
    car.close(s, False)
    car.add("Body", s)
    car.add("Body", box((0, 3.24, .62), (2.10, .20, .26), .03, "Trim"), [box((sx * .5, 3.35, .62), (.08, .05, .30), .01, "Metal") for sx in (-1, 1)], whole=True)
    # Strongbox: chamfered shell, open at the back behind the doors.
    hw, z0, z1, yb, ch = 1.15, 1.00, 2.68, -3.30, .10
    ring = lambda y, d=0.0: [Vector((sx, y, zz)) for sx, zz in ((hw - d, z0 + d), (hw - d, z1 - ch - d), (hw - ch - d, z1 - d), (-hw + ch + d, z1 - d), (-hw + d, z1 - ch - d), (-hw + d, z0 + d))]
    shell = loft([ring(.92, .05), ring(.87), ring(yb)], "Paint", False, True, 15)
    front_ = Mesh()
    front_.face([front_.vert(p) for p in ring(.92, .05)][::-1], None, "", "Paint")
    if front_.normal(front_.F[1]).y < 0:
        front_.flip()
    inside = loft([ring(yb, .06), ring(-1.9, .06)], "Trim", False, True, 15).flip()
    back = Mesh()
    back.face([back.vert(p) for p in ring(-1.9, .06)], None, "", "Trim")
    if back.normal(back.F[1]).y > 0:
        back.flip()
    frame = Mesh()
    a, b = [frame.vert(p) for p in ring(yb)], [frame.vert(p) for p in ring(yb, .06)]
    for i in range(6):
        j = (i + 1) % 6
        frame.face([a[i], a[j], b[j], b[i]], None, "", "Trim")
        if frame.normal(list(frame.F.values())[-1]).y > 0:
            list(frame.F.values())[-1].v.reverse()
            list(frame.F.values())[-1].n = [Vector((0, -1, 0))] * 4
    under = box((0, -1.2, z0 - .03), (1.7, 4.2, .10), 0, "Trim")
    car.add("Body", shell, front_, inside, back, frame, under, whole=True)
    # What everybody is after.
    review.COL["Gold"] = ((.95, .62, .12), 1.0, .25)
    for r, n in ((0, 4), (1, 3), (2, 2)):
        for q in range(n):
            car.add("Body", box(((q - (n - 1) / 2) * .30, -2.55, z0 + .14 + r * .12), (.26, .62, .10), .02, "Gold"), whole=True)
    # Ribs, stripe, bolts and firing slits on the flanks.
    for y in (.62, -.10, -.82, -1.54, -2.26, -3.10):
        car.add("Body", box((hw + .012, y, 1.80), (.035, .07, 1.44), .01, "Paint"))
    for y0, y1 in ((.58, -.06), (-.14, -.78), (-.86, -1.50), (-1.58, -2.22), (-2.30, -3.06)):
        car.add("Body", box((hw + .003, (y0 + y1) / 2, 1.42), (.012, y0 - y1, .24), 0, "Paint2"))
    car.add("Body", box((hw + .012, -.46, 2.12), (.03, .40, .14), .01, "Trim"), box((hw + .028, -.46, 2.12), (.006, .28, .04), 0, "Glass"))
    # Belly boxes, rear guards.
    car.add("Body", box((.93, .10, .74), (.32, 1.30, .46), .03, "Trim"), box((1.08, .10, .74), (.05, .5, .30), .01, "Metal"))
    r = .60
    arch = [(ax[1] + r * math.cos(math.radians(t)), car.hub_z + r * .93 * math.sin(math.radians(t))) for t in (0, 40, 70, 110, 140, 180)]
    guard = loft([[Vector((x_, y * 1.0 + ax[1] * 0, zz)) for x_ in (.62, 1.16)] + [Vector((x_, ax[1] + (y - ax[1]) * .93, car.hub_z + (zz - car.hub_z) * .93)) for x_ in (1.16, .62)] for y, zz in arch], "Trim", True, True, 20)
    car.add("Body", guard, box((.90, -3.22, .62), (.46, .03, .44), 0, "Rubber"))
    # Doors: separate nodes hinged at the outer edge so a mission can swing or drop them.
    for sx, node in ((-1, "cargo_door_l"), (1, "cargo_door_r")):
        d = Mesh()
        cx, w_, zc_, h_ = sx * .564, 1.12, (z0 + z1) / 2, z1 - z0 - .13
        d.add(box((cx, yb - .035, zc_), (w_, .07, h_), .018, "Paint"))
        d.add(box((cx, yb - .078, zc_ + .40), (w_ - .22, .03, .46), .012, "Paint"))
        d.add(box((cx, yb - .078, zc_ - .32), (w_ - .22, .03, .62), .012, "Paint"))
        d.add(box((cx, yb - .098, zc_ + .42), (.40, .015, .12), 0, "Glass"))
        for zz in (-.60, 0.03, .66):
            d.add(box((sx * 1.05, yb - .075, zc_ + zz), (.12, .06, .12), .012, "Metal"))
        for xx in (.13, .30):
            d.add(tube([(sx * xx, yb - .105, z0 + .05), (sx * xx, yb - .105, z1 - .08)], .018, 6, "Metal"))
            d.add(box((sx * xx, yb - .095, z0 + .16), (.07, .05, .07), 0, "Trim"))
            d.add(box((sx * xx, yb - .095, z1 - .20), (.07, .05, .07), 0, "Trim"))
        d.add(box((sx * .215, yb - .125, zc_ - .02), (.24, .03, .045), .008, "Metal"))
        for q in range(4):      # hazard slashes along the bottom of each door
            x0 = sx * (.12 + q * .24)
            e = prism([(x0, z0 + .10), (x0 + .10, z0 + .10), (x0 + .17, z0 + .24), (x0 + .07, z0 + .24)], lambda u, v, t: (u, yb - .078 + t, v), .01, 0, "Paint2", False)
            d.add(e)
        car.doors = getattr(car, "doors", []) + [(node, d, (sx * 1.09, yb - .035, zc_))]
    # Step, lights, beacons.
    car.add("Body", box((0, yb - .10, .78), (2.20, .30, .10), .02, "Trim"), box((0, yb + .06, .86), (2.0, .10, .24), 0, "Trim"), plate(yb - .03, .62), whole=True)
    car.add("Body", box((.92, yb - .20, .78), (.30, .12, .075), .01, "LightRear"), box((1.045, yb - .012, 2.60), (.12, .05, .07), .01, "LightRear"), box((1.0, yb + .0, .92), (.16, .04, .12), 0, "Trim"))
    car.add("Body", [lathe([(.075, 0, "Trim"), (.070, .02, "Trim"), (.058, .025), (.050, .11), (0, .13)], (sx * .70, 1.30, 2.33), (0, 0, 1), 10, "LightFront", 40) for sx in (-1, 1)], box((0, 1.12, 2.40), (.9, .30, .10), .02, "Trim"), whole=True)
    car.add("Body", box((1.24, 1.66, 1.66), (.12, .14, .36), .03, "Trim"), box((1.12, 1.66, 1.56), (.18, .04, .04), 0, "Trim"), tube([(1.02, 1.02, .60), (1.10, 1.02, 1.0), (1.10, 1.02, 2.72)], .045, 8, "Metal"))
    # Cab interior.
    car.cabin(1.62, 1.02, ((1.10, .45),), z_floor=.80, shelf=1.0, glow=False, wheel_x=None)
    car.wells(.55, 16)
    m = Mesh()
    car.axles = ax
    car.add("Body", box((0, ax[1], car.hub_z), (1.30, .14, .14), .02, "Trim"), box((0, .2, .72), (.9, 5.4, .22), 0, "Trim"), whole=True)
    car.nose_y, car.tail_y = 3.35, yb - .2
    car.mark2("light_f", (.78, 3.24, .98))
    car.mark2("light_r", (.92, yb - .28, .78))
    car.mark("exhaust_0", (-1.10, 1.02, 2.74))
    car.mark("exhaust_1", (1.10, 1.02, 2.74))
    return car


ALL = {"cruiser": cruiser, "bastion": bastion, "sedan": sedan, "taxi": taxi, "van": van, "armored": armored}

if __name__ == "__main__":
    want = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if a in ALL] or list(ALL)
    review.VIEWS.update({"big_rear": ((0, 0, .9), 9.5, 35, 12, 55), "arch": ((1, -1.4, .55), 3.2, 65, 10, 45), "arch_f": ((1, 1.6, .55), 3.2, 100, 10, 45), "big_front": ((0, 0, .9), 9.5, 142, 9, 55)})
    for name in want:
        build_scene()
        car = ALL[name]()
        n = car.finish()
        for node, mesh, pivot in getattr(car, "doors", []):
            ob = split_node(node, mesh, car.uv, pivot)
            n[node] = len(ob.data.polygons)
        export(os.path.join(ROOT, "assets/models/cars/%s.glb" % name))
        print("[car] %s total %d | %s" % (name, sum(n.values()), n))
        out = os.environ.get("REVIEW")
        if out and os.environ.get("SHEET") != "none":
            rims.add_wheels(car, 4 if name != "armored" else 0)
            if os.environ.get("VIEW"):
                review.contact(os.path.join(out, name + "_view.png"), os.environ["VIEW"].split(","), "studio", 2, (620, 400))
                continue
            big = name in ("van", "armored", "bastion")
            review.contact(os.path.join(out, name + "_small.png"), ["big_rear", "big_front"] if big else ["rear34", "front34"], "studio", 2, (620, 400))
