"""Everything cars have in common: arches, glass, shut lines, lamps, cabin, kit joints, export.

A Car starts as the right half of a smooth skin. Features are cut into it, regions are taken out to become kit
parts, and details are added to a named node either as a half (mirrored for you) or whole.

Kit parts never leave gaps because every variant of a slot keeps the exact border it was cut along, and the body
carries a dark return flange underneath that border.
"""
import math
import os
from mathutils import Vector, Matrix
from meshkit import *
import surface
import review
import slim

SIDE = lambda p, q: (p.y, p.z)
TOP = lambda p, q: (p.x, p.y)
FACE = lambda p, q: (p.x, p.z)
CAGE = lambda p, q: q
NOSE = lambda p, q: (p.x * 1.0 - p.y + 0.0, p.z)      # unwraps the front corner: grows from the centre to the flank
TAIL = lambda p, q: (p.x * 1.0 + p.y + 0.0, p.z)

GAP = 0.0032          # half a shut line
PANELS = ("body", "front", "rear", "skirt", "hood")


class Car:
    def __init__(self, name, spec, axles, hubs, arch=0.385, level=2, wheel=1.0, cheap=False, facet=False):
        self.name, self.sp, self.axles, self.hubs, self.arch, self.wheel, self.cheap = name, spec, axles, hubs, arch, wheel, cheap
        self.hub_z = 0.34 * wheel
        self.facet = facet            # armour plate look: flat panels, eight-sided arches
        self.skin = surface.build(spec, level, 0 if facet else 6, 12 if facet else 85)
        self.half = {}        # node -> list of half meshes
        self.whole = {}       # node -> list of full meshes
        self.marks = []       # (name, position, scale)
        self.order = []
        self.arch_x = 0.45            # arches only cut skin further out than this (low bonnets dip below the arch top)
        self.diet = (0.0007, 4.5)     # see slim.py

    # ------------------------------------------------------------ bookkeeping
    def add(self, node, *meshes, whole=False):
        d = self.whole if whole else self.half
        for m in meshes:
            if isinstance(m, (list, tuple)):
                self.add(node, *m, whole=whole)
            elif m is not None:
                d.setdefault(node, []).append(m)
        if node not in self.order:
            self.order.append(node)

    def mark(self, name, p, scale=1.0):
        self.marks.append((name, Vector(p), scale))

    def mark2(self, prefix, p):
        """_l and _r pair from the right-hand position."""
        self.mark(prefix + "_r", p)
        self.mark(prefix + "_l", (-p[0], p[1], p[2]))

    def freeze(self):
        """Call once the shape is final and before panels are cut out: everything is seated against this."""
        self.ref = self.skin.copy()
        self.ray = Ray(self.ref)
        b = self.ref.bounds()
        self.nose_y, self.tail_y, self.height = b[1].y, b[0].y, b[1].z

    # ------------------------------------------------------------ shape
    def reach(self, dy, dz):
        """Distance from a hub as the arch sees it: round, or octagonal on armoured cars."""
        if not self.facet:
            return math.hypot(dy, dz)
        a, b = abs(dy), abs(dz)
        return max(a, b, (a + b) * 0.7071) * 1.0

    def flare(self, axle, out, width=0.16, up=1.0, r=None):
        """Swells the skin around an arch."""
        cy = self.axles[axle]
        r0 = r or self.arch

        def f(p):
            if p.x < 0.45:
                return (0, 0, 0)
            d = math.hypot(p.y - cy, (p.z - self.hub_z) * up)
            k = 1 - smooth(r0 * 0.98, r0 + width, d)
            return (out * k, 0, 0)
        self.skin.move(f)

    def cut_arches(self):
        s = self.skin
        for cy in self.axles:
            near = lambda f: s.centre(f).x > self.arch_x and abs(s.centre(f).y - cy) < self.arch + 0.3 and s.centre(f).z < self.hub_z + self.arch + 0.2
            if self.cheap:      # long bodies have cells wide enough for the arch to slip between two vertices
                for k in range(-3, 4):
                    s.cut(lambda p, q: p.y - cy - k * self.arch * 0.31, near)
                for k in (0.45, 0.8, 0.95):
                    s.cut(lambda p, q: p.z - self.hub_z - k * self.arch, near)
            s.cut(lambda p, q: self.reach(p.y - cy, p.z - self.hub_z) - self.arch, near)
            s.remove(lambda f: near(f) and self.reach(s.centre(f).y - cy, s.centre(f).z - self.hub_z) < self.arch)

    def on_arch(self, a, b):
        return any(abs(self.reach(p.y - cy, p.z - self.hub_z) - self.arch) < 0.02 and p.x > self.arch_x for p in [(a + b) / 2] for cy in self.axles)

    def on_floor(self, a, b):
        """The open bottom edge of the skin."""
        lo = self.sp.fz["under"]
        return all(p.z < lo(max(self.sp.stations[-1], min(self.sp.stations[0], p.y))) + 0.012 for p in (a, b))

    # ------------------------------------------------------------ panels
    def split(self, fn, sel, tag):
        """Cuts the skin along fn(P) == 0 and tags the negative side."""
        s = self.skin
        s.cut(lambda p, q: fn(p), sel)
        for f in s.F.values():
            if sel(f) and fn(s.centre(f)) < 0:
                f.t = tag

    def is_joint(self, a, b):
        return not self.on_arch(a, b) and not self.on_floor(a, b)

    def close(self, mesh, joint=True, gutter=False):
        """Finishes the raw edges of a panel: shut lines get a gap, a lip and a return; arches get a rolled lip."""
        lip = [(0, 0, 0), (0.005, 0.003, 45, "Paint"), (0.007, 0.014, 90, "Paint"), (0.006, 0.07, 90, "Trim")]
        if self.cheap:
            lip = [(0, 0, 25), (0.012, 0.010, 70, "Trim"), (0.006, 0.07, 90, "Trim")]
        jobs = [(lip, self.on_arch)]
        if joint:
            mesh.trim(GAP, None, self.is_joint, PANELS)
            prof = [(0, 0, 0), (0.0018, 0.0018, 50, "Paint"), (0.002, 0.016, 90, "Trim")]
            if gutter:
                prof.append((0.045, 0.019, 0, "Trim"))
            jobs.append((prof, self.is_joint))
        mesh.rims(jobs, None, "Paint", "edge", None, PANELS)
        return mesh

    def groove(self, poly, proj, sel, w=0.0065, depth=0.011, tag="body", mesh=None):
        """Shut line along a closed outline."""
        s = mesh or self.skin
        s.imprint(grown(poly, w / 2), proj, sel, "gv")
        s.imprint(grown(poly, -w / 2), proj, lambda f: f.t == "gv", tag)
        self._sink(s, "gv", depth)

    def line(self, pts, proj, sel, w=0.0065, depth=0.011, mesh=None):
        """Shut line along an open polyline."""
        s = mesh or self.skin
        k = len(pts)
        l, r = [], []
        for i, p in enumerate(pts):
            a, b = Vector(pts[max(0, i - 1)]), Vector(pts[min(k - 1, i + 1)])
            d = (b - a).normalized()
            n = Vector((-d.y, d.x)) * w / 2
            l.append(tuple(Vector(p) + n))
            r.append(tuple(Vector(p) - n))
        s.imprint(l + r[::-1], proj, sel, "gv")
        self._sink(s, "gv", depth)

    def _sink(self, s, tag, depth):
        sel = lambda f: f.t == tag
        if self.cheap:
            s.paint("Trim", sel)
            s.tag("line", sel)
            return
        carve(s, tag, depth, None, bevel=0.0, wall="Trim", floor="Trim", edge="Trim", new="line")

    # ------------------------------------------------------------ glass
    def glaze(self, panes, seal=0.016, sink=0.004):
        """panes: list of (polygon in cage coordinates, face filter). Cuts them out, seats the glass, adds seals."""
        s = self.skin
        for poly, sel in panes:
            s.imprint(poly, CAGE, sel, "glass", "Glass")
        g = s.take(lambda f: f.t == "glass")
        hole = lambda a, b: self._edge_in(g, a, b)
        if not self.cheap:
            s.rim([(0, 0, 0), (0.002, 0.002, 50, "Paint"), (0.002, 0.012, 90, "Trim")], None, hole, "Trim", "edge")
        g.offset(-sink)
        seals = Mesh()
        g.rim([(0.004, -0.0015, 0), (-seal, -0.0015, 0)], None, None, "Trim", "seal", seals)
        seals.flip()
        self.glass = g.copy()
        g.add(seals)
        self.add("Body", g)

    def _edge_in(self, g, a, b):
        if getattr(self, "_gk", None) is not g:
            self._gk = g
            self._gs = {_r(p) for f in g.F.values() for p in g.pts(f)}
        return _r(a) in self._gs and _r(b) in self._gs

    # ------------------------------------------------------------ hidden structure
    def wells(self, inner=0.40, seg=20):
        for cy in self.axles:
            m = Mesh()
            r0 = self.arch + 0.014
            rows = []
            for i in range(seg + 1):
                a = math.radians(-32 + 244 * i / seg)
                r = r0 / self.reach(math.cos(a), math.sin(a))
                y, z = cy + r * math.cos(a), self.hub_z + r * math.sin(a)
                h = self.ray.side(y + math.cos(a) * 0.02, max(z + math.sin(a) * 0.02, self.sp.fz["under"](y) + 0.03))
                x = (h.x if h else 0.8) - 0.045
                n = Vector((0, -math.cos(a), -math.sin(a)))
                if self.cheap:
                    z = max(z, self.sp.fz["under"](y) + 0.01)
                zi = z
                for xx in (inner, (inner + x) / 2, x - 0.03):       # stay under a bonnet that is lower than the arch
                    top = self.ray.down(xx, y)
                    if top and z > self.hub_z:
                        zi = min(zi, top.z - 0.02)
                rows.append((m.vert((x, y, z)), m.vert((inner, y, zi)), n))
            c = m.vert((inner, cy, self.hub_z))
            for i in range(seg):
                a, b = rows[i], rows[i + 1]
                m.face([a[0], b[0], b[1], a[1]], [a[2], b[2], b[2], a[2]], "", "Trim")
                m.face([a[1], b[1], c], None, "", "Trim")
            if poly_normal([m.P[i] for i in next(iter(m.F.values())).v]).dot(rows[0][2]) < 0:
                n = m.F[1].n
                for f in m.F.values():
                    f.v.reverse()
                    f.n.reverse()
            for f in m.F.values():
                if len(f.v) == 3:
                    f.n = [Vector((1, 0, 0))] * 3
            self.add("Body", m)

    def floor(self, z=None, inner=0.40):
        """Flat underbody, narrow between the wheels."""
        y0, y1 = self.sp.stations[0] + 0.05, self.sp.stations[-1] - 0.05
        fx, fz = self.sp.fx["under"], self.sp.fz["under"]
        ys = sorted({y0, y1, *[cy + s * (self.arch + 0.001) for cy in self.axles for s in (-1, 1)]}, reverse=True)
        m = Mesh()
        for a, b in zip(ys, ys[1:]):
            mid = (a + b) / 2
            well = any(abs(mid - cy) < self.arch for cy in self.axles)
            ca, cb = max(min(a, self.sp.stations[0]), self.sp.stations[-1]), max(min(b, self.sp.stations[0]), self.sp.stations[-1])
            xa, xb = (inner, inner) if well else (fx(ca) + 0.01, fx(cb) + 0.01)
            za, zb = z or fz(ca) + 0.012, z or fz(cb) + 0.012
            m.face([m.vert((0, a, za)), m.vert((xa, a, za)), m.vert((xb, b, zb)), m.vert((0, b, zb))], None, "", "Trim")
            if m.normal(list(m.F.values())[-1]).z > 0:
                f = list(m.F.values())[-1]
                f.v.reverse()
                f.n = [Vector((0, 0, -1))] * 4
        self.add("Body", m)

    def cabin(self, y_dash, y_back, seats=((-0.35, 0.36),), z_floor=0.32, shelf=None, wheel_x=-0.36, lining=0.022, seat_z=0.0, seat_scale=1.0, rear_bench=None, glow=True):
        """Inner lining, tub, dash, steering wheel and seats: what you see through the glass."""
        s, sp = self.skin, self.sp
        lo = lambda f: s.centre(f).z > sp.fz["belt"](max(sp.stations[-1], min(sp.stations[0], s.centre(f).y))) - 0.05
        inner = s.copy(lambda f: f.t in ("body",) and lo(f) and y_back - 0.55 < s.centre(f).y < y_dash + 0.42)
        inner.offset(-lining)
        inner.flip()
        inner.paint("Trim")
        self.add("Body", inner)
        # Tub: walls hang from just under the glass.
        ys = [y_dash + (y_back - y_dash) * i / 6 for i in range(7)]
        m = Mesh()
        ring = [(sp.fx["belt"](y) - 0.05, y, sp.fz["belt"](y) - 0.015) for y in ys]
        top = [m.vert(p) for p in ring]
        bot = [m.vert((p[0] - 0.03, p[1], z_floor)) for p in ring]
        cen = [m.vert((0, p[1], z_floor)) for p in ring]
        for i in range(6):
            m.face([top[i], top[i + 1], bot[i + 1], bot[i]], None, "", "Trim")
            m.face([bot[i], bot[i + 1], cen[i + 1], cen[i]], None, "", "Trim")
        for f in m.F.values():
            n = poly_normal(m.pts(f))
            if n.x > 0.5 or n.z < -0.5:
                f.v.reverse()
            f.n = [poly_normal(m.pts(f))] * 4
        ct = m.vert((0, ys[-1], ring[-1][2]))
        m.face([cen[-1], bot[-1], top[-1], ct], None, "", "Trim")
        if poly_normal(m.pts(list(m.F.values())[-1])).y < 0:
            f = list(m.F.values())[-1]
            f.v.reverse()
            f.n = [Vector((0, 1, 0))] * 4
        self.add("Body", m)
        # Parcel shelf runs from the seat backs to the base of the rear window.
        ye = shelf if shelf is not None else y_back - 0.5
        zb = sp.fz["belt"](y_back) - 0.03
        xe = sp.fx["belt"](ye) - 0.06
        sh = Mesh()
        ze = min(sp.fz["rail"](ye) - 0.035, zb + 0.06)
        sh.face([sh.vert((0, y_back, zb)), sh.vert((0, ye, ze)), sh.vert((xe, ye, ze)), sh.vert((ring[-1][0] + 0.03, y_back, zb))], None, "", "Trim")
        f = next(iter(sh.F.values()))
        if poly_normal(sh.pts(f)).z < 0:
            f.v.reverse()
        f.n = [Vector((0, 0, 1))] * 4
        self.add("Body", sh)
        # Dash.
        zt = sp.fz["belt"](y_dash) - 0.005
        xd = sp.fx["belt"](y_dash) - 0.055
        yw = y_dash + 0.34
        prof = [(yw, zt - 0.02), (y_dash + 0.05, zt + 0.02), (y_dash - 0.03, zt), (y_dash - 0.05, zt - 0.08), (y_dash + 0.02, zt - 0.2), (y_dash + 0.06, z_floor)]
        d = Mesh()
        l = [d.vert((0, y, z)) for y, z in prof]
        r = [d.vert((xd, y, z)) for y, z in prof]
        for i in range(len(prof) - 1):
            d.face([l[i], r[i], r[i + 1], l[i + 1]], None, "", "Trim")
        d.shade(50)
        if d.normal(next(iter(d.F.values()))).z < 0:
            d.flip()
        self.add("Body", d)
        if wheel_x is not None:
            c = Vector((wheel_x, y_dash - 0.14, zt - 0.02))
            ax = Vector((0, -0.92, 0.38)).normalized()
            u, v = Vector((1, 0, 0)), ax.cross(Vector((1, 0, 0)))
            ring = [c + (u * math.cos(t) + v * math.sin(t)) * 0.17 for t in [2 * math.pi * i / 12 for i in range(12)]]
            self.add("Body", tube(ring, 0.014, 5, "Trim", closed=True), whole=True)
            self.add("Body", box(c - ax * 0.02, (0.30, 0.03, 0.045), 0.0, "Trim"), box(c - ax * 0.12, (0.05, 0.22, 0.05), 0, "Trim"), whole=True)
            if glow:
                self.add("Body", box((wheel_x, y_dash - 0.028, zt + 0.0), (0.24, 0.012, 0.035), 0.0, "Glow"), whole=True)
        for y, x in seats:
            for sx in (-1, 1):
                self.add("Body", seat(seat_scale, not self.cheap).shift(sx * x, y, z_floor + seat_z), whole=True)
        if rear_bench is not None:
            w = sp.fx["belt"](rear_bench) - 0.09
            self.add("Body", box((0, rear_bench, z_floor + 0.36), (w * 1.8, 0.14, 0.46), 0.05, "Trim", Matrix.Rotation(math.radians(-14), 3, "X")),
                     box((0, rear_bench + 0.28, z_floor + 0.12), (w * 1.8, 0.5, 0.18), 0.04, "Trim"), whole=True)
            for sx in (-1, 1):
                self.add("Body", box((sx * w * 0.5, rear_bench - 0.075, z_floor + 0.64), (0.24, 0.07, 0.12), 0.03, "Trim"), whole=True)

    # ------------------------------------------------------------ output
    def uv(self, p, n):
        """U: 0 at the nose, 1 at the tail. V: 0.5 on the centreline; top surfaces add 0.25 per metre of x;
        flanks run from the belt down to the road at 0.25 per metre (0 = road on the left, 1 = road on the right)."""
        u = (self.nose_y - p.y) / (self.nose_y - self.tail_y)
        top = 0.25 * abs(p.x)
        side = 0.5 - 0.25 * p.z
        w = smooth(0.45, 0.8, abs(n.x))
        g = lerp(top, side, w)
        return (max(0.0, min(1.0, u)), 1.0 - (0.5 + math.copysign(g, p.x)))

    def finish(self):
        """Creates the Blender objects. Returns {node: triangles}."""
        tol, turn = self.diet
        sc = {}
        for node in self.order:
            thin = [slim.slim(h, tol, turn) for h in self.half.get(node, [])]
            if os.environ.get("TRIS"):
                print("[tris]", node, "half:", [(h.tris(), t.tris()) for h, t in zip(self.half.get(node, []), thin)], "whole:", [h.tris() for h in self.whole.get(node, [])])
                for h in thin:
                    if h.tris() > 600:
                        c = {}
                        for f in h.F.values():
                            c[f.t, f.m] = c.get((f.t, f.m), 0) + 1
                        print("[tris]    ", sorted(c.items(), key=lambda q: -q[1])[:14])
            whole = merge(*[h.mirrored() for h in thin], *self.whole.get(node, []))
            ob = review.to_object(node, whole, self.uv)
            sc[node] = len(ob.data.polygons)
        for i, ax in enumerate("fr"):
            for sx, sd in ((-1, "l"), (1, "r")):
                review.empty("wheel_%s%s" % (ax, sd), (sx * self.hubs[i], self.axles[i], self.hub_z), self.wheel)
        for n, p, s in self.marks:
            review.empty(n, p, s)
        return sc


