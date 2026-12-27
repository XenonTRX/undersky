"""Triangle diet for finished panels: removes vertices the eye cannot miss.

Cutting outlines into a dense skin leaves many triangles on nearly flat metal. A vertex is folded into a neighbour
only if every removed point stays within tol of the new surface and the interpolated normal there turns less than
turn degrees, so reflections keep their shape. Borders between materials, seams and hard edges only slide along themselves.
"""
import heapq
import math
from mathutils import Vector
from meshkit import Mesh, EPS


def slim(mesh, tol=0.0006, turn=5.0, min_faces=120):
    if len(mesh.F) < min_faces:
        return mesh
    from review import triangulate
    P = mesh.P
    # Weld corners that share position, so rims and panels are treated as one sheet.
    T, N, M, tags = [], [], [], []
    for f in mesh.F.values():
        ps = [P[i] for i in f.v]
        for t in triangulate(ps):
            a, b, c = (ps[i] for i in t)
            if (b - a).cross(c - a).length < 1e-10:
                continue
            T.append([f.v[i] for i in t])
            N.append([f.n[i] for i in t])
            M.append(f.m)
            tags.append(f.t)
    vf = {}
    for ti, t in enumerate(T):
        for v in t:
            vf.setdefault(v, set()).add(ti)
    dead = set()
    gone = [[] for _ in T]        # removed points (position, normal) each triangle answers for
    # Lips and returns are millimetres wide and swing through 90 degrees, so only their outline matters.
    loose = [math.cos(math.radians(32 if t in ("edge", "wall", "rim", "seal", "line") or t.endswith("_e") else turn)) for t in tags]
    cos1 = math.cos(math.radians(1.5))

    def corner(ti, v):
        return N[ti][T[ti].index(v)]

    def classify(v):
        """None: locked. Else the set of neighbours v may fold into."""
        fs = vf[v]
        edges = {}
        for ti in fs:
            for u in T[ti]:
                if u != v:
                    edges.setdefault(u, []).append(ti)
        feat = []
        for u, ts in edges.items():
            if len(ts) != 2:
                feat.append(u)
                continue
            a, b = ts
            if M[a] != M[b] or tags[a] != tags[b] or corner(a, v).dot(corner(b, v)) < cos1 or corner(a, u).dot(corner(b, u)) < cos1:
                feat.append(u)
        if not feat:
            return list(edges), None
        if len(feat) == 2:
            a, b = P[feat[0]] - P[v], P[feat[1]] - P[v]
            if a.length < 1e-9 or b.length < 1e-9 or a.normalized().dot(b.normalized()) < -0.94:
                return feat, feat
        return [], feat

    def attempt(v, u, feat):
        """Cost of folding v into u, or None."""
        ring = [t for t in vf[v] if u not in T[t]]
        die = [t for t in vf[v] if u in T[t]]
        around = lambda w: {x for t in vf[w] for x in T[t]}
        if len(around(v) & around(u)) - 2 != len(die):
            return None         # would pinch the sheet into a fold
        new = []
        pts = [(P[v], None, tg) for tg in {tags[t] for t in vf[v]}]
        for t in vf[v]:
            pts += gone[t]
        for t in ring:
            tri = [u if x == v else x for x in T[t]]
            a, b, c = (P[x] for x in tri)
            g = (b - a).cross(c - a)
            ar = g.length
            if ar < 1e-9:
                return None
            g /= ar
            old = T[t]
            o = (P[old[1]] - P[old[0]]).cross(P[old[2]] - P[old[0]])
            if o.length > 1e-10 and g.dot(o.normalized()) < 0.8:
                return None
            e = max((b - a).length, (c - b).length, (a - c).length)
            if ar / e < 0.0012 and ar / e < 0.5 * o.length / e:
                return None
            # The normal u uses on this side: take it from a dying triangle of the same material and smoothness.
            nu = None
            for d in die:
                if M[d] == M[t] and corner(d, v).dot(corner(t, v)) > cos1:
                    nu = corner(d, u)
                    break
            if nu is None:
                return None
            ns = [nu if x == v else N[t][k] for k, x in enumerate(old)]
            if min(n.dot(g) for n in ns) < 0.5 and min(n.dot(o.normalized()) for n in N[t]) >= 0.5:
                return None
            new.append((t, tri, ns, g))
        if not new:
            return None
        worst = 0.0
        own = {}
        for p, n, tg in pts:
            best = None
            same = [x for x in new if tags[x[0]] == tg]
            for t, tri, ns, g in same or new:
                a, b, c = (P[x] for x in tri)
                w = _bary(p, a, b, c, g)
                q = a * w[0] + b * w[1] + c * w[2]
                d = (q - p).length
                if best is None or d < best[0]:
                    nn = (ns[0] * w[0] + ns[1] * w[1] + ns[2] * w[2])
                    best = (d, t, nn)
            if best[0] > tol:
                return None
            if n is None:
                # The folded vertex may have several normals (a hard edge); check the side it lands on.
                src = corner(best[1], v)
            else:
                src = n
            nn = best[2].normalized() if best[2].length > 1e-9 else src
            lim = loose[best[1]]
            if nn.dot(src) < lim:
                return None
            worst = max(worst, best[0] / tol + (1 - nn.dot(src)) / (1 - lim))
            own.setdefault(best[1], []).append((p, src, tg))
        return worst + (P[v] - P[u]).length * 2.0, new, die, own

    def best(v):
        cand, feat = classify(v)
        if abs(P[v].x) < EPS:
            cand = [u for u in cand if abs(P[u].x) < EPS]
            if feat is not None and any(abs(P[u].x) > EPS for u in feat):
                return None
        out = None
        for u in cand:
            r = attempt(v, u, feat)
            if r and (out is None or r[0] < out[0]):
                out = (r[0], u, r)
        return out
    heap = []
    stamp = {}
    for v in list(vf):
        b = best(v)
        stamp[v] = 0
        if b:
            heapq.heappush(heap, (b[0], v, 0))
    while heap:
        c, v, s = heapq.heappop(heap)
        if v not in vf or stamp[v] != s:
            continue
        b = best(v)
        if not b:
            continue
        if b[0] > c + 1e-6:
            stamp[v] += 1
            heapq.heappush(heap, (b[0], v, stamp[v]))
            continue
        _, u, (_, new, die, own) = b
        touched = set()
        for t in die:
            dead.add(t)
            for x in T[t]:
                vf[x].discard(t)
                touched.add(x)
        for t, tri, ns, _ in new:
            T[t], N[t] = tri, ns
            gone[t] = own.get(t, [])
            vf[u].add(t)
            touched.update(tri)
        del vf[v]
        touched.discard(v)
        for x in touched:
            if x in vf:
                if not vf[x]:
                    del vf[x]
                    continue
                stamp[x] += 1
                bb = best(x)
                if bb:
                    heapq.heappush(heap, (bb[0], x, stamp[x]))
    out = Mesh()
    remap = {}
    for ti, t in enumerate(T):
        if ti in dead:
            continue
        ids = []
        for v in t:
            if v not in remap:
                remap[v] = out.vert(P[v], mesh.Q[v])
            ids.append(remap[v])
        out.face(ids, N[ti], tags[ti], M[ti])
    return out


