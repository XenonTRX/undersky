"""Rook Calloway, crocodile, pirate lord. All teeth and tailoring. One gold tooth, one bad scar, eyes that never quite smile."""
from wardrobe import *

RIM, RIM2 = "7bd650", "ffb24a"
BOOTH = dict(zoom=1.20, look=(0.44, 0, -0.26))
MOODS = {"neutral": dict(yaw=40, pitch=2, roll=-2, corner=0.12, eye=dict(cut=0.30, cut_k=0.14)), "happy": dict(yaw=38, pitch=-3, roll=5, corner=0.17, eye=dict(cut=0.40, cut_k=0.05, cheek=-0.25)),
         "angry": dict(yaw=36, pitch=8, roll=-3, corner=0.02, eye=dict(cut=0.14, cut_k=0.40)), "worried": dict(yaw=43, roll=-6, corner=0.0)}
HIDE, BELLY = "4f7d3a", "d8cf95"


def scutes(P, f=6.0, seed=3):
    """Distance to the nearest scale border: pebbled hide."""
    Q = P * f; i = np.floor(Q); a = np.full(P.shape[1], 9.0, F); b = a.copy()
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([[dx], [dy], [dz]], F); n = c.astype(np.int64)
                o = np.stack([_h(n, seed + k) for k in range(3)]) * 0.7 + 0.15
                r = norm(c + o - Q); m = r < a; b = np.where(m, a, np.minimum(b, r)); a = np.where(m, r, a)
    return b - a
def _h(n, s):
    import sdf; return sdf._hash(n[0], n[1], n[2], s)


