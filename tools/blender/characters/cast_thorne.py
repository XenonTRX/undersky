"""Cmdr. Ansel Thorne, mastiff, Constabulary. Jowls, bags under the eyes, a cap worn dead level, and no hurry at all."""
from wardrobe import *

RIM, RIM2 = "4d8dff", "ff7a6a"
BOOTH = dict(zoom=1.14, look=(0.04, 0, -0.16))
MOODS = {"neutral": dict(corner=-0.04, roll=-1, brow=(-0.01, -0.06, 0.02), eye=dict(cut=0.36, cut_k=-0.14)), "happy": dict(corner=0.05, roll=3, eye=dict(cut=0.42, cut_k=-0.16, cheek=-0.25)),
         "angry": dict(corner=-0.08, roll=-2, eye=dict(cut=0.22, cut_k=0.34)), "worried": dict(roll=-4)}
FAWN, MASK, GREY = "c4945c", "2c211f", "a79f9b"
CAP_Z = 0.72


def body():
    sculpt("Shirt", lambda P: smin(neck(P, 0.60), torso(P, 1.28, 1.1), 0.1), LO, HI, matte("d9dfec", 0.7), 0.024, head=False)
    T = lambda P: torso(P, 1.32, 1.14, 0.34)
    tall = lambda a: 0.36 + 0.06 * step(0.5, 2.0, a)
    def tunic(P):
        d = smin(T(P) - 0.08, neck(P, 0.66, -1.12), 0.05); c, *_ = collar(P, -1.38, 0.74, 0.10, tall, 0.065)
        return smin(d, smax(c, 0.055 - np.abs(P[0]) - np.where(P[1] > 0, 9, 0), 0.03), 0.05)
    def paint(P, N):
        x = np.abs(P[0]); p = Paint(P, N, "1f2c56", 0.62)
        c, side, z, a = collar(P, -1.38, 0.74, 0.10, tall, 0.065); inc = step(0.07, 0.04, c) * (z > -0.02)
        p.mix(inc, "16203f"); p.mix(inc * step(0.030, 0.018, np.abs(z - tall(a) + 0.06)), "e6c36a", rough=0.25, metal=1.0)
        tab = np.maximum(np.abs(x - 0.24) - 0.10, np.abs(z - 0.18) - 0.09); p.mix(inc * step(0.012, 0.0, tab) * (P[1] < 0), "b3262e")
        for k in (-1, 0, 1): p.mix(inc * step(0.026, 0.018, np.sqrt((x - 0.24 - 0.06 * k) ** 2 + (z - 0.18) ** 2)) * (P[1] < 0), "ffe08a", rough=0.2, metal=0.6, emit=0.25)
        p.mix(step(0.030, 0.018, np.abs(P[0] - 0.10 * step(-1.4, -2.6, P[2]) + 0.0)) * (P[1] < 0) * (z < 0), "e6c36a", rough=0.25, metal=1.0)
        return p.scale(step(0.020, 0.008, np.abs(x - 1.22 - 0.12 * (P[2] + 1.5))), 0.45)
    sculpt("Tunic", tunic, LO, HI, paint, 0.02, head=False)
    # epaulettes with rank bars, medal ribbons, a shoulder cord
    ez = on_top(lambda P: T(P) - 0.08, 1.0, 0.16) + 0.02
    def ep(P): return box(mx(P), (1.00, 0.16, ez), (0.36, 0.23, 0.045), rotm(0, 0, 17), 0.03)
    def epp(P, N):
        q = local(mx(P), (1.00, 0.16, ez), rotm(0, 0, 17)); p = Paint(P, N, "121a35", 0.5)
        e = np.maximum(np.abs(q[0]) - 0.36, np.abs(q[1]) - 0.23); p.mix(step(-0.05, -0.035, e), "e6c36a", rough=0.25, metal=1.0)
        for k in range(3): p.mix(step(0.035, 0.025, np.abs(q[0] + 0.12 - 0.13 * k)) * (np.abs(q[1]) < 0.13), "ffe08a", rough=0.2, metal=0.7, emit=0.15)
        return p
    sculpt("Epaulettes", ep, (-1.6, -0.3, -1.8), (1.6, 0.6, -1.0), epp, 0.016, head=False)
    for i, c in enumerate(("b3262e", "4d8dff", "e9eef7", "e6c36a", "3fae7a", "7a4fc0")):
        x, z = 0.52 + 0.19 * (i % 3), -1.72 - 0.12 * (i // 3)
        y = ground(lambda P: T(P) - 0.08, x, z)
        sculpt("Ribbon", lambda P: box(P, (x, y - 0.01, z), (0.09, 0.03, 0.052), rotm(18, 0, 0), 0.01), (x - 0.2, y - 0.2, z - 0.15), (x + 0.2, y + 0.2, z + 0.15), matte(c, 0.6), 0.012, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; drop = 0.20 * talk
    def base(P):
        Q = mx(P)
        d = ell(P, (0, 0.12, 0.10), (0.92, 0.88, 0.82))
        d = smin(d, ell(Q, (0.50, -0.22, -0.24), (0.46, 0.48, 0.46)), 0.2)
        d = smin(d, box(P, (0, -0.72, -0.20), (0.34, 0.42, 0.24), rotm(0, 8, 0), 0.22), 0.16)              # square muzzle
        sway = 0.03 * talk
        d = smin(d, ell(Q, (0.27, -0.86, -0.44 - sway), (0.24, 0.30, 0.34), rotm(0, 10, -8)), 0.08)        # jowls
        d = smin(d, ell(Q, (0.42, -0.55, -0.58 - sway), (0.24, 0.32, 0.36), rotm(0, 0, -10)), 0.10)
        d = smin(d, ell(P, (0, -0.62, -0.66 - drop * 0.8), (0.40, 0.46, 0.22)), 0.08)
        for k, z in enumerate((0.36, 0.47)):                                                                 # frown lines
            d = d + 0.022 * np.exp(-((P[2] - z - 0.35 * Q[0] ** 2) / 0.022) ** 2) * step(0.30, 0.12, Q[0]) * (P[1] < 0)
        d = d + 0.024 * np.exp(-((P[2] + 0.10 - 0.25 * (Q[0] - 0.2) + 0.9 * (Q[0] - 0.36) ** 2) / 0.025) ** 2) * step(0.12, 0.2, Q[0]) * step(0.62, 0.5, Q[0]) * (P[1] < 0)   # bags
        return d
    eyes = [Eye(s, (0.36, -0.66, 0.15), 0.215, yaw=14, slant=-0.12, up=0.72, low=0.62, line=0.036, liner="140d0f", thick=0.16) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    o = 0.25 if talk else 1.0        # the jowls swing apart when he speaks
    line = lambda P: -0.50 + o * (0.10 * np.exp(-(P[0] / 0.09) ** 2) - 0.20 * step(0.10, 0.42, np.abs(P[0]))) + corner * clamp(np.abs(P[0]) / 0.4)
    mouth = Mouth(line, lambda P: np.maximum(np.abs(P[0]) - (0.29 if talk else 0.42), P[1] + 0.58), drop, lambda P: drop * np.sqrt(clamp(1 - (P[0] / 0.30) ** 2)), ink="0d0608")
    brow = brows(base, ((0.14, 0.38), (0.34, 0.45), (0.60, 0.34)), [0.075, 0.09, 0.09, 0.08, 0.06, 0.03], m, 0.02)
    solid, skin = assemble(base, eyes, mouth, brow, 0.10)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, FAWN, 0.62, fur=0.55).radiate((0, -0.5, 0.0), 14)
        p.scale(step(0.55, 0.75, noise(P * np.array([[3], [3], [7]], F), 8)) * step(-0.2, 0.3, P[1]), 0.6)       # brindle
        p.mix(step(0.14, -0.10, ell(P, (0, -0.95, -0.36), (0.62, 0.60, 0.42))), MASK)
        p.mix(step(0.10, -0.05, ell(Q, (0.36, -0.74, 0.12), (0.30, 0.28, 0.24))) * 0.85, MASK)
        p.mix(step(0.55, 0.40, noise(P * 11, 4)) * step(0.10, -0.05, ell(Q, (0.24, -1.05, -0.62), (0.30, 0.30, 0.26))) * 0.75, GREY)     # he has gone grey at the muzzle
        p.mix(step(-0.70, -0.82, P[2] + drop * 0.6) * 0.7, GREY)
        for e in eyes: e.paint(p, "1c1416")
        p.mix(step(0.02, -0.02, brow(P)), "ecc791", fur=0.8)
        p.mix(step(0.035, 0.015, ell(P, (0, -1.17, -0.10), (0.20, 0.12, 0.13))), "120d12", rough=0.2, fur=0.0)
        mouth.paint(p, solid)
        return p.mix(step(0.016, 0.006, x) * step(-0.18, -0.21, P[2]) * step(-0.45, -0.40, P[2]) * (P[1] < -0.8), "0a0508", fur=0.0)
    sculpt("Skin", lambda P: smin(skin(P), ell(P, (0, -1.17, -0.10), (0.185, 0.11, 0.115)), 0.03), (-1.2, -1.5, -1.2), (1.2, 1.1, 1.05), paint)
    for s in (1, -1):         # drop ears
        t = m["ear"] * 0.004
        f = lambda P: ell(P, ((0.92 - t) * s, 0.06, 0.12 + t), (0.10, 0.30, 0.46), rotm(-14 * s, 0, -16 * s))
        g = lambda P: smin(f(P), ell(P, (0.80 * s, 0.10, 0.44), (0.20, 0.24, 0.13)), 0.12)
        sculpt("Ear", g, (min(0.5 * s, 1.4 * s), -0.5, -0.6), (max(0.5 * s, 1.4 * s), 0.7, 0.9), lambda P, N: Paint(P, N, "4a332a", 0.65, fur=0.6).radiate((0.8 * s, 0.1, 0.6), 12), 0.018)
    for e in eyes: e.ball(m["cam"], "d08a3a", "7a4316", pupil=0.32, size=0.74, glow=0.3, white="efe6e2")
    if talk: sculpt("Tongue", lambda P: ell(P, (0, -0.66, -0.58 - drop * 0.8), (0.20, 0.26, 0.06)), (-0.4, -1.2, -1), (0.4, -0.3, -0.3), matte("c9566a", 0.3), 0.02)
    fang(0.17, -0.98, -0.52, 0.09, 0.03)
    cap()


def cap():
    R = rotm(0, -7, 0); c = np.array([0, 0.08, CAP_Z], F)
    def crown(P):
        q = local(P, c, R); r = np.sqrt((q[0] / 1.0) ** 2 + (q[1] / 0.98) ** 2)
        band = np.maximum(np.abs(q[2] - 0.04) - 0.13, r - 0.90)
        top = ell(q, (0, -0.02, 0.34), (1.20, 1.14, 0.24)); top = smin(top, ell(q, (0, -0.55, 0.44), (0.62, 0.42, 0.24)), 0.25)
        return smin(band, top, 0.10)
    def cp(P, N):
        q = local(P, c, R); p = Paint(P, N, "1f2c56", 0.62); b = step(0.17, 0.15, q[2])
        p.mix(b, "10182f", rough=0.5); p.mix(step(0.022, 0.012, np.abs(q[2] - 0.165)), "e6c36a", rough=0.25, metal=1.0)
        return p.mix(step(0.020, 0.010, np.abs(q[2] - 0.33)) * step(1.05, 1.12, np.sqrt(q[0] ** 2 + q[1] ** 2)), "e6c36a", rough=0.3, metal=1.0)
    sculpt("Cap", crown, (-1.4, -1.4, 0.3), (1.4, 1.5, 1.6), cp, 0.02)
    def peak(P):
        q = local(P, c + R @ np.array([0, -0.62, -0.08], F), R @ rotm(0, 20, 0)); r = np.sqrt((q[0] / 0.86) ** 2 + (q[1] / 0.62) ** 2)
        d = smax(np.abs(q[2] + 0.16 * q[0] ** 2) - 0.026, (r - 1) * 0.6, 0.03)
        i = local(P, c, R); return smax(d, 0.80 - np.sqrt(i[0] ** 2 + i[1] ** 2), 0.02)
    sculpt("Peak", peak, (-1.1, -1.6, 0.1), (1.1, 0.2, 0.95), lambda P, N: Paint(P, N, "0b0f1c", 0.12), 0.016)
    b = c + R @ np.array([0, -1.06, 0.30], F); Rb = R @ rotm(0, -12, 0)
    def badge(P):          # a tower on a shield: the Palisade
        q = local(P, b, Rb); x = np.abs(q[0]); sh = np.maximum(x - 0.145 * np.sqrt(clamp(1 - np.maximum(-q[2] - 0.02, 0) / 0.20)), np.abs(q[2] + 0.02) - 0.18)
        return smax(sh * 0.8, np.abs(q[1]) - 0.05, 0.02)
    def bp(P, N):
        q = local(P, b, Rb); x = np.abs(q[0]); p = Paint(P, N, "e6c36a", 0.22, 1.0)
        tower = np.minimum(np.maximum(x - 0.045, np.abs(q[2] + 0.03) - 0.09), np.maximum(np.abs(x - 0.045) - 0.022, np.abs(q[2] - 0.08) - 0.035))
        return p.mix(step(0.006, -0.004, tower), "2a57d6", rough=0.3, metal=0.0, emit=0.5)
    sculpt("Badge", badge, b - 0.35, b + 0.35, bp, 0.01)
