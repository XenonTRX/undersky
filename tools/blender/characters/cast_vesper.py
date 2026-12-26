"""Vesper Lune, snow leopard, rival racer. Pale, rosetted, unhurried; the visor is up because you are not worth lowering it for."""
from wardrobe import *

RIM, RIM2 = "bfe6ff", "7f9dff"
BOOTH = dict(zoom=1.24, look=(0.02, 0, -0.14))
MOODS = {"neutral": dict(corner=0.08, eye=dict(cut=0.30, cut_k=0.03), pitch=-3, brow=(-0.02, 0.02, 0)), "happy": dict(corner=0.14, eye=dict(cut=0.42, cheek=-0.18), pitch=-4)}
FUR, WHITE, SPOT = "9aa6bd", "e9edf4", "1f2434"


def body():
    sculpt("Base", lambda P: smin(neck(P, 0.45), torso(P, 1.02, 0.95), 0.1), LO, HI, matte("14161f", 0.6), 0.024, head=False)
    T = lambda P: torso(P, 1.05, 0.98)
    vx = lambda z: 0.02 + 0.30 * clamp((z + 1.95) / 0.6, 0, 1.6)
    tall = lambda a: 0.10 + 0.42 * step(0.25, 0.75, a) + 0.05 * step(1.5, 3, a)
    def jacket(P):
        d = open_front(P, T(P) - 0.08, vx); c, *_ = collar(P, -1.46, 0.60, 0.16, tall, 0.055)
        pads = smax(T(P) - 0.13, -(P[2] + 1.72 + 0.5 * (np.abs(P[0]) - 1.1)), 0.02); pads = np.maximum(pads, 0.80 - np.abs(P[0]))
        return union(0.04, d, smax(c, 0.10 + 0.25 * (P[2] + 1.46) - np.abs(P[0]) - np.where(P[1] > 0.2, 9, 0), 0.03), pads)
    def paint(P, N):
        x = np.abs(P[0]); p = Paint(P, N, "e9eef7", 0.36); e = x - vx(P[2])
        p.mix(step(0.52, 0.50, x) * (P[1] < 0.6), "1c2338")
        p.mix(step(0.045, 0.030, np.abs(x - 0.60)), "4aa8ff", rough=0.3)
        p.mix(step(0.095, 0.11, T(P)) * (x > 0.78) * (P[2] < -1.2), "1c2338", rough=0.3)
        c, side, z, a = collar(P, -1.46, 0.60, 0.16, tall, 0.055)
        inc = step(0.06, 0.03, c); p.mix(inc, "1c2338"); p.mix(inc * step(0.045, 0.030, np.abs(z - tall(a) + 0.13)), "4aa8ff"); p.mix(inc * step(0, -0.03, side), "8fb6e8")
        p.mix(step(0.030, 0.015, np.abs(e - 0.03)) * (P[1] < 0.2) * (P[2] < -1.4), "d5d9e2", rough=0.2, metal=1.0)
        return p
    sculpt("Jacket", jacket, LO, HI, paint, 0.02, head=False)