def _r(p):
    return (round(p.x, 4), round(p.y, 4), round(p.z, 4))


def carve(mesh, tag, depth, direction=None, bevel=0.003, wall="Trim", floor="Trim", edge="Paint", new=None, taper=0.0, keep_floor=True):
    """Sinks the faces tagged tag into the panel, leaving walls. Returns the floor as its own mesh (also added back
    unless keep_floor is False). direction: a vector for a straight-sided hole, else along the surface normal."""
    sel = lambda f: f.t == tag
    dv = Vector(direction).normalized() * depth if direction is not None else None
    steps = [(0, 0.0, 0), (bevel, bevel, 45), (bevel, None, 90)] if bevel > 0 else [(0, 0.0, 90), (0, None, 90)]
    borders = [(c, cl, mesh.frames(c, cl, sel)) for c, cl in mesh.chains(sel)]
    if not borders:
        return Mesh()
    n0, below = {}, {}
    for f in mesh.F.values():
        if sel(f):
            for i, n in zip(f.v, f.n):
                n0[i] = n0.get(i, Vector()) + n
    for chain, closed, fr in borders:
        rows = []
        for a, d, ang in steps:
            row = []
            ca, sa = math.cos(math.radians(ang)), math.sin(math.radians(ang))
            for i, (n, o) in zip(chain, fr):
                dn = (dv if dv is not None else -n * depth)
                step = dn if d is None else dn.normalized() * d
                ins = a + (taper if d is None else 0.0)
                v = i if not rows else mesh.vert(mesh.P[i] - o * ins + step, mesh.Q[i])
                row.append((v, (n * ca - o.normalized() * sa).normalized()))
            rows.append(row)
        below.update({i: r[0] for i, r in zip(chain, rows[-1])})
        k = len(chain)
        for ri in range(len(rows) - 1):
            mat = edge if ri == 0 and bevel > 0 else wall
            r0, r1 = rows[ri], rows[ri + 1]
            for c in range(k if closed else k - 1):
                e = (c + 1) % k
                mesh.face([r0[c][0], r0[e][0], r1[e][0], r1[c][0]], [r0[c][1], r0[e][1], r1[e][1], r1[c][1]], "wall", mat)
    # The floor shares the feet of the walls, so the pocket is one closed sheet.
    old = [(fid, f) for fid, f in mesh.F.items() if sel(f)]
    out = Mesh() if not keep_floor else None
    for fid, f in old:
        vs = []
        for i in f.v:
            if i not in below:
                p = mesh.P[i]
                n = n0[i].copy()
                if abs(p.x) < EPS:
                    n.x = 0
                below[i] = mesh.vert(p + (dv if dv is not None else -n.normalized() * depth), mesh.Q[i])
            vs.append(below[i])
        mesh.kill(fid)
        if floor:
            nid = mesh.face(vs, f.n, new or tag, floor)
    if not keep_floor:
        out = mesh.take(lambda f: f.t == (new or tag))
    return out


