"""Eyes, brows and mouths shared by every species. All of them are carved into or blended onto the skin field,
so lids wrap the eyeball and lips part properly instead of being decals."""
import numpy as np
from sdf import *
from studio import Paint, lin, add, sculpt, matte


class Eye:
    """side +1 is the character's left (viewer's right). Lid numbers are in eyeball radii."""
    def __init__(s, side, c, r, yaw=14, pitch=0, w=1.0, up=0.72, low=0.52, slant=0.12, thick=0.1, liner="140c14", line=0.05, bow=2.2):
        s.side = side; s.c = np.array([c[0] * side, c[1], c[2]], F); s.r = r
        s.R = rotm(yaw * side, pitch, 0); s.w = w; s.up = up; s.low = low; s.slant = slant; s.thick = thick; s.liner = liner; s.line = line; s.bow = bow
        s.cut = 9.0; s.cut_k = 0.0; s.cheek = -9.0; s.shut = False

    def uvw(s, P):
        q = local(P, s.c, s.R) / s.r
        return q[0] * s.side, q[2], -q[1]

    def lids(s, u):
        arc = 1 - np.abs(u / s.w) ** s.bow
        U = s.slant * u + s.up * arc; L = s.slant * u - s.low * arc
        U = np.minimum(U, s.cut + s.cut_k * u)
        L = np.maximum(L, s.cheek - 0.35 * u * u + s.slant * u)
        if s.shut: U = L - 0.02
        return U, L

    def gap(s, P):
        """Negative inside the opening between the lids."""
        u, v, w = s.uvw(P); U, L = s.lids(u)
        return np.maximum(v - U, L - v) * s.r * 0.75, u, v, w

    def carve(s, P, d, k=0.05):
        near = norm(local(P, s.c)) < s.r * 2.6
        if not near.any(): return d
        Q = P[:, near]; e = d[near]
        e = smin(e, sph(Q, s.c, s.r * (1 + s.thick)), k)
        g, u, v, w = s.gap(Q)
        e = smax(e, -np.maximum(g, (0.05 - w) * s.r), 0.02)
        d = d.copy(); d[near] = e
        return d

    def paint(s, p, shade=None):
        g, u, v, w = s.gap(p.P); U, L = s.lids(u)
        near = (w > 0) & (norm(local(p.P, s.c)) < s.r * 1.5) & (np.abs(u) < s.w * 1.25)
        if shade is not None:       # soft eyeshadow so the eye sits in the face
            p.mix(near * step(0.55 * s.r, 0.0, np.maximum(g, 0)) * 0.8, shade)
        if s.shut:
            m = step(s.line * 1.5, s.line * 0.8, np.abs(v - L) * s.r) * (np.abs(u) < s.w * 1.02)
        else:
            edge = np.where(v > (U + L) / 2, s.line, s.line * 0.55)
            m = step(edge * 1.15, edge * 0.75, np.maximum(g, 0))
        p.mix(near * m, s.liner, rough=0.45, fur=0.0)

    def ball(s, look, iris="5fd0ff", iris2=None, white="f3f1ff", size=0.66, pupil=0.36, slit=1.0, ring="100a18", glow=0.35, n=150, up=(0, 0, 1)):
        """An eyeball looking at head-space point `look`. slit < 1 narrows the pupil to a vertical slot."""
        z = np.asarray(look, F) - s.c; z = z / np.linalg.norm(z)
        ax = s.R @ np.array([0, -1, 0], F)      # keep the iris inside the lids even at a hard side glance
        lim = np.cos(np.radians(26)); dot = float(z @ ax)
        if dot < lim:
            t = z - ax * dot; t /= np.linalg.norm(t); z = ax * lim + t * np.sqrt(1 - lim * lim)
        x = np.cross(np.asarray(up, F), z); x /= np.linalg.norm(x); x = -x if x[0] < 0 else x
        y = np.cross(z, x); y = -y if y[2] < 0 else y
        th = np.linspace(0, 1, n) ** 1.15 * np.pi; ph = np.linspace(0, 2 * np.pi, n, endpoint=False)
        T, H = np.meshgrid(th, ph, indexing="ij")
        a = (np.sin(T) * np.cos(H)).ravel().astype(F); b = (np.sin(T) * np.sin(H)).ravel().astype(F); c = np.cos(T).ravel().astype(F)
        N = x.reshape(3, 1) * a + y.reshape(3, 1) * b + z.reshape(3, 1) * c
        V = s.c.reshape(3, 1) + N * s.r
        i = np.arange((n - 1) * n).reshape(n - 1, n); j = np.roll(i, -1, 1)
        Q = np.stack([i, i + n, j + n, j], 2).reshape(-1, 4)
        p = Paint(V, N, white, 0.12)
        ang = T.ravel().astype(F); d2 = np.sqrt((a / slit) ** 2 + b ** 2)
        p.mix(step(size * 1.09, size * 1.0, ang), ring, rough=0.08)
        t = clamp((b / np.sin(size) + 1) / 2)       # iris is lit from below: dark under the lid, bright at the bottom
        c1, c2 = lin(iris).reshape(3, 1), lin(iris2 or iris).reshape(3, 1) * (1.0 if iris2 else 1.7)
        ic = c2 * (1 - t) + c1 * t * 0.55 + c1 * (1 - t) * 0.25
        ic = ic * (0.86 + 0.28 * noise(np.stack([np.arctan2(b, a) * 9, ang * 3, ang * 0]), 3))
        m = step(size * 0.93, size * 0.85, ang); p.col = p.col * (1 - m) + clamp(ic, 0, 1.4) * m
        p.v["emit"] = np.maximum(p.v["emit"], m * glow)
        m = step(pupil * 1.06, pupil * 0.96, np.where(c > 0, d2, 9)); p.mix(m, "050308", emit=0.0)
        # painted catch-lights: always up and to the viewer's left, so every eye has life at 160 px
        for (hx, hy, hr) in ((-0.30, 0.34, 0.21), (0.27, -0.26, 0.10)):
            hx *= size / 0.66; hy *= size / 0.66; hr *= size / 0.66
            p.mix(step(hr * 1.12, hr * 0.9, np.where(c > 0, np.sqrt((a - hx) ** 2 + (b - hy) ** 2), 9)), "ffffff", emit=1.1 if hr > 0.12 else 0.6)
        add("Eye", V, Q, p)


