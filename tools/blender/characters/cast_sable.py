"""Sable Quill, raven, hacker. A hood, a heavy beak, and one eye that is reading your mail."""
from wardrobe import *

RIM, RIM2 = "8f7bff", "4fd8ff"
BOOTH = dict(zoom=1.22, look=(0.10, 0, -0.10))
MOODS = {"neutral": dict(yaw=25, eye=dict(cut=0.46, cut_k=0.0)), "happy": dict(yaw=23, eye=dict(cheek=-0.15, cut=0.6)), "angry": dict(yaw=22), "worried": dict(yaw=28)}
INK = "2b2848"


def body():
    sculpt("Shirt", lambda P: smin(neck(P, 0.42), torso(P, 1.0, 0.92), 0.1), LO, HI, matte("15131f", 0.8), 0.024, head=False)
    T = lambda P: torso(P, 1.02, 0.96)
    vx = lambda z: 0.05 + 0.34 * clamp((z + 2.35) / 0.9, 0, 1.5)
    def hoodie(P):
        d = open_front(P, T(P) - 0.09, vx)
        r = torus(P, (0, 0.20, -1.24), 0.70, 0.20, rotm(0, 16, 0), 1.0, 0.95) + 0.05 * (noise(P * 3.0, 2) - 0.5)
        return smin(d, smax(r, -np.maximum(np.abs(P[0]) - 0.20, P[1] - 0.2), 0.05), 0.08)
    def paint(P, N):
        p = Paint(P, N, "2c2740", 0.8); x = np.abs(P[0])
        e = x - vx(P[2]); p.mix(step(0.035, 0.015, np.abs(e - 0.05)) * (P[1] < 0.25) * (P[2] < -1.5), "8f7bff", emit=1.5)
        return p.scale(step(0.4, 0.6, noise(P * np.array([[60], [60], [20]], F), 4)), 0.85)
    sculpt("Hoodie", hoodie, LO, HI, paint, 0.02, head=False)
    for s in (1, -1):
        pts = curve((0.24 * s, -0.55, -1.32), (0.27 * s, -0.80, -1.55), (0.25 * s, -0.70, -1.95 + 0.12 * s), 6)
        sculpt("Cord", lambda P: np.minimum(chain(P, pts, [0.028] * 6), cone(P, pts[-1], pts[-1] - np.array([0, 0, 0.09], F), 0.036, 0.036)), (min(0, 0.5 * s), -1, -2.2), (max(0, 0.5 * s), -0.3, -1.1),
               lambda P, N: Paint(P, N, "c9c2ff", 0.6).mix(step(-1.93 + 0.12 * s, -1.96 + 0.12 * s, P[2]), "dfe6ff", rough=0.2, metal=1.0), 0.012, head=False)