def emboss(mesh, tag, height, bevel=0.003, mat=None, wall=None):
    """Raises tagged faces of a mesh into blocks (light bars, badges)."""
    sel = lambda f: f.t == tag
    top = mesh.take(sel)
    base = top.copy()
    top.offset(height)
    if bevel > 0:
        top.trim(bevel)
    if mat:
        top.paint(mat)
    m = mat or next(iter(top.F.values())).m
    top.copy().rim([(0, 0, 0), (bevel, bevel, 45, m), (bevel, height, 90, wall or m)], None, None, m, tag + "_e", top)
    mesh.add(top)
    return top


def seat(k=1.0, bolster=True):
    """Bucket seat, base at the floor, facing +Y."""
    def ring(z, y, w, d, b):
        return [(-w, y + d, z), (-w * 0.86, y + d + b, z), (-w * 0.6, y + d * 0.55, z), (w * 0.6, y + d * 0.55, z), (w * 0.86, y + d + b, z), (w, y + d, z), (w * 0.9, y - d, z), (-w * 0.9, y - d, z)]
    out = Mesh()
    rows = [(0.18, 0.02, 0.24, 0.07, 0.05), (0.42, -0.05, 0.25, 0.07, 0.05), (0.60, -0.10, 0.23, 0.055, 0.04), (0.68, -0.125, 0.15, 0.045, 0.01), (0.72, -0.135, 0.12, 0.045, 0.0), (0.84, -0.155, 0.115, 0.04, 0.0), (0.87, -0.16, 0.08, 0.025, 0.0)]
    if not bolster:
        rows = [rows[0], rows[2], rows[3], rows[5]]
    out.add(loft([ring(*r) for r in rows], "Trim", angle=50))
    out.add(box((0, 0.24, 0.13), (0.48, 0.52, 0.16), 0.04, "Trim", Matrix.Rotation(math.radians(8), 3, "X")))
    if k != 1.0:
        out.xform(Matrix.Scale(k, 4))
    return out