def mood_eyes(eyes, m):
    """Lids from a mood dict: lid lowers the top, cheek raises the bottom, cut_k slopes the brow line."""
    for e in eyes:
        e.up *= m.get("up", 1.0)
        if "cut" in m: e.cut, e.cut_k = m["cut"], m.get("cut_k", 0.0)
        if "cheek" in m: e.cheek = m["cheek"]
        e.shut = m.get("shut", False)


class Mouth:
    """A mouth is a sheet Z(x, y). Closed, it is a painted groove; open, everything between the upper sheet and
    the dropped lower sheet is carved out."""
    def __init__(s, line, inside, open=0.0, drop=None, depth=0.012, width=0.022, ink="1a0a12", flesh="5a1626"):
        s.line = line; s.inside = inside; s.open = open; s.drop = drop or (lambda P: open)
        s.depth = depth; s.width = width; s.ink = ink; s.flesh = flesh

    def cut(s, P):
        Z = s.line(P); return np.maximum(np.maximum(P[2] - Z, Z - s.drop(P) - P[2]) * 0.8, s.inside(P))

    def carve(s, P, d):
        if s.open > 0.001: return smax(d, -s.cut(P), 0.025)
        near = np.abs(d) < 0.2
        Q = P[:, near]; m = np.exp(-((Q[2] - s.line(Q)) / s.width) ** 2) * step(0.03, -0.03, s.inside(Q))
        d = d.copy(); d[near] += m * s.depth
        return d

    def paint(s, p, solid):
        """solid(P) is the face before the mouth was cut: anything well inside it is flesh."""
        ins = step(0.03, -0.02, s.inside(p.P))
        if s.open > 0.001:
            deep = step(-0.012, -0.05, solid(p.P))
            c = s.cut(p.P)
            p.mix(step(0.022, 0.008, np.abs(c)) * step(-0.05, 0.0, solid(p.P)), s.ink, rough=0.4, fur=0.0)
            p.mix(deep * step(0.06, 0.03, c), s.flesh, rough=0.35, fur=0.0)
        else:
            p.mix(step(s.width * 0.95, s.width * 0.5, np.abs(p.P[2] - s.line(p.P))) * ins, s.ink, rough=0.5, fur=0.0)


def ground(f, x, z, y0=-2.6, n=40):
    """Where a ray from in front of the face meets the skin at (x, z)."""
    y = y0
    for _ in range(n): y += float(f(np.array([[x], [y], [z]], F))[0]) * 0.8
    return y


def on_face(f, pts, lift=0.0):
    return [np.array([x, ground(f, x, z) - lift, z], F) for x, z in pts]


# ---------------------------------------------------------------- species kit
def brows(base, spec, radii, m, sink=0.02, amount=1.0):
    """spec: (x, z) of the inner end, middle and outer end of the character's left brow. Moves with the mood."""
    lift, slope, pinch = (v * amount for v in m["brow"]); out = []
    for s in (1, -1):
        (x0, z0), (x1, z1), (x2, z2) = spec
        a, b, c = on_face(base, [((x0 - pinch) * s, z0 + lift - slope), (x1 * s, z1 + lift), (x2 * s, z2 + lift + slope * 0.4)], -sink)
        out.append(curve(a, 2 * b - (a + c) / 2, c, len(radii)))
    return lambda P: np.minimum(chain(P, out[0], radii), chain(P, out[1], radii))


def assemble(base, eyes, mouth, brow=None, kb=0.05, kl=0.05):
    """Returns (solid, skin): the face before and after the eyes and mouth are cut."""
    solid = base if brow is None else (lambda P: smin(base(P), brow(P), kb))
    def skin(P):
        d = solid(P)
        for e in eyes: d = e.carve(P, d, kl)
        return mouth.carve(P, d) if mouth else d
    return solid, skin


