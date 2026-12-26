"""Six rims with tyres and brake discs. Axle along X, face toward +X, radius 0.34, width 0.24, origin at the hub centre.
Material 'Metal' is the recolourable rim; 'Steel' (discs, bolts, polished lips) keeps its own look."""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector, Matrix
from meshkit import *
import carparts
import review

X = (1, 0, 0)
RR = 0.252            # rim edge radius
FX = 0.112            # outer face of the lip


def at(r, a, x):
    """Polar point in the wheel plane."""
    return Vector((x, r * math.cos(a), r * math.sin(a)))


def tyre():
    p = [(RR - 0.012, -0.100), (RR + 0.012, -0.114), (0.300, -0.120), (0.326, -0.108), (0.340, -0.082), (0.340, -0.047), (0.333, -0.044), (0.333, -0.038), (0.340, -0.035),
         (0.340, 0.035), (0.333, 0.038), (0.333, 0.044), (0.340, 0.047), (0.340, 0.082), (0.326, 0.108), (0.300, 0.120), (RR + 0.012, 0.114), (RR - 0.006, 0.100)]
    return lathe(p, (0, 0, 0), X, 32, "Rubber", 32)


def barrel(depth, lip="Metal", lip_w=0.014, step=0.0):
    """Outer lip and the inside of the rim down to depth (metres behind the lip face)."""
    r = RR
    rows = [(r + 0.004, FX - 0.012, lip), (r + 0.002, FX, lip), (r - lip_w + 0.003, FX, lip), (r - lip_w, FX - 0.004, lip)]
    if step:
        rows += [(r - lip_w - 0.004, FX - step, lip), (r - lip_w - 0.018, FX - step - 0.004, "Metal")]
    rin = r - lip_w - (0.018 if step else 0.002)
    rows += [(rin, FX - max(depth, step + 0.01), "Metal"), (rin - 0.006, -0.095, "Trim"), (0.0, -0.095, "Trim")]
    return lathe(rows, (0, 0, 0), X, 32, "Metal", 30)


def disc(x=0.004):
    """Vented brake disc with its bell."""
    m = lathe([(0.176, x - 0.018), (0.176, x), (0.108, x), (0.104, x + 0.004), (0.098, x + 0.004), (0.092, x + 0.018, "Trim"), (0.0, x + 0.018, "Trim")], (0, 0, 0), X, 28, "Steel", 30)
    for i in range(14):         # curved slots catch the light as the wheel turns
        a = 2 * math.pi * i / 14
        p = [at(0.118, a, x + 0.0012), at(0.142, a + 0.09, x + 0.0012), at(0.166, a + 0.24, x + 0.0012)]
        for u, v in zip(p, p[1:]):
            d = (v - u).normalized().cross(Vector(X)) * 0.0028
            m.face([m.vert(u + d), m.vert(v + d), m.vert(v - d), m.vert(u - d)], [Vector(X)] * 4, "", "Trim")
            f = list(m.F.values())[-1]
            if poly_normal(m.pts(f)).x < 0:
                f.v.reverse()
    return m


def spoke(stations, m="Metal", back=0.022, edge=0.006):
    """stations: (radius, angle, half width, x of the face). A bevelled bar from hub to lip."""
    rows = []
    k = len(stations)
    for i, (r, a, w, x) in enumerate(stations):
        a0, r0, a1, r1 = stations[max(0, i - 1)][1], stations[max(0, i - 1)][0], stations[min(k - 1, i + 1)][1], stations[min(k - 1, i + 1)][0]
        d = (at(r1, a1, 0) - at(r0, a0, 0)).normalized()
        s = d.cross(Vector(X)).normalized()
        c = at(r, a, x)
        e = min(edge, w * 0.45)
        rows.append([c + s * w - Vector((back, 0, 0)), c + s * w - Vector((e, 0, 0)), c + s * (w - e), c - s * (w - e), c - s * w - Vector((e, 0, 0)), c - s * w - Vector((back, 0, 0))])
    return loft(rows, m, False, True, 28)


def hub(r, x, cap="Trim", m="Metal", h=0.012, bolts=5, br=0.045):
    out = lathe([(r + 0.006, x - 0.03), (r + 0.004, x - 0.004), (r, x), (0.032, x), (0.030, x + h, cap), (0.024, x + h + 0.003, cap), (0, x + h + 0.003, cap)], (0, 0, 0), X, 20, m, 30)
    for i in range(bolts):
        a = 2 * math.pi * (i + 0.5) / bolts
        out.add(lathe([(0.0085, 0), (0.0085, 0.006), (0.006, 0.009), (0, 0.009)], at(br, a, x), X, 6, "Steel", 20))
    return out


