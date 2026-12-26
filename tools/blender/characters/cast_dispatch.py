"""Dispatch, greyhound, Constabulary. Long, narrow, upright. The headset is on straight and so is everything else."""
from wardrobe import *

RIM, RIM2 = "6fa8ff", "9fe0ff"
BOOTH = dict(zoom=1.20, look=(0.12, 0, -0.18))
MOODS = {"neutral": dict(yaw=31, pitch=2, roll=0, corner=0.02, eye=dict(cut=0.56, cut_k=0.0)), "happy": dict(yaw=29, roll=3, corner=0.10), "angry": dict(yaw=27, pitch=5, roll=-2), "worried": dict(yaw=34, roll=-5)}
COAT, PALE, DARK = "7d8aa3", "f1f3f8", "2a3042"


def body():
    sculpt("Neck", lambda P: smin(neck(P, 0.36), torso(P, 0.92, 0.9), 0.1), LO, HI, lambda P, N: Paint(P, N, COAT, 0.6, fur=0.4).radiate((0, 0, 0), 10).mix(step(0.30, 0.18, np.abs(P[0])) * (P[1] < 0.2), PALE), 0.022, head=False)
    T = lambda P: torso(P, 0.96, 0.94, 0.36)
    tall = lambda a: 0.34 + 0.05 * step(0.5, 2.0, a)
    def tunic(P):
        d = T(P) - 0.08; c, *_ = collar(P, -1.42, 0.56, 0.08, tall, 0.055)
        return smin(d, smax(c, 0.04 + 0.3 * (P[2] + 1.42) - np.abs(P[0]) - np.where(P[1] > 0, 9, 0), 0.03), 0.05)
    def paint(P, N):
        x = np.abs(P[0]); p = Paint(P, N, "2b4478", 0.62); c, side, z, a = collar(P, -1.42, 0.56, 0.08, tall, 0.055)
        yoke = P[2] + 1.98 - 0.45 * x; p.mix(step(-0.01, 0.01, yoke) * (z < 0.02), "dfe7f6", rough=0.7); p.mix(step(0.028, 0.016, np.abs(yoke)) , "6fa8ff", emit=0.7)
        inc = step(0.06, 0.03, c) * (z > -0.02); p.mix(inc, "1c2d55"); p.mix(inc * step(0.028, 0.016, np.abs(z - tall(a) + 0.05)), "c9d6ee", rough=0.25, metal=1.0)
        tab = np.maximum(np.abs(x - 0.26) - 0.075, np.abs(z - 0.17) - 0.075); p.mix(inc * step(0.012, 0.0, tab) * (P[1] < 0), "6fa8ff", emit=0.5)
        return p.scale(step(0.020, 0.008, np.abs(x - 0.92 - 0.12 * (P[2] + 1.5))), 0.45)
    sculpt("Tunic", tunic, LO, HI, paint, 0.02, head=False)
    y = ground(lambda P: T(P) - 0.08, -0.52, -1.92)
    sculpt("Tag", lambda P: box(P, (-0.52, y - 0.01, -1.92), (0.17, 0.03, 0.055), rotm(-16, 0, 0), 0.012), (-0.9, y - 0.2, -2.1), (-0.2, y + 0.2, -1.7), matte("e8eefb", 0.25, 0.8), 0.012, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; H = (0, -0.42, -0.36); deg = 14 * talk
    def base(P):
        Q = mx(P); J = hinge(P, H, deg)
        d = ell(P, (0, 0.14, 0.14), (0.62, 0.76, 0.62))
        d = smin(d, ell(Q, (0.28, -0.22, -0.16), (0.34, 0.46, 0.36)), 0.2)
        d = smin(d, chain(P, [np.array(v, F) for v in ((0, -0.45, 0.02), (0, -1.05, -0.12), (0, -1.52, -0.22))], [0.33, 0.215, 0.145]), 0.16)
        d = smin(d, ell(Q, (0.07, -1.38, -0.29), (0.115, 0.20, 0.10)), 0.06)
        return smin(d, chain(J, [np.array(v, F) for v in ((0, -0.30, -0.40), (0, -0.90, -0.42), (0, -1.36, -0.42))], [0.27, 0.135, 0.085]), 0.07)
    eyes = [Eye(s, (0.325, -0.49, 0.18), 0.22, yaw=23, slant=0.10, up=0.74, low=0.56, line=0.042, liner="0e1018", thick=0.12) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    mouth = long_mouth((-0.62, -0.33), (-1.6, -0.37), deg, corner)
    brow = brows(base, ((0.15, 0.44), (0.31, 0.52), (0.50, 0.44)), [0.035, 0.045, 0.045, 0.04, 0.03, 0.012], m)
    solid, skin = assemble(base, eyes, mouth, brow, 0.04)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, COAT, 0.5, fur=0.35).radiate((0, -0.4, 0.0), 13)
        p.mix(step(0.13, 0.08, x + 0.05 * np.sin(P[2] * 7)) * (P[1] < 0.3) * step(-0.3, -0.2, P[2]), PALE)          # blaze
        p.mix(step(-0.24, -0.33, P[2] - 0.12 * step(-0.9, -1.4, P[1])), PALE)
        p.mix(step(0.12, -0.05, ell(Q, (0.34, -0.56, 0.18), (0.27, 0.27, 0.22))) * 0.7, DARK)
        for e in eyes: e.paint(p, "3a4258")
        p.mix(step(0.012, -0.004, brow(P)), DARK)
        p.mix(step(0.035, 0.015, ell(P, (0, -1.64, -0.17), (0.105, 0.09, 0.085))), "10121a", rough=0.18, fur=0.0)
        mouth.paint(p, solid); return p
    sculpt("Skin", lambda P: smin(skin(P), ell(P, (0, -1.63, -0.17), (0.095, 0.08, 0.075)), 0.03), (-0.95, -1.95, -1.1), (0.95, 1.1, 0.95), paint)
    for s in (1, -1):         # rose ears, folded back
        t = m["ear"] * 0.008; root = np.array([0.44 * s, 0.22, 0.60], F)
        pts = curve(root, (0.70 * s, 0.34, 0.98 + t), (0.98 * s, 0.66, 0.66 + t * 2), 6)
        f = lambda P: smax(chain(P, pts, [0.17, 0.19, 0.175, 0.145, 0.10, 0.03]), -ell(P, (0.80 * s, 0.24, 0.80 + t), (0.24, 0.16, 0.12), rotm(30 * s, 0, 30 * s)), 0.05)
        def ep(P, N): return Paint(P, N, DARK, 0.55, fur=0.4).radiate(root, 10).mix(step(0.05, -0.02, ell(P, (0.80 * s, 0.24, 0.80 + t), (0.24, 0.16, 0.12), rotm(30 * s, 0, 30 * s))), "a8808c")
        sculpt("Ear", f, (min(0.2 * s, 1.3 * s), -0.2, 0.2), (max(0.2 * s, 1.3 * s), 1.0, 1.35), ep, 0.016)
    for e in eyes: e.ball(m["cam"], "8fc6ff", "3f6fd0", pupil=0.30, size=0.70, glow=0.4)
    if talk: sculpt("Tongue", lambda P: ell(hinge(P, H, deg), (0, -1.02, -0.32), (0.085, 0.36, 0.035)), (-0.3, -1.6, -0.9), (0.3, -0.5, -0.1), matte("d9687c", 0.3), 0.016)
    if talk: sculpt("Maw", lambda P: ell(hinge(P, H, deg * 0.5), (0, -0.78, -0.33), (0.105, 0.42, 0.12)), (-0.3, -1.4, -0.9), (0.3, -0.2, 0.0), matte("4a1424", 0.4), 0.018)
    fang(0.075, -1.42, -0.35, 0.08, 0.022)
    headset("6fa8ff", m, (0.60, 0.10, 0.06), 0.27, band_z=0.90, mic=(-0.52, -0.98, -0.74), shell="e6ecf7", pad="1b2136", y=0.10)