def sweep(path, section, up=(0, 0, 1), m="Trim", caps=True, angle=35, closed=False):
    """Runs a 2D section (u sideways, v up) along a 3D path."""
    ps = [Vector(p) for p in path]
    up = Vector(up)
    rows = []
    k = len(ps)
    for i, p in enumerate(ps):
        a = ps[(i - 1) % k] if (closed or i > 0) else p
        b = ps[(i + 1) % k] if (closed or i < k - 1) else p
        d = (b - a).normalized()
        u = d.cross(up).normalized()
        v = u.cross(d)
        s = section[i] if isinstance(section[0][0], (list, tuple)) else section
        rows.append([p + u * x + v * y for x, y in s])
    if closed:
        rows.append(rows[0])
    return loft(rows, m, caps and not closed, True, angle)


def slab(w, h, b=0.0):
    """Rectangular section, optionally chamfered."""
    if b <= 0:
        return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    return [(-w / 2 + b, -h / 2), (w / 2 - b, -h / 2), (w / 2, -h / 2 + b), (w / 2, h / 2 - b), (w / 2 - b, h / 2), (-w / 2 + b, h / 2), (-w / 2, h / 2 - b), (-w / 2, -h / 2 + b)]


def spans(poly, v, axis=1):
    """Where the line (axis == v) crosses a 2D polygon: list of (start, end)."""
    o = 1 - axis
    xs = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if (a[axis] > v) != (b[axis] > v):
            xs.append(a[o] + (b[o] - a[o]) * (v - a[axis]) / (b[axis] - a[axis]))
    xs.sort()
    return list(zip(xs[::2], xs[1::2]))


