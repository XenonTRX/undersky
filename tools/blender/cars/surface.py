"""Car body skin: a cage described by feature lines, subdivided to its smooth limit surface.

A car is drawn as nine lines running nose to tail (sill to roof centre). The cage is solved so the smooth surface
passes through the numbers you type, so they can be read as real dimensions. Nose and tail are closed by fascia
grids whose columns continue the bonnet and boot lines down to the bumper.
"""
import bpy
from mathutils import Vector
from meshkit import Mesh, pchip, lerp

ROWS = ["under", "sill", "low", "mid", "shoulder", "belt", "rail", "top", "centre"]
R = {n: i for i, n in enumerate(ROWS)}
NR = len(ROWS)
TOP0 = R["belt"]


class Spec:
    """stations: y of each section, nose first.
    x, z: {row name: [(y, value), ...]} feature lines ('centre' has no x).
    bow: [(y, metres)] how far the centreline leads the belt line forward at a section (windscreens curve).
    nose, tail: {row: (y of the centreline, y of the corner)} fascia profile for rows under..shoulder;
    crease: [(row, s0, s1, weight)] sharp feature lines between station indices.
    xcrease: [(station, r0, r1, weight)] sharp section lines."""

    def __init__(self, stations, x, z, nose, tail, bow=None, crease=(), xcrease=(), fcrease=(), round_nose=2.2, round_tail=2.4, nose_z=None, tail_z=None):
        self.stations, self.x, self.z, self.nose, self.tail = stations, x, z, nose, tail
        self.bow = bow or [(0, 0)]
        self.crease, self.xcrease, self.fcrease = crease, xcrease, fcrease
        self.round_nose, self.round_tail = round_nose, round_tail
        self.nose_z, self.tail_z = nose_z or {}, tail_z or {}
        self.fx = {r: pchip(x[r]) for r in ROWS if r != "centre"}
        self.fz = {r: pchip(z[r]) for r in ROWS}
        self.fbow = pchip(self.bow)


def _targets(sp):
    n = len(sp.stations)
    fx, fz, bow = sp.fx, sp.fz, sp.fbow
    P, Q, idx = [], [], {}

    def put(key, p, q):
        idx[key] = len(P)
        P.append(Vector(p))
        Q.append(q)
    for i, y in enumerate(sp.stations):
        xb = fx["belt"](y)
        for j, r in enumerate(ROWS):
            x = 0.0 if r == "centre" else fx[r](y)
            yy = y + (bow(y) * (1 - (x / xb) ** 2) if j > TOP0 else 0.0)
            if j < TOP0 and i in (0, n - 1):
                prof = sp.nose if i == 0 else sp.tail
                yy = prof[r][1]
            put((i, j), (x, yy, fz[r](y)), (float(i), float(j)))
    for end, i, prof, pw, zc in (("N", 0, sp.nose, sp.round_nose, sp.nose_z), ("T", n - 1, sp.tail, sp.round_tail, sp.tail_z)):
        s = -1.0 if end == "N" else 1.0
        xb = P[idx[i, TOP0]].x
        for j in range(TOP0):
            c = P[idx[i, j]]
            r = ROWS[j]
            for k in (1, 2, 3):
                fr = P[idx[i, TOP0 + k]].x / xb
                y = lerp(prof[r][0], c.y, fr ** pw)
                z = lerp(zc.get(r, c.z), c.z, fr ** 2)
                put((end, j, k), (c.x * fr, y, z), (i + s * k, float(j)))
    return P, Q, idx


def _faces(sp, idx):
    n = len(sp.stations)
    fs = []
    for i in range(n - 1):
        for j in range(NR - 1):
            fs.append((idx[i, j], idx[i, j + 1], idx[i + 1, j + 1], idx[i + 1, j]))

    def fv(end, i, j, k):
        if k == 0:
            return idx[i, j]
        if j == TOP0:
            return idx[i, TOP0 + k]
        return idx[end, j, k]
    for end, i in (("N", 0), ("T", n - 1)):
        for j in range(TOP0):
            for k in range(3):
                q = (fv(end, i, j, k), fv(end, i, j, k + 1), fv(end, i, j + 1, k + 1), fv(end, i, j + 1, k))
                fs.append(q if end == "N" else q[::-1])
    return fs


