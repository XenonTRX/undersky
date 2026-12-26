"""Clothes. Everything hangs on one torso field: garments are that field, puffed out a little and cut open."""
from face import *

LO, HI = (-2.3, -1.3, -2.75), (2.3, 1.6, -0.45)


def torso(P, w=1.12, bulk=1.0, slope=0.40, top=-1.36):
    Q = mx(P); s = np.array([w, 0.42, top - slope], F)
    d = cone(Q, (0, 0.30, top), s, 0.36 * bulk, 0.40 * bulk)
    d = smin(d, ell(P, (0, 0.26, top - 1.25), (w * 1.0, 0.74 * bulk, 1.05)), 0.30)
    return smin(d, cone(Q, s, s + np.array([0.16, 0.0, -1.5], F), 0.42 * bulk, 0.40 * bulk), 0.10)


def neck(P, r=0.46, top=-0.7): return cone(P, (0, 0.22, top), (0, 0.32, -1.7), r, r * 1.12)


def angle(P, cy=0.30):
    """0 at the throat, pi at the nape."""
    return np.arctan2(np.abs(P[0]), -(P[1] - cy))


def collar(P, z0, r0, flare, top, th=0.045, cy=0.30, sy=0.95, k=0.03):
    """A tube round the neck: radius r0 + flare per unit of height; top(phi) is the height of its edge."""
    r = np.sqrt(P[0] ** 2 + ((P[1] - cy) / sy) ** 2); z = P[2] - z0; phi = angle(P, cy)
    side = (r - (r0 + flare * z)) / np.sqrt(1 + flare * flare)
    d = np.abs(side) - th
    return smax(smax(d, (z - top(phi)) * 0.8, k), -z - 0.12, k), side, z, phi


def open_front(P, d, vx, k=0.03):
    """Cut away the front where |x| < vx(z)."""
    return smax(d, -np.maximum(np.abs(P[0]) - vx(P[2]), P[1] - 0.25), k)


def knit(c, ribs=70, depth=0.7, around=True, rough=0.85):
    def paint(P, N):
        a = np.arctan2(P[0], -(P[1] - 0.3)) * 0.55 if around else P[2]
        p = Paint(P, N, c, rough); return p.scale(step(-0.2, 0.7, np.sin(a * ribs)), depth)
    return paint


def stitch(p, dist, along, c, w=0.010, freq=26):
    """A dashed seam where dist is about 0."""
    return p.mix(step(w * 1.4, w * 0.6, np.abs(dist)) * step(-0.15, 0.15, np.sin(along * freq)), c, rough=0.8)


def headset(rim, m, cup_c, cup_r=0.26, tilt=0, band_z=0.98, band_r=None, mic=None, shell="23232e", pad="15131c", near=-1, both=True, y=0.05):
    """Head-mounted comms: ear cups at (+-x, y, z), a band over the crown, and a boom to `mic`."""
    x, y, z = cup_c
    for s in ((1, -1) if both else (near,)):
        R = rotm(0, 0, 0) @ rotm(90, 0, 0) if False else np.array([[0, 0, s], [0, 1, 0], [-s, 0, 0]], F) @ rotm(0, tilt, 0)
        sculpt("Pad", lambda P: cyl(P, (x * s, y, z), cup_r, 0.10, R, 0.07), (x * s - 0.45, y - 0.5, z - 0.5), (x * s + 0.45, y + 0.5, z + 0.5), matte(pad, 0.85), 0.018)
        def cup(P): return np.minimum(cyl(P, (x * s + 0.12 * s, y, z), cup_r * 0.86, 0.07, R, 0.04), cyl(P, (x * s + 0.18 * s, y, z), cup_r * 0.55, 0.05, R, 0.03))
        def cp(P, N):
            p = Paint(P, N, shell, 0.35); r = np.sqrt((P[1] - y) ** 2 + (P[2] - z) ** 2)
            return p.mix(step(0.030, 0.012, np.abs(r - cup_r * 0.68)) * (np.abs(P[0]) > x + 0.12), rim, emit=1.6)
        sculpt("Cup", cup, (x * s - 0.45, y - 0.5, z - 0.5), (x * s + 0.45, y + 0.5, z + 0.5), cp, 0.014)
    a = x + 0.08; H = band_z - z
    def band(P):
        q = local(P, (0, y, z)); r = np.sqrt((q[0] / a) ** 2 + (np.maximum(q[2], 0) / H) ** 2)
        d = np.maximum(np.abs((r - 1) * min(a, H)) - 0.035, np.abs(q[1]) - 0.075)
        return smax(d, -q[2], 0.02)
    sculpt("Band", band, (-a - 0.2, y - 0.3, z - 0.1), (a + 0.2, y + 0.3, band_z + 0.2), matte(shell, 0.4), 0.018)
    if mic is not None:
        p0 = np.array([(x + 0.12) * near, y - 0.12, z - 0.12], F); p2 = np.asarray(mic, F); p1 = np.array([p0[0] * 1.02, (p0[1] + p2[1]) / 2 - 0.25, p2[2] - 0.06], F)
        pts = curve(p0, p1, p2, 10); lo = np.min(pts, 0) - 0.2; hi = np.max(pts, 0) + 0.2
        sculpt("Boom", lambda P: chain(P, pts, [0.022] * 10), lo, hi, matte(shell, 0.4), 0.012)
        sculpt("Mic", lambda P: ell(P, p2, (0.085, 0.07, 0.06)), p2 - 0.2, p2 + 0.2, matte(pad, 0.9), 0.012)