def slats(ray, poly, zs, depth, w=0.012, h=0.012, m="Trim", rear=False, n=5, b=0.0):
    """Horizontal grille bars that follow the panel's curve, sunk by depth. poly in (x, z), right half."""
    out = Mesh()
    s = -1 if not rear else 1
    for z in zs:
        for x0, x1 in spans(poly, z):
            x0 = max(x0, 0.0)
            if x1 - x0 < 0.02:
                continue
            path = []
            for i in range(n + 1):
                x = lerp(x0, x1, i / n)
                h0 = (ray.back if rear else ray.front)(max(x, 0.001), z)
                if h0:
                    path.append((x, h0.y + s * depth, z))
            if len(path) > 1:
                out.add(sweep(path, slab(w, h, b), (0, 0, 1), m, caps=x0 > 0.001))
    return out


def lattice(ray, poly, pitch, depth, w=0.007, m="Trim", rear=False, slope=0.6):
    """Diamond mesh made of thin crossing strips. poly in (x, z), right half."""
    out = Mesh()
    s = -1 if not rear else 1
    hit = ray.back if rear else ray.front
    x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
    z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
    for sg in (1, -1):
        c = z0 - max(0, sg) * slope * x1 - pitch
        while c < z1 + slope * x1 + pitch:
            # line z = c + sg*slope*x : rotate the polygon so the strip runs along one axis
            pr = [(p[0], p[1] - sg * slope * p[0]) for p in poly]
            for a, b in spans(pr, c):
                a = max(a, 0.0)
                if b - a < 0.01:
                    continue
                ps = []
                k = 1 if b - a < 0.25 else 2
                for i in range(k + 1):
                    x = lerp(a, b, i / k)
                    z = c + sg * slope * x
                    h = hit(max(x, 0.001), z)
                    if h:
                        ps.append(Vector((x, h.y + s * (depth + 0.002 * sg), z)))
                off = Vector((0, 0, w / 2 * math.hypot(1, slope)))
                for p, q in zip(ps, ps[1:]):
                    f = [out.vert(p - off), out.vert(p + off), out.vert(q + off), out.vert(q - off)]
                    if rear:
                        f.reverse()
                    out.face(f, None, "", m)
            c += pitch
    return out


