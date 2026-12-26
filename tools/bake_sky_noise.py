"""Bakes the tileable noise the sky, cloud sea and danger clouds are made of.
    source tools/env.sh; "$BPY" tools/bake_sky_noise.py
assets/textures/sky/sea_noise.png   1024^2  R billow, G fine billow, B streaks (cirrus), A smooth large scale
assets/textures/sky/cloud_3d.png    64^3 as an 8x8 slice atlas  R perlin-worley, G worley, B fine worley, A smooth
"""
import os, struct, zlib
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "sky")
rng = np.random.default_rng(4127)


def png(path, a):
    h, w, _ = a.shape
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def grid(n, dims):
    axes = [np.arange(n) / n] * dims
    return np.stack(np.meshgrid(*axes, indexing="ij"), -1)


def worley(p, cells):
    """1 at feature points, 0 far away. Tiles over [0,1)."""
    dims = p.shape[-1]
    pts = rng.random((cells,) * dims + (dims,))
    q = p * cells
    base = np.floor(q).astype(int)
    best = np.full(p.shape[:-1], 9.0)
    for off in np.ndindex(*(3,) * dims):
        c = base + np.array(off) - 1
        f = pts[tuple(np.moveaxis(c % cells, -1, 0))] + c
        best = np.minimum(best, ((q - f) ** 2).sum(-1))
    return 1.0 - np.clip(np.sqrt(best), 0, 1)


def perlin(p, cells):
    """-1..1-ish gradient noise. cells may differ per axis. Tiles."""
    dims = p.shape[-1]
    cells = np.array([cells] * dims if np.isscalar(cells) else cells)
    g = rng.normal(size=tuple(cells) + (dims,))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    q = p * cells
    base = np.floor(q).astype(int)
    f = q - base
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = np.zeros(p.shape[:-1])
    for off in np.ndindex(*(2,) * dims):
        o = np.array(off)
        gg = g[tuple(np.moveaxis((base + o) % cells, -1, 0))]
        w = np.prod(np.where(o == 1, u, 1 - u), -1)
        out += w * (gg * (f - o)).sum(-1)
    return out * 1.6


def fbm(fn, p, cells, octaves, gain=0.5):
    out, amp, tot = 0, 1.0, 0.0
    for i in range(octaves):
        c = cells * 2 ** i if np.isscalar(cells) else [k * 2 ** i for k in cells]
        out = out + fn(p, c) * amp
        tot += amp
        amp *= gain
    return out / tot


def norm(a, lo=0.5, hi=99.5):
    l, h = np.percentile(a, [lo, hi])
    return np.clip((a - l) / (h - l), 0, 1)


def pack(chs):
    return (np.stack(chs, -1) * 255 + 0.5).astype(np.uint8)


p2 = grid(1024, 2)
warp = np.stack([fbm(perlin, p2, 4, 4), fbm(perlin, p2, 4, 4)], -1) * 0.012
w2 = (p2 + warp) % 1.0
soft = norm(fbm(perlin, w2, 5, 5))
billow = norm(fbm(worley, w2, 7, 4, 0.48) * 0.75 + soft * 0.45)
fine = norm(fbm(worley, w2, 22, 4, 0.55))
streak = norm(fbm(perlin, (p2 + warp * [1.5, 5.0]) % 1.0, [3, 14], 6, 0.6), 2, 99)
large = norm(fbm(perlin, p2, 3, 3))
png(os.path.join(OUT, "sea_noise.png"), pack([billow, fine, streak, large]))

n = 64
p3 = grid(n, 3)
pw = norm(fbm(perlin, p3, 4, 3))
w1 = fbm(worley, p3, 4, 3)
w3 = norm(fbm(worley, p3, 10, 2))
r = norm(pw * 0.55 + norm(w1) * 0.6)
vol = pack([r, norm(w1), w3, norm(perlin(p3, 3))])
png(os.path.join(OUT, "cloud_3d.png"), vol.reshape(8, 8, n, n, 4).transpose(0, 2, 1, 3, 4).reshape(8 * n, 8 * n, 4))
print("ok")
