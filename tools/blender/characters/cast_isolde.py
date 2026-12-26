"""Dr. Isolde Wren, axolotl, relic scholar. A permanent smile, six gill plumes that give away her mood, one brass lens."""
from wardrobe import *

RIM, RIM2 = "4fe3d1", "ff9ad0"
BOOTH = dict(zoom=1.16, look=(0.02, 0, -0.10))
MOODS = {"neutral": dict(corner=0.16, brow=(0.03, 0, 0), yaw=24), "happy": dict(corner=0.22, eye=dict(cheek=-0.18), yaw=22), "angry": dict(corner=-0.05, yaw=22),
         "worried": dict(corner=-0.06, yaw=26)}
SKIN, BLUSH, GILL = "ffc9d2", "ff8fa8", "e8326e"


def body():
    sculpt("Blouse", lambda P: smin(smin(neck(P, 0.44), torus(P, (0, 0.26, -1.12), 0.46, 0.085), 0.05), torso(P, 1.0, 0.95), 0.08), LO, HI, matte("f4ead8", 0.7), 0.022, head=False)
    T = lambda P: torso(P, 1.04, 1.0)
    vx = lambda z: 0.10 + 0.40 * clamp((z + 2.5) / 1.0, 0, 1.5)
    tall = lambda a: 0.02 + 0.50 * step(0.50, 0.9, a)
    def coat(P):
        x = np.abs(P[0]); t = T(P); d = open_front(P, t - 0.09, vx); e = x - vx(P[2])
        lap = np.maximum(np.maximum(t - 0.15, 0.10 - t), np.maximum(np.maximum(-e - 0.02, e - 0.26), P[2] + 1.55))
        c, *_ = collar(P, -1.48, 0.70, 0.30, tall, 0.05)
        cape = np.maximum(np.maximum(t - 0.17, 0.09 - t), np.maximum(-(P[2] + 1.98 - 0.10 * np.abs(np.sin(x * 9))), 0.55 - x))       # short shoulder cape, scalloped
        return union(0.03, d, smax(lap, P[1] - 0.2, 0.03), smax(cape, cape, 0.03), c)
    def paint(P, N):
        x = np.abs(P[0]); t = T(P); e = x - vx(P[2]); p = Paint(P, N, "1d5f62", 0.65)
        p.mix(step(0.12, 0.14, t), "2a7d7c")
        c, side, z, a = collar(P, -1.48, 0.70, 0.30, tall, 0.05)
        p.mix(step(0.0, -0.03, side) * step(0.04, 0.02, c), "f0c98a", rough=0.5)
        p.mix(step(0.05, 0.03, np.abs(P[2] + 1.93 - 0.10 * np.abs(np.sin(x * 9)))) * step(0.12, 0.15, t) * (x > 0.55), "ffd58a", rough=0.3, metal=0.7)
        p.mix(step(0.03, 0.015, np.abs(z - tall(a) + 0.05)) * step(0.05, 0.02, c), "ffd58a", rough=0.3, metal=0.7)
        return p
    sculpt("Coat", coat, LO, HI, paint, 0.02, head=False)
    # a chip of lift rock on a cord: she is not supposed to have it
    sculpt("Clasp", lambda P: np.maximum(cyl(P, (0, -0.56, -1.52), 0.15, 0.04, rotm(0, 80, 0), 0.02), -cyl(P, (0, -0.60, -1.52), 0.095, 0.1, rotm(0, 80, 0))), (-0.3, -0.9, -1.8), (0.3, -0.3, -1.2), matte("ffd58a", 0.22, 1.0), 0.012, head=False)
    sculpt("Shard", lambda P: (np.abs(local(P, (0, -0.60, -1.52))) * np.array([[1.0], [1.0], [0.75]], F)).sum(0) * 0.6 - 0.05, (-0.3, -0.9, -1.8), (0.3, -0.3, -1.2), matte("5ff5e2", 0.1, emit=1.8), 0.01, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; drop = 0.24 * talk
    def base(P):
        Q = mx(P)
        d = ell(P, (0, 0.10, 0.10), (0.98, 0.86, 0.70))
        d = smin(d, ell(Q, (0.42, -0.30, -0.22), (0.54, 0.52, 0.40)), 0.25)
        d = smin(d, ell(P, (0, -0.50, -0.16), (0.52, 0.44, 0.30)), 0.25)
        d = smin(d, ell(P, (0, -0.42, -0.46 - drop * 0.7), (0.56, 0.46, 0.24)), 0.12)
        d = smin(d, cone(P, (0, 0.05, 0.72), (0, 0.75, 0.42), 0.05, 0.08), 0.22)          # crest fin
        return d
    eyes = [Eye(s, (0.50, -0.50, 0.14), 0.265, yaw=24, slant=0.02, up=0.82, low=0.70, liner="6b1f3a", line=0.032, thick=0.09) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    line = lambda P: -0.40 + corner * clamp(np.abs(P[0]) / 0.52) ** 2.2
    mouth = Mouth(line, lambda P: np.maximum(np.abs(P[0]) - 0.52 * (1 - 0.2 * talk), P[1] + 0.35), drop, lambda P: drop * np.sqrt(clamp(1 - (P[0] / 0.43) ** 2)), ink="8a2746", flesh="7a1d3c")
    brow = brows(base, ((0.26, 0.50), (0.48, 0.60), (0.72, 0.50)), [0.03, 0.042, 0.048, 0.044, 0.034, 0.012], m, 0.012)
    solid, skin = assemble(base, eyes, mouth, brow, 0.03)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, SKIN, 0.36, sss=0.25)
        p.mix(step(0.35, 0.8, P[2]) * 0.55, "ff9fb6")
        p.mix(step(0.26, 0.04, norm(local(Q, (0.60, -0.66, -0.20)))) * 0.75, BLUSH)
        for i in range(46):       # freckles, seeded by index
            r = np.random.default_rng(900 + i); a, b = r.uniform(-1.0, 1.0), r.uniform(0.35, 1.0)
            c = np.array([a * 0.75, -0.75 * b + 0.05, 0.40 + 0.32 * r.uniform(0, 1)], F)
            if i % 3 == 0: c = np.array([np.sign(a) * r.uniform(0.40, 0.80), -0.68, r.uniform(-0.28, -0.12)], F)
            n = P / norm(P); p.mix(step(0.030, 0.018, norm(n - (c / np.linalg.norm(c)).reshape(3, 1)) * r.uniform(0.8, 1.7)) * 0.65, "d9587e")
        for e in eyes: e.paint(p, "ff8fae")
        p.mix(step(0.010, -0.004, brow(P)), "c23a66")
        p.mix(step(0.022, 0.010, norm(local(Q, (0.075, ground(base, 0.075, -0.13), -0.13)))), "a3355a")
        mouth.paint(p, solid)
        return p
    sculpt("Skin", skin, (-1.25, -1.2, -1.1), (1.25, 1.1, 1.0), paint)
    for e in eyes: e.ball(m["cam"], "35d6c4", "0f6f86", pupil=0.40, size=0.80, glow=0.35)
    if talk: sculpt("Tongue", lambda P: ell(P, (0, -0.55, -0.42 - drop * 0.80), (0.26, 0.26, 0.07)), (-0.5, -1.1, -1), (0.5, -0.2, -0.2), matte("ff7a94", 0.3), 0.02)
    gills(m["ear"], m["name"])
    lens(base)


def gills(turn, name):
    lift = {"happy": 0.16, "angry": -0.10, "worried": -0.24}.get(name, 0.0)
    for s in (1, -1):
        for i, (z, dx, dz, l) in enumerate(((0.42, 0.62, 0.62, 0.80), (0.12, 0.86, 0.22, 0.86), (-0.18, 0.74, -0.20, 0.72))):
            a = np.array([0.80 * s, 0.10, z], F); t = np.array([(0.80 + dx) * s, 0.42, z + dz + lift * (1.2 - 0.3 * i)], F)
            mid = (a + t) / 2 + np.array([0.05 * s, 0.05, -0.10 + 0.05 * i], F); pts = curve(a, mid, t, 9); d0 = t - a; d0 /= np.linalg.norm(d0)
            up = np.cross(d0, np.array([0, 1, 0], F)); up /= np.linalg.norm(up)
            fr = []
            for k in range(1, 9):
                for sg in (1, -1):
                    w = 0.27 * np.sin(np.pi * (0.18 + 0.80 * k / 9)) ** 0.8; q = pts[k]
                    fr.append((q, q + (up * sg * 0.75 + d0 * 0.35) * w * 0.6, q + (up * sg * 0.80 + d0 * 0.85) * w * 1.1 + np.array([0, -0.04, -0.03], F)))
            def f(P):
                d = chain(P, pts, list(np.linspace(0.085, 0.03, 9)))
                return union(0.025, d, *[spike(P, *q, 0.042, 0.016, 4) for q in fr])
            lo = np.minimum(a, t) - 0.38; hi = np.maximum(a, t) + 0.38
            def paint(P, N):
                r = chain(P, pts, [0.0] * 9); u = clamp(((P - a.reshape(3, 1)) * d0.reshape(3, 1)).sum(0) / l)
                return Paint(P, N, GILL, 0.35, sss=0.2).mix(step(0.10, 0.03, r) * step(0.5, 0.0, u), "ff9fb6").mix(step(0.12, 0.26, r), "ff6f9d", emit=0.12)
            sculpt("Gill", f, lo, hi, paint, 0.015)


def lens(base):
    """A brass loupe on a headband, swung up off the near eye."""
    def band(P):
        q = local(P, (0, 0.10, 0.34), rotm(0, -14, 0)); d = base(P)
        return np.maximum(np.abs(d - 0.012) - 0.018, np.abs(q[2] - 0.22) - 0.04)
    sculpt("Band", band, (-1.2, -1.0, 0.2), (1.2, 1.2, 1.0), matte("5a3a2a", 0.6), 0.014)
    c = np.array([-0.40, -0.72, 0.80], F); R = rotm(-14, 62, 0)
    lo, hi = c - 0.45, c + 0.45
    sculpt("Rim", lambda P: np.minimum(np.maximum(cyl(P, c, 0.235, 0.05, R, 0.02), -cyl(P, c, 0.19, 0.2, R)), cone(P, c + R @ np.array([0.0, 0.22, 0], F), (-0.38, -0.60, 0.56), 0.035, 0.035)), lo, hi, matte("ffc861", 0.2, 1.0), 0.012)
    def glass(P, N):
        q = local(P, c, R); return Paint(P, N, "8ff5ea", 0.05, emit=0.35).mix(step(0.03, 0.0, np.abs(q[0] * 0.7 + q[1] - 0.04) - 0.025) * 0.9, "ffffff", emit=0.9)
    sculpt("Glass", lambda P: ell(P, c, (0.19, 0.19, 0.035), R), lo, hi, glass, 0.013)
