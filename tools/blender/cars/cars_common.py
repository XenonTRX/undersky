"""Shared add-ons used by several cars, plus the build / review entry point."""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector, Matrix
from meshkit import *
from surface import Spec
from carparts import *
import review
import rims

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))


def seamless(m):
    """Drops faces lying on the centreline, which would hide inside the mirrored part."""
    return m.remove(lambda f: all(abs(m.P[i].x) < 1.5e-3 for i in f.v))


def overfender(car, axle, out, width, rivet=True, m="Paint", edge="Trim", a0=-22, a1=202, lip=0.0):
    """Bolt-on arch: a band hugging the body around the wheel, standing proud by out at the lip."""
    cy, r = car.axles[axle], car.arch
    n = 15
    rings, heads = [], []
    for i in range(n + 1):
        a = math.radians(lerp(a0, a1, i / n))
        ca, sa = math.cos(a), math.sin(a)
        k = 1.0 - 0.35 * (abs(i / n - 0.5) * 2) ** 3

        def on(rr):
            y, z = cy + ca * rr, car.hub_z + sa * rr
            z = max(z, 0.155)
            h = car.ray.side(y, z)
            return Vector((h.x if h else 0.84, y, z))
        p0, p1 = on(r + 0.003), on(r + width * k)
        o = out * k
        d = Vector((0, ca, sa))
        base = max(p0.x, p1.x)
        rings.append([Vector((p0.x - 0.05, p0.y, p0.z)), Vector((base + o - 0.004, p0.y, p0.z)) - d * lip, Vector((base + o, p0.y, p0.z)) + d * 0.006,
                      Vector((lerp(base + o, p1.x, 0.18), *(Vector((p0.y, p0.z)).lerp(Vector((p1.y, p1.z)), 0.55)))), Vector((p1.x + 0.006, p1.y, p1.z)) - d * 0.004, Vector((p1.x - 0.012, p1.y, p1.z))])
        if rivet and i % 3 == 0 and 0 < i < n:
            heads.append(rings[-1][3].lerp(rings[-1][4], 0.35))
    f = loft(rings, m, True, True, 38)
    out_ = [f]
    for h in heads:
        out_.append(lathe([(0.009, -0.004), (0.007, 0.005), (0, 0.005)], h, (1, 0, 0.0), 5, "Metal", 30))
    return out_


def wing_stand(ray, x, y0, y1, z_top, foot, chord, yt0=None, yt1=None, m="Trim", thick=0.012):
    """Upright from the panel to the underside of a wing."""
    za, zb = ray.down(x, y0).z, ray.down(x, y1).z
    yt0 = y0 if yt0 is None else yt0
    yt1 = y1 if yt1 is None else yt1
    poly = [(y0, za - 0.012), (y1, zb - 0.012), (yt1, z_top + 0.004), (yt0, z_top + 0.004)]
    return [fin(poly, x, thick, m), box((x, (y0 + y1) / 2, (za + zb) / 2 + 0.002), (0.05, abs(y1 - y0) + 0.05, 0.012), 0.003, m)]


def lattice_flat(poly, y, pitch, w=0.006, m="Trim", slope=0.7):
    """Diamond mesh in a plane facing the nose. poly in (x, z), any side."""
    out = Mesh()
    xs, zs = [p[0] for p in poly], [p[1] for p in poly]
    for sg in (1, -1):
        c = min(zs) - slope * max(abs(min(xs)), abs(max(xs)))
        while c < max(zs) + slope * max(abs(min(xs)), abs(max(xs))):
            pr = [(p[0], p[1] - sg * slope * p[0]) for p in poly]
            for a, b in spans(pr, c):
                if b - a < 0.008:
                    continue
                o = Vector((0, 0, w * 0.6))
                p, q = Vector((a, y + 0.001 * sg, c + sg * slope * a)), Vector((b, y + 0.001 * sg, c + sg * slope * b))
                out.face([out.vert(p + o), out.vert(p - o), out.vert(q - o), out.vert(q + o)], None, "", m)
                if out.normal(list(out.F.values())[-1]).y < 0:
                    f = list(out.F.values())[-1]
                    f.v.reverse()
                    f.n = [Vector((0, 1, 0))] * 4
            c += pitch
    return out


def hood_pin(ray, x, y):
    p = ray.down(x, y)
    return merge(lathe([(0.022, -0.004), (0.021, 0.003), (0.008, 0.004), (0.007, 0.016), (0, 0.017)], p, (0, 0, 1), 10, "Metal", 30), box(p + Vector((0, 0, 0.011)), (0.05, 0.005, 0.005), 0, "Metal"))


def away(car, axle, z0, z1):
    """Weight for reshaping a bumper: 1 low down and clear of the wheel, 0 at the borders it shares with the body."""
    cy = car.axles[axle]
    return lambda p: smooth(car.arch + .01, car.arch + .17, math.hypot(p.y - cy, p.z - car.hub_z)) * (1 - smooth(z0, z1, p.z))