def body():
    sculpt("Neck", lambda P: smin(neck(P, 0.62), torso(P, 1.25, 1.1), 0.1) + 0.02 * step(0.12, 0.0, scutes(P, 5)), LO, HI, lambda P, N: Paint(P, N, BELLY, 0.45), 0.02, head=False)
    T = lambda P: torso(P, 1.35, 1.18, 0.34)
    vx = lambda z: 0.16 + 0.44 * clamp((z + 2.6) / 1.1, 0, 1.5)
    tall = lambda a: 0.05 + 0.86 * step(0.62, 1.05, a) - 0.10 * step(1.2, 3, a)
    def coat(P):
        x = np.abs(P[0]); t = T(P); d = open_front(P, t - 0.10, vx); e = x - vx(P[2])
        lap = np.maximum(np.maximum(t - 0.17, 0.10 - t), np.maximum(np.maximum(-e - 0.03, e - 0.34 - 0.3 * clamp(P[2] + 2.3, 0, 0.7)), P[2] + 1.55))
        c, *_ = collar(P, -1.46, 0.86, 0.34, tall, 0.06)
        return union(0.035, d, smax(lap, P[1] - 0.2, 0.03), c)
    def paint(P, N):
        x = np.abs(P[0]); t = T(P); e = x - vx(P[2]); p = Paint(P, N, "6a1626", 0.5)
        p.mix(step(0.13, 0.15, t) * (P[1] < 0.3), "2a1420", rough=0.6)
        c, side, z, a = collar(P, -1.46, 0.86, 0.34, tall, 0.06); inc = step(0.07, 0.03, c) * (z > 0.0)
        p.mix(inc * step(0, -0.03, side), "2a1420")
        p.mix(inc * step(0.040, 0.025, np.abs(z - tall(a) + 0.07)), "f0b845", rough=0.25, metal=1.0)
        p.mix(step(0.035, 0.02, np.abs(e - 0.33 - 0.3 * clamp(P[2] + 2.3, 0, 0.7))) * step(0.13, 0.15, t) * (P[1] < 0.3), "f0b845", rough=0.25, metal=1.0)
        return p
    sculpt("Greatcoat", coat, LO, HI, paint, 0.02, head=False)
    ez = on_top(lambda P: T(P) - 0.10, 1.12, 0.16) + 0.02
    def ep(P):
        q = local(mx(P), (1.12, 0.16, ez), rotm(0, 0, 18)); d = ell(q, (0.10, 0, 0), (0.36, 0.32, 0.09))
        for i in range(11):
            a = -1.25 + 0.25 * i; d = np.minimum(d, cone(q, (0.10 + 0.33 * np.cos(a), 0.30 * np.sin(a), -0.02), (0.13 + 0.36 * np.cos(a), 0.33 * np.sin(a), -0.30), 0.045, 0.04))
        return d
    sculpt("Epaulettes", ep, (-1.8, -0.5, -2.0), (1.8, 0.8, -1.0), matte("f0b845", 0.28, 1.0), 0.016, head=False)
    def cravat(P):
        d = ell(P, (0, -0.42, -1.42), (0.20, 0.16, 0.12))
        for k, (x, l) in enumerate(((-0.10, 0.55), (0.10, 0.60), (0.0, 0.70))): d = smin(d, cone(P, (x * 0.4, -0.50, -1.48), (x * 1.6, -0.66, -1.42 - l), 0.08, 0.15), 0.03)
        return d + 0.02 * np.sin(P[0] * 30)
    sculpt("Cravat", cravat, (-0.6, -1.0, -2.3), (0.6, 0, -1.1), matte("efe3c6", 0.7), 0.018, head=False)
    sculpt("Stone", lambda P: ell(P, (0, -0.60, -1.45), (0.075, 0.05, 0.075)), (-0.2, -0.8, -1.6), (0.2, -0.4, -1.3), matte("b6ff3d", 0.08, emit=1.0), 0.01, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; H = (0, -0.10, -0.30); deg = 1.5 + 17 * talk
    flat = lambda P, kx, kz: np.stack([P[0] / kx, P[1], P[2] / kz])
    def upper(P):
        Q = mx(P)
        d = ell(P, (0, 0.16, 0.06), (0.80, 0.72, 0.52))
        d = smin(d, ell(Q, (0.50, -0.02, -0.16), (0.36, 0.52, 0.32)), 0.18)
        q = flat(P, 1.25, 0.78)
        s = chain(q, [np.array(v, F) for v in ((0, -0.35, 0.04), (0, -0.90, -0.08), (0, -1.45, -0.18), (0, -1.86, -0.20))], [0.40, 0.29, 0.225, 0.235]) * 0.8
        d = smin(d, s, 0.16)
        d = smin(d, ell(Q, (0.115, -1.95, 0.00), (0.11, 0.13, 0.09)), 0.07)               # nostrils
        d = smin(d, ell(Q, (0.24, -1.50, -0.24), (0.10, 0.16, 0.12)), 0.08)               # canine bulges
        for i in range(5): d = smin(d, ell(Q, (0.10, -0.62 - 0.22 * i, 0.27 - 0.075 * i), (0.05, 0.10, 0.05)), 0.05)       # ridge
        return d
    def low(P):
        J = hinge(P, H, deg); q = flat(J, 1.30, 0.62)
        d = chain(q, [np.array(v, F) for v in ((0, -0.10, -0.66), (0, -0.80, -0.70), (0, -1.50, -0.62), (0, -1.74, -0.60))], [0.44, 0.28, 0.17, 0.15]) * 0.7
        return smin(d, ell(mx(J), (0.40, 0.05, -0.40), (0.38, 0.42, 0.26)), 0.15)
    yc, yt = -0.22, -2.0
    def lip(P):
        u = clamp((P[1] - yt) / (yc - yt)); return -0.36 + 0.02 * u + corner * u ** 2.5 + 0.035 * np.sin(u * 13 + 0.6) * (1 - u * 0.6)
    t = np.tan(np.radians(deg))
    mouth = Mouth(lip, lambda P: P[1] - yc, t, lambda P: 0.012 + t * np.maximum(yc - P[1], 0), flesh="8a2f3a", ink="1b1410")
    def base(P): return smin(upper(P), low(P), 0.05)
    eyes = [Eye(s, (0.36, -0.26, 0.50), 0.215, yaw=20, pitch=-6, slant=0.12, up=0.72, low=0.62, line=0.034, liner="10140a", thick=0.2) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    lift, slope, pinch = m["brow"]
    def ridge(P):        # bony brow over each eye
        out = None
        for s in (1, -1):
            d = chain(P, curve((0.17 * s, -0.40, 0.62 + lift - slope), (0.36 * s, -0.46, 0.78 + lift), (0.60 * s, -0.20, 0.68 + lift + slope * 0.4), 6), [0.06, 0.085, 0.095, 0.09, 0.075, 0.03])
            out = d if out is None else np.minimum(out, d)
        return out
    solid, carved = assemble(base, eyes, mouth, ridge, 0.07, 0.10)
    def skin(P):
        d = carved(P); near = np.abs(d) < 0.12
        e = d.copy(); q = P[:, near]
        e[near] += 0.016 * step(0.14, 0.0, scutes(q, 6.5)) * step(-0.55, -0.35, q[2] - 0.0 * q[1]); return e
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, HIDE, 0.42); s = scutes(P, 6.5)
        p.mix(step(0.3, 0.7, noise(P * 2.2, 6)) * 0.6, "3a6330"); p.mix(step(0.1, 0.6, P[2]) * 0.5, "2f5230")
        z = P[2] - lip(P); below = step(0.0, -0.05, z + 0.015) * (P[1] < yc + 0.6)
        p.mix(step(-0.36, -0.52, P[2]) , BELLY); p.mix(step(0.13, 0.03, z) * step(-0.02, 0.0, z) * step(-0.2, -0.5, P[1]) * 0.6, BELLY)
        p.scale(step(0.10, 0.0, s) * step(-0.5, -0.3, P[2]), 0.62)
        for e in eyes: e.paint(p, "27331a")
        scar = chain(np.stack([P[0], P[0] * 0, P[2]]), [np.array(v, F) for v in ((-0.52, 0, 0.86), (-0.44, 0, 0.62), (-0.50, 0, 0.20), (-0.44, 0, 0.02))], [0.012, 0.02, 0.02, 0.008])
        p.mix(step(0.022, 0.0, scar) * (P[1] < 0.1), "e3b7a0", rough=0.3)
        n = ell(Q, (0.115, -2.03, 0.055), (0.045, 0.05, 0.03)); p.mix(step(0.02, 0.0, n), "0d1208")
        mouth.paint(p, solid)
        return p
    sculpt("Skin", skin, (-1.1, -2.35, -1.55), (1.1, 1.05, 1.05), paint, 0.016)
    for e in eyes: e.ball(m["cam"], "ffc21a", "e06a00", pupil=0.40, slit=0.30, size=0.78, glow=0.5, white="f4e9c8")
    teeth(base, lip, m, H, deg)
    if talk: sculpt("Tongue", lambda P: ell(hinge(P, H, deg * 0.85), (0, -1.05, -0.40), (0.17, 0.55, 0.05)), (-0.4, -1.9, -1.2), (0.4, -0.3, -0.2), matte("d9707a", 0.35), 0.02)
    sculpt("Ring", lambda P: torus(P, (-0.70, 0.10, 0.10), 0.12, 0.024, rotm(0, 90, 90)), (-1.0, -0.2, -0.2), (-0.4, 0.4, 0.4), matte("ffc65a", 0.18, 1.0), 0.012)


def teeth(base, lip, m, H, deg):
    """Uppers hang outside the lower jaw, lowers stand up between them. The third upper on the near side is gold."""
    ups, lows = [], []
    for s in (1, -1):
        for i in range(9):
            y = -0.55 - 0.155 * i; z = float(lip(np.array([[0], [y], [0]], F))[0])
            xs = np.linspace(1.0, 0.0, 60); d = base(np.stack([xs * s, xs * 0 + y, xs * 0 + z + 0.05]).astype(F))
            if not (d < 0).any(): continue
            x = float(xs[np.argmax(d < 0)])
            big = 1.0 + 0.55 * (i in (3, 6)) - 0.15 * (i % 2)
            ups.append((s, i, (np.array([(x - 0.035) * s, y, z + 0.05], F), np.array([(x + 0.02) * s, y, z - 0.07 * big], F), np.array([(x - 0.01) * s, y, z - 0.17 * big], F), 0.045 * (0.8 + 0.2 * big))))
            if i < 8:
                y2 = y - 0.078; lows.append((np.array([(x - 0.075) * s, y2, z - 0.10], F), np.array([(x - 0.05) * s, y2, z + 0.02], F), np.array([(x - 0.06) * s, y2, z + 0.085], F), 0.036))
    lo, hi = (-0.9, -2.3, -1.4), (0.9, -0.3, 0.0)
    gold = lambda s, i: s < 0 and i == 6
    sculpt("Uppers", lambda P: union(0, *[spike(P, *q, 0.006, 4) for s, i, q in ups if not gold(s, i)]), lo, hi, matte("fff3d6", 0.22), 0.013)
    sculpt("Gold", lambda P: union(0, *[spike(P, *q, 0.006, 4) for s, i, q in ups if gold(s, i)]), lo, hi, matte("ffc23a", 0.15, 1.0), 0.012)
    sculpt("Lowers", lambda P: union(0, *[spike(hinge(P, H, deg), *q, 0.006, 4) for q in lows]), lo, hi, matte("fff3d6", 0.22), 0.013)