def head(m):
    corner, talk = m["corner"], m["talk"]; drop = 0.23 * talk
    def base(P):
        Q = mx(P)
        d = ell(P, (0, 0.10, 0.12), (0.86, 0.86, 0.76))
        d = smin(d, ell(Q, (0.42, -0.26, -0.26), (0.44, 0.46, 0.38)), 0.22)
        d = smin(d, cone(P, (0, -0.55, 0.14), (0, -0.98, -0.12), 0.25, 0.18), 0.16)
        d = smin(d, ell(Q, (0.16, -0.90, -0.33), (0.245, 0.25, 0.18)), 0.07)
        d = smin(d, ell(P, (0, -0.55, -0.55 - drop * 0.7), (0.38, 0.40, 0.22)), 0.12)
        d = smin(d, ell(P, (0, -0.80, -0.59 - drop * 0.85), (0.19, 0.16, 0.13)), 0.10)
        for z0, z1, l, w in ((-0.18, -0.28, 0.96, 0.22), (-0.34, -0.56, 0.98, 0.24), (-0.48, -0.80, 0.80, 0.21)):
            d = smin(d, spike(Q, (0.42, -0.05, z0), (0.78, -0.12, (z0 + z1) / 2 + 0.06), (l, 0.04, z1), w, 0.03), 0.07)
        return d
    def hair(P):        # a white crest, combed back and to the far side
        out = []
        for i in range(6):
            x = -0.36 + 0.13 * i
            out.append(spike(P, (x, -0.16 - 0.04 * np.sin(i), 0.78), (x + 0.02, -0.22, 1.30 - 0.03 * i), (x + 0.44, 0.02 + 0.06 * i, 1.30 - 0.09 * i), 0.16, 0.012, 7))
        return union(0.025, *out)
    eyes = [Eye(s, (0.35, -0.60, 0.11), 0.27, yaw=15, slant=0.24, up=0.68, low=0.48, line=0.05, liner="0d0f1a") for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    mouth = cat_mouth(-0.44, corner, 0.36, -0.50, drop, 0.045, -0.04)
    brow = brows(base, ((0.14, 0.42), (0.34, 0.54), (0.62, 0.52)), [0.05, 0.058, 0.055, 0.045, 0.03, 0.012], m)
    solid, skin = assemble(base, eyes, mouth, brow, 0.04)
    rings = [(-0.60, -0.16, 0.135), (-0.80, 0.16, 0.14), (-0.50, 0.60, 0.115), (-0.84, -0.42, 0.125), (-0.78, 0.50, 0.13), (-0.20, 0.66, 0.095), (-0.98, -0.12, 0.12), (-0.98, 0.36, 0.12), (-0.60, -0.52, 0.10),
             (0.0, 0.46, 0.055), (0.62, -0.16, 0.125), (0.76, 0.18, 0.12), (0.50, 0.60, 0.115), (0.20, 0.66, 0.095), (0.72, -0.44, 0.10), (0.78, 0.50, 0.12)]
    def paint(P, N):
        Q = mx(P); x = Q[0]
        p = Paint(P, N, FUR, 0.65, fur=0.7).radiate((0, -0.55, -0.1), 15)
        p.mix(step(0.12, -0.10, ell(Q, (0.17, -0.95, -0.44), (0.34, 0.45, 0.32))), WHITE)
        p.mix(step(0.10, -0.06, ell(Q, (0.36, -0.75, 0.0), (0.34, 0.3, 0.30))) * 0.9, WHITE)
        p.mix(step(-0.30, -0.6, P[2]) * 0.9, WHITE)
        for i, (rx, rz, rr) in enumerate(rings):
            y = ground(base, rx, rz) if abs(rx) < 0.86 else -0.15
            q = P - np.array([[rx], [y], [rz]], F); r = norm(q); a = np.arctan2(q[2], q[0] * 1.3 + q[1] * np.sign(rx) * -0.8)
            wob = r * (1 + 0.10 * np.sin(a * 3 + i)); gapm = step(-0.75, -0.35, np.sin(a * (2 + i % 2) + i * 1.7))
            p.mix(step(rr * 0.80, rr * 0.55, wob) * 0.6, "77809a")
            p.mix(step(0.040, 0.026, np.abs(wob - rr * 0.80)) * gapm, SPOT, fur=0.4)
        for z, w in ((-0.30, 0.012), (-0.36, 0.013), (-0.42, 0.012)):      # whisker rows
            for k in range(4): p.mix(step(w * 1.4, w * 0.8, np.sqrt((x - 0.13 - 0.065 * k) ** 2 + (P[2] - z + 0.02 * k) ** 2)) * (P[1] < -0.75), SPOT)
        for e in eyes: e.paint(p, "6d7c98")
        p.mix(step(0.55, 0.60, x) * step(0.03, 0.012, np.abs(P[2] - 0.12 - 0.28 * (x - 0.55))) * step(0.80, 0.72, x) * (P[1] < -0.2), "0d0f1a")     # tear-line flick
        p.mix(step(0.012, -0.004, brow(P)), SPOT)
        p.mix(step(0.035, 0.015, ell(P, (0, -1.15, -0.13), (0.15, 0.10, 0.08))), "8d6f86", rough=0.25, fur=0.0)
        mouth.paint(p, solid)
        return p.mix(step(0.016, 0.006, x) * step(-0.20, -0.23, P[2]) * step(-0.48, -0.43, P[2]) * (P[1] < -0.7), "1a0a12", fur=0.0)
    sculpt("Skin", lambda P: smin(skin(P), ell(P, (0, -1.15, -0.13), (0.14, 0.085, 0.07)), 0.03), (-1.3, -1.4, -1.15), (1.3, 1.05, 1.05), paint)
    sculpt("Hair", hair, (-0.9, -0.8, 0.45), (1.2, 0.8, 1.5), lambda P, N: Paint(P, N, "eef3ff", 0.4, fur=0.5).mix(step(1.0, 0.7, P[2]) * 0.6, "8ea2c8").mix(step(0.55, 0.9, P[0]) * 0.8, "7fc4ff"), 0.016)
    for s in (1, -1):
        e = Ear((0.60 * s, 0.12, 0.62), rotm(20 * s, 2 - m["ear"] * 0.6, 28 * s - m["ear"] * 0.7 * s), 0.46, 0.31, "round", 0.55, 0.075)
        def tufts(q, d): return smin(d, fluff(q, [(-0.14, 0.02, -0.10, 0.28), (0.0, 0.0, 0.0, 0.32), (0.14, 0.02, 0.10, 0.28)], 0.06), 0.03)
        def ep(P, N, e=e):
            q, z, side, y = e.parts(P)
            return Paint(P, N, SPOT, 0.65, fur=0.8).radiate(e.c, 12).mix(step(0, -0.05, y), "d9b9c4").mix(step(-0.07, -0.03, side) * step(0.02, -0.03, y), FUR).mix(step(-0.05, -0.09, y), WHITE)
        sculpt("Ear", lambda P: e.field(P, tufts), *e.box(0.1), ep, 0.015)
    for e in eyes: e.ball(m["cam"], "7fe0ff", "2f7fe0", pupil=0.27, slit=0.85, size=0.68, glow=0.5)
    if talk: sculpt("Tongue", lambda P: ell(P, (0, -0.68, -0.49 - drop * 0.75), (0.19, 0.24, 0.07)), (-0.4, -1.1, -1), (0.4, -0.3, -0.2), matte("e0667f", 0.3), 0.02)
    fang(0.135, -1.0, -0.42, 0.13, 0.032)
    visor(base)


def visor(base):
    """Racing shades pushed up onto the forehead: one curved smoked lens and a thin strap."""
    c = (0, 0.02, 0.60)
    half = lambda x: 0.125 - 0.10 * step(0.25, 0.75, x) + 0.035 * np.exp(-((x - 0.26) / 0.16) ** 2) - 0.03 * np.exp(-(x / 0.07) ** 2)
    def lens(P): return wrap(base, P, c, -24, 0.075, half, -0.12, 0.024)[0]
    def paint(P, N):
        q = wrap(base, P, c, -24, 0.075, half)[1]; p = Paint(P, N, "0d1a38", 0.05)
        p.mix(step(-0.10, 0.14, q[2] + 0.25 * q[0]) * 0.75, "3f7df0", emit=0.15)
        p.mix(step(0.026, 0.010, np.abs(q[2] + 0.7 * q[0] + 0.10)) + step(0.012, 0.004, np.abs(q[2] + 0.7 * q[0] + 0.045)), "e6f5ff", emit=0.8)
        return p.mix(step(-0.030, -0.018, np.abs(q[2]) - half(np.abs(q[0]))), "dfe6f2", rough=0.25)
    sculpt("Shades", lens, (-1.05, -1.1, 0.2), (1.05, 0.2, 1.15), paint, 0.012)
    sculpt("Strap", lambda P: wrap(base, P, c, -24, 0.03, 0.035, 9.0, 0.02)[0], (-1.1, -1.0, 0.0), (1.1, 1.2, 1.15), matte("11141f", 0.7), 0.014)
