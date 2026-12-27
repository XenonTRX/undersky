"""Polygon mesh with explicit per-corner normals, built for car bodies.

Why not bmesh: every cut we make (glass, lamps, shut lines, arches) must leave the reflections of the smooth
parent surface untouched. Here a cut interpolates the parent's corner normals, so panels cut from one surface
keep flowing into each other however the triangles fall.

Conventions: metres, nose +Y, up +Z, right +X. Faces are CCW seen from outside.
"""
import math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

EPS = 1e-5


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def bump(x, c, w):
    """1 at c falling smoothly to 0 at c +- w."""
    return 1.0 - smooth(0.0, w, abs(x - c))


class Face:
    __slots__ = ("v", "n", "t", "m")

    def __init__(self, v, n, t, m):
        self.v, self.n, self.t, self.m = v, n, t, m


class Mesh:
    def __init__(self):
        self.P = []          # Vector positions
        self.Q = []          # (s, r) cage coordinates, see surface.py
        self.F = {}
        self.E = {}          # undirected edge -> set of face ids
        self._id = 0

    # ---------------------------------------------------------------- building
    def vert(self, p, q=(0.0, 0.0)):
        self.P.append(Vector(p))
        self.Q.append(q)
        return len(self.P) - 1

    def face(self, vs, ns=None, t="", m="Paint"):
        vs = list(vs)
        if ns is None:
            n = poly_normal([self.P[i] for i in vs])
            ns = [n] * len(vs)
        self._id += 1
        self.F[self._id] = Face(vs, list(ns), t, m)
        for a, b in _edges(vs):
            self.E.setdefault(_key(a, b), set()).add(self._id)
        return self._id

    def kill(self, fid):
        f = self.F.pop(fid)
        for a, b in _edges(f.v):
            s = self.E.get(_key(a, b))
            if s:
                s.discard(fid)
                if not s:
                    del self.E[_key(a, b)]

    def remove(self, sel):
        for fid in [i for i, f in self.F.items() if sel(f)]:
            self.kill(fid)
        return self

    def add(self, other, m=None, t=None):
        off = len(self.P)
        self.P += [p.copy() for p in other.P]
        self.Q += list(other.Q)
        for f in other.F.values():
            self.face([i + off for i in f.v], f.n, t if t is not None else f.t, m or f.m)
        return self

    def copy(self, sel=None):
        """New mesh with the selected faces only, vertices re-indexed."""
        out, remap = Mesh(), {}
        for f in self.F.values():
            if sel and not sel(f):
                continue
            vs = []
            for i in f.v:
                if i not in remap:
                    remap[i] = out.vert(self.P[i], self.Q[i])
                vs.append(remap[i])
            out.face(vs, f.n, f.t, f.m)
        return out

    def take(self, sel):
        """Cuts the selected faces out into their own mesh."""
        out = self.copy(sel)
        self.remove(sel)
        return out

    # ---------------------------------------------------------------- queries
    def pts(self, f):
        return [self.P[i] for i in f.v]

    def centre(self, f):
        c = Vector()
        for i in f.v:
            c += self.P[i]
        return c / len(f.v)

    def normal(self, f):
        n = Vector()
        for k in f.n:
            n += k
        return n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))

    def tris(self):
        return sum(len(f.v) - 2 for f in self.F.values())

    def bounds(self):
        used = [self.P[i] for f in self.F.values() for i in f.v]
        return (Vector([min(p[k] for p in used) for k in range(3)]), Vector([max(p[k] for p in used) for k in range(3)]))

    def ray(self):
        return Ray(self)

    # ---------------------------------------------------------------- cutting
    def split_edge(self, a, b, t):
        """Puts a vertex on edge a-b in every face that uses it."""
        qa, qb = self.Q[a], self.Q[b]
        m = self.vert(self.P[a].lerp(self.P[b], t), (lerp(qa[0], qb[0], t), lerp(qa[1], qb[1], t)))
        fids = self.E.pop(_key(a, b), set())
        for fid in fids:
            f = self.F[fid]
            k = len(f.v)
            for i in range(k):
                x, y = f.v[i], f.v[(i + 1) % k]
                if (x == a and y == b) or (x == b and y == a):
                    tt = t if x == a else 1 - t
                    n = f.n[i].lerp(f.n[(i + 1) % k], tt)
                    n = n.normalized() if n.length > 1e-9 else f.n[i]
                    f.v.insert(i + 1, m)
                    f.n.insert(i + 1, n)
                    break
            self.E.setdefault(_key(a, m), set()).add(fid)
            self.E.setdefault(_key(m, b), set()).add(fid)
        return m

    def split_face(self, fid, i, j):
        """Splits a face between loop positions i and j. Returns both face ids."""
        f = self.F[fid]
        if i > j:
            i, j = j, i
        k = len(f.v)
        if j - i < 2 or (i == 0 and j == k - 1):
            return [fid]
        v1, n1 = f.v[i:j + 1], f.n[i:j + 1]
        v2, n2 = f.v[j:] + f.v[:i + 1], f.n[j:] + f.n[:i + 1]
        t, m = f.t, f.m
        self.kill(fid)
        return [self.face(v1, n1, t, m), self.face(v2, n2, t, m)]

    def _cut_face(self, fid, val, eps):
        """Splits one face along val == 0 (val: vertex index -> signed value)."""
        f = self.F[fid]
        d = [val(i) for i in f.v]
        if max(d) <= eps or min(d) >= -eps:
            return [fid]
        k = len(f.v)
        cross = [(f.v[i], f.v[(i + 1) % k], d[i], d[(i + 1) % k]) for i in range(k)]
        on = [f.v[i] for i in range(k) if abs(d[i]) <= eps]
        for a, b, da, db in cross:
            if (da > eps and db < -eps) or (da < -eps and db > eps):
                on.append(self.split_edge(a, b, da / (da - db)))
        f = self.F[fid]
        pos = sorted({f.v.index(v) for v in on})
        if len(pos) < 2:
            return [fid]
        if len(pos) == 2:
            return self.split_face(fid, pos[0], pos[1])
        # Non-convex crossing: connect the pair that separates the signs best.
        best = None
        for x in range(len(pos)):
            for y in range(x + 1, len(pos)):
                i, j = pos[x], pos[y]
                if j - i < 2 or (i == 0 and j == len(f.v) - 1):
                    continue
                side = [val(v) for v in f.v[i + 1:j]]
                other = [val(v) for v in f.v[j + 1:] + f.v[:i]]
                bad = min(sum(1 for s in side if s > eps) + sum(1 for s in other if s < -eps),
                          sum(1 for s in side if s < -eps) + sum(1 for s in other if s > eps))
                if best is None or bad < best[0]:
                    best = (bad, i, j)
        return self.split_face(fid, best[1], best[2]) if best else [fid]

    def cut(self, fn, sel=None, eps=1e-4):
        """Splits selected faces along the iso-line fn(P, Q) == 0."""
        cache = {}

        def val(i):
            if i not in cache:
                cache[i] = fn(self.P[i], self.Q[i])
            return cache[i]
        for fid in [i for i, f in self.F.items() if sel is None or sel(f)]:
            if fid in self.F:
                self._cut_face(fid, val, eps)
        return self

    def imprint(self, poly, proj, sel=None, tag=None, mat=None, closed=True):
        """Cuts a 2D polygon into the selected faces and tags/paints what lies inside.
        proj maps (P, Q) to 2D. Any simple polygon works; each face only gets cut by segments that touch it."""
        cache = {}

        def uv(i):
            if i not in cache:
                cache[i] = proj(self.P[i], self.Q[i])
            return cache[i]
        lo = (min(p[0] for p in poly), min(p[1] for p in poly))
        hi = (max(p[0] for p in poly), max(p[1] for p in poly))

        def near(f):
            us = [uv(i) for i in f.v]
            return not (max(u[0] for u in us) < lo[0] or min(u[0] for u in us) > hi[0]
                        or max(u[1] for u in us) < lo[1] or min(u[1] for u in us) > hi[1])
        live = [i for i, f in self.F.items() if (sel is None or sel(f)) and near(f)]
        n = len(poly)
        for k in range(n if closed else n - 1):
            a, b = poly[k], poly[(k + 1) % n]
            dx, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dy)
            if ln < 1e-7:
                continue
            nx, ny = -dy / ln, dx / ln
            nxt = []
            for fid in live:
                us = [uv(i) for i in self.F[fid].v]
                if _seg_hits(a, b, us):
                    nxt += self._cut_face(fid, lambda i: (uv(i)[0] - a[0]) * nx + (uv(i)[1] - a[1]) * ny, 2e-4)
                else:
                    nxt.append(fid)
            live = nxt
        inside = []
        if closed:
            for fid in live:
                us = [uv(i) for i in self.F[fid].v]
                c = (sum(u[0] for u in us) / len(us), sum(u[1] for u in us) / len(us))
                if point_in(c, poly):
                    inside.append(fid)
                    if tag is not None:
                        self.F[fid].t = tag
                    if mat is not None:
                        self.F[fid].m = mat
        return inside

    # ---------------------------------------------------------------- boundaries
    def chains(self, sel=None, keep=None, tags=None):
        """Ordered boundary chains of the selected faces: list of (vertex ids, closed). Interior on the left.
        keep(pa, pb) filters boundary edges (the x = 0 seam is always dropped), tags limits them to faces so tagged."""
        nxt = {}
        for f in self.F.values():
            if (sel and not sel(f)) or (tags and f.t not in tags):
                continue
            for a, b in _edges(f.v):
                users = [g for g in self.E.get(_key(a, b), ()) if sel is None or sel(self.F[g])]
                if len(users) != 1:
                    continue
                pa, pb = self.P[a], self.P[b]
                if abs(pa.x) < EPS and abs(pb.x) < EPS:
                    continue
                if keep and not keep(pa, pb):
                    continue
                nxt.setdefault(a, []).append(b)
        prev = {b for bs in nxt.values() for b in bs}
        out = []

        def walk(s):
            chain = [s]
            cur = s
            while nxt.get(cur):
                cur2 = nxt[cur].pop()
                if not nxt[cur]:
                    del nxt[cur]
                if cur2 == s:
                    return chain, True
                chain.append(cur2)
                cur = cur2
            return chain, False
        for s in [a for a in nxt if a not in prev]:
            if s in nxt:
                c = walk(s)
                if len(c[0]) > 1:
                    out.append(c)
        while nxt:
            c = walk(next(iter(nxt)))
            if len(c[0]) > 1:
                out.append(c)
        return out

    def frames(self, chain, closed, sel=None):
        """Per chain vertex: (surface normal, in-surface outward direction with mitre scale)."""
        acc = {i: Vector() for i in chain}
        for f in self.F.values():
            if sel and not sel(f):
                continue
            for i, n in zip(f.v, f.n):
                if i in acc:
                    acc[i] += n
        k = len(chain)
        out = []
        for c, i in enumerate(chain):
            p = self.P[i]
            n = acc[i].copy()
            seam = abs(p.x) < EPS
            if seam:
                n.x = 0
            n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
            ds = []
            if closed or c > 0:
                ds.append(p - self.P[chain[c - 1]])
            if closed or c < k - 1:
                ds.append(self.P[chain[(c + 1) % k]] - p)
            os = []
            for d in ds:
                o = d.cross(n)
                if o.length > 1e-9:
                    os.append(o.normalized())
            if not os:
                os = [n.orthogonal().normalized()]
            o = os[0] + os[-1]
            if seam:
                o.x = 0
            if o.length < 1e-3:
                o = os[0].copy()
            o.normalize()
            o *= min(1.7, 1.0 / max(0.4, o.dot(os[0])))
            out.append((n, o))
        return out

    def trim(self, amount, sel=None, keep=None, tags=None):
        """Pulls the boundary of the selection inward along the surface, opening a gap. Vertices just inside it
        are nudged ahead of the moving edge, or the sheet would fold over itself."""
        segs, moved = [], {}
        for chain, closed in self.chains(sel, keep, tags):
            fr = self.frames(chain, closed, sel)
            k = len(chain)
            for i, (_, o) in zip(chain, fr):
                moved[i] = o
            for c in range(k if closed else k - 1):
                segs.append((self.P[chain[c]].copy(), self.P[chain[(c + 1) % k]].copy(), fr[c][1], fr[(c + 1) % k][1]))
        reach = amount * 3
        ring = {i for f in self.F.values() if (sel is None or sel(f)) and any(v in moved for v in f.v) for i in f.v}
        ring = {i for f in self.F.values() if (sel is None or sel(f)) and any(v in ring for v in f.v) for i in f.v} - set(moved)
        push = {}
        for i in ring:
            p, best = self.P[i], None
            for a, b, oa, ob in segs:
                if min(abs(a.x - p.x), abs(b.x - p.x)) > 0.12 or min(abs(a.y - p.y), abs(b.y - p.y)) > 0.12:
                    continue
                ab = b - a
                t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-12)))
                d = (a + ab * t - p).length
                if d < reach and (best is None or d < best[0]):
                    best = (d, oa.lerp(ob, t))
            if best:
                push[i] = best[1] * amount * (1 - best[0] / reach)
        for i, o in moved.items():
            self.P[i] = self.P[i] - o * amount
        for i, d in push.items():
            if abs(self.P[i].x) < EPS:
                d.x = 0
            self.P[i] = self.P[i] - d
        return self

    def rim(self, profile, sel=None, keep=None, m="Trim", t="rim", into=None):
        """Sweeps a profile along the boundary of the selection. profile rows are (out, down, angle[, material]):
        offset outward in the surface, offset below it, and normal angle in degrees (0 = surface normal, 90 = outward).
        A material on row k applies to the strip that ends at row k."""
        return self.rims([(profile, keep)], sel, m, t, into)

    def rims(self, jobs, sel=None, m="Trim", t="rim", into=None, tags=None):
        """Several rims at once, measured before any is added so they cannot grow on each other.
        A profile that starts on the border is welded to it, which also marks that border as closed."""
        dst = into or self
        todo = []
        for profile, keep in jobs:
            for chain, closed in self.chains(sel, keep, tags):
                todo.append((profile, chain, closed, self.frames(chain, closed, sel)))
        for profile, chain, closed, fr in todo:
            rows = []
            for r in profile:
                a, d, ang = r[0], r[1], math.radians(r[2])
                weld = dst is self and not rows and a == 0 and d == 0
                row = []
                for i, (n, o) in zip(chain, fr):
                    v = i if weld else dst.vert(self.P[i] + o * a - n * d, self.Q[i])
                    row.append((v, (n * math.cos(ang) + o.normalized() * math.sin(ang)).normalized()))
                rows.append(row)
            k = len(chain)
            for ri in range(len(rows) - 1):
                mat = profile[ri + 1][3] if len(profile[ri + 1]) > 3 else m
                r0, r1 = rows[ri], rows[ri + 1]
                for c in range(k if closed else k - 1):
                    e = (c + 1) % k
                    dst.face([r0[e][0], r0[c][0], r1[c][0], r1[e][0]], [r0[e][1], r0[c][1], r1[c][1], r1[e][1]], t, mat)
        return self

    # ---------------------------------------------------------------- shaping
    def offset(self, d, sel=None):
        """Moves faces along their normals (d may be fn(P) -> metres)."""
        acc = {}
        for f in self.F.values():
            if sel and not sel(f):
                continue
            for i, n in zip(f.v, f.n):
                acc.setdefault(i, Vector())
                acc[i] += n
        for i, n in acc.items():
            if abs(self.P[i].x) < EPS:
                n.x = 0
            if n.length > 1e-9:
                self.P[i] = self.P[i] + n.normalized() * (d(self.P[i]) if callable(d) else d)
        return self

    def move(self, fn, sel=None, fix_normals=True, angle=85):
        """P += fn(P). Normals are corrected by the change in geometric normal, so untouched borders still match."""
        ids = None
        if sel:
            ids = {i for f in self.F.values() if sel(f) for i in f.v}
        before = self.geo_normals(angle) if fix_normals else None
        for i in (ids if ids is not None else range(len(self.P))):
            d = Vector(fn(self.P[i]))
            if abs(self.P[i].x) < EPS:
                d.x = 0
            self.P[i] = self.P[i] + d
        if fix_normals:
            after = self.geo_normals(angle)
            for fid, f in self.F.items():
                for k in range(len(f.n)):
                    n = f.n[k] + (after[fid][k] - before[fid][k])
                    if n.length > 1e-6:
                        f.n[k] = n.normalized()
        return self

    def geo_normals(self, angle=40):
        """Angle- and area-weighted corner normals, split where faces meet sharper than angle."""
        cosl = math.cos(math.radians(angle))
        fn, vf = {}, {}
        for fid, f in self.F.items():
            ps = self.pts(f)
            fn[fid] = (poly_normal(ps), poly_area(ps))
            for i in f.v:
                vf.setdefault(i, []).append(fid)
        out = {}
        for fid, f in self.F.items():
            n0 = fn[fid][0]
            row = []
            for k, i in enumerate(f.v):
                n = Vector()
                for g in vf[i]:
                    ng, ar = fn[g]
                    if ng.dot(n0) >= cosl:
                        n += ng * ar
                if abs(self.P[i].x) < EPS and abs(n0.x) < 0.5 and not self._has_twin(vf[i]):
                    n.x = 0
                row.append(n.normalized() if n.length > 1e-12 else n0)
            out[fid] = row
        return out

    def _has_twin(self, fids):
        """True when faces exist on both sides of the seam (mesh is already mirrored)."""
        l = r = False
        for g in fids:
            x = sum(self.P[i].x for i in self.F[g].v)
            l, r = l or x < -1e-4, r or x > 1e-4
        return l and r

    def shade(self, angle=40):
        ns = self.geo_normals(angle)
        for fid, f in self.F.items():
            f.n = ns[fid]
        return self

    def flip(self):
        for f in self.F.values():
            f.v.reverse()
            f.n = [-n for n in reversed(f.n)]
        return self

    def xform(self, mat):
        self.P = [mat @ p for p in self.P]
        r = mat.to_3x3().inverted_safe().transposed()
        for f in self.F.values():
            f.n = [(r @ n).normalized() for n in f.n]
        if mat.determinant() < 0:
            for f in self.F.values():
                f.v.reverse()
                f.n.reverse()
            self.E = {}
            for fid, f in self.F.items():
                for a, b in _edges(f.v):
                    self.E.setdefault(_key(a, b), set()).add(fid)
        return self

    def shift(self, x=0, y=0, z=0):
        d = Vector((x, y, z))
        self.P = [p + d for p in self.P]
        return self

    def mirrored(self):
        """This half plus its reflection across x = 0, welded at the seam."""
        out = self.copy()
        remap = {}
        for f in list(out.F.values()):
            vs = []
            for i in f.v:
                if i not in remap:
                    p = out.P[i]
                    remap[i] = i if abs(p.x) < EPS else out.vert((-p.x, p.y, p.z), out.Q[i])
                vs.append(remap[i])
            out.face(vs[::-1], [Vector((-n.x, n.y, n.z)) for n in reversed(f.n)], f.t, f.m)
        return out

    def paint(self, m, sel=None):
        for f in self.F.values():
            if sel is None or sel(f):
                f.m = m
        return self

    def tag(self, t, sel=None):
        for f in self.F.values():
            if sel is None or sel(f):
                f.t = t
        return self


