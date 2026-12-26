"""Pip Marrow, red panda, wingmate. All ears and eyes; the headset and the shearling are the newest things Pip owns."""
from wardrobe import *

RIM, RIM2 = "ff7043", "ffd08a"
BOOTH = dict(zoom=1.22, look=(0.02, 0, -0.10))
MOODS = {"neutral": dict(corner=0.11, roll=-5, brow=(0.02, -0.03, 0)), "happy": dict(corner=0.17, roll=8, eye=dict(cheek=-0.10)),
         "angry": dict(eye=dict(cut=0.46, cut_k=0.36, cheek=-0.45))}
RUST, CREAM, DARK = "c8481f", "fff0df", "3a1a1a"


def body():
    sculpt("Shirt", lambda P: smin(neck(P, 0.44), torso(P, 0.98, 0.95), 0.1), LO, HI, knit("1f4650", 60, 0.75), 0.022, head=False)
    T = lambda P: torso(P, 1.0, 1.0)
    vx = lambda z: 0.05 + 0.42 * clamp((z + 2.30) / 0.9, 0, 1.5)
    def jacket(P):
        d = open_front(P, T(P) - 0.10, vx); q = np.abs(P[0])
        return smin(d, box(mx(P), (1.05, 0.10, -1.40), (0.20, 0.34, 0.03), rotm(0, 0, 20), 0.02), 0.03)
    def paint(P, N):
        p = Paint(P, N, "5a3524", 0.42).scale(step(0.4, 0.8, noise(P * 4, 3)), 0.8); x = np.abs(P[0])
        p.mix(step(0.035, 0.02, np.abs(x - vx(P[2]) - 0.04)) * (P[1] < 0.2), "c9ccd6", rough=0.25, metal=1.0)
        stitch(p, x - 1.02, P[2] + P[1], "e0a25a")
        patch = np.sqrt((P[0] + 0.66) ** 2 + (P[2] + 1.92) ** 2)
        p.mix(step(0.17, 0.155, patch) * (P[1] < 0), "ff7043", rough=0.7); p.mix(step(0.12, 0.10, np.abs(P[0] + 0.66) + np.abs(P[2] + 1.92)) * (P[1] < 0), "ffe2b0", rough=0.7)
        return p
    sculpt("Jacket", jacket, LO, HI, paint, 0.02, head=False)
    def fleece(P):
        q = mx(P)
        d = chain(q, [np.array(v, F) for v in ((0.02, 0.95, -1.02), (0.55, 0.78, -1.02), (0.86, 0.30, -1.08), (0.72, -0.28, -1.26), (0.40, -0.62, -1.62))], [0.23, 0.24, 0.25, 0.22, 0.13])
        return (d - 0.055 * (noise(P * 9, 1) + 0.5 * noise(P * 19, 2) - 0.7)) * 0.8
    sculpt("Fleece", fleece, (-1.4, -1.1, -2.0), (1.4, 1.5, -0.6), lambda P, N: Paint(P, N, "f1dfc2", 0.95).scale(step(0.55, 0.25, noise(P * 9, 1)), 0.72), 0.016, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; drop = 0.24 * talk
    def base(P):
        Q = mx(P)
        d = ell(P, (0, 0.08, 0.12), (0.92, 0.84, 0.78))
        d = smin(d, ell(Q, (0.50, -0.26, -0.24), (0.46, 0.46, 0.40)), 0.22)
        d = smin(d, cone(P, (0, -0.55, 0.05), (0, -0.90, -0.20), 0.24, 0.16), 0.16)
        d = smin(d, ell(Q, (0.12, -0.84, -0.34), (0.20, 0.22, 0.155)), 0.08)
        d = smin(d, ell(P, (0, -0.50, -0.52 - drop * 0.7), (0.38, 0.40, 0.23)), 0.12)
        for z0, z1, l, w in ((-0.05, -0.12, 1.10, 0.20), (-0.20, -0.42, 1.17, 0.24), (-0.36, -0.72, 1.04, 0.24), (-0.48, -0.88, 0.76, 0.20)):
            d = smin(d, spike(Q, (0.45, -0.10, z0), (0.85, -0.18, (z0 + z1) / 2 + 0.05), (l, -0.04, z1), w, 0.02), 0.05)
        for i, (x, l) in enumerate(((-0.10, 1.12), (0.03, 1.20), (0.15, 1.10))):       # cowlick
            d = smin(d, spike(P, (x, -0.42, 0.74), (x - 0.02, -0.66, 0.98), (x + 0.10 + 0.08 * i, -0.62, l - 0.02), 0.10, 0.01), 0.03)
        return d
    eyes = [Eye(s, (0.37, -0.56, 0.08), 0.315, yaw=17, slant=0.06, up=0.80, low=0.64, liner="1d0d10", line=0.045) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    mouth = cat_mouth(-0.42, corner, 0.33, -0.46, drop, 0.04)
    brow = brows(base, ((0.18, 0.48), (0.38, 0.57), (0.58, 0.50)), [0.06, 0.085, 0.09, 0.085, 0.07, 0.03], m)
    solid, skin = assemble(base, eyes, mouth, brow, 0.04)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, RUST, 0.65, fur=0.8).radiate((0, -0.5, -0.1), 14)
        p.scale(step(0.4, 0.95, P[2]) * step(0.2, 0.0, x), 0.75)
        p.mix(step(0.08, -0.06, ell(Q, (0.13, -0.85, -0.38), (0.34, 0.45, 0.27))), CREAM)
        p.mix(step(0.06, -0.05, slab(Q, [(0.66, -0.02, 0.10), (0.80, -0.28, 0.20), (0.66, -0.55, 0.16)])) * step(0.3, 0.1, P[1]), CREAM)   # cheeks
        p.mix(step(0.03, -0.03, slab(Q, [(0.40, -0.22, 0.055), (0.50, -0.42, 0.075), (0.52, -0.70, 0.08)])) * step(0.2, 0.0, P[1]), "9a2f14")     # tear stripe
        p.mix(step(-0.66, -0.80, P[2] + drop * 0.9) * 0.9, DARK)
        p.mix(step(0.09, -0.02, ell(Q, (0.36, -0.62, 0.46), (0.22, 0.3, 0.11))) , CREAM)
        for e in eyes: e.paint(p, "6b2415")
        p.mix(step(0.012, -0.006, brow(P)), CREAM, fur=1.0)
        p.mix(step(0.035, 0.015, ell(P, (0, -1.05, -0.17), (0.12, 0.09, 0.08))), "2a1418", rough=0.18, fur=0.0)
        mouth.paint(p, solid)
        return p.mix(step(0.015, 0.006, x) * step(-0.22, -0.25, P[2]) * step(-0.46, -0.41, P[2]) * (P[1] < -0.7), "1a0a12", fur=0.0)
    sculpt("Skin", lambda P: smin(skin(P), ell(P, (0, -1.05, -0.17), (0.11, 0.08, 0.07)), 0.03), (-1.4, -1.3, -1.1), (1.4, 1.05, 1.35), paint)
    for s in (1, -1):
        e = Ear((0.60 * s, 0.10, 0.55), rotm(22 * s, 2 - m["ear"] * 0.6, 34 * s - m["ear"] * 0.7 * s), 0.66, 0.40, "point", 0.5, 0.085, power=0.36)
        def tufts(q, d, s=s): return smin(d, fluff(q, [(-0.20, 0.02, -0.16, 0.40), (0.0, 0.0, -0.02, 0.47), (0.18, 0.02, 0.14, 0.40), (-0.34, 0.0, -0.46, 0.30), (0.34, 0.0, 0.46, 0.30), (-0.34, 0.15, -0.42, 0.48), (0.34, 0.15, 0.42, 0.48)], 0.085), 0.03)
        def ep(P, N, e=e):
            q, z, side, y = e.parts(P); p = Paint(P, N, RUST, 0.65, fur=0.9).radiate(e.c, 12)
            p.mix(step(0.0, -0.05, y), DARK); p.mix(step(-0.085, -0.045, side), CREAM); return p.mix(step(-0.06, -0.10, y), CREAM)
        sculpt("Ear", lambda P: e.field(P, tufts), *e.box(0.1), ep, 0.016)
    for e in eyes: e.ball(m["cam"], "a35a22", "5a2408", pupil=0.40, size=0.80, glow=0.25)
    if talk: sculpt("Tongue", lambda P: ell(P, (0, -0.64, -0.46 - drop * 0.75), (0.19, 0.24, 0.07)), (-0.4, -1.1, -1), (0.4, -0.3, -0.2), matte("ef6a7c", 0.3), 0.02)
    fang(0.12, -0.93, -0.39, 0.085, 0.028)
    headset("ff7043", m, (0.86, 0.02, 0.10), 0.27, band_z=1.0, mic=(-0.62, -0.92, -0.60), shell="d9d2c4", pad="3b2a26")