def head(m):
    talk = m["talk"]; H = (0, -0.45, -0.12); deg = 15 * talk
    sq = lambda P, f, k: np.stack([P[0] / k, P[1], P[2]])
    def beak_top(P):
        q = sq(P, 0, 0.74)
        d = chain(q, curve((0, -0.45, -0.02), (0, -1.28, 0.10), (0, -1.66, -0.38), 8), [0.29, 0.28, 0.26, 0.225, 0.18, 0.135, 0.085, 0.022]) * 0.8
        return smax(d, -(P[2] + 0.115 + 0.10 * np.maximum(-P[1] - 1.05, 0) ** 1.0 * 1.4), 0.03)
    def beak_low(P):
        q = sq(hinge(P, H, deg), 0, 0.70)
        d = chain(q, curve((0, -0.45, -0.17), (0, -1.05, -0.20), (0, -1.42, -0.20), 6), [0.20, 0.185, 0.16, 0.125, 0.085, 0.03]) * 0.8
        J = hinge(P, H, deg)
        return smax(d, J[2] + 0.125 + 0.10 * np.maximum(-J[1] - 1.05, 0) * 1.4, 0.03)
    def base(P):
        Q = mx(P)
        d = ell(P, (0, 0.10, 0.12), (0.74, 0.80, 0.72))
        d = smin(d, ell(Q, (0.34, -0.22, -0.14), (0.38, 0.40, 0.40)), 0.2)
        d = smin(d, ell(hinge(P, H, deg * 0.6), (0, -0.20, -0.42), (0.40, 0.42, 0.34)), 0.15)
        for row, (z, y, l) in enumerate(((-0.56, -0.38, 0.52), (-0.42, -0.46, 0.44), (-0.26, -0.50, 0.36))):      # throat hackles, three overlapping rows
            for i in range(4):
                x = (0.09 + 0.19 * i) if row % 2 == 0 else (0.0 + 0.19 * i); back = 0.10 * i * (0.6 + 0.4 * i / 3)
                d = smin(d, spike(Q, (x, y + back, z + 0.05 * i), (x * 1.15, y - 0.07 + back, z - l * 0.45 + 0.05 * i), (x * 1.22, y + 0.02 + back, z - l + 0.09 * i), 0.115, 0.012), 0.022)
        for i in range(4):                                                                           # crest, lying back
            d = smin(d, spike(Q, (0.05 + 0.13 * i, -0.36 + 0.05 * i, 0.68 - 0.05 * i), (0.06 + 0.15 * i, -0.30, 1.0 - 0.07 * i), (0.08 + 0.17 * i, 0.18, 1.08 - 0.10 * i), 0.12, 0.012), 0.03)
        return d
    eyes = [Eye(s, (0.385, -0.47, 0.20), 0.25, yaw=25, slant=0.08, up=0.74, low=0.60, liner="0c0a16", line=0.035, thick=0.13) for s in (1, -1)]
    mood_eyes(eyes, m["eye"])
    brow = brows(base, ((0.20, 0.44), (0.36, 0.53), (0.60, 0.46)), [0.05, 0.065, 0.07, 0.065, 0.05, 0.015], m)
    solid, skin = assemble(base, eyes, None, brow, 0.03)
    def paint(P, N):
        p = Paint(P, N, INK, 0.40, fur=0.5).radiate((0, -0.5, 0.1), 13)
        p.mix(step(0.2, 0.9, P[2]) * 0.6, "3a3170"); p.mix(step(-0.35, -0.9, P[2]) * 0.6, "2f4a72")
        for e in eyes: e.paint(p, "7d74b8")
        return p.mix(step(0.012, -0.006, brow(P)), "6a5fb0", fur=0.6)
    sculpt("Skin", skin, (-1.15, -1.0, -1.35), (1.15, 1.05, 1.2), paint)
    def bp(P, N):
        p = Paint(P, N, "6b6880", 0.26); inner = np.maximum(-beak_top(P), -beak_low(P))
        p.scale(step(-0.6, -1.6, P[1]), 0.6); p.mix(step(0.03, 0.0, np.abs(P[2] + 0.115)) * step(-1.05, -0.95, P[1]) * 0.5, "8d86b8")
        nostril = ell(mx(P), (0.19, -0.92, 0.12), (0.05, 0.085, 0.032), rotm(0, 14, 0)); return p.mix(step(0.012, 0.0, nostril), "0a0812")
    sculpt("BeakTop", beak_top, (-0.5, -1.95, -0.6), (0.5, -0.2, 0.6), bp, 0.014)
    sculpt("BeakLow", beak_low, (-0.5, -1.75, -1.0), (0.5, -0.2, 0.2), bp, 0.014)
    if talk: sculpt("Maw", lambda P: ell(hinge(P, H, deg * 0.62), (0, -0.78, -0.16), (0.13, 0.42, 0.055)), (-0.3, -1.4, -0.7), (0.3, -0.2, 0.1), matte("b0406e", 0.35), 0.018)
    for e in eyes: e.ball(m["cam"], "b79bff", "6d4dff", pupil=0.30, size=0.72, glow=0.6, white="e9e6ff")
    hood(m)
    optic(eyes[1], m["cam"])