# -------------------------------------------------------------------- helpers
def _key(a, b):
    return (a, b) if a < b else (b, a)


def _edges(vs):
    return zip(vs, vs[1:] + vs[:1])


def poly_normal(ps):
    n = Vector()
    for i in range(len(ps)):
        a, b = ps[i], ps[(i + 1) % len(ps)]
        n.x += (a.y - b.y) * (a.z + b.z)
        n.y += (a.z - b.z) * (a.x + b.x)
        n.z += (a.x - b.x) * (a.y + b.y)
    return n.normalized() if n.length > 1e-14 else Vector((0, 0, 1))


def poly_area(ps):
    n = Vector()
    for i in range(1, len(ps) - 1):
        n += (ps[i] - ps[0]).cross(ps[i + 1] - ps[0])
    return n.length / 2


def area2(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) / 2


def point_in(p, poly):
    x, y = p
    c = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def _seg_hits(a, b, us):
    """Does segment a-b pass through the (roughly convex) 2D polygon us?"""
    x0, x1 = min(a[0], b[0]), max(a[0], b[0])
    y0, y1 = min(a[1], b[1]), max(a[1], b[1])
    if max(u[0] for u in us) < x0 or min(u[0] for u in us) > x1 or max(u[1] for u in us) < y0 or min(u[1] for u in us) > y1:
        return False
    s = 1.0 if area2(us) > 0 else -1.0
    t0, t1 = 0.0, 1.0
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy)
    for i in range(len(us)):
        p, q = us[i], us[(i + 1) % len(us)]
        ex, ey = q[0] - p[0], q[1] - p[1]
        el = math.hypot(ex, ey)
        if el < 1e-9:
            continue
        nx, ny = -ey / el * s, ex / el * s
        d = (a[0] - p[0]) * nx + (a[1] - p[1]) * ny
        dd = dx * nx + dy * ny
        if abs(dd) < 1e-12:
            if d < -1e-6:
                return False
            continue
        t = -d / dd
        if dd > 0:
            t0 = max(t0, t)
        else:
            t1 = min(t1, t)
        if t0 >= t1:
            return False
    return (t1 - t0) * ln > 1e-5