def airfoil(chord, thick, camber=0.0, n=5, tail=0.004):
    """Wing section in (u, v): u from leading edge 0 to trailing edge chord. Closed ring."""
    up, lo = [], []
    for i in range(n + 1):
        t = i / n
        t = t * t * (3 - 2 * t) if i not in (0, n) else t
        th = thick * (2.6 * math.sqrt(t) * (1 - t) * 0.62 + 0.0) + tail * t / 2
        c = camber * 4 * t * (1 - t)
        up.append((t * chord, c + th / 2))
        lo.append((t * chord, c - th / 2))
    return lo + up[::-1][:-1]


def wing(stations, m="Paint", angle=50):
    """Wing half from the centre outward. stations: (x, y_lead, z, chord, thick, camber, incidence degrees).
    Positive incidence lifts the trailing edge (downforce)."""
    rows = []
    for x, y, z, ch, th, cam, inc in stations:
        a = math.radians(inc)
        ring = []
        for u, v in airfoil(ch, th, -cam):
            ring.append((x, y - (u * math.cos(a) - v * math.sin(a)), z + u * math.sin(a) + v * math.cos(a)))
        rows.append(ring)
    out = loft(rows, m, True, True, angle)
    # The cap on the centreline would sit inside the mirrored wing.
    if abs(stations[0][0]) < EPS:
        out.remove(lambda f: all(abs(out.P[i].x) < EPS for i in f.v))
    return out


