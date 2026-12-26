"""Shared modelling kit for every UNDERSKY ship, so they feel built in the same yards.

Blender space: nose +Y, up +Z, right +X, metres. glTF export turns that into Godot's -Z forward.

The one idea everything rests on: `loft` skins a list of rings, and rings may fold back on themselves. An
intake, a nozzle with depth and a hollow cargo bay are all the same operation. Faces remember which station
and segment they came from, so paint layouts and panel breaks are chosen by (station, segment).
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

# name: (base colour, metallic, roughness, emission strength)
MATERIALS = {
    "Paint": ("c8ccd8", 0.45, 0.34, 0), "Paint2": ("ff3d9a", 0.45, 0.34, 0),
    "Trim": ("262a36", 0.55, 0.5, 0), "Metal": ("8b90a0", 0.9, 0.32, 0),
    "Glass": ("0c1524", 0.2, 0.06, 0), "Rubber": ("14151b", 0.0, 0.85, 0),
    "LightFront": ("fff1d2", 0.0, 0.3, 3), "LightRear": ("ff2a3c", 0.0, 0.3, 2.5),
    "Glow": ("38e1ff", 0.0, 0.3, 2.4), "Shard": ("2fe0cc", 0.0, 0.08, 0.75),
    "Windows": ("ffc27a", 0.0, 0.3, 2.6),
    "CargoA": ("c4502e", 0.3, 0.55, 0), "CargoB": ("2f7d86", 0.3, 0.55, 0), "CargoC": ("c9a23a", 0.3, 0.55, 0),
}
MAT_NAMES = list(MATERIALS)
MAT_ID = {n: i for i, n in enumerate(MAT_NAMES)}
TOP, BOTTOM, CAP0, CAP1 = 90, 91, 98, 99  # segment ids: flat top, flat bottom, first and last cap


def srgb(hexa):
    def f(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(hexa[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1.0,)


# ------------------------------------------------------------------ pieces
class Piece:
    """One closed, bevelled chunk of hull. Methods chain."""

    def __init__(self):
        self.bm = bmesh.new()
        self.tag = self.bm.faces.layers.int.new("tag")
        self.flat = self.bm.faces.layers.int.new("flat")
        self.conform = False

    # --- tags
    def faces(self, sel):
        """sel(station, segment, face) or None for every tagged face."""
        out = []
        for f in self.bm.faces:
            t = f[self.tag]
            if t >= 0 and (sel is None or sel(t // 100, t % 100, f)):
                out.append(f)
        return out

    def paint(self, mat, sel=None):
        for f in self.faces(sel):
            f.material_index = MAT_ID[mat]
        return self

    def paint_all(self, mat):
        for f in self.bm.faces:
            f.material_index = MAT_ID[mat]
        return self

    # --- edges and panels
    def bevel(self, width=0.05, seg=1, angle=24.0, sel=None):
        self.bm.normal_update()
        lim = math.radians(angle)
        edges = [e for e in self.bm.edges if e.is_manifold and e.calc_face_angle(0.0) > lim and (sel is None or sel(e))]
        if edges:
            r = bmesh.ops.bevel(self.bm, geom=edges, offset=width, offset_type="OFFSET", segments=seg, profile=0.6,
                                affect="EDGES", clamp_overlap=True, loop_slide=True, material=-1)
            for f in r["faces"]:
                f[self.tag] = -1
        return self

    def panel(self, sel=None, inset=0.035, depth=-0.025, rim="Trim", each=False, mat=None, keep=False):
        """Sink (or raise) the selected faces as one plate, or each as its own plate, leaving a dark gap."""
        faces = self.faces(sel)
        if not faces:
            return self
        self.bm.normal_update()
        op = bmesh.ops.inset_individual if each else bmesh.ops.inset_region
        kw = {} if each else {"use_boundary": True}
        r = op(self.bm, faces=faces, thickness=inset, depth=depth, use_even_offset=True, **kw)
        for f in r["faces"]:
            f[self.tag] = -1
            if rim:
                f.material_index = MAT_ID[rim]
        for f in faces:
            if mat:
                f.material_index = MAT_ID[mat]
            if not keep:
                f[self.tag] = -1
        return self

    # --- placement
    def xf(self, m):
        self.bm.transform(m)
        if m.determinant() < 0:
            bmesh.ops.reverse_faces(self.bm, faces=self.bm.faces[:])
        return self

    def move(self, x=0.0, y=0.0, z=0.0):
        return self.xf(Matrix.Translation((x, y, z)))

    def rot(self, axis, deg, at=(0, 0, 0)):
        t = Matrix.Translation(at)
        return self.xf(t @ Matrix.Rotation(math.radians(deg), 4, axis) @ t.inverted())

    def scale(self, x=1.0, y=1.0, z=1.0):
        return self.xf(Matrix.Diagonal((x, y, z, 1)))

    def copy(self):
        p = Piece.__new__(Piece)
        p.bm = self.bm.copy()
        p.tag = p.bm.faces.layers.int["tag"]
        p.flat = p.bm.faces.layers.int["flat"]
        p.conform = self.conform
        return p

    def mirrored(self):
        return self.copy().scale(-1)

    def flatten(self):
        """Faceted shading, for crystals."""
        for f in self.bm.faces:
            f[self.flat] = 1
        return self

    def surface(self, origin, direction):
        """Matrix whose +Z is the surface normal where the ray lands and whose +Y points at the nose."""
        self.bm.normal_update()
        loc, n, _, _ = BVHTree.FromBMesh(self.bm).ray_cast(Vector(origin), Vector(direction).normalized())
        if loc is None:
            raise ValueError("ray missed the hull: %s %s" % (origin, direction))
        return frame(loc, n)


def frame(pos, normal, forward=(0, 1, 0)):
    z = Vector(normal).normalized()
    y = Vector(forward)
    y = y - z * y.dot(z)
    if y.length < 1e-3:
        y = Vector((0, 0, 1)) - z * z.z
    y.normalize()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(pos)
    return m


# ------------------------------------------------------------------ rings
def sym(y, pts):
    """Half profile, top centre to bottom centre on the +X side, mirrored into a full ring.
    Points are (x, z) or (x, z, dy). Returns (ring, segment ids)."""
    r = [Vector((p[0], y + (p[2] if len(p) > 2 else 0.0), p[1])) for p in pts]
    n = len(r)
    top, bot = r[0].x > 1e-5, r[-1].x > 1e-5
    left = [Vector((-p.x, p.y, p.z)) for p in reversed(r)]
    if not bot:
        left = left[1:]
    if not top:
        left = left[:-1]
    segs = list(range(n - 1)) + ([BOTTOM] if bot else []) + list(range(n - 2, -1, -1)) + ([TOP] if top else [])
    return r + left, segs


def loft(rings, mats="Paint", cap=(True, True), capmat=None, segs=None):
    """Skin rings of equal length. mats is a name or f(station, segment) -> name."""
    p = Piece()
    bm = p.bm
    n = len(rings[0])
    segs = segs or list(range(n))
    vs = [[bm.verts.new(v) for v in ring] for ring in rings]
    pick = mats if callable(mats) else (lambda s, k: mats)
    for s in range(len(rings) - 1):
        for k in range(n):
            q = (vs[s][k], vs[s][(k + 1) % n], vs[s + 1][(k + 1) % n], vs[s + 1][k])
            f = bm.faces.new(q)
            f[p.tag] = s * 100 + segs[k]
            f.material_index = MAT_ID[pick(s, segs[k])]
    cm = capmat if isinstance(capmat, (tuple, list)) else (capmat, capmat)
    for end, ring, sid in ((0, vs[0], CAP0), (1, vs[-1], CAP1)):
        if cap[end]:
            f = bm.faces.new(list(reversed(ring)) if end == 0 else ring)
            st = 0 if end == 0 else len(rings) - 1
            f[p.tag] = st * 100 + sid
            f.material_index = MAT_ID[cm[end] or pick(max(st - end, 0), sid)]
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-4)
    bm.normal_update()
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        bm.normal_update()
    return p


def hull(stations, mats="Paint", cap=(True, True), capmat=None, smooth=0):
    """Symmetric loft from [(y, half profile)]. smooth inserts that many Catmull-Rom stations per interval."""
    if smooth:
        stations = refine(stations, smooth)
    rings, segs = [], None
    for y, pts in stations:
        r, segs = sym(y, pts)
        rings.append(r)
    return loft(rings, mats, cap, capmat, segs)


def refine(stations, n):
    pts = [[Vector((p[0], y + (p[2] if len(p) > 2 else 0.0), p[1])) for p in prof] for y, prof in stations]
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(n + 1):
            t = k / (n + 1)
            ring = []
            for j in range(len(b)):
                m0, m1 = (c[j] - a[j]) * 0.5, (d[j] - b[j]) * 0.5
                t2, t3 = t * t, t * t * t
                v = b[j] * (2 * t3 - 3 * t2 + 1) + m0 * (t3 - 2 * t2 + t) + c[j] * (3 * t2 - 2 * t3) + m1 * (t3 - t2)
                ring.append((max(v.x, 0.0) if b[j].x > 1e-5 or c[j].x > 1e-5 else 0.0, v.z, v.y))
            out.append((0.0, ring))
    out.append((0.0, [(v.x, v.z, v.y) for v in pts[-1]]))
    return out


def circle(c, r, n=16, rz=None, power=2.0, phase=0.5, axis="Y"):
    """Superellipse ring about an axis. power 2 is round, 4 is a squircle."""
    rz = r if rz is None else rz
    out = []
    for i in range(n):
        a = math.tau * (i + phase) / n
        ca, sa = math.cos(a), math.sin(a)
        x = math.copysign(abs(ca) ** (2 / power), ca) * r
        z = math.copysign(abs(sa) ** (2 / power), sa) * rz
        v = {"Y": (x, 0, z), "X": (0, x, z), "Z": (x, z, 0)}[axis]
        out.append(Vector(c) + Vector(v))
    return out


def rrect(c, w, h, ch, roll=0.0, shear=0.0):
    """Chamfered rectangle ring in the XZ plane. shear leans it back: y -= shear * z."""
    w, h = w / 2, h / 2
    ch = min(ch, w * 0.98, h * 0.98)
    pts = [(w - ch, h), (w, h - ch), (w, -h + ch), (w - ch, -h), (-w + ch, -h), (-w, -h + ch), (-w, h - ch), (-w + ch, h)]
    ca, sa = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    return [Vector(c) + Vector((x * ca - z * sa, -shear * z, x * sa + z * ca)) for x, z in pts]


# ------------------------------------------------------------------ solids
def box(size, at=(0, 0, 0), mat="Paint", bevel=0.04, seg=1, front=(1, 1), back=(1, 1), shift=(0, 0), top=(1, 1)):
    """Bevelled box. front/back scale (x, z) of the +Y/-Y faces, shift moves the front face (x, z), top scales the top (x, y)."""
    sx, sy, sz = (s / 2 for s in size)
    rings = []
    for y, (kx, kz), (ox, oz) in ((-sy, back, (0, 0)), (sy, front, shift)):
        ring = []
        for x, z in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
            tx, ty = top if z > 0 else (1, 1)
            ring.append(Vector((x * sx * kx * tx + ox, y * ty, z * sz * kz + oz)))
        rings.append(ring)
    p = loft(rings, mat)
    if bevel:
        p.bevel(bevel, seg)
    return p.move(*at)


def prism(pts, thick, at=(0, 0, 0), mat="Paint", bevel=0.03, axis="X", taper=1.0):
    """Extrude a 2D outline. axis X: outline is (y, z). axis Z: (x, y). axis Y: (x, z)."""
    rings = []
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    for s, k in ((-0.5, 1.0), (0.5, taper)):
        t = s * thick
        ring = []
        for a, b in pts:
            a, b = cx + (a - cx) * k, cy + (b - cy) * k
            ring.append(Vector({"X": (t, a, b), "Z": (a, b, t), "Y": (a, t, b)}[axis]))
        rings.append(ring)
    p = loft(rings, mat)
    if bevel:
        p.bevel(bevel)
    return p.move(*at)


def lathe(profile, sides=16, mats="Metal", at=(0, 0, 0), cap=(True, True), axis="Y", power=2.0, squash=1.0, capmat=None):
    """Revolve [(radius, distance along axis)]; the profile may fold back to make depth."""
    rings = []
    for r, d in profile:
        c = {"Y": (0, d, 0), "X": (d, 0, 0), "Z": (0, 0, d)}[axis]
        rings.append(circle(c, max(r, 1e-6), sides, max(r, 1e-6) * squash, power, axis=axis))
    return loft(rings, mats, cap, capmat).move(*at)


def tube(path, r=0.05, sides=6, mat="Metal", flat=1.0):
    """Pipe or bar along a polyline, mitred at the corners."""
    path = [Vector(p) for p in path]
    r = r if isinstance(r, (list, tuple)) else [r] * len(path)
    rings = []
    ref = None
    for i, p in enumerate(path):
        d0 = (p - path[i - 1]).normalized() if i else (path[1] - p).normalized()
        d1 = (path[i + 1] - p).normalized() if i < len(path) - 1 else d0
        t = (d0 + d1).normalized()
        if ref is None:
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((0, 1, 0))
        u = (ref - t * ref.dot(t)).normalized()
        ref = u
        v = t.cross(u)
        k = 1.0 / max(d0.dot(t), 0.5)
        rings.append([p + (u * math.sin(a) * flat + v * math.cos(a)) * r[i] * k
                      for a in (math.tau * (j + 0.5) / sides for j in range(sides))])
    return loft(rings, mat)


def wing(secs, mats=None, bevel=0.0, profile=None, flaps=None, edge="Paint2", skin="Paint"):
    """Lofted aerofoil. secs: [(leading edge, trailing edge, thickness, up)]. Segments: 0 leading edge (upper), 1 fore skin,
    2 aft skin, 3 trailing edge, 4 aft lower, 5 fore lower, 6 leading edge (lower)."""
    prof = profile or [(0.0, 0.10), (0.10, 0.62), (0.45, 1.0), (1.0, 0.16), (1.0, -0.16), (0.45, -0.8), (0.10, -0.55), (0.0, -0.10)]
    rings = []
    for s in secs:
        le, te, th = Vector(s[0]), Vector(s[1]), s[2]
        up = Vector(s[3]).normalized() if len(s) > 3 else Vector((0, 0, 1))
        rings.append([le.lerp(te, c) + up * h * th * 0.5 for c, h in prof])
    default = {0: edge, 6: edge, 7: edge, 3: "Trim"}
    p = loft(rings, mats or (lambda s, k: default.get(k, skin)))
    for i in flaps or ():   # never sink a flap past the middle of a thin trailing edge
        thin = min(secs[i][2], secs[i + 1][2]) * min(abs(h) for _, h in prof[2:6]) * 0.5
        p.panel(lambda s, k, f: k in (2, 4) and s == i, 0.04, -min(0.03, thin * 0.5))
    if bevel:
        p.bevel(bevel)
    return p


# ------------------------------------------------------------------ fittings
def nozzle(r, length=1.0, sides=16, shell="Trim", inner="Metal", squash=1.0, power=2.0, petals=True, spike=True):
    """Engine nozzle. Exhaust plane at y=0, body runs toward +Y. Deep, dark, with a hot ring at the bottom."""
    prof = [(r * 0.96, length), (r * 1.06, length * 0.62), (r * 0.98, length * 0.5), (r * 0.86, 0.0), (r * 0.76, 0.0),
            (r * 0.72, length * 0.34), (r * 0.66, length * 0.5), (r * 0.26, length * 0.5)]
    if spike:
        prof += [(r * 0.2, length * 0.34), (r * 0.02, length * 0.08)]
    mats = [shell, "Metal", shell, "Metal", inner, "Glow", "Glow", "Metal", "Metal", "Metal"]
    p = lathe(prof, sides, lambda s, k: mats[s], squash=squash, power=power, capmat=(shell, "Metal" if spike else "Glow"))
    p.panel(lambda s, k, f: s == 6, 0.045 * r, 0.02, "Rubber", each=True)  # flame holder spokes
    if petals:
        p.panel(lambda s, k, f: s == 2, 0.03 * max(r, 0.4), -0.02, "Rubber", each=True)
    return p


def slot_nozzle(w, h, length=1.0, ch=None, shell="Trim", roll=0.0):
    """Flat vectoring nozzle: exhaust at y=0, body toward +Y."""
    ch = ch if ch is not None else h * 0.3
    k = lambda y, a, b: rrect((0, y, 0), w * a, h * b, ch * b, roll)
    p = loft([k(length, 0.98, 1.0), k(length * 0.55, 1.03, 1.1), k(length * 0.45, 1.0, 1.0), k(0, 0.94, 0.8), k(0, 0.88, 0.62),
              k(length * 0.4, 0.88, 0.62), k(length * 0.55, 0.84, 0.5)],
             lambda s, q: [shell, "Metal", shell, "Metal", "Trim", "Glow"][min(s, 5)], capmat=(shell, "Glow"))
    p.panel(lambda s, q, f: s == 2, 0.03, -0.02, "Rubber", each=True)
    return p


def fan(r, blades=9, hub=0.28, mat="Metal", twist=38.0, chord=0.34, hubmat="Trim"):
    """Fan disc facing +Y at the origin."""
    parts = [lathe([(r * hub, -0.12 * r), (r * hub, 0.02 * r), (r * hub * 0.6, 0.2 * r), (0.01, 0.28 * r)], 10, hubmat)]
    for i in range(blades):
        b = box((r * (1 - hub * 0.8), r * chord, r * 0.05), (r * (0.5 + hub * 0.4), 0, 0), mat, 0)
        b.rot("X", 90 - twist).rot("Y", 360 * i / blades)
        parts.append(b)
    return parts


def shard(length, r, seed=1, sides=6, satellites=2, axis="Y"):
    """Lift rock: an irregular crystal with a few smaller ones grown out of its flank. Centred on the origin."""
    rng = random.Random(seed)

    def one(l, rad, sd):
        rg = random.Random(sd)
        k = [rg.uniform(0.82, 1.15) for _ in range(sides)]
        off = [rg.uniform(-0.05, 0.05) * l for _ in range(sides)]
        prof = [(0.03, -0.5), (0.72, -0.27), (1.0, -0.1), (0.94, 0.2), (0.5, 0.38), (0.03, 0.5)]
        rings = []
        for a, d in prof:
            ring = []
            for i in range(sides):
                t = math.tau * i / sides + 0.3
                ring.append(Vector((math.cos(t) * rad * a * k[i], d * l + off[i] * (0.4 < a), math.sin(t) * rad * a * k[i])))
            rings.append(ring)
        return loft(rings, "Shard").flatten()

    out = [one(length, r, seed)]
    for i in range(satellites):
        s = one(length * rng.uniform(0.38, 0.55), r * rng.uniform(0.4, 0.55), seed * 7 + i)
        ang = 360 * (i + rng.uniform(0.1, 0.5)) / max(satellites, 1)
        s.rot("X", rng.uniform(18, 34) * rng.choice((-1, 1))).move(0, rng.uniform(-0.16, 0.16) * length, r * 0.62).rot("Y", ang)
        out.append(s)
    if axis == "Z":
        for s in out:
            s.rot("X", 90)
    elif axis == "X":
        for s in out:
            s.rot("Z", 90)
    return out


def cage(length, r, ribs=3, rails=4, bar=0.05, mat="Metal", arc=(0, 360), axis="Y", clamp=True, phase=45.0):
    """The cradle that holds a shard: rib hoops, long rails, and clamps that bite the crystal's ends."""
    out = []
    a0, a1 = arc
    full = a1 - a0 >= 359
    n = 14 if full else max(5, int((a1 - a0) / 26))
    for i in range(ribs):
        y = (i / (ribs - 1) - 0.5) * length * 0.72 if ribs > 1 else 0.0
        rr = r * (1.0 if ribs < 3 or 0 < i < ribs - 1 else 0.86)
        prof = [(-bar * 0.7, y - bar), (bar * 0.7, y - bar), (bar * 0.7, y + bar), (-bar * 0.7, y + bar)]
        rings = []
        for j in range(n + (0 if full else 1)):
            t = math.radians(a0 + (a1 - a0) * j / n)
            rings.append([Vector((math.cos(t) * (rr + d), yy, math.sin(t) * (rr + d))) for d, yy in prof])
        if full:
            rings.append(rings[0])
            out.append(loft(rings, mat, (False, False)))
        else:
            out.append(loft(rings, mat))
    for i in range(rails):
        t = math.radians(phase + 360 * i / rails) if full else math.radians(a0 + (a1 - a0) * i / max(rails - 1, 1))
        c, s = math.cos(t), math.sin(t)
        h = length * 0.5
        path = [(c * r * 0.3, -h, s * r * 0.3), (c * r * 0.86, -h * 0.72, s * r * 0.86), (c * r, 0, s * r),
                (c * r * 0.86, h * 0.72, s * r * 0.86), (c * r * 0.3, h, s * r * 0.3)]
        out.append(tube(path, bar * 0.8, 4, mat))
    if clamp:
        for sgn in (-1, 1):
            c = lathe([(r * 0.08, 0.0), (r * 0.2, 0.02), (r * 0.2, 0.1 * r), (r * 0.08, 0.36 * r)], 6, "Metal")
            if sgn < 0:
                c.rot("Z", 180)
            out.append(c.move(0, sgn * length * 0.46, 0))
    if axis == "Z":
        for p in out:
            p.rot("X", 90)
    elif axis == "X":
        for p in out:
            p.rot("Z", 90)
    return out


