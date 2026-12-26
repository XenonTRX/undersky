"""Mesh toolkit for the city kit.

Models are written in "front view" coordinates, metres: x right, -y toward the viewer, z up, ground at 0.
write_glb() turns that into Godot space with the front facing -Z.

Everything goes into one mesh with one surface per material name. Bevels are cheap: a chamfer strip borrows the
normals of the faces beside it, so it shades like a rounded edge for two triangles.
Vertex colours carry tints and street grime, and work with MultiMesh per-instance colours.
"""
import json
import math
import struct
from contextlib import contextmanager

import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

FLOOR = 3.0  # one window cell
ATLAS = 16   # window cells per atlas side
# Tiles of the interior atlas, 4 x 4, top left first.
SHOPS = ["noodle", "arcade", "shelves", "workshop", "fashion", "lobby", "bar", "screens",
         "laundry", "florist", "records", "cafe", "bay_back", "bay_side", "bay_floor", "bay_ceiling"]


def srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


# colour, roughness, metallic, emission colour, emission strength, texture set
MATS = {
    "Wall": dict(color="#6d6580", rough=0.8),
    "Wall2": dict(color="#46506c", rough=0.7),
    "Trim": dict(color="#262530", rough=0.5),
    "Metal": dict(color="#8a90a3", rough=0.38, metal=0.75),
    "Windows": dict(color="#ffffff", rough=0.22, emit="#ffffff", power=1.5, tex="windows"),
    "Glass": dict(color="#1b2338", rough=0.08),
    "Neon": dict(color="#ff3d9a", rough=0.4, emit="#ff2f92", power=4.0),
    "LampGlow": dict(color="#ffd9a6", rough=0.5, emit="#ffc27a", power=4.0),
    "Foliage": dict(color="#3f7a5a", rough=0.85),
    "Rock": dict(color="#6a6078", rough=0.9),
}
EMISSIVE = ("Neon", "LampGlow")