def plate(y, z, rear=True, w=0.44, h=0.12):
    """Number plate in its frame. The face is the material Plate, which the game writes on (game/car/car_plate.gd)."""
    s = -1 if rear else 1
    face = box((0, y + s * 0.006, z), (w - 0.03, 0.008, h - 0.03), 0.003, "Metal")
    for f in face.F.values():
        if face.normal(f).y * s > 0.99:
            f.m = "Plate"
    return merge(box((0, y, z), (w, 0.012, h), 0.004, "Trim"), face)


def exhaust(p, r=0.045, length=0.16, m="Metal", ry=None, seg=13, flare_=1.0, tilt=0.0):
    """Tip pointing backwards (-Y) with a dark bore. p is the rear lip centre."""
    o = lathe([(r * 0.82, -length), (r * 0.9, -length * 0.5), (r * flare_, -0.012), (r * flare_, -0.004), (r * flare_ - 0.004, 0.0), (r * flare_ - 0.009, -0.004), (r * 0.80, -0.03), (r * 0.76, -length * 0.9, "Trim"), (0.0, -length * 0.9, "Trim")],
              (0, 0, 0), (0, -1, 0), seg, m)
    if ry:
        o.xform(Matrix.Diagonal((1, 1, ry / r, 1)))
    if tilt:
        o.xform(Matrix.Rotation(math.radians(tilt), 4, "X"))
    return o.shift(*p)


def ring_lamp(p, r, axis=(0, 1, 0), m="LightFront", bezel="Metal", seg=16, dome=True):
    """Projector lamp: bezel ring, dark throat, glowing lens."""
    rows = [(r, -0.05, bezel), (r, 0.0, bezel), (r * 0.94, 0.006, bezel), (r * 0.86, 0.002, bezel), (r * 0.74, -0.022, "Trim"), (r * 0.72, -0.022, m), (r * 0.5, -0.012, m), (0, -0.006, m)]
    return lathe(rows, p, axis, seg, bezel, 40)


def mirror(root, tip, size=(0.20, 0.085, 0.12), m="Paint", stalk="Trim", sweep_=0.05):
    """Door mirror, right side. root on the door, tip = centre of the housing."""
    rx, ry, rz = size
    t = Vector(tip)
    rings = []
    seg = 12
    for k, (dy, sc, dx) in enumerate([(ry * 0.75, 0.42, -0.010), (ry * 0.55, 0.78, -0.005), (0.0, 0.98, 0.0), (-ry * 0.45, 1.0, 0.0)]):
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            c, s = math.cos(a), math.sin(a)
            e = 0.62
            u = math.copysign(abs(c) ** e, c) * rx / 2 * sc
            v = math.copysign(abs(s) ** e, s) * rz / 2 * sc
            v *= 1.0 - 0.18 * (u / rx + 0.5)
            ring.append(t + Vector((u + dx, dy - sweep_ * (u / rx + 0.5) - (0.012 * v / rz), v)))
        rings.append(ring)
    out = loft(rings, m, True, True, 60)
    back = [f for f in out.F.values() if len(f.v) == seg and out.normal(f).y < 0]
    for f in back:
        f.t = "glassface"
        f.m = "Trim"
    carve(out, "glassface", 0.012, None, 0.004, "Trim", "Metal", m)
    r = Vector(root)
    base = t + Vector((-rx * 0.30, -0.005, -rz * 0.42))
    out.add(loft([[r + Vector((-0.02, 0.05, -0.02)), r + Vector((-0.02, -0.05, -0.02)), r + Vector((-0.02, -0.045, 0.025)), r + Vector((-0.02, 0.045, 0.025))],
                  [base + Vector((0, 0.03, -0.012)), base + Vector((0, -0.03, -0.012)), base + Vector((0, -0.025, 0.02)), base + Vector((0, 0.025, 0.02))]], stalk, True, True, 40))
    return out


