"""Signed-distance modelling in numpy: faces are smooth unions of simple shapes, so an expression is just
different numbers. Points are float32 arrays shaped (3, N); a field maps them to N distances (negative inside).
Head space: face toward -Y, up +Z, the character's left ear at +X. A head is about 2 units wide."""
import numpy as np

F = np.float32


def rotm(yaw=0.0, pitch=0.0, roll=0.0):
    """Degrees. yaw turns the nose toward +X, pitch tips it down, roll leans the crown toward +X."""
    y, p, r = np.radians([yaw, pitch, roll])
    cz, sz, cx, sx, cy, sy = np.cos(y), np.sin(y), np.cos(p), np.sin(p), np.cos(r), np.sin(r)
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    return (rz @ rx @ ry).astype(F)


def local(P, c, R=None):
    q = P - np.asarray(c, F).reshape(3, 1)
    return q if R is None else np.asarray(R, F).T @ q


def mx(P):
    """Mirror: model the +X side once."""
    return np.stack([np.abs(P[0]), P[1], P[2]])


def norm(q): return np.sqrt((q * q).sum(0) + 1e-12)
def clamp(x, a=0.0, b=1.0): return np.minimum(np.maximum(x, a), b)
def step(a, b, x):
    t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t


# ---------------------------------------------------------------- shapes
def sph(P, c, r): return norm(local(P, c)) - r


def ell(P, c, r, R=None):
    q = local(P, c, R); r = np.asarray(r, F).reshape(3, 1)
    k0 = norm(q / r); k1 = norm(q / (r * r))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def cone(P, a, b, ra, rb):
    """Capsule whose radius runs from ra to rb."""
    a = np.asarray(a, F).reshape(3, 1); ab = np.asarray(b, F).reshape(3, 1) - a
    q = P - a
    t = clamp((q * ab).sum(0) / float((ab * ab).sum()))
    return norm(q - ab * t) - (ra + (rb - ra) * t)


def chain(P, pts, radii):
    d = cone(P, pts[0], pts[1], radii[0], radii[1])
    for i in range(1, len(pts) - 1):
        d = np.minimum(d, cone(P, pts[i], pts[i + 1], radii[i], radii[i + 1]))
    return d


def curve(p0, p1, p2, n=6):
    """Points on a quadratic bezier, for chain()."""
    p0, p1, p2 = (np.asarray(p, F) for p in (p0, p1, p2))
    return [((1 - t) ** 2) * p0 + 2 * t * (1 - t) * p1 + t * t * p2 for t in np.linspace(0, 1, n)]


def spike(P, p0, p1, p2, r, tip=0.012, n=5, flat=None):
    """A curved tuft of fur or a lock of hair: fat near the root, pointed at the tip."""
    t = np.linspace(0, 1, n)
    return chain(P, curve(p0, p1, p2, n), list(tip + (r - tip) * (1 - t ** 1.6)))


def box(P, c, h, R=None, r=0.0):
    q = np.abs(local(P, c, R)) - (np.asarray(h, F).reshape(3, 1) - r)
    return norm(np.maximum(q, 0)) + np.minimum(q.max(0), 0) - r


def cyl(P, c, r, hh, R=None, rd=0.0):
    """Disc or cylinder along local Z."""
    q = local(P, c, R)
    a = np.sqrt(q[0] ** 2 + q[1] ** 2) - (r - rd); b = np.abs(q[2]) - (hh - rd)
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - rd


def torus(P, c, R1, r, R=None, sx=1.0, sy=1.0):
    q = local(P, c, R)
    a = np.sqrt((q[0] / sx) ** 2 + (q[1] / sy) ** 2) - R1
    return np.sqrt(a * a + q[2] ** 2) - r


def plane(P, c, n):
    n = np.asarray(n, F); n = n / np.linalg.norm(n)
    return (local(P, c) * n.reshape(3, 1)).sum(0)


# ---------------------------------------------------------------- combining
def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25
def smax(a, b, k): return -smin(-a, -b, k)
def union(k, *ds):
    d = ds[0]
    for e in ds[1:]: d = smin(d, e, k) if k > 0 else np.minimum(d, e)
    return d


# ---------------------------------------------------------------- cheap value noise, seeded
def _hash(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 974711) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF).astype(F) / 65535.0
def noise(Q, seed=0):
    i = np.floor(Q).astype(np.int64); f = (Q - i).astype(F); f = f * f * (3 - 2 * f)
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
                out = out + w * _hash(i[0] + a, i[1] + b, i[2] + c, seed)
    return out