def hood(m):
    c = (0, 0.30, 0.10)
    def f(P):
        q = local(P, c); r = np.array([1.06, 1.0, 1.10], F)
        peak = spike(P, (0, 0.3, 0.95), (0, 0.55, 1.30), (0, 1.0, 1.25), 0.32, 0.12)
        out = smin(ell(P, c, r), peak, 0.2) + 0.035 * np.sin(q[2] * 9 + np.abs(q[0]) * 5) * step(0.2, 0.8, q[1])
        d = np.abs(out) - 0.055
        rim = P[1] + 0.33 - 0.34 * np.abs(P[0]) ** 2 + 0.28 * (P[2] - 0.2)          # the opening, leaning forward at the crown
        return smax(smax(d, -rim, 0.05), -(P[2] + 1.15), 0.05)
    def paint(P, N):
        rim = P[1] + 0.33 - 0.34 * np.abs(P[0]) ** 2 + 0.28 * (P[2] - 0.2)
        p = Paint(P, N, "332d4c", 0.8).scale(step(0.4, 0.6, noise(P * np.array([[60], [60], [20]], F), 4)), 0.85)
        p.mix(step(0.0, -0.05, ell(P, c, (1.06, 1.0, 1.10))), "15121f")
        return p.mix(step(0.030, 0.012, np.abs(rim - 0.10)) * step(-0.02, 0.0, ell(P, c, (1.06, 1.0, 1.10))), "8f7bff", emit=1.5)
    sculpt("Hood", f, (-1.35, -1.0, -1.3), (1.35, 1.75, 1.6), paint, 0.02)


def optic(e, cam):
    """A targeting monocle on the near eye. It sits on the line from eye to lens, so it always frames the iris."""
    d = np.asarray(cam, F) - e.c; d /= np.linalg.norm(d); c = e.c + d * 0.40
    z = d * 0.6 + (e.R @ np.array([0, -1, 0], F)) * 0.4; z /= np.linalg.norm(z)
    x = np.cross(np.array([0, 0, 1], F), z); x /= np.linalg.norm(x); R = np.stack([x, np.cross(z, x), z], 1).astype(F)
    lo, hi = c - 0.5, c + 0.5
    temple = np.array([-0.70, -0.06, 0.34], F); joint = c + R @ np.array([-0.27, 0.08, -0.02], F)
    def ring(P):
        d = np.maximum(cyl(P, c, 0.325, 0.05, R, 0.02), -cyl(P, c, 0.262, 0.2, R))
        for a in (35, 155, 275):        # focus lugs
            t = np.radians(a); d = np.minimum(d, box(P, c + R @ np.array([0.33 * np.cos(t), 0.33 * np.sin(t), 0], F), (0.045, 0.045, 0.045), R, 0.012))
        return d
    sculpt("Optic", ring, lo, hi, matte("565670", 0.25, 0.8), 0.011)
    sculpt("Arm", lambda P: np.minimum(cone(P, joint, temple, 0.035, 0.05), box(P, temple, (0.08, 0.13, 0.09), None, 0.03)), np.minimum(joint, temple) - 0.3, np.maximum(joint, temple) + 0.3, matte("3a3a4c", 0.3, 0.8), 0.013)
    def glow(P):
        q = local(P, c, R); a = np.arctan2(q[1], q[0]); r = torus(P, c + R @ np.array([0, 0, 0.05], F), 0.290, 0.015, R)
        return smax(r, -0.02 - 0.3 * (np.sin(a * 1.0 - 0.6) + 0.93), 0.01)
    sculpt("OpticGlow", glow, lo, hi, matte("4fe8ff", 0.3, emit=2.2), 0.009)
    sculpt("Led", lambda P: sph(P, temple + np.array([-0.08, -0.06, 0.02], F), 0.028), temple - 0.2, temple + 0.2, matte("ff4f8a", 0.3, emit=2.5), 0.008)