def wiper(car, x0, x1, s=5.0, lift=0.012, length=0.42):
    """Blade lying on the windscreen base. Runs from (x0) outward to (x1)."""
    pts = []
    for i in range(4):
        x = lerp(x0, x1, i / 3)
        y = car.sp.stations[int(s)] + car.sp.fbow(car.sp.stations[int(s)]) * (1 - (x / car.sp.fx["belt"](car.sp.stations[int(s)])) ** 2)
        h = car.ray.down(abs(x), y - 0.05 - 0.05 * i / 3)
        if h:
            pts.append((x, h.y, h.z + lift))
    return sweep(pts, slab(0.012, 0.014), m="Trim") if len(pts) > 1 else None


def build_scene():
    import bpy
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for blk in (bpy.data.meshes, bpy.data.materials):
        for d in list(blk):
            blk.remove(d)


def split_node(name, mesh, uv, pivot=(0, 0, 0)):
    """Extra node with its own origin (hinged doors)."""
    ob = review.to_object(name, mesh.copy().shift(*[-c for c in pivot]), lambda p, n: uv(p + Vector(pivot), n))
    ob.location = pivot
    return ob


def export(path):
    import bpy
    os.makedirs(os.path.dirname(path), exist_ok=True)
    keep = [o for o in bpy.data.objects if o.name not in ("floor", "cam") and not o.name.startswith(("rv_", "a."))]
    for o in bpy.data.objects:
        o.select_set(o in keep)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_normals=True,
                              export_texcoords=True, export_tangents=False, export_animations=False, export_skins=False, export_morph=False,
                              export_cameras=False, export_lights=False, export_extras=False, export_materials="EXPORT")


# -------------------------------------------------------------------- bumpers, blades, joints
def plan(ray, z, centre, a0, a1, n):
    """Outline of a bumper seen from above at height z: casts inward around centre (0, y).
    Angles in degrees, 90 = straight ahead, 0 = right, -90 = straight back. Returns [(point, outward direction)]."""
    out = []
    for i in range(n + 1):
        a = math.radians(lerp(a0, a1, i / n))
        d = Vector((math.cos(a), math.sin(a), 0))
        if abs(d.x) < 1e-6:
            d.x = 0.0
        c = Vector((0, centre, z))
        off = Vector((1e-4, 0, 0)) if d.x == 0 else Vector()
        p, _ = ray.hit(c + off + d * 4, -d)
        if p:
            if d.x == 0:
                p.x = 0.0
            out.append((p, d))
    return out


def blade(line, z, ext, inner=0.10, thick=0.014, m="Trim", edge=None, tip=None, droop=0.0, bevel=0.003):
    """Splitter or lip: a thin plate following an outline from plan(). ext may be fn(t) for t 0..1 along the line."""
    rings = []
    k = len(line) - 1
    for i, (p, d) in enumerate(line):
        t = i / k
        e = ext(t) if callable(ext) else ext
        a, b = p - d * inner, p + d * e
        zz = z - droop * t
        b2 = b - d * bevel
        rings.append([Vector((a.x, a.y, zz)), Vector((b2.x, b2.y, zz)), Vector((b.x, b.y, zz + bevel)), Vector((b.x, b.y, zz + thick - bevel)), Vector((b2.x, b2.y, zz + thick)), Vector((a.x, a.y, zz + thick))])
    out = loft(rings, m, True, True, 30)
    out.remove(lambda f: all(abs(out.P[i].x) < EPS for i in f.v))
    if edge:
        # The outer edge strip carries the accent colour.
        for f in out.F.values():
            c = out.centre(f)
            if len(f.v) == 4 and abs(out.normal(f).z) < 0.3:
                near = min(line, key=lambda q: (q[0] - c).length)
                if (c - near[0]).dot(near[1]) > 0:
                    f.m = edge
    return out


def fin(poly, x, thick=0.010, m="Trim", bevel=0.002):
    """Vertical plate in the (y, z) plane."""
    return prism(poly, lambda u, v, w: (x + thick / 2 - w, u, v), thick, bevel, m, True, True)


def canard(ray, pts, reach, thick=0.008, m="Trim"):
    """Dive plane: a curved wedge fixed along surface points. pts: 3D points on the panel, reach: per point."""
    out = Mesh()
    a = [Vector(p) for p in pts]
    top_in, top_out = [], []
    for p, r in zip(a, reach):
        q = ray.near(p) or p
        c = Vector((0, p.y - 0.6, p.z))
        d = Vector((q.x, (q.y - c.y) * 0.8, 0)).normalized()
        top_in.append(q - d * 0.02)
        top_out.append(q + d * r + Vector((0, 0, r * 0.10)))
    up = Vector((0, 0, thick / 2))
    rows = [[i + up, o + up, o - up, i - up] for i, o in zip(top_in, top_out)]
    return loft(rows, m, True, True, 30)


def panel_tag(mesh, fn, tag):
    for f in mesh.F.values():
        if fn(mesh.centre(f), mesh.normal(f), f):
            f.t = tag