class Ray:
    """Ray casts and nearest points against a mesh, to seat add-on parts without gaps."""

    def __init__(self, mesh):
        self.t = BVHTree.FromPolygons(mesh.P, [f.v for f in mesh.F.values()])

    def hit(self, o, d):
        p, n, _, _ = self.t.ray_cast(Vector(o), Vector(d).normalized())
        return p, n

    def down(self, x, y, z=3.0):
        p, _ = self.hit((max(x, 0.0015), y, z), (0, 0, -1))
        return p

    def side(self, y, z, x=2.0):
        p, _ = self.hit((x, y, z), (-1, 0, 0))
        return p

    def front(self, x, z, y=4.0):
        p, _ = self.hit((max(x, 0.0015), y, z), (0, -1, 0))
        return p

    def back(self, x, z, y=-4.5):
        p, _ = self.hit((max(x, 0.0015), y, z), (0, 1, 0))
        return p

    def near(self, p):
        return self.t.find_nearest(Vector(p))[0]


# -------------------------------------------------------------------- 2D shapes
def rounded(pts, r, seg=3):
    """Rounds polygon corners. r is one radius or one per point; coordinates are 2D."""
    out = []
    k = len(pts)
    for i in range(k):
        p = Vector(pts[i])
        a, b = Vector(pts[i - 1]) - p, Vector(pts[(i + 1) % k]) - p
        rr = r[i] if isinstance(r, (list, tuple)) else r
        if rr <= 0:
            out.append(tuple(p))
            continue
        la, lb = a.length, b.length
        a.normalize()
        b.normalize()
        ang = math.acos(max(-1, min(1, a.dot(b))))
        if ang > math.pi - 0.06:
            out.append(tuple(p))
            continue
        cut = min(rr / math.tan(ang / 2), la * 0.48, lb * 0.48)
        p0, p1 = p + a * cut, p + b * cut
        for s in range(seg + 1):
            t = s / seg
            out.append(tuple(p0.lerp(p, t).lerp(p.lerp(p1, t), t)))
    return out