def vent(w, l, slats=4, h=0.06, frame_mat="Trim", glow=False):
    """Louvred vent lying on the XY plane, slats across X."""
    t = min(w, l) * 0.12
    f = loft([[Vector((x * w / 2, y * l / 2, -0.05)) for x, y in ((1, 1), (1, -1), (-1, -1), (-1, 1))],
              [Vector((x * (w / 2 - t * 0.3), y * (l / 2 - t * 0.3), h)) for x, y in ((1, 1), (1, -1), (-1, -1), (-1, 1))],
              [Vector((x * (w / 2 - t), y * (l / 2 - t), h)) for x, y in ((1, 1), (1, -1), (-1, -1), (-1, 1))],
              [Vector((x * (w / 2 - t), y * (l / 2 - t), 0.004)) for x, y in ((1, 1), (1, -1), (-1, -1), (-1, 1))]],
             frame_mat, capmat=(frame_mat, "Glow" if glow else "Rubber"))
    out = [f]
    for i in range(slats):
        y = (l - 2 * t) * ((i + 0.5) / slats - 0.5)
        out.append(box((w - 2 * t + 0.02, (l - 2 * t) / slats * 0.72, 0.016), (0, 0, 0), "Metal", 0).rot("X", -32).move(0, y, h * 0.55))
    return out


