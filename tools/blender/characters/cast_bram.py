"""Bram Oduya, badger, mechanic. A wide, low face, mutton chops, goggles, and somebody's engine oil."""
from wardrobe import *

RIM, RIM2 = "ffb347", "ff7a3d"
BOOTH = dict(zoom=1.24, look=(0.04, 0, -0.24))
MOODS = {"neutral": dict(corner=-0.02, brow=(-0.03, 0.03, 0), eye=dict(cut=0.50, cut_k=0.10)), "happy": dict(corner=0.14)}
WHITE, BLACK, GREY = "efe6da", "211b22", "8d8481"


def body():
    sculpt("Henley", lambda P: smin(neck(P, 0.56), torso(P, 1.25, 1.1), 0.1), LO, HI, knit("6b6a72", 50, 0.8), 0.022, head=False)
    vx = lambda z: 0.20 + 0.36 * clamp((z + 2.7) / 1.2, 0, 1.6)
    T = lambda P: torso(P, 1.25, 1.1)
    def jacket(P):
        x = np.abs(P[0]); t = T(P)
        d = open_front(P, t - 0.09, vx)
        # a flat work collar folded over: a puffed band that follows the opening
        e = x - vx(P[2])
        lap = np.maximum(np.maximum(t - 0.17, 0.09 - t), np.maximum(-e - 0.04, np.maximum(-(P[2] + 1.85), e - 0.30 - 0.5 * (P[2] + 1.6))))
        c, *_ = collar(P, -1.40, 0.70, 0.28, lambda a: 0.05 + 0.22 * step(0.6, 1.3, a), 0.06)
        return union(0.03, d, smax(lap, P[1] - 0.6, 0.03), c)
    def paint(P, N):
        p = Paint(P, N, "a8602c", 0.72); t = T(P); x = np.abs(P[0])
        p.scale(step(0.45, 0.75, noise(P * 2.3, 5)), 0.72)
        p.mix(step(0.12, 0.14, t), "7a3f1f")
        stitch(p, x - vx(P[2]) - 0.07, P[2], "f0c07a"); stitch(p, x - 1.12, P[2], "f0c07a")
        p.mix(step(0.62, 0.74, noise(P * 3.1 + 7, 9)) * (P[2] < -1.4) * 0.8, "2a1a16", rough=0.35)     # oil
        return p
    sculpt("Jacket", jacket, LO, HI, paint, 0.02, head=False)
    sculpt("Kerchief", lambda P: smin(torus(P, (0, 0.18, -1.20), 0.56, 0.12, rotm(0, 12, 0)), smin(ell(P, (0.02, -0.50, -1.38), (0.13, 0.12, 0.12)), spike(mx(P), (0.05, -0.50, -1.42), (0.12, -0.62, -1.55), (0.20, -0.60, -1.80), 0.10, 0.03), 0.05), 0.05),
           (-0.9, -0.9, -2.0), (0.9, 1.0, -0.9), lambda P, N: Paint(P, N, "c23a2b", 0.8).scale(step(0.55, 0.65, np.sin(P[0] * 26) * np.sin(P[2] * 26 + P[1] * 9)), 2.2), 0.018, head=False)
    # an ID patch and a torque driver in the chest pocket
    sculpt("Driver", lambda P: np.minimum(cone(P, (0.62, -0.60, -1.98), (0.66, -0.62, -1.70), 0.055, 0.07), cone(P, (0.66, -0.62, -1.70), (0.67, -0.62, -1.62), 0.045, 0.045)), (0.4, -0.8, -2.2), (0.9, -0.4, -1.5), matte("ffd23f", 0.3), 0.014, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; H = (0, -0.62, -0.42); deg = 17 * talk
    def base(P):
        Q = mx(P); J = hinge(P, H, deg)
        d = ell(P, (0, 0.12, 0.08), (0.96, 0.88, 0.74))
        d = smin(d, ell(Q, (0.50, -0.18, -0.28), (0.48, 0.48, 0.42)), 0.22)
        d = smin(d, cone(P, (0, -0.50, 0.02), (0, -1.14, -0.22), 0.44, 0.235), 0.18)
        d = smin(d, ell(Q, (0.13, -1.02, -0.34), (0.20, 0.30, 0.16)), 0.08)
        d = smin(d, cone(J, (0, -0.35, -0.52), (0, -0.98, -0.52), 0.36, 0.17), 0.10)
        for z0, z1, l, w in ((-0.12, -0.30, 1.12, 0.22), (-0.30, -0.66, 1.16, 0.25), (-0.44, -0.94, 0.98, 0.24), (-0.55, -1.06, 0.72, 0.20)):
            d = smin(d, spike(Q, (0.50, -0.10, z0), (0.88, -0.20, (z0 + z1) / 2 + 0.05), (l, -0.06, z1), w, 0.02), 0.05)
        return d
    eyes = [Eye(s, (0.345, -0.66, 0.15), 0.205, yaw=17, slant=0.06, up=0.72, low=0.52, line=0.03, liner="0d090d", thick=0.14) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    mouth = long_mouth((-0.70, -0.40), (-1.25, -0.44), deg, corner)
    brow = brows(base, ((0.17, 0.40), (0.34, 0.50), (0.60, 0.42)), [0.075, 0.09, 0.09, 0.08, 0.06, 0.02], m)
    solid, skin = assemble(base, eyes, mouth, brow, 0.03)
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, WHITE, 0.7, fur=0.8).radiate((0, -0.5, -0.1), 14)
        band = slab(Q, [(0.16, -0.26, 0.045), (0.30, 0.02, 0.17), (0.40, 0.25, 0.25), (0.52, 0.62, 0.23), (0.60, 1.0, 0.2)])
        p.mix(step(0.03, -0.02, band) * step(0.55, 0.3, P[1]) , BLACK)
        p.mix(step(0.45, 0.75, P[1]), GREY)
        p.mix(step(0.62, 0.95, x) * step(-0.05, -0.25, P[2]) * 0.75, GREY)
        p.mix(step(-0.68, -0.85, P[2]) * 0.8, BLACK)
        for e in eyes: e.paint(p, "4a4048")
        p.mix(step(0.012, -0.006, brow(P)), "8b8078", fur=1.0)
        for k in range(3):
            p.mix(step(0.030, 0.012, slab(P, [(-0.50 - 0.05 * k, -0.20 - 0.085 * k, 0.0), (-0.74 - 0.04 * k, -0.14 - 0.085 * k, 0.022 - 0.004 * k)])) * step(0.30, 0.45, noise(P * 14, 21)) * (P[1] < 0) * 0.9, "2b2020", rough=0.3, fur=0.3)     # grease on the near cheek
        p.mix(step(0.035, 0.015, ell(P, (0, -1.36, -0.13), (0.19, 0.13, 0.12))), "17121a", rough=0.18, fur=0.0)
        mouth.paint(p, solid)
        return p
    sculpt("Skin", lambda P: smin(skin(P), ell(P, (0, -1.34, -0.13), (0.175, 0.125, 0.11)), 0.03), (-1.4, -1.65, -1.25), (1.4, 1.1, 1.0), paint)
    for s in (1, -1):
        e = Ear((0.70 * s, 0.10, 0.52), rotm(24 * s, -m["ear"] * 0.5, 34 * s - m["ear"] * 0.4 * s), 0.40, 0.27, "round", 0.5, 0.075)
        def ep(P, N, e=e):
            q, z, side, y = e.parts(P)
            return Paint(P, N, BLACK, 0.7, fur=0.8).radiate(e.c, 12).mix(step(-0.09, -0.05, side) * step(0.10, 0.22, q[2]), WHITE).mix(step(0, -0.04, y) * step(-0.08, -0.12, side), "7a5a58", fur=0.4)
        sculpt("Ear", e.field, *e.box(0.15), ep, 0.016)
    for e in eyes: e.ball(m["cam"], "f0a03a", "a85a14", pupil=0.32, size=0.74, glow=0.4)
    if talk: sculpt("Tongue", lambda P: ell(hinge(P, H, deg), (0, -0.86, -0.41), (0.13, 0.30, 0.05)), (-0.3, -1.3, -0.95), (0.3, -0.4, -0.2), matte("d8576a", 0.3), 0.018)
    fang(0.135, -1.10, -0.40, 0.11, 0.03)
    goggles(base)


def goggles(base):
    tilt = rotm(0, -32, 0)
    def strap(P): return wrap(base, P, (0, 0.10, 0.55), -8, 0.03, 0.075, 9.0, 0.03)[0]
    sculpt("Strap", strap, (-1.1, -1.1, 0.2), (1.1, 1.2, 1.0), matte("2b2329", 0.8), 0.018)
    for s in (1, -1):
        c = (0.265 * s, -0.71, 0.76); R = rotm(12 * s, 58, 0)
        cup = lambda P: smax(cyl(P, c, 0.245, 0.11, R, 0.03), -cyl(P, np.array(c) + R @ np.array([0, 0, 0.11]), 0.19, 0.05, R, 0.01), 0.015)
        lo, hi = np.array(c) - 0.4, np.array(c) + 0.4
        sculpt("Cup", cup, lo, hi, matte("c98b3a", 0.25, 1.0), 0.013)
        def glass(P, N):
            q = local(P, c, R); p = Paint(P, N, "ff8a1f", 0.05, emit=0.25)
            return p.mix(step(0.03, 0.0, np.abs(q[0] * 0.7 + q[1] - 0.05) - 0.03) * 0.8, "ffe9b8", emit=0.7).scale(step(0.05, -0.18, q[1]), 0.45)
        sculpt("Lens", lambda P: ell(P, np.array(c) + R @ np.array([0, 0, 0.055]), (0.195, 0.195, 0.05), R), lo, hi, glass, 0.013)
    sculpt("Bridge", lambda P: cone(P, (-0.06, -0.83, 0.78), (0.06, -0.83, 0.78), 0.035, 0.035), (-0.2, -1, 0.6), (0.2, -0.6, 0.9), matte("c98b3a", 0.25, 1.0), 0.013)