def grown(poly, d):
    """Offsets a polygon outward (negative: inward) with mitred corners."""
    s = 1.0 if area2(poly) > 0 else -1.0
    out = []
    k = len(poly)
    for i in range(k):
        p = Vector(poly[i])
        a, b = (p - Vector(poly[i - 1])), (Vector(poly[(i + 1) % k]) - p)
        if a.length < 1e-9:
            a = b.copy()
        if b.length < 1e-9:
            b = a.copy()
        a.normalize()
        b.normalize()
        na, nb = Vector((a.y, -a.x)) * s, Vector((b.y, -b.x)) * s
        n = na + nb
        if n.length < 1e-6:
            n = na
        n.normalize()
        out.append(tuple(p + n * d * min(2.0, 1 / max(0.35, n.dot(na)))))
    return out


def circle(c, r, seg=16, a0=0.0, a1=360.0, ry=None):
    n = seg if abs(a1 - a0 - 360) < 1e-6 else seg + 1
    return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / seg)), c[1] + (ry or r) * math.sin(math.radians(a0 + (a1 - a0) * i / seg))) for i in range(n)]


def pchip(keys):
    """Monotone cubic through (x, y) keys: no overshoot between the points you typed."""
    ks = sorted(keys)
    xs, ys = [k[0] for k in ks], [k[1] for k in ks]
    n = len(xs)
    if n == 1:
        return lambda x: ys[0]
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(x):
        if x <= xs[0]:
            return ys[0] + (x - xs[0]) * m[0]
        if x >= xs[-1]:
            return ys[-1] + (x - xs[-1]) * m[-1]
        i = next(j for j in range(n - 1) if x <= xs[j + 1])
        t = (x - xs[i]) / h[i]
        return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h[i] * m[i]
                + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h[i] * m[i + 1])
    return f