def _bary(p, a, b, c, n):
    """Barycentric coordinates of the closest point on triangle abc."""
    ab, ac, ap = b - a, c - a, p - a
    d1, d2 = ab.dot(ap), ac.dot(ap)
    if d1 <= 0 and d2 <= 0:
        return (1, 0, 0)
    bp = p - b
    d3, d4 = ab.dot(bp), ac.dot(bp)
    if d3 >= 0 and d4 <= d3:
        return (0, 1, 0)
    vc = d1 * d4 - d3 * d2
    if vc <= 0 and d1 >= 0 and d3 <= 0:
        v = d1 / (d1 - d3) if d1 != d3 else 0
        return (1 - v, v, 0)
    cp = p - c
    d5, d6 = ab.dot(cp), ac.dot(cp)
    if d6 >= 0 and d5 <= d6:
        return (0, 0, 1)
    vb = d5 * d2 - d1 * d6
    if vb <= 0 and d2 >= 0 and d6 <= 0:
        w = d2 / (d2 - d6) if d2 != d6 else 0
        return (1 - w, 0, w)
    va = d3 * d6 - d5 * d4
    if va <= 0 and (d4 - d3) >= 0 and (d5 - d6) >= 0:
        den = (d4 - d3) + (d5 - d6)
        w = (d4 - d3) / den if den else 0
        return (0, 1 - w, w)
    den = va + vb + vc
    if abs(den) < 1e-18:
        return (1, 0, 0)
    return (va / den, vb / den, vc / den)