def rivets(n, r, x, s=0.0045):
    out = Mesh()
    for i in range(n):
        out.add(lathe([(s, 0), (s * 0.8, 0.004), (0, 0.004)], at(r, 2 * math.pi * i / n, x), X, 5, "Steel", 30))
    return out


def five():
    """Chunky five-spoke with a concave face."""
    out = [barrel(0.10), hub(0.062, FX - 0.040)]
    for i in range(5):
        a = 2 * math.pi * i / 5 + math.pi / 2
        out.append(spoke([(0.045, a, 0.036, FX - 0.040), (0.10, a, 0.030, FX - 0.036), (0.18, a, 0.031, FX - 0.020), (0.226, a, 0.040, FX - 0.006), (0.246, a, 0.050, FX - 0.005)], back=0.035, edge=0.010))
        for s in (-1, 1):       # machined groove down each spoke
            pass
        g = [at(0.095, a, FX - 0.0352), at(0.21, a, FX - 0.0095)]
        d = Vector((0, -math.sin(a), math.cos(a))) * 0.006
        m = Mesh()
        m.face([m.vert(g[0] + d), m.vert(g[0] - d), m.vert(g[1] - d * 1.5), m.vert(g[1] + d * 1.5)], [Vector(X)] * 4, "", "Trim")
        f = m.F[1]
        if poly_normal(m.pts(f)).x < 0:
            f.v.reverse()
        out.append(m)
    return out


def mesh():
    """Cross-laced mesh in a stepped, riveted lip."""
    out = [barrel(0.09, "Steel", 0.012, 0.016), hub(0.050, FX - 0.022, bolts=0), rivets(20, 0.229, FX - 0.021)]
    n = 10
    for i in range(n):
        a = 2 * math.pi * i / n
        st = math.pi / n
        for s in (-1, 1):
            out.append(spoke([(0.046, a, 0.0075, FX - 0.022), (0.105, a + s * st * 0.42, 0.007, FX - 0.020), (0.165, a + s * st * 1.0, 0.0068, FX - 0.021), (0.226, a + s * st * 1.75, 0.008, FX - 0.024)], back=0.020, edge=0.003))
    return out


def dish():
    """Deep polished dish around a small, thick centre."""
    out = [barrel(0.13, "Steel", 0.010, 0.0)]
    out.append(lathe([(RR - 0.011, FX - 0.004), (RR - 0.022, FX - 0.075), (RR - 0.040, FX - 0.090)], (0, 0, 0), X, 32, "Steel", 60))
    xf = FX - 0.078
    out += [rivets(16, 0.205, xf + 0.001, 0.006), hub(0.060, xf + 0.006, "Steel", bolts=4, br=0.044, h=0.03)]
    out.append(lathe([(0.216, xf - 0.012), (0.216, xf), (0.190, xf), (0.186, xf - 0.022)], (0, 0, 0), X, 32, "Metal", 30))
    for i in range(4):
        a = 2 * math.pi * i / 4 + math.pi / 4
        out.append(spoke([(0.04, a, 0.044, xf + 0.006), (0.12, a, 0.040, xf + 0.010), (0.165, a, 0.052, xf + 0.004), (0.196, a, 0.070, xf - 0.001)], back=0.030, edge=0.008))
    return out


def turbine():
    """Fifteen swept blades, like a compressor face."""
    out = [barrel(0.08), hub(0.052, FX - 0.012, bolts=0, h=0.016)]
    n = 15
    for i in range(n):
        a = 2 * math.pi * i / n
        rows = []
        for r, da, w, x, tw in ((0.044, 0, 0.008, FX - 0.014, 0.010), (0.10, 0.10, 0.013, FX - 0.012, 0.016), (0.17, 0.30, 0.019, FX - 0.010, 0.020), (0.238, 0.60, 0.026, FX - 0.008, 0.022)):
            c = at(r, a + da, x)
            t = Vector((0, -math.sin(a + da), math.cos(a + da)))
            rows.append([c - t * w - Vector((tw + 0.006, 0, 0)), c - t * w - Vector((tw, 0, 0)), c + t * (w - 0.003), c + t * w - Vector((0.004, 0, 0)), c + t * w - Vector((0.012, 0, 0))])
        out.append(loft(rows, "Metal", False, True, 30))
    return out


def split_ten():
    """Five pairs of slim spokes that fork into the lip."""
    out = [barrel(0.10, "Metal", 0.010), hub(0.056, FX - 0.030)]
    for i in range(5):
        a = 2 * math.pi * i / 5 + math.pi / 2
        for s in (-1, 1):
            out.append(spoke([(0.044, a + s * 0.20, 0.013, FX - 0.030), (0.10, a + s * 0.115, 0.0105, FX - 0.026), (0.17, a + s * 0.135, 0.010, FX - 0.014), (0.244, a + s * 0.215, 0.015, FX - 0.004)], back=0.032, edge=0.005))
        out.append(spoke([(0.15, a - 0.13, 0.007, FX - 0.024), (0.15, a, 0.007, FX - 0.026), (0.15, a + 0.13, 0.007, FX - 0.024)], back=0.012, edge=0.002))
    return out