def cat_mouth(z0, corner, w, back, drop, dip=0.05, tilt=0.0, **kw):
    """The short-muzzled mouth: a dip under each whisker pad, corners that go up or down with the mood. Opening it
    flattens the curve, otherwise the gap pinches into a slot at the corners."""
    o = 1.0 if drop <= 0.001 else 0.45
    def line(P):
        a = np.abs(P[0]); return z0 - o * dip * np.sin(np.pi * clamp(a / (w * 0.82))) + o * corner * clamp(a / w) ** 2 + tilt * P[0]
    ww = w * (1.0 if o == 1.0 else 0.86)
    return Mouth(line, lambda P: np.maximum(np.abs(P[0]) - ww, P[1] - back), drop, lambda P: drop * np.sqrt(clamp(1 - (P[0] / (ww * 1.04)) ** 2)), **kw)


def on_top(f, x, y, z0=0.0, n=40):
    """Height of a surface at (x, y), found from above."""
    z = z0
    for _ in range(n): z -= float(f(np.array([[x], [y], [z]], F))[0]) * 0.8
    return z


def wrap(base, P, c, pitch, off, half, front=9.0, th=0.018, k=0.015):
    """A band that follows the skull: headbands, straps, visors. half may be a function of |x|."""
    q = local(P, c, rotm(0, pitch, 0)); h = half(np.abs(q[0])) if callable(half) else half
    return smax(smax(np.abs(base(P) - off) - th, np.abs(q[2]) - h, k), q[1] - front, k), q


def hinge(P, c, deg):
    """Points as seen by a jaw that has swung open deg around c: evaluate jaw shapes at these."""
    if deg == 0: return P
    R = rotm(0, deg, 0); c = np.asarray(c, F).reshape(3, 1)
    return R.T @ (P - c) + c


def long_mouth(c, tip, deg, corner=0.0, sag=0.0, half=9.0, **kw):
    """Mouth line of a long muzzle, from the corner c=(y, z) to the front tip=(y, z)."""
    (yc, zc), (yt, zt) = c, tip
    def line(P):
        u = clamp((P[1] - yt) / (yc - yt)); return zt + (zc - zt) * u + corner * u ** 3 - sag * np.sin(np.pi * u)
    t = np.tan(np.radians(deg))
    return Mouth(line, lambda P: np.maximum(P[1] - yc, np.abs(P[0]) - half), t, lambda P: t * np.maximum(yc - P[1], 0) + 0.004, **kw)


class Ear:
    """A cupped plate. outline 'point' or 'round'; c is the root, R its frame (Z along the ear, -Y the open side)."""
    def __init__(s, c, R, H, W, outline="point", cup=0.55, th=0.07, curl=0.1, power=0.8, k=0.05):
        s.c, s.R, s.H, s.W, s.outline, s.cup, s.th, s.curl, s.power, s.k = np.asarray(c, F), R, H, W, outline, cup, th, curl, power, k

    def parts(s, P):
        q = local(P, s.c, s.R); z = clamp(q[2] / s.H)
        if s.outline == "point": side = (np.abs(q[0]) - s.W * (1 - z) ** s.power) * 0.88
        else: side = (np.sqrt((q[0] / s.W) ** 2 + ((q[2] - s.H * 0.45) / (s.H * 0.55)) ** 2) - 1) * min(s.W, s.H * 0.55)
        y = q[1] + s.cup * q[0] ** 2 / s.W + s.curl * z * z * s.H
        return q, z, side, y

    def field(s, P, extra=None):
        q, z, side, y = s.parts(P)
        d = smax(smax(side, np.abs(y) - s.th * (1 - 0.55 * z), s.k), -q[2] - 0.25, 0.05)
        return d if extra is None else extra(q, d)

    def box(s, pad=0.35):
        tip = s.c + s.R @ np.array([0, 0, s.H], F); mid = (s.c + tip) / 2; r = s.H / 2 + s.W * 0.7 + pad
        return mid - r, mid + r


def fluff(q, spots, r=0.05, k=0.03):
    """Tufts in ear space: each spot is (x0, z0, x1, z1)."""
    return union(k, *[spike(q, (a, -0.02, b), ((a + c) / 2, -0.15, (b + d) / 2), (c, -0.09, d), r) for a, b, c, d in spots])


def slab(P, pts):
    """Distance to a polyline painted straight through the head from the front: for stripes. pts are (x, z, radius)."""
    Q = np.stack([P[0], P[0] * 0, P[2]])
    return chain(Q, [np.array([x, 0, z], F) for x, z, r in pts], [r for _, _, r in pts])


def fang(x, y, z, l=0.16, r=0.035, side=None, c="fff6e6", h=0.012):
    f = (lambda P: spike(mx(P) if side is None else P, (x, y, z), (x * 1.03, y - 0.02, z - l * 0.5), (x, y + 0.02, z - l), r, 0.006))
    a = abs(x) + 0.15
    sculpt("Fang", f, (-a, y - 0.2, z - l - 0.1), (a, y + 0.2, z + 0.1), matte(c, 0.2), h)