# -------------------------------------------------------------------- solids
def _frame(z):
    z = Vector(z).normalized()
    x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
    x = (x - z * x.dot(z)).normalized()
    return x, z.cross(x), z


def box(c, size, bevel=0.0, m="Trim", rot=None):
    """Box with chamfered edges. rot is an optional Matrix (3x3) about its centre."""
    out = Mesh()
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    b = min(bevel, hx * 0.95, hy * 0.95, hz * 0.95)
    c = Vector(c)

    def v(p):
        q = Vector(p)
        return out.vert(c + (rot @ q if rot else q))
    if b <= 0:
        i = [v((sx * hx, sy * hy, sz * hz)) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
        for q in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)):
            out.face([i[k] for k in q], None, "", m)
        return out
    vid = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                vid[sx, sy, sz, 0] = v((sx * hx, sy * (hy - b), sz * (hz - b)))
                vid[sx, sy, sz, 1] = v((sx * (hx - b), sy * hy, sz * (hz - b)))
                vid[sx, sy, sz, 2] = v((sx * (hx - b), sy * (hy - b), sz * hz))

    def quad(ids, want):
        ps = [out.P[i] for i in ids]
        w = rot @ Vector(want) if rot else Vector(want)
        if poly_normal(ps).dot(w) < 0:
            ids = ids[::-1]
        out.face(ids, None, "", m)
    for s in (-1, 1):
        quad([vid[s, -1, -1, 0], vid[s, 1, -1, 0], vid[s, 1, 1, 0], vid[s, -1, 1, 0]], (s, 0, 0))
        quad([vid[-1, s, -1, 1], vid[1, s, -1, 1], vid[1, s, 1, 1], vid[-1, s, 1, 1]], (0, s, 0))
        quad([vid[-1, -1, s, 2], vid[1, -1, s, 2], vid[1, 1, s, 2], vid[-1, 1, s, 2]], (0, 0, s))
        for u in (-1, 1):
            quad([vid[s, u, -1, 0], vid[s, u, 1, 0], vid[s, u, 1, 1], vid[s, u, -1, 1]], (s, u, 0))
            quad([vid[s, -1, u, 0], vid[s, 1, u, 0], vid[s, 1, u, 2], vid[s, -1, u, 2]], (s, 0, u))
            quad([vid[-1, s, u, 1], vid[1, s, u, 1], vid[1, s, u, 2], vid[-1, s, u, 2]], (0, s, u))
            for w in (-1, 1):
                quad([vid[s, u, w, 0], vid[s, u, w, 1], vid[s, u, w, 2]], (s, u, w))
    big = {fid: poly_area(out.pts(f)) for fid, f in out.F.items()}
    # Weighted normals: each corner takes the normal of the largest face it belongs to.
    vf = {}
    for fid, f in out.F.items():
        for i in f.v:
            if i not in vf or big[fid] > big[vf[i]]:
                vf[i] = fid
    fn = {fid: poly_normal(out.pts(f)) for fid, f in out.F.items()}
    for f in out.F.values():
        f.n = [fn[vf[i]] for i in f.v]
    return out