def build(sp, level=2, solve=6, smooth_angle=85):
    """Returns the right half (x >= 0) of the smooth skin as a Mesh, tagged 'body', with (station, row) in Q."""
    P, Q, idx = _targets(sp)
    fs = _faces(sp, idx)
    n = len(sp.stations)
    # Mirror so the seam at x = 0 is a true interior line of the smooth surface.
    nv = len(P)
    mir = {}
    vs = [p.copy() for p in P]
    for i, p in enumerate(P):
        if abs(p.x) < 1e-9:
            mir[i] = i
        else:
            mir[i] = len(vs)
            vs.append(Vector((-p.x, p.y, p.z)))
    allf = list(fs) + [tuple(mir[i] for i in reversed(f)) for f in fs]
    cr = {}

    def crease(a, b, w):
        for u, v in ((a, b), (mir[a], mir[b])):
            cr[min(u, v), max(u, v)] = w
    for row, s0, s1, w in sp.crease:
        j = R[row]
        for i in range(s0, s1):
            ww = w(i + 0.5) if callable(w) else w
            crease(idx[i, j], idx[i + 1, j], ww)
    for st, r0, r1, w in sp.xcrease:
        for j in range(R[r0], R[r1]):
            crease(idx[st, j], idx[st, j + 1], w)
    for end, row, w in sp.fcrease:      # across a fascia: ('N' | 'T', row, weight)
        i, j = (0 if end == "N" else n - 1), R[row]
        ks = [idx[i, j]] + [idx[i, TOP0 + k] if j == TOP0 else idx[end, j, k] for k in (1, 2, 3)]
        for a, b in zip(ks, ks[1:]):
            crease(a, b, w)

    me = bpy.data.meshes.new("cage")
    me.from_pydata([tuple(v) for v in vs], [], allf)
    uv = me.uv_layers.new(name="sr")
    back = {m: k for k, m in mir.items()}
    li = 0
    for f in allf:
        for v in f:
            uv.data[li].uv = Q[v if v < nv else back[v]]
            li += 1
    if cr:
        at = me.attributes.new("crease_edge", "FLOAT", "EDGE")
        for e in me.edges:
            a, b = e.vertices
            w = cr.get((min(a, b), max(a, b)))
            if w:
                at.data[e.index].value = w
    ob = bpy.data.objects.new("cage", me)
    bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("s", "SUBSURF")
    md.use_limit_surface = True
    md.quality = 4
    md.uv_smooth = "NONE"
    md.levels = md.render_levels = 1

    def evaluated():
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        return ob.evaluated_get(dg)
    ctrl = [v.copy() for v in vs]
    for _ in range(solve):
        ev = evaluated()
        em = ev.to_mesh()
        for i in range(len(vs)):
            ctrl[i] += (vs[i] - em.vertices[i].co) * 0.85
        ev.to_mesh_clear()
        for i, c in enumerate(ctrl):
            me.vertices[i].co = c
        me.update()
    md.levels = md.render_levels = level
    ev = evaluated()
    em = ev.to_mesh()
    out = Mesh()
    remap = {}
    luv = em.uv_layers[0].data
    qv = {}
    for p in em.polygons:
        for l in p.loop_indices:
            # The fascia top edge has two addresses; keep the bonnet/boot one. Fascias are cut in metres instead.
            v, q = em.loops[l].vertex_index, luv[l].uv.copy()
            if v not in qv or q.y > qv[v].y:
                qv[v] = q
    for p in em.polygons:
        cs = [em.vertices[i].co for i in p.vertices]
        if sum(c.x for c in cs) / len(cs) <= 1e-6:
            continue
        ids = []
        for i in p.vertices:
            if i not in remap:
                c = em.vertices[i].co.copy()
                if abs(c.x) < 2e-5:
                    c.x = 0.0
                remap[i] = out.vert(c, tuple(qv[i]))
            ids.append(remap[i])
        out.face(ids, None, "body", "Paint")
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    out.shade(smooth_angle)
    return out