class Kit:
    def __init__(self, name, **mats):
        self.name = name
        self.mats = mats
        self.data = {}
        self.M = Matrix.Identity(4)
        self.col = (1.0, 1.0, 1.0)
        self.grime = 0.6      # brightness at ground level ...
        self.grime_top = 7.0  # ... fading to clean at this height

    # ------------------------------------------------------------ transforms
    @contextmanager
    def at(self, x=0.0, y=0.0, z=0.0, rz=0.0, rx=0.0, ry=0.0, s=1.0, flip=False):
        old = self.M
        m = Matrix.Translation((x, y, z))
        for a, ax in ((rz, "Z"), (ry, "Y"), (rx, "X")):
            if a:
                m = m @ Matrix.Rotation(math.radians(a), 4, ax)
        if s != 1.0 or flip:
            m = m @ Matrix.Diagonal((-s if flip else s, s, s, 1))
        self.M = old @ m
        yield self
        self.M = old

    def side(self, i, w, d, y=0.0):
        """Frame of one side of a w x d block. 0 front, 1 right, 2 back, 3 left. Wall plane y=0, outward -y."""
        return self.at(*[(0, -d / 2), (w / 2, 0), (0, d / 2), (-w / 2, 0)][i], y, rz=(0, 90, 180, -90)[i])

    def edge(self, a, b):
        return self.at((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0, rz=math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))

    @contextmanager
    def tint(self, r, g=None, b=None):
        old = self.col
        c = (r, r, r) if g is None else (r, g, b)
        self.col = tuple(o * v for o, v in zip(old, c))
        yield
        self.col = old

    # ------------------------------------------------------------ faces
    def face(self, mat, pts, n=None, uv=None):
        """Polygon, counter-clockwise from outside. n: None = flat, or one normal per corner."""
        P = [self.M @ Vector(p) for p in pts]
        R = self.M.to_3x3()
        flip = R.determinant() < 0
        N = None
        if n is not None:
            it = R.inverted().transposed()
            N = [(it @ Vector(v)).normalized() for v in n]
        if uv is None:
            uv = [(0.0, 0.0)] * len(P)
        idx = list(range(len(P)))
        if len(P) == 3:
            tris = [idx]
        elif len(P) == 4:
            tris = [(0, 1, 2), (0, 2, 3)]
        else:
            ref = sum(((P[i] - P[0]).cross(P[i + 1] - P[0]) for i in range(1, len(P) - 1)), Vector())
            tris = []
            for t in tessellate_polygon([P]):
                c = (P[t[1]] - P[t[0]]).cross(P[t[2]] - P[t[0]])
                tris.append(t if c.dot(ref) > 0 else (t[0], t[2], t[1]))
        out = self.data.setdefault(mat, [])
        for t in tris:
            c = (P[t[1]] - P[t[0]]).cross(P[t[2]] - P[t[0]])
            if c.length < 1e-7:
                continue
            if flip:
                t = (t[0], t[2], t[1])
                c = -c
            c.normalize()
            for i in t:
                out.append((*P[i], *(N[i] if N else c), *uv[i], *self.col))

    def quad(self, mat, x0, z0, x1, z1, y=0.0, uv=None):
        """Upright rectangle facing the viewer (-y). uv = (u0, v0, u1, v1)."""
        u = uv and [(uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3])]
        self.face(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], uv=u)

    def floor(self, mat, x0, y0, x1, y1, z, down=False):
        p = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
        self.face(mat, p[::-1] if down else p)

    def shop(self, x0, z0, x1, z1, y, tile, mat="Glass"):
        """Lit shopfront from the shop atlas."""
        self.quad(mat, x0, z0, x1, z1, y, tile_rect(tile))

    # ------------------------------------------------------------ solids
    def box(self, mat, x0, y0, z0, x1, y1, z1, b=0.0, skip=""):
        """Box with optional soft bevel b. skip: letters of missing faces, f b l r t d (front back left right top down)."""
        lo, hi = (x0, y0, z0), (x1, y1, z1)
        names = {(0, -1): "l", (0, 1): "r", (1, -1): "f", (1, 1): "b", (2, -1): "d", (2, 1): "t"}
        on = {k: v not in skip for k, v in names.items()}

        def corner(s, face_axis):
            p = [0, 0, 0]
            for a in range(3):
                full = hi[a] if s[a] > 0 else lo[a]
                p[a] = full if a == face_axis or not on[(a, s[a])] else full - s[a] * b
            return tuple(p)

        def nrm(a, s):
            v = [0, 0, 0]
            v[a] = s
            return tuple(v)
        for a in range(3):
            u, v = (a + 1) % 3, (a + 2) % 3
            for s in (-1, 1):
                if not on[(a, s)]:
                    continue
                ring = []
                for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    c = [0, 0, 0]
                    c[a], c[u], c[v] = s, su, sv
                    ring.append(corner(c, a))
                self.face(mat, ring if s > 0 else ring[::-1])
        if b <= 0:
            return
        for c in range(3):  # edges along axis c, between faces of axes a and v
            a, v = (c + 1) % 3, (c + 2) % 3
            for sa in (-1, 1):
                for sv in (-1, 1):
                    if not (on[(a, sa)] and on[(v, sv)]):
                        continue
                    s0, s1 = [0, 0, 0], [0, 0, 0]
                    s0[a] = s1[a] = sa
                    s0[v] = s1[v] = sv
                    s0[c], s1[c] = -1, 1
                    p = [corner(s0, a), corner(s0, v), corner(s1, v), corner(s1, a)]
                    n = [nrm(a, sa), nrm(v, sv), nrm(v, sv), nrm(a, sa)]
                    if sa * sv < 0:
                        p, n = p[::-1], n[::-1]
                    self.face(mat, p, n)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    if on[(0, sx)] and on[(1, sy)] and on[(2, sz)]:
                        s = (sx, sy, sz)
                        p = [corner(s, i) for i in range(3)]
                        n = [nrm(i, s[i]) for i in range(3)]
                        if sx * sy * sz < 0:
                            p, n = p[::-1], n[::-1]
                        self.face(mat, p, n)

    def prism(self, mat, pts, z0, z1, cap="t", b=0.0, soft=2.5, capmat=None, top=None):
        """Extruded convex polygon (CCW from above). Edges shorter than `soft` shade as rounded corners.
        b = top bevel. top = polygon to loft to instead of straight up."""
        n = len(pts)
        q = top or pts
        nn = []
        for i in range(n):
            a, c = pts[i], pts[(i + 1) % n]
            e = Vector((c[0] - a[0], c[1] - a[1], 0))
            nn.append((Vector((e.y, -e.x, 0)).normalized(), e.length))
        zt = z1 - b
        qb = offset(q, -b) if b else q
        for i in range(n):
            j = (i + 1) % n
            m, ln = nn[i]
            if ln < soft and n > 4:
                n0, n1 = nn[i - 1], nn[j]
                n0 = n0[0] if n0[1] >= soft else (n0[0] + m).normalized()
                n1 = n1[0] if n1[1] >= soft else (n1[0] + m).normalized()
            else:
                n0 = n1 = m
            self.face(mat, [(*pts[i], z0), (*pts[j], z0), (*q[j], zt), (*q[i], zt)], [n0, n1, n1, n0])
            if b:
                u = Vector((0, 0, 1))
                self.face(mat, [(*q[i], zt), (*q[j], zt), (*qb[j], z1), (*qb[i], z1)], [n0, n1, u, u])
        if "t" in cap:
            self.face(capmat or mat, [(*p, z1) for p in qb])
        if "d" in cap:
            self.face(capmat or mat, [(*p, z0) for p in pts][::-1])

    def lathe(self, mat, prof, n=12, smooth=True, a0=0.0, a1=360.0, caps="", crease=40.0):
        """Revolve [(r, z), ...] (bottom to top) around z. Rings closer in angle than `crease` shade smooth."""
        full = abs(a1 - a0 - 360) < 1e-6
        ang = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
        if full:
            off = math.pi / n
            ang = [a + off for a in ang]
        segn = []
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            segn.append(Vector((z1 - z0, r0 - r1)).normalized())
        cr = math.cos(math.radians(crease))
        for k, ((r0, z0), (r1, z1)) in enumerate(zip(prof, prof[1:])):
            m = segn[k]
            lo = (m + segn[k - 1]).normalized() if k > 0 and m.dot(segn[k - 1]) > cr else m
            hi = (m + segn[k + 1]).normalized() if k + 1 < len(segn) and m.dot(segn[k + 1]) > cr else m
            for i in range(n):
                c0, s0, c1, s1 = math.cos(ang[i]), math.sin(ang[i]), math.cos(ang[i + 1]), math.sin(ang[i + 1])
                p = [(r0 * c0, r0 * s0, z0), (r0 * c1, r0 * s1, z0), (r1 * c1, r1 * s1, z1), (r1 * c0, r1 * s0, z1)]
                if smooth:
                    v = [(lo.x * c0, lo.x * s0, lo.y), (lo.x * c1, lo.x * s1, lo.y), (hi.x * c1, hi.x * s1, hi.y), (hi.x * c0, hi.x * s0, hi.y)]
                else:
                    v = None
                if r0 < 1e-6:
                    p, v = p[1:], v and v[1:]
                elif r1 < 1e-6:
                    p, v = p[:3], v and v[:3]
                self.face(mat, p, v)
        ring = [(math.cos(a), math.sin(a)) for a in (ang[:-1] if full else ang)]
        if "t" in caps:
            self.face(mat, [(prof[-1][0] * c, prof[-1][0] * s, prof[-1][1]) for c, s in ring])
        if "d" in caps:
            self.face(mat, [(prof[0][0] * c, prof[0][0] * s, prof[0][1]) for c, s in ring][::-1])

    def cyl(self, mat, r, z0, z1, n=12, r1=None, caps="t", b=0.0, smooth=True):
        r1 = r if r1 is None else r1
        prof = [(r, z0), (r1, z1)] if not b else [(r, z0), (r1, z1 - b), (r1 - b, z1)]
        self.lathe(mat, prof, n, smooth, caps=caps, crease=50 if b else 40)

    def tube(self, mat, pts, r, n=5, closed=False, caps=False, smooth=True, r1=None):
        """Round pipe along a polyline with mitred corners."""
        P = [Vector(p) for p in pts]
        m = len(P)
        segs = [(P[(i + 1) % m] - P[i]).normalized() for i in range(m if closed else m - 1)]
        up = Vector((0, 0, 1)) if abs(segs[0].z) < 0.9 else Vector((0, 1, 0))
        rings = []
        x = up.cross(segs[0]).normalized()
        for i in range(m):
            if closed:
                a, c = segs[i - 1], segs[i]
            else:
                a, c = segs[max(i - 1, 0)], segs[min(i, len(segs) - 1)]
            t = (a + c).normalized() if (a + c).length > 1e-4 else c
            x = (x - t * x.dot(t)).normalized()
            y = t.cross(x)
            k = 1 / max(0.5, t.dot(c))
            bend = (c - a)
            bend = bend.normalized() if bend.length > 1e-3 else None
            rr = r if r1 is None else r + (r1 - r) * i / (m - 1)
            ring = []
            for j in range(n):
                g = 2 * math.pi * (j + 0.5) / n
                d = x * math.cos(g) + y * math.sin(g)
                off = d * rr
                if bend is not None:
                    off += bend * (off.dot(bend) * (k - 1))
                ring.append((P[i] + off, d))
            rings.append(ring)
        for i in range(m if closed else m - 1):
            A, B = rings[i], rings[(i + 1) % m]
            for j in range(n):
                l = (j + 1) % n
                p = [A[j][0], A[l][0], B[l][0], B[j][0]]
                v = [A[j][1], A[l][1], B[l][1], B[j][1]] if smooth else None
                self.face(mat, p, v)
        if caps and not closed:
            self.face(mat, [v[0] for v in rings[0]][::-1])
            self.face(mat, [v[0] for v in rings[-1]])

    def beam(self, mat, a, b, w=0.2, caps=False):
        self.tube(mat, [a, b], w * 0.7071, 4, smooth=False, caps=caps)

    # ------------------------------------------------------------ facades
    def walls(self, pts, z0, floors, fh=FLOOR, cell=FLOOR, ins=0.45, post=0.8, pier=0.35, pier_d=0.45, pier_every=1,
              sp=0.7, sp_d=0.25, sp_every=1, sp_skip="", mat="Wall", pmat=None, smat=None, solid=(), seed=0, soft=2.5):
        """Window walls around a polygon: recessed Windows quads behind corner posts, piers and spandrels.
        Edges shorter than `soft` or listed in `solid` are plain wall. sp_skip="td" leaves only the spandrel fronts,
        which is enough far above the street. Returns the top height."""
        pmat, smat = pmat or mat, smat or mat
        n = len(pts)
        z1 = z0 + floors * fh
        N = []
        for i in range(n):
            a, c = pts[i], pts[(i + 1) % n]
            e = Vector((c[0] - a[0], c[1] - a[1], 0))
            N.append((Vector((e.y, -e.x, 0)).normalized(), e.length))
        for i in range(n):
            a, c = pts[i], pts[(i + 1) % n]
            m, ln = N[i]
            if ln < soft or i in solid:
                n0 = N[i - 1][0] if ln < soft else m
                n1 = N[(i + 1) % n][0] if ln < soft else m
                self.face(mat, [(*a, z0), (*c, z0), (*c, z1), (*a, z1)], [n0, n1, n1, n0])
                continue
            h = ln / 2
            with self.edge(a, c):
                w = ln - 2 * post
                bays = max(1, round(w / cell))
                u, v = (seed * 5 + i * 7) % ATLAS, (seed * 3 + i * 5) % ATLAS
                self.quad("Windows", -h + post, z0, h - post, z1, ins, (u, v, u + bays, v + floors))
                for s in (-1, 1):
                    x0, x1 = sorted((s * h, s * (h - post)))
                    self.quad(mat, x0, z0, x1, z1)
                    x = s * (h - post)
                    p = [(x, 0, z0), (x, ins, z0), (x, ins, z1), (x, 0, z1)]
                    self.face(mat, p if s < 0 else p[::-1])
                self.floor(mat, -h + post, 0, h - post, ins, z0)
                self.floor(mat, -h + post, 0, h - post, ins, z1, down=True)
                if pier:
                    for k in range(pier_every, bays, pier_every):
                        x = -h + post + w * k / bays
                        self.box(pmat, x - pier / 2, ins - pier_d, z0, x + pier / 2, ins, z1, skip="btd")
                if sp:
                    for k in range(0, floors, sp_every):
                        z = z0 + k * fh
                        self.box(smat, -h + post, ins - sp_d, z, h - post, ins, z + sp, skip="blr" + sp_skip + ("d" if k == 0 else ""))
        return z1

    def cap(self, pts, z0, z1, out=0.25, t=0.5, b=0.15, mat="Wall", roof="Trim", roof_z=None):
        """Parapet: overhanging rim with a bevelled lip around a sunken roof."""
        o = offset(pts, out)
        rz = z0 + 0.1 if roof_z is None else roof_z
        self.prism(mat, o, z0, z1, cap="", b=b)
        if out > 0:
            self.ring(mat, pts, o, z0, down=True)
        inner = offset(o, -b - t)
        self.ring(mat, inner, offset(o, -b), z1)
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            self.face(mat, [(*inner[j], rz), (*inner[i], rz), (*inner[i], z1), (*inner[j], z1)])
        self.face(roof, [(*p, rz) for p in inner])
        return z1

    def ring(self, mat, inner, outer, z, down=False):
        n = len(inner)
        for i in range(n):
            j = (i + 1) % n
            p = [(*outer[i], z), (*outer[j], z), (*inner[j], z), (*inner[i], z)]
            self.face(mat, p[::-1] if down else p)

    # ------------------------------------------------------------ export
    def count(self):
        return sum(len(v) // 3 for v in self.data.values())


# ---------------------------------------------------------------- 2D helpers
def tile_rect(tile):
    """u0, v0, u1, v1 of an interior atlas tile."""
    t = SHOPS.index(tile)
    u, v, e = (t % 4) / 4, 0.75 - (t // 4) / 4, 0.003
    return u + e, v + e, u + 0.25 - e, v + 0.25 - e


def rect(w, d, c=0.0, x=0.0, y=0.0):
    """CCW rectangle with chamfered corners, starting along the front (-y) edge."""
    a, b = w / 2, d / 2
    if not c:
        p = [(-a, -b), (a, -b), (a, b), (-a, b)]
    else:
        p = [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]
    return [(px + x, py + y) for px, py in p]


def ngon(r, n, rot=0.0, x=0.0, y=0.0, sy=1.0):
    return [(x + r * math.cos(math.radians(rot) + 2 * math.pi * i / n), y + sy * r * math.sin(math.radians(rot) + 2 * math.pi * i / n)) for i in range(n)]


def offset(pts, d):
    """Offset a convex CCW polygon outward by d."""
    n = len(pts)
    out = []
    for i in range(n):
        p, a, c = Vector(pts[i]), Vector(pts[i - 1]), Vector(pts[(i + 1) % n])
        e0, e1 = (p - a).normalized(), (c - p).normalized()
        n0, n1 = Vector((e0.y, -e0.x)), Vector((e1.y, -e1.x))
        m = (n0 + n1)
        m = m / max(1e-6, m.dot(n0)) if m.length > 1e-6 else n0
        q = p + m * d
        out.append((q.x, q.y))
    return out


def arc(r, a0, a1, n, x=0.0, z=0.0, y=0.0):
    """Points of an arc in the facade plane (x, z)."""
    return [(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y, z + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


# ---------------------------------------------------------------- glb
def write_glb(kit, path):
    """Write the kit as a .glb. Textures are referenced beside it, so all models share one copy."""
    buf = bytearray()
    views, accs, prims, mats, images, textures = [], [], [], [], [], []
    tex_index = {}

    def view(arr, target):
        while len(buf) % 4:
            buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": arr.nbytes, "target": target})
        buf.extend(arr.tobytes())
        return len(views) - 1

    def texture(uri):
        if uri not in tex_index:
            images.append({"uri": uri, "mimeType": "image/png"})
            textures.append({"sampler": 0, "source": len(images) - 1})
            tex_index[uri] = len(textures) - 1
        return tex_index[uri]

    for name in [m for m in MATS if m in kit.data]:
        a = np.array(kit.data[name], dtype=np.float64)
        p, nr, uv, col = a[:, 0:3], a[:, 3:6], a[:, 6:8], a[:, 8:11].copy()
        if name not in EMISSIVE + ("Windows", "Glass"):
            g = np.clip(p[:, 2] / kit.grime_top, 0, 1)
            col *= (kit.grime + (1 - kit.grime) * g ** 0.7)[:, None]
        v = np.concatenate([
            np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1), np.stack([-nr[:, 0], nr[:, 2], nr[:, 1]], 1),
            np.stack([uv[:, 0], 1 - uv[:, 1]], 1), col, np.ones((len(a), 1))], 1).astype(np.float32)
        key = np.round(v, 4) + 0.0
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        order = np.argsort(first)       # keep authoring order: better vertex cache use and stable files
        rank = np.empty_like(order)
        rank[order] = np.arange(len(order))
        v = v[first[order]]
        ix = rank[inv.reshape(-1)]
        nl = np.linalg.norm(v[:, 3:6], axis=1, keepdims=True)
        v[:, 3:6] /= np.maximum(nl, 1e-9)
        small = len(v) < 65535
        attrs = {}
        for key_, sl, typ in (("POSITION", slice(0, 3), "VEC3"), ("NORMAL", slice(3, 6), "VEC3"), ("TEXCOORD_0", slice(6, 8), "VEC2"), ("COLOR_0", slice(8, 12), "VEC4")):
            d = np.ascontiguousarray(v[:, sl])
            acc = {"bufferView": view(d, 34962), "componentType": 5126, "count": len(v), "type": typ}
            if key_ == "POSITION":
                acc["min"], acc["max"] = d.min(0).tolist(), d.max(0).tolist()
            accs.append(acc)
            attrs[key_] = len(accs) - 1
        accs.append({"bufferView": view(ix.astype(np.uint16 if small else np.uint32), 34963), "componentType": 5123 if small else 5125, "count": len(ix), "type": "SCALAR"})
        d = dict(MATS[name])
        d.update(kit.mats.get(name, {}))
        pbr = {"baseColorFactor": [round(c, 5) for c in srgb(d["color"])] + [1.0], "metallicFactor": d.get("metal", 0.0), "roughnessFactor": d["rough"]}
        m = {"name": name, "pbrMetallicRoughness": pbr}
        if "emit" in d:
            m["emissiveFactor"] = [round(c, 5) for c in srgb(d["emit"])]
            m["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": d["power"]}}
        if "tex" in d:
            def info(kind):
                t = {"index": texture("%s_%s.png" % (d["tex"], kind))}
                if d["tex"] == "windows":
                    t["extensions"] = {"KHR_texture_transform": {"scale": [1 / ATLAS, 1 / ATLAS]}}
                return t
            pbr["baseColorTexture"] = info("color")
            m["emissiveTexture"] = info("glow")
        mats.append(m)
        prims.append({"attributes": attrs, "indices": len(accs) - 1, "material": len(mats) - 1})
    while len(buf) % 4:
        buf.append(0)
    doc = {
        "asset": {"version": "2.0", "generator": "UNDERSKY city kit"},
        "extensionsUsed": ["KHR_materials_emissive_strength", "KHR_texture_transform"],
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": kit.name}],
        "meshes": [{"name": kit.name, "primitives": prims}], "materials": mats,
        "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(buf)}],
    }
    if images:
        doc.update(images=images, textures=textures, samplers=[{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}])
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(buf)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))