def diffuser(car, node, ray, poly, fins, y0, zb, ext=0.0, fin_z=0.165, thick=.010, m="Trim"):
    """Ramp under the tail with upright fins. poly is the opening cut in the bumper, in (x, z), right half."""
    top = max(p[1] for p in poly)
    wide = max(p[0] for p in poly)
    slim_ = min(p[0] for p in poly if p[0] > 0 and p[1] > top - .05)
    y1 = ray.back(.1, top + .02).y + .02
    ramp = Mesh()
    rows = []
    for k in range(6):
        t = k / 5
        y, z = lerp(y0, y1, t), lerp(zb, top + .004, t ** 1.6)
        w = lerp(wide, slim_, t) + .02
        rows.append([ramp.vert((0, y, z)), ramp.vert((w, y, z)), ramp.vert((w, y, .13 + .03 * t))])
    for a, b in zip(rows, rows[1:]):
        ramp.face([a[0], b[0], b[1], a[1]], None, "", "Trim")
        ramp.face([a[1], b[1], b[2], a[2]], None, "", "Trim")
    ramp.shade(40)
    if ramp.normal(next(iter(ramp.F.values()))).z > 0:
        ramp.flip()
    car.add(node, ramp)
    for x in fins:
        pl = rounded([(y0 + .05, zb - .012), (y1 - ext, fin_z), (y1 - ext - .012, top - .03), (y1 + .04, top), (y1 + .2, top - .02)], [0, .02, .02, 0, 0])
        car.add(node, fin(pl, x, thick, m), whole=x == 0)
    return y1


def neon(car, z=0.135, inset=0.10):
    """Under-car tubes: visible as thin lines of light when the car is seen from low down."""
    y0, y1 = car.axles[0] - car.arch - 0.08, car.axles[1] + car.arch + 0.08
    x = car.sp.fx["under"](0) - inset
    car.add("Body", tube([(x, y0, z), (x, y1, z)], 0.011, 6, "Glow"))
    car.add("Body", box((x, y0 - 0.1, z + 0.02), (0.03, 0.03, 0.04), 0, "Trim"), box((x, y1 + 0.1, z + 0.02), (0.03, 0.03, 0.04), 0, "Trim"))


SHEETS = {
    "quick": [("rear34", "studio"), ("front34", "studio"), ("chase", "dusk"), ("side", "studio")],
}


def show_kit(kit):
    import bpy
    for o in bpy.data.objects:
        slot, _, i = o.name.partition("_")
        if slot in ("front", "rear", "skirt", "hood", "spoiler") and i.isdigit():
            o.hide_render = int(i) != kit.get(slot, 0)


def main(build):
    """tools/blender.sh <car>.py [paint=r,g,b] ; REVIEW=<folder> also renders contact sheets (SHEET=quick|full|kits|zebra)."""
    build_scene()
    car = build()
    n = car.finish()
    export(os.path.join(ROOT, "assets/models/cars/%s.glb" % car.name))
    print("[car] %s total %d | %s" % (car.name, sum(n.values()), " ".join("%s:%d" % kv for kv in n.items())))
    out = os.environ.get("REVIEW")
    if not out:
        return
    if not os.environ.get("NOWHEELS"):
        rims.add_wheels(car, int(os.environ.get("RIM", "0")))
    base = os.path.join(out, car.name)
    K = lambda i: {"front": i, "rear": i, "skirt": i, "hood": i, "spoiler": i}
    for sh in os.environ.get("SHEET", "stock").split(","):
        if sh == "stock":
            show_kit(K(0))
            review.contact(base + "_stock.png", ["rear34", "front34", "side", "chase", "front", "rear"], "studio")
        elif sh == "dusk":
            show_kit(K(0))
            review.contact(base + "_dusk.png", ["rear34", "front34", "chase", "rearlow", "frontlow", "cabin"], "dusk")
        elif sh == "close":
            show_kit(K(int(os.environ.get("KIT", "0"))))
            review.contact(base + "_close.png", ["rearlow", "frontlow", "cabin", "front34hi"], "studio", 2, (960, 600))
        elif sh == "zebra":
            show_kit(K(0))
            review.contact(base + "_zebra.png", ["rear34hi", "front34hi", "side", "top"], "zebra")
        elif sh == "kits":
            cells = []
            review.setup((640, 400))
            review.light("studio")
            for i in range(1, 4):
                show_kit({"front": min(i, 2), "rear": min(i, 2), "skirt": min(i, 2), "hood": min(i, 2), "spoiler": i} if i < 3 else {"front": 0, "rear": 1, "skirt": 2, "hood": 1, "spoiler": 3})
                for v in ("rear34", "front34hi", "side"):
                    p = "%s_k%d%s.png" % (base, i, v)
                    review.shot(v, p)
                    cells.append(p)
            review.sheet(cells, 3, base + "_kits.png")
        elif sh == "small":               # one cheap look: stock and full kit
            review.setup((560, 350))
            review.light("studio")
            cells = []
            for k, v in ((0, "rear34"), (0, "front34"), (2, "rear34"), (2, "front34hi")):
                show_kit(K(k))
                cells.append("%s_s%d%s.png" % (base, k, v))
                review.shot(v, cells[-1])
            review.sheet(cells, 2, base + "_small.png")
        elif sh.startswith("one:"):       # one:<view>:<kit>:<light>
            _, v, k, l = sh.split(":")
            show_kit(K(int(k)))
            review.contact("%s_%s_%s.png" % (base, v, k), [v], l, 1, (1280, 800))