def gun(length=1.6, r=0.09, barrels=1, body=0.45, mat="Trim", spread=0.13):
    """Gun with its muzzle at the origin and its receiver toward -Y."""
    out = [box((body, length * 0.55, body * 0.8), (0, -length * 0.76, 0), mat, 0.05, front=(0.7, 0.7))]
    for i in range(barrels):
        x = (i - (barrels - 1) / 2) * spread
        out.append(lathe([(r * 0.7, -length * 0.55), (r * 0.7, -0.34), (r * 1.25, -0.32), (r * 1.25, -0.03), (r * 1.05, 0.0), (r * 0.6, 0.0), (r * 0.55, -0.2)],
                         8, "Metal", (x, 0, 0), capmat=("Metal", "Rubber")))
    return out


def rack(tubes=2, w=0.5, h=0.4, l=1.4, mat="Trim"):
    """Missile box with open tubes. Mouth at y=0, body toward -Y."""
    out = [box((w, l, h), (0, -l / 2 - 0.02, 0), mat, 0.04, back=(0.8, 0.7))]
    cols = min(tubes, 2) if tubes < 5 else 3
    rows = -(-tubes // cols)
    r = min(w / cols, h / rows) * 0.36
    for i in range(tubes):
        x = ((i % cols) - (cols - 1) / 2) * w / cols
        z = ((i // cols) - (rows - 1) / 2) * h / rows
        out.append(lathe([(r * 1.15, -0.06), (r * 1.15, 0.03), (r * 0.85, 0.03), (r * 0.85, -0.03)], 8, "Metal", (x, 0, z), capmat=("Metal", "LightRear")))
    return out


def lamp(r=0.1, mat="LightFront", housing="Trim", depth=0.14, sides=8, squash=1.0):
    """Lamp facing +Y at the origin."""
    return lathe([(r * 0.8, -depth), (r * 1.25, -depth * 0.5), (r * 1.2, 0.0), (r * 0.95, 0.0), (r * 0.9, -depth * 0.2)], sides,
                 housing, capmat=(housing, mat), squash=squash)


def lens(pts, mat="Glow", rim=0.04, h=0.03, housing="Trim", bed=0.05, seat=0.25):
    """Flush fitting on the XY plane: outline pts, raised bezel, inlaid face. Lamps, windows, screens, hatches."""
    c = sum((Vector((p[0], p[1], 0)) for p in pts), Vector()) / len(pts)

    def ring(inset, z):
        out = []
        for p in pts:
            v = Vector((p[0], p[1], 0))
            d = c - v
            out.append(v + d.normalized() * min(inset, d.length * 0.8) + Vector((0, 0, z)))
        return out
    return loft([ring(-rim * 0.4, -bed), ring(0, h), ring(rim, h), ring(rim * 1.25, h * seat)], housing, capmat=(housing, mat))


def slab(w, l, r=0.0, mat="Glow", rim=0.03, h=0.03, housing="Trim", bed=0.05, skew=0.0, seat=0.25):
    """Rectangular lens. skew slides the +Y edge along X, r chamfers the corners."""
    a, b = w / 2, l / 2
    pts = [(a + skew, b - r), (a, -b + r), (a - r, -b), (-a + r, -b), (-a, -b + r), (-a + skew, b - r), (-a + r + skew, b), (a - r + skew, b)] if r \
        else [(a + skew, b), (a, -b), (-a, -b), (-a + skew, b)]
    return lens(pts, mat, rim, h, housing, bed, seat)


def hatch(w, l, mat="Paint", r=0.06):
    """Access panel: a dark seam around a plate that sits almost flush."""
    p = slab(w, l, r, mat, min(w, l) * 0.07, 0.026, bed=0.04, seat=0.7)
    p.conform = True
    return p


def stripe(w, l, mat="Paint2", skew=0.0, n=5):
    """Painted flash, a hair proud of the skin."""
    rings = []
    for i in range(n + 1):
        t = i / n * 2 - 1
        y, k = t * l / 2, t * skew
        rings.append([Vector((k - w / 2, y, 0.012)), Vector((k, y, 0.012)), Vector((k + w / 2, y, 0.012)), Vector((k + w / 2, y, -0.03)), Vector((k - w / 2, y, -0.03))])
    p = loft(rings, mat)
    p.conform = True
    return p


def grab(w=0.4, h=0.09, mat="Metal"):
    """Handrail bracket."""
    return tube([(-w / 2, 0, -0.03), (-w / 2, 0, h), (w / 2, 0, h), (w / 2, 0, -0.03)], 0.018, 5, mat)


def blister(w=0.24, l=0.7, h=0.12, mat="Trim"):
    """Teardrop fairing over whatever would not fit under the skin."""
    return box((w, l, h * 2), (0, 0, 0), mat, min(w, h) * 0.3, front=(0.55, 0.35), back=(0.35, 0.2), top=(0.7, 0.92))


def wrap(piece, m, fit):
    """Drape a fitting over the skin so nothing floats or digs in where the hull curves. False if it hangs off an edge."""
    piece.bm.normal_update()
    tree = BVHTree.FromBMesh(piece.bm)
    n = m.to_3x3() @ Vector((0, 0, 1))
    for v in fit.bm.verts:
        z = v.co.z
        o = m @ Vector((v.co.x, v.co.y, 0.0))
        hit = tree.ray_cast(o + n * 0.4, -n, 0.75)
        if hit[0] is None or hit[1].dot(n) < 0.45:
            return False
        v.co = hit[0] + n * z
    return True


def dress(part, piece, specs, mirror=True):
    """Lay fittings on a hull. specs: (origin, direction, fitting or list)."""
    for o, d, fit in specs:
        m = piece.surface(o, d)
        if getattr(fit, "conform", False):
            if wrap(piece, m, fit):
                part.add(fit, mirror)
            else:
                print("[ship]   OVERHANG %s at %s" % (part.name, tuple(round(x, 2) for x in m.translation)))
        else:
            part.add(on(m, fit), mirror)


def band(piece, secs, seg, t, w, mat="Paint2", side=1):
    """Painted chordwise band on a wing, between sections seg and seg+1 at span fraction t, broken at the flap line."""
    return [_band(piece, secs, seg, t, w, a, b, mat, side, 4) for a, b in ((0.13, 0.42), (0.54, 0.88))]


def _band(piece, secs, seg, t, w, c0, c1, mat, side, n):
    piece.bm.normal_update()
    tree = BVHTree.FromBMesh(piece.bm)
    a, b = secs[seg], secs[seg + 1]
    up = (Vector(a[3]).normalized() if len(a) > 3 else Vector((0, 0, 1))) * side
    span = (Vector(b[0]) - Vector(a[0]))
    span.y = 0
    k = w / 2 / max(span.length, 0.01)
    rings = []
    for i in range(n + 1):
        c = c0 + (c1 - c0) * i / n
        ring = []
        for tt, lift in ((t - k, 0.02), (t, 0.02), (t + k, 0.02), (t + k, -0.03), (t - k, -0.03)):
            q = Vector(a[0]).lerp(Vector(b[0]), tt).lerp(Vector(a[1]).lerp(Vector(b[1]), tt), c)
            hit = tree.ray_cast(q + up * 1.0, -up, 2.0)
            ring.append((hit[0] if hit[0] else q) + up * lift)
        rings.append(ring)
    return loft(rings, mat)


def edge_glow(secs, a=0, b=None, r=0.035, mat="Glow", inset=0.0):
    """Light along the trailing edge of a wing, so it reads from behind."""
    pts = []
    for s in secs[a:b]:
        le, te = Vector(s[0]), Vector(s[1])
        pts.append(te + (te - le).normalized() * (r * 0.5 - inset))
    if len(pts) == 2:
        d = (pts[1] - pts[0]) * 0.06
        pts = [pts[0] + d, pts[1] - d]
    return tube(pts, r, 4, mat)


def door(width, length, thick=0.12, ribs=3, mat="Paint", stripe="Paint2"):
    """Cargo ramp lying flat: hinge at the origin along X, body toward -Y, outside face down (-Z)."""
    out = [box((width, length, thick), (0, -length / 2, 0), "Trim", 0.03)]
    k = length / ribs
    for i in range(ribs):
        out.append(box((width * 0.9, k * 0.84, 0.06), (0, -k * (i + 0.5), -thick / 2 - 0.015), stripe if i == ribs - 1 else mat, 0.025))
    for x in (-0.3, 0.3):   # wheel tracks on the inside
        out.append(box((width * 0.2, length * 0.94, 0.03), (x * width, -length / 2, thick / 2 + 0.01), "Metal", 0))
    return out


def leg(hip, foot, r=0.1, toe=0.5, toes=3, knee=(0, -0.3, 0), mat="Trim", spread=34):
    """Sprung landing leg with a splayed foot. foot is the ground point."""
    hip, foot = Vector(hip), Vector(foot)
    ankle = foot + Vector((0, 0, toe * 0.42))
    kn = hip.lerp(ankle, 0.45) + Vector(knee)
    out = [tube([hip, kn], [r * 1.5, r * 1.2], 8, mat), tube([kn, ankle], [r, r * 0.9], 8, "Metal"),
           lathe([(r * 1.7, -r * 1.3), (r * 1.7, r * 1.3)], 8, mat, kn, axis="X"),
           lathe([(r * 1.4, -r * 1.2), (r * 1.4, r * 1.2)], 8, mat, ankle, axis="X")]
    for i in range(toes + 1):
        back = i == toes
        a = 180 if back else (i - (toes - 1) / 2) * spread
        t = box((r * 1.9, toe * (0.6 if back else 1.0), toe * 0.3), (0, toe * (0.3 if back else 0.5), 0), mat, r * 0.3, front=(0.6, 0.45), shift=(0, -toe * 0.08))
        out.append(t.rot("X", -9).rot("Z", -a).move(*(foot + Vector((0, 0, toe * 0.24)))))
        out.append(box((r * 2.2, toe * 0.34, toe * 0.1), (0, toe * (0.42 if back else 0.82), 0), "Rubber", 0.015).rot("Z", -a).move(*(foot + Vector((0, 0, toe * 0.05)))))
    return out


def petal(a0, a1, secs, thick=0.12, mats="Paint", n=4, bevel=0.03, sq=1.0):
    """A curved shield plate around the Y axis. secs: [(y, radius)] front to back, angles in degrees."""
    rings = []
    ang = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    for y, r in secs:
        ring = [Vector((math.cos(a) * r, y, math.sin(a) * r * sq)) for a in ang]
        ring += [Vector((math.cos(a) * (r - thick), y, math.sin(a) * (r - thick) * sq)) for a in reversed(ang)]
        rings.append(ring)
    p = loft(rings, mats)
    return p.bevel(bevel, 1, 30) if bevel else p


def claw(path, r=0.12, mat="Trim", flat=0.5):
    """Tapered talon along a path."""
    n = len(path)
    return tube(path, [r * (1 - 0.82 * i / (n - 1)) for i in range(n)], 6, mat, flat)


def skid(x, y0, y1, z, hips, h=0.24, w=0.28, r=0.12, mat="Trim"):
    """Long landing ski under one side. hips are the strut roots on the hull."""
    n = len(hips)
    out = [loft([rrect((x, y1 - 0.35, z + h * 2.2), w * 0.5, h * 0.4, 0.02), rrect((x, y1, z + h * 0.55), w, h, 0.03), rrect((x, y0 - 0.7, z + h * 0.55), w, h, 0.03),
                 rrect((x, y0, z + h * 3.2), w * 0.7, h * 0.6, 0.02)], mat).bevel(0.02),
           box((w * 1.2, (y0 - y1) * 0.72, h * 0.4), (x, (y0 + y1) / 2 - 0.1, z + h * 0.2), "Rubber", 0.01)]
    for i, hp in enumerate(hips):
        fy = y1 + (y0 - 0.9 - y1) * (i + 0.5) / n
        f = Vector((x, fy, z + h))
        k = Vector(hp).lerp(f, 0.55)
        out += [tube([hp, k], [r * 1.5, r * 1.3], 8, mat), tube([k, f], r, 8, "Metal"), box((w * 1.3, 0.5, h * 0.9), f, mat, 0.03, top=(0.6, 0.6))]
    return out


def antenna(h=1.0, rake=0.3, r=0.03, mat="Trim"):
    return [tube([(0, 0, -0.05), (0, -h * rake * 0.4, h * 0.45), (0, -h * rake, h)], [r * 1.6, r, r * 0.4], 5, mat),
            box((r * 6, r * 9, 0.08), (0, 0, 0.0), mat, 0.015)]


def strip(path, w=0.06, h=0.03, mat="Glow"):
    return tube(path, w / 2, 4, mat, flat=h / w)


def on(m, pieces):
    """Place locally built pieces with a surface matrix."""
    pieces = pieces if isinstance(pieces, list) else [pieces]
    for p in pieces:
        p.xf(m)
    return pieces


# ------------------------------------------------------------------ model
class Part:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.bm.faces.layers.int.new("tag")
        self.bm.faces.layers.int.new("flat")
        self.origin = Vector((0, 0, 0))

    def add(self, pieces, mirror=False):
        for p in pieces if isinstance(pieces, (list, tuple)) else [pieces]:
            for q in (p, p.mirrored()) if mirror else (p,):
                me = bpy.data.meshes.new("tmp")
                q.bm.to_mesh(me)
                self.bm.from_mesh(me)
                bpy.data.meshes.remove(me)
        return self


class Model:
    """Collects parts and markers, then turns them into Blender objects with clean normals."""

    def __init__(self, name, length, colors=None):
        self.name, self.length = name, length
        self.parts, self.empties = {}, {}
        self.colors = colors or {}

    def part(self, name, origin=None):
        if name not in self.parts:
            self.parts[name] = Part(name)
        if origin:
            self.parts[name].origin = Vector(origin)
        return self.parts[name]

    def empty(self, name, at):
        self.empties[name] = Vector(at)

    def pair(self, name, i, at):
        """Two markers, left first."""
        self.empty("%s_%d" % (name, i), (-at[0], at[1], at[2]))
        self.empty("%s_%d" % (name, i + 1), at)

    def finish(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = make_materials(self.colors)
        objs = {}
        for name, part in self.parts.items():
            bm = part.bm
            bmesh.ops.translate(bm, verts=bm.verts[:], vec=-part.origin)
            flat = bm.faces.layers.int["flat"]
            bm.normal_update()
            for f in bm.faces:
                f.smooth = not f[flat]
            for e in bm.edges:
                if e.is_manifold:
                    e.smooth = e.calc_face_angle(0.0) < math.radians(38)
            used = sorted({f.material_index for f in bm.faces})
            remap = {m: i for i, m in enumerate(used)}
            for f in bm.faces:
                f.material_index = remap[f.material_index]
            me = bpy.data.meshes.new(name)
            bm.faces.layers.int.remove(bm.faces.layers.int["tag"])
            bm.faces.layers.int.remove(bm.faces.layers.int["flat"])
            bm.to_mesh(me)
            bm.free()
            for i in used:
                me.materials.append(mats[MAT_NAMES[i]])
            ob = bpy.data.objects.new(name, me)
            ob.location = part.origin
            bpy.context.scene.collection.objects.link(ob)
            mod = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
            mod.keep_sharp = True
            mod.weight = 80
            with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
                bpy.ops.object.modifier_apply(modifier="wn")
            objs[name] = ob
        for name, at in self.empties.items():
            ob = bpy.data.objects.new(name, None)
            ob.empty_display_size = 0.4
            ob.location = at
            bpy.context.scene.collection.objects.link(ob)
            objs[name] = ob
        bpy.context.view_layer.update()
        return objs


def make_materials(colors):
    out = {}
    for name, (hexa, metal, rough, emit) in MATERIALS.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        c = srgb(colors.get(name, hexa))
        b.inputs["Base Color"].default_value = c
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough
        if emit:
            b.inputs["Emission Color"].default_value = c
            b.inputs["Emission Strength"].default_value = emit
        m.diffuse_color = c
        out[name] = m
    return out


# ------------------------------------------------------------------ checks
def islands(ob):
    """Connected chunks of an object as lists of polygon indices."""
    me = ob.data
    parent = list(range(len(me.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            parent[a] = b
    groups = {}
    for p in me.polygons:
        groups.setdefault(find(p.vertices[0]), []).append(p.index)
    return list(groups.values())


def audit(objs, hide=()):
    """Report chunks that touch nothing (floating bits) and coplanar overlapping faces (z-fighting)."""
    chunks = []
    for name, ob in objs.items():
        if ob.type != "MESH" or name in hide:
            continue
        me, mw = ob.data, ob.matrix_world
        vs = [mw @ v.co for v in me.vertices]
        for g in islands(ob):
            polys = [list(me.polygons[i].vertices) for i in g]
            idx = sorted({v for p in polys for v in p})
            m = {v: i for i, v in enumerate(idx)}
            co = [vs[i] for i in idx]
            t = BVHTree.FromPolygons(co, [[m[v] for v in p] for p in polys])
            lo = Vector([min(c[k] for c in co) for k in range(3)])
            hi = Vector([max(c[k] for c in co) for k in range(3)])
            normals = [mw.to_3x3() @ me.polygons[i].normal for i in g]
            cents = [mw @ me.polygons[i].center for i in g]
            areas = [me.polygons[i].area for i in g]
            chunks.append((name, t, lo, hi, normals, cents, areas, co))
    n = len(chunks)
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            a = parent[a]
        return a
    zf = []
    for i in range(n):
        for j in range(i + 1, n):
            a, b = chunks[i], chunks[j]
            if any(a[2][k] > b[3][k] + 0.03 or b[2][k] > a[3][k] + 0.03 for k in range(3)):
                continue
            if find(i) != find(j):
                touch = bool(a[1].overlap(b[1])) or any(b[1].find_nearest(c, 0.03)[0] for c in a[7]) or any(a[1].find_nearest(c, 0.03)[0] for c in b[7])
                if touch:
                    parent[find(i)] = find(j)
            for p, q in ((a, b), (b, a)):
                for nrm, c, ar in zip(p[4], p[5], p[6]):
                    if ar < 0.01:
                        continue
                    loc, nn, _, d = q[1].find_nearest(c, 0.0025)
                    if loc is not None and nn.dot(nrm) > 0.999 and abs((c - loc).dot(nrm)) <= d + 1e-6:
                        zf.append((p[0], q[0], tuple(round(x, 2) for x in c)))
    roots = {}
    for i in range(n):
        roots.setdefault(find(i), []).append(i)
    main = max(roots.values(), key=len)
    loose = [(chunks[g[0]][0], tuple(round(x, 2) for x in (chunks[g[0]][2] + chunks[g[0]][3]) / 2)) for g in roots.values() if g is not main]
    return loose, zf


def tri_count(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)
