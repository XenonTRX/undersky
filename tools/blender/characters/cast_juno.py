"""Juno Vex, lynx, fixer. Tall black ear tufts, big ruff, heavy lids, a coat that cost somebody else money."""
from wardrobe import *

RIM, RIM2 = "ff4fa3", "ff9a6b"
BOOTH = dict(zoom=1.12, look=(0.02, 0, 0.05))
MOODS = {"neutral": dict(corner=0.09, eye=dict(cut=0.40, cut_k=0.02)), "happy": dict(corner=0.2)}
FUR, PALE, DARK = "b98a63", "f3e3d0", "2a1a1e"


def body():
    roll = lambda P: smin(neck(P, 0.47), torus(P, (0, 0.27, -1.16), 0.47, 0.10), 0.06)
    sculpt("Turtleneck", lambda P: smin(roll(P), torso(P), 0.1), LO, HI, knit("26202e", 60), 0.022, head=False)
    vx = lambda z: 0.16 + 0.30 * clamp((z + 2.7) / 1.2, 0, 1.6)
    tall = lambda phi: 0.05 + 0.80 * step(0.42, 0.95, phi) - 0.12 * step(1.0, 3.0, phi)
    def coat(P):
        x = np.abs(P[0]); t = torso(P)
        d = open_front(P, t - 0.08, vx)
        lap = np.maximum(np.maximum(t - 0.14, 0.10 - t), np.maximum(vx(P[2]) - 0.02 - x, x - vx(P[2]) - 0.20 - 0.20 * clamp(P[2] + 2.3, 0, 0.75)))
        lap = np.maximum(np.maximum(lap, P[1] - 0.2), (P[2] + 1.60) + 0.35 * (x - 0.6))
        d = np.minimum(d, smax(lap, lap, 0.02))
        c, *_ = collar(P, -1.55, 0.70, 0.36, tall)
        return smin(d, c, 0.05)
    def paint(P, N):
        p = Paint(P, N, "3c1a36", 0.50); x = np.abs(P[0])
        c, side, z, phi = collar(P, -1.55, 0.70, 0.36, tall)
        p.mix(step(0.01, -0.02, side) * step(0.05, 0.02, c) * (z > -0.1), "ff4fa3", rough=0.45)
        t = torso(P); lap = step(0.095, 0.11, t) * (P[1] < 0.3) * (z < 0.0)
        p.mix(lap, "56254b", rough=0.4)
        p.mix(step(0.024, 0.012, np.abs(x - 1.02 - 0.12 * (P[2] + 1.5))), "ff4fa3", emit=0.25)
        return p
    sculpt("Coat", coat, LO, HI, paint, 0.02, head=False)
    # the only jewellery she wears on the job: a lift-rock pin
    sculpt("Pin", lambda P: box(P, (-0.60, -0.56, -1.86), (0.05, 0.03, 0.09), rotm(0, 0, 35), 0.01), (-0.9, -0.8, -2.1), (-0.3, -0.3, -1.6), matte("ff8ac6", 0.15, 0.0, emit=1.3), 0.01, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]
    drop = 0.26 * talk
    def quiff(P):       # swept over to one side
        return union(0.018, *[spike(P, (-0.20 + 0.10 * i, 0.06 - 0.10 * (i % 2), 0.86), (-0.06 + 0.14 * i, -0.66 + 0.05 * i, 1.22 - 0.04 * i), (0.20 + 0.13 * i, -0.86 + 0.09 * i, 0.66 + 0.02 * i), 0.13, 0.008, 9) for i in range(5)])
    def base(P):
        Q = mx(P); x = Q[0]
        d = ell(P, (0, 0.08, 0.14), (0.88, 0.86, 0.80))
        d = smin(d, ell(Q, (0.44, -0.30, -0.28), (0.44, 0.46, 0.40)), 0.22)          # cheeks
        d = smin(d, cone(P, (0, -0.55, 0.16), (0, -0.98, -0.16), 0.24, 0.15), 0.16)  # bridge
        d = smin(d, ell(Q, (0.15, -0.90, -0.36), (0.235, 0.25, 0.175)), 0.07)        # whisker pads
        d = smin(d, ell(P, (0, -0.56, -0.58 - drop * 0.70), (0.42, 0.42, 0.24)), 0.12)  # jaw
        d = smin(d, ell(P, (0, -0.80, -0.62 - drop * 0.85), (0.20, 0.17, 0.14)), 0.10)  # chin
        for z0, z1, l, w in ((0.02, 0.00, 1.02, 0.20), (-0.16, -0.30, 1.17, 0.24), (-0.32, -0.60, 1.16, 0.25), (-0.46, -0.86, 1.00, 0.24), (-0.56, -1.02, 0.74, 0.20)):
            d = smin(d, spike(Q, (0.45, -0.05, z0), (0.85, -0.12, (z0 + z1) / 2 + 0.06), (l, 0.02, z1), w, 0.02), 0.05)
        return smin(d, quiff(P), 0.05)
    eyes = [Eye(s, (0.355, -0.60, 0.10), 0.285, yaw=15, slant=0.20, up=0.70, low=0.50) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    mouth = cat_mouth(-0.47, corner, 0.37, -0.50, drop, 0.045, -0.10 if m["name"] == "neutral" else -0.03)      # the smirk leans to the near side
    lift, slope, pinch = m["brow"]
    def brow(P):
        d = None
        for s in (1, -1):
            pts = on_face(base, [((0.13 - pinch) * s, 0.42 + lift - slope), (0.34 * s, 0.53 + lift), (0.60 * s, 0.50 + lift + slope * 0.4)], -0.02)
            b = chain(P, curve(pts[0], 2 * pts[1] - (pts[0] + pts[2]) / 2, pts[2], 6), [0.055, 0.062, 0.058, 0.048, 0.034, 0.014])
            d = b if d is None else np.minimum(d, b)
        return d
    def solid(P): return smin(base(P), brow(P), 0.05)
    def skin(P):
        d = solid(P)
        for e in eyes: d = e.carve(P, d)
        return mouth.carve(P, d)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, FUR, 0.65, fur=0.7).radiate((0, -0.55, -0.1), 15)
        p.scale(step(0.2, 0.9, P[2]), 0.72)
        p.mix(step(0.12, -0.10, ell(Q, (0.17, -0.95, -0.44), (0.32, 0.4, 0.30))), PALE)                       # muzzle
        p.mix(step(0.10, -0.06, ell(Q, (0.36, -0.75, 0.02), (0.36, 0.3, 0.34))) * 0.85, PALE)                 # eye rings
        p.mix(step(-0.25, -0.6, P[2]) * step(0.35, 0.8, x) * 0.8, PALE)                                       # ruff
        for a, b, c, w in (((0.60, -0.55, -0.06), (0.86, -0.3, -0.16), (1.02, -0.1, -0.30), 0.035), ((0.52, -0.62, -0.22), (0.80, -0.35, -0.38), (0.98, -0.1, -0.56), 0.04)):
            q = curve(a, b, c, 5); q = [np.array([k[0], 0, k[2]]) for k in q]
            p.mix(step(w, w * 0.4, chain(np.stack([x, x * 0, P[2]]), q, [0.0, 0.012, 0.016, 0.012, 0.0])) * (P[1] < 0.2), DARK)
        p.mix(step(1.03, 1.12, x) * step(-0.2, -0.3, P[2]), DARK)                                             # ruff tips
        for k in (0.0, 0.15, 0.31):                                                                           # crown stripes
            p.mix(step(0.035, 0.012, np.abs(x - k - 0.03 * P[1])) * step(0.62, 0.74, P[2]) * step(0.5, 0.2, P[1]) * 0.85, DARK)
        p.mix(step(0.03, 0.0, quiff(P)), "5a3230", rough=0.5)
        for e in eyes: e.paint(p, "6b3f3a")
        p.mix(step(0.012, -0.004, brow(P)), DARK)
        nose = ell(P, (0, -1.13, -0.17), (0.125, 0.10, 0.085))
        p.mix(step(0.035, 0.015, nose), "c25a74", rough=0.25, fur=0.0)
        mouth.paint(p, solid)
        p.mix(step(0.016, 0.006, x) * step(-0.24, -0.27, P[2]) * step(-0.52, -0.46, P[2]) * (P[1] < -0.7), "1a0a12", fur=0.0)
        return p
    withnose = lambda P: smin(skin(P), ell(P, (0, -1.13, -0.17), (0.115, 0.085, 0.075)), 0.03)
    sculpt("Skin", withnose, (-1.45, -1.4, -1.25), (1.45, 1.05, 1.05), paint)
    ears(m["ear"])
    for e in eyes: e.ball(m["cam"], "ffb52e", "ff7a1a", pupil=0.30, slit=0.8)
    if talk:
        sculpt("Tongue", lambda P: ell(P, (0, -0.70, -0.52 - drop * 0.75), (0.20, 0.24, 0.07)), (-0.4, -1.1, -1), (0.4, -0.3, -0.2), matte("e0566f", 0.3), 0.02)
    sculpt("Fangs", lambda P: spike(mx(P), (0.135, -1.0, -0.43), (0.14, -1.02, -0.52), (0.135, -0.98, -0.60), 0.035, 0.006), (-0.3, -1.2, -0.7), (0.3, -0.7, -0.3), matte("fff6e6", 0.2), 0.012)