def prism(poly, place, depth, bevel=0.0, m="Trim", back=True, bevel_back=False, m_side=None):
    """Extrudes a 2D polygon. place(u, v, w) -> 3D, w runs from 0 (front face) to depth (back)."""
    out = Mesh()
    if area2(poly) < 0:
        poly = poly[::-1]
    k = len(poly)
    rows = []
    if bevel > 0:
        rows.append((grown(poly, -bevel), 0.0))
        rows.append((poly, bevel))
    else:
        rows.append((poly, 0.0))
    if bevel > 0 and bevel_back:
        rows.append((poly, depth - bevel))
        rows.append((grown(poly, -bevel), depth))
    else:
        rows.append((poly, depth))
    ids = [[out.vert(place(u, v, w)) for u, v in pl] for pl, w in rows]
    # Orientation depends on the handedness of place(); test it once.
    a, b, c = Vector(place(0, 0, 0)), Vector(place(1, 0, 0)), Vector(place(0, 1, 0))
    w = Vector(place(0, 0, 1)) - a
    good = (b - a).cross(c - a).dot(w) < 0

    def add(vs, mat):
        out.face(vs if good else vs[::-1], None, "", mat)
    add(ids[0], m)
    for r in range(len(ids) - 1):
        for i in range(k):
            j = (i + 1) % k
            add([ids[r][j], ids[r][i], ids[r + 1][i], ids[r + 1][j]], m_side or m)
    if back:
        add(ids[-1][::-1], m)
    if bevel > 0:
        keep = {id(f): f for f in out.F.values()}
        capn = poly_normal([out.P[i] for i in (ids[0] if good else ids[0][::-1])])
        ns = out.geo_normals(50)
        for fid, f in out.F.items():
            f.n = [capn if v in ids[0] else n for v, n in zip(f.v, ns[fid])]
        del keep
    else:
        out.shade(35)
    return out