def halo():
    """Closed aero disc: slotted shell with a lit ring."""
    out = [barrel(0.05, "Metal", 0.010)]
    n, k = 6, 6
    r0, r1, r2, r3 = 0.055, 0.128, 0.150, 0.243
    x = lambda r: FX - 0.030 + 0.026 * smooth(0.03, 0.24, r)
    m = Mesh()

    def sector(ra, rb, a0, a1, steps, mat="Metal", dx=0.0, shear=0.0, walls=True):
        ring = []
        for i in range(steps + 1):
            t = i / steps
            ring.append((lerp(a0, a1, t), lerp(a0, a1, t) + shear))
        lo = [m.vert(at(ra, a, x(ra) + dx)) for a, _ in ring]
        hi = [m.vert(at(rb, a, x(rb) + dx)) for _, a in ring]
        nn = Vector((1, 0, 0))
        for i in range(steps):
            m.face([lo[i], hi[i], hi[i + 1], lo[i + 1]], None, "", mat)
        if walls:
            lob = [m.vert(m.P[v] - nn * 0.02) for v in lo]
            hib = [m.vert(m.P[v] - nn * 0.02) for v in hi]
            m.face([lo[0], lob[0], hib[0], hi[0]], None, "", "Trim")
            m.face([hi[-1], hib[-1], lob[-1], lo[-1]], None, "", "Trim")
            for i in range(steps):
                m.face([hi[i], hib[i], hib[i + 1], hi[i + 1]], None, "", "Trim")
                m.face([lo[i + 1], lob[i + 1], lob[i], lo[i]], None, "", "Trim")
    for i in range(n):
        a = 2 * math.pi * i / n
        w = 2 * math.pi / n
        sector(r2, r3, a + 0.07, a + w - 0.07, k, shear=0.16)
        sector(r1 + 0.005, r2 - 0.005, a + 0.02, a + w - 0.02, 5, "Glow", -0.004, walls=False)
    sector(r0, r1, 0, 2 * math.pi, 24)
    sector(r1, r2, 0, 2 * math.pi, 24, "Trim", -0.007, walls=False)
    m.shade(30)
    for f in m.F.values():
        if m.normal(f).x < -0.5:
            f.v.reverse()
            f.n = [-q for q in reversed(f.n)]
    out += [m, lathe([(r0, x(r0)), (0.040, x(r0) + 0.008), (0.036, x(r0) + 0.002, "Trim"), (0, x(r0) + 0.002, "Trim")], (0, 0, 0), X, 24, "Metal", 25)]
    return out


ALL = [five, mesh, dish, turbine, split_ten, halo]


def make():
    review.COL["Steel"] = ((0.55, 0.56, 0.58), 1.0, 0.22)
    obs = []
    for i, fn in enumerate(ALL):
        m = merge(tyre(), disc(-0.045 if fn is dish else 0.004), *fn())
        ob = review.to_object("rim_%d" % i, m)
        print("[rims] rim_%d %d tris" % (i, len(ob.data.polygons)))
        obs.append(ob)
    return obs


def add_wheels(car, idx):
    """For review sheets: fits rim idx on every hub of a Car."""
    import bpy
    review.COL["Steel"] = ((0.55, 0.56, 0.58), 1.0, 0.22)
    m = merge(tyre(), disc(-0.045 if ALL[idx] is dish else 0.004), *ALL[idx]())
    base = review.to_object("rv_wheel", m)
    for i in (0, 1):
        for s in (1, -1):
            o = bpy.data.objects.new("rv_w", base.data)
            o.location = (s * car.hubs[i], car.axles[i], car.hub_z)
            o.rotation_euler = (0.5, 0, 0 if s > 0 else math.pi)
            o.scale = (car.wheel,) * 3
            bpy.context.scene.collection.objects.link(o)
    bpy.data.objects.remove(base)


if __name__ == "__main__":
    carparts.build_scene()
    make()
    root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
    carparts.export(os.path.join(root, "assets/models/cars/rims.glb"))
    out = os.environ.get("REVIEW")
    if out:
        import bpy
        for i in range(6):
            bpy.data.objects["rim_%d" % i].location = (0, (i % 3 - 1) * -0.78, 0.35 + (1 - i // 3) * 0.72)
        review.VIEWS["wall"] = ((0, 0, 0.71), 5.0, 90, 2, 75)
        review.VIEWS["wall34"] = ((0, 0, 0.71), 5.0, 52, 8, 80)
        for k in ("studio", "dusk"):
            review.contact(out + "/rims_%s.png" % k, ["wall", "wall34"], k, 2, (960, 640))