def ears(turn):
    for s in (1, -1):
        R = rotm(18 * s, 4 - turn * 0.6, 17 * s - turn * 0.5 * s); c = (0.50 * s, 0.10, 0.70)
        H, W = 0.80, 0.36
        def parts(P):
            q = local(P, c, R); z = clamp(q[2] / H, 0, 1)
            g = (1 - z) ** 0.8; side = (np.abs(q[0]) - W * g) * 0.88
            y = q[1] + 0.55 * q[0] ** 2 / W + 0.10 * z
            return q, z, side, y
        def f(P):
            q, z, side, y = parts(P)
            d = smax(smax(side, np.abs(y) - (0.075 - 0.045 * z), 0.05), -q[2] - 0.25, 0.05)
            t = spike(q, (0, -0.10, H * 0.86), (0.02 * s, -0.12, H * 1.15), (0.10 * s, 0.05, H * 1.62), 0.055, 0.008, 6)
            d = smin(d, t, 0.06)
            for k in (-1, 0, 1):      # fluff inside the ear
                d = smin(d, spike(q, (0.12 * k - 0.05, -0.02, 0.02), (0.10 * k, -0.14, 0.25), (0.04 * k + 0.05 * s, -0.10, 0.50 - 0.08 * abs(k)), 0.05), 0.03)
            return d
        def paint(P, N):
            q, z, side, y = parts(P)
            p = Paint(P, N, FUR, 0.65, fur=0.8).radiate(c, 14)
            p.scale(np.ones_like(z), 0.8)
            front = step(0.0, -0.05, y)
            p.mix(front * step(-0.03, -0.08, side), "e8a89a", fur=0.3)
            p.mix(front * step(-0.055, -0.085, y), PALE, fur=1.0)
            p.mix(step(0.60, 0.76, q[2] / H), DARK)
            p.mix(step(-0.05, -0.015, side) * step(0.25, 0.5, z), DARK)
            return p
        sculpt("Ear", f, (min(0.1 * s, 1.3 * s) , -0.6, 0.35), (max(0.1 * s, 1.3 * s), 0.8, 2.15), paint, 0.014)
    # gold hoops in the ear on the near side
    for k, (x, z) in enumerate(((-0.80, 0.80), (-0.86, 0.95))):
        sculpt("Hoop", lambda P: torus(P, (x, 0.0, z), 0.085, 0.018, rotm(20, 90, 0)), (x - 0.2, -0.3, z - 0.2), (x + 0.2, 0.3, z + 0.2), matte("ffc65a", 0.18, 1.0), 0.01)