def tube(path, r, seg=8, m="Trim", caps=True, closed=False):
    """Round tube along 3D points. r may be a list."""
    out = Mesh()
    ps = [Vector(p) for p in path]
    k = len(ps)
    rows = []
    up = None
    for i, p in enumerate(ps):
        d = (ps[(i + 1) % k] if (closed or i < k - 1) else p) - (ps[i - 1] if (closed or i > 0) else p)
        d.normalize()
        if up is None:
            x, y, _ = _frame(d)
        else:
            x = (up - d * up.dot(d)).normalized()
            y = d.cross(x)
        up = x
        rr = r[i] if isinstance(r, (list, tuple)) else r
        rows.append([(out.vert(p + (x * math.cos(a) + y * math.sin(a)) * rr), x * math.cos(a) + y * math.sin(a)) for a in [2 * math.pi * s / seg for s in range(seg)]])
    for i in range(k if closed else k - 1):
        r0, r1 = rows[i], rows[(i + 1) % k]
        for s in range(seg):
            e = (s + 1) % seg
            out.face([r0[s][0], r0[e][0], r1[e][0], r1[s][0]], [r0[s][1], r0[e][1], r1[e][1], r1[s][1]], "", m)
    if caps and not closed:
        out.face([v for v, _ in rows[0]][::-1], None, "", m)
        out.face([v for v, _ in rows[-1]], None, "", m)
    return out