# ---------------------------------------------------------------- meshing
def grad(f, P, e):
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    g = 0
    for v in k: g = g + v.reshape(3, 1) * f(P + v.reshape(3, 1) * e)
    return g / (4 * e)


def mesh(f, lo, hi, h, refine=1):
    """Surface nets on a sparse grid, then split quads and slide the vertices onto the exact surface.
    Returns (verts (3,N), quads (M,4), normals (3,N))."""
    lo = np.asarray(lo, F); hi = np.asarray(hi, F)
    B = 4
    nb = np.ceil((hi - lo) / (h * B)).astype(int) + 1
    ax = [lo[i] + (np.arange(nb[i]) * B + (B - 1) / 2) * h for i in range(3)]
    C = np.stack(np.meshgrid(*ax, indexing="ij")).reshape(3, -1).astype(F)
    dc = f(C).reshape(nb)
    D = np.repeat(np.repeat(np.repeat(dc, B, 0), B, 1), B, 2).astype(F)
    sel = np.argwhere(np.abs(dc) < h * B * 1.75)
    o = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij")).reshape(3, -1)
    I = (sel.T[:, :, None] * B + o[:, None, :]).reshape(3, -1)
    D[I[0], I[1], I[2]] = f(lo.reshape(3, 1) + I.astype(F) * h)
    S = D < 0
    # one vertex per cell that the surface crosses, at the mean of its edge crossings
    c = [S[i:S.shape[0] - 1 + i, j:S.shape[1] - 1 + j, k:S.shape[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cnt = sum(x.astype(np.int8) for x in c)
    cell = np.argwhere((cnt > 0) & (cnt < 8))
    idx = np.full(cnt.shape, -1, np.int32); idx[cell[:, 0], cell[:, 1], cell[:, 2]] = np.arange(len(cell))
    acc = np.zeros((len(cell), 3), F); w = np.zeros(len(cell), F)
    for axis in range(3):
        for u in (0, 1):
            for v in (0, 1):
                off = [0, 0, 0]; o2 = [a for a in range(3) if a != axis]; off[o2[0]] = u; off[o2[1]] = v
                p = cell + off; q = p.copy(); q[:, axis] += 1
                a = D[p[:, 0], p[:, 1], p[:, 2]]; b = D[q[:, 0], q[:, 1], q[:, 2]]
                m = (a < 0) != (b < 0); t = np.where(m, a / np.where(m, a - b, 1), 0)
                pos = np.array(off, F) + t[:, None] * np.eye(3, dtype=F)[axis]
                acc += pos * m[:, None]; w += m
    V = (lo + (cell + acc / w[:, None]) * h).T.astype(F)
    quads = []
    for axis in range(3):
        u, v = [(1, 2), (2, 0), (0, 1)][axis]
        s = np.moveaxis(S, axis, 0); e = np.argwhere(np.moveaxis(s[1:] != s[:-1], 0, axis))
        e = e[(e[:, u] > 0) & (e[:, v] > 0) & (e[:, u] < S.shape[u] - 1) & (e[:, v] < S.shape[v] - 1)]
        du = np.eye(3, dtype=int)[u]; dv = np.eye(3, dtype=int)[v]
        g = lambda p: idx[p[:, 0], p[:, 1], p[:, 2]]
        q = np.stack([g(e - du - dv), g(e - dv), g(e), g(e - du)], 1)
        flip = ~S[e[:, 0], e[:, 1], e[:, 2]]
        q[flip] = q[flip][:, ::-1]
        quads.append(q)
    Q = np.concatenate(quads); Q = Q[(Q >= 0).all(1)]
    def slide(V):
        g = grad(f, V, h * 0.25); m = np.maximum((g * g).sum(0), 0.2)
        return V - clamp(f(V), -h, h) * g / m, g / norm(g)
    V, N = slide(V)
    for _ in range(refine):
        V, Q = split(V, Q); V, N = slide(V)
    return V, Q, N


def split(V, Q):
    n = V.shape[1]
    e = np.stack([Q, np.roll(Q, -1, 1)], 2).reshape(-1, 2); e.sort(1)
    key = e[:, 0].astype(np.int64) * n + e[:, 1]
    uq, inv = np.unique(key, return_inverse=True)
    a, b = uq // n, uq % n
    M = (V[:, a] + V[:, b]) / 2; C = V[:, Q].mean(2)
    ei = n + inv.reshape(-1, 4); ci = n + len(uq) + np.arange(len(Q))
    out = [np.stack([Q[:, k], ei[:, k], ci, ei[:, k - 1]], 1) for k in range(4)]
    return np.concatenate([V, M, C], 1), np.concatenate(out)