def lathe(profile, origin=(0, 0, 0), axis=(0, 1, 0), seg=16, m="Metal", angle=35, a0=0.0, a1=360.0):
    """Revolves (radius, along[, material]) rows around axis. Row material applies to the strip ending there.
    Walk the profile so that outside is on the left when looking along +axis with radius up."""
    out = Mesh()
    o = Vector(origin)
    x, y, z = _frame(axis)
    full = abs(a1 - a0 - 360) < 1e-6
    n = seg if full else seg + 1
    rows = []
    for row in profile:
        r, h = row[0], row[1]
        if r < 1e-6:
            c = out.vert(o + z * h)
            rows.append([c] * n)
        else:
            rows.append([out.vert(o + z * h + (x * math.cos(a) + y * math.sin(a)) * r) for a in [math.radians(a0 + (a1 - a0) * s / seg) for s in range(n)]])
    for i in range(len(rows) - 1):
        mat = profile[i + 1][2] if len(profile[i + 1]) > 2 else m
        for s in range(seg):
            e = (s + 1) % n
            vs = [rows[i][s], rows[i][e], rows[i + 1][e], rows[i + 1][s]]
            uniq = []
            for v in vs:
                if v not in uniq:
                    uniq.append(v)
            if len(uniq) > 2:
                out.face(uniq, None, "", mat)
    out.shade(angle)
    return out


def loft(sections, m="Paint", caps=True, closed_loop=True, angle=40):
    """Skins equal-length point rings. Rings are CCW seen against the travel direction."""
    out = Mesh()
    rows = [[out.vert(p) for p in s] for s in sections]
    k = len(rows[0])
    for i in range(len(rows) - 1):
        for s in range(k if closed_loop else k - 1):
            e = (s + 1) % k
            out.face([rows[i][s], rows[i][e], rows[i + 1][e], rows[i + 1][s]], None, "", m)
    if caps and closed_loop:
        out.face(rows[0][::-1], None, "", m)
        out.face(rows[-1], None, "", m)
    out.shade(angle)
    # A loft drawn the other way round comes out inside out; fix it by its signed volume.
    vol = 0.0
    for f in out.F.values():
        ps = out.pts(f)
        for i in range(1, len(ps) - 1):
            vol += ps[0].dot(ps[i].cross(ps[i + 1]))
    if closed_loop and vol < 0:
        out.flip()
    return out


def merge(*meshes):
    out = Mesh()
    for x in meshes:
        if isinstance(x, (list, tuple)):
            x = merge(*x)
        if x:
            out.add(x)
    return out
