"""Bakes the two textures every combat effect uses. Run: source tools/env.sh; "$BPY" tools/make_fx_textures.py
fx_puff.png   2x2 atlas of billowing puffs. RG = view-space normal, B = thickness (erode against it), A = fine noise.
fx_noise.png  tileable. R = soft cloud noise, G = same, other seed, B = ridged filaments, A = fine grain."""
import os, struct, zlib
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "shaders")


def save_png(path, a):
    a = np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)
    h, w, _ = a.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, w * 4)], axis=1).tobytes()
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def tile_noise(n, beta, lo, rng):
    """Periodic noise by shaping white noise in frequency space."""
    f = np.fft.fftfreq(n) * n
    r = np.hypot(*np.meshgrid(f, f))
    amp = np.where(r >= lo, 1.0 / np.maximum(r, 1e-6) ** beta, 0.0)
    x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * amp).real
    rank = np.argsort(np.argsort(x.ravel())).reshape(n, n) / (n * n - 1.0)  # flat histogram: thresholds behave
    return rank


def puff(n, rng):
    """Cauliflower: the upper envelope of many spheres sitting on one big one."""
    y, x = np.mgrid[0:n, 0:n]
    x = (x + 0.5) / n * 2 - 1
    y = 1 - (y + 0.5) / n * 2
    balls = [(0.0, 0.0, 0.0, 0.56)]
    for _ in range(46):
        d = rng.standard_normal(3); d /= np.linalg.norm(d)
        if d[2] < -0.25: d[2] = -d[2]
        r = rng.uniform(0.13, 0.30)
        balls.append((*(d * rng.uniform(0.46, 0.60)), r))
    for _ in range(70):
        d = rng.standard_normal(3); d /= np.linalg.norm(d)
        if d[2] < 0: d[2] = -d[2]
        balls.append((*(d * rng.uniform(0.62, 0.72)), rng.uniform(0.06, 0.13)))
    h = np.full((n, n), -1.0); nx = np.zeros((n, n)); ny = np.zeros((n, n)); edge = np.full((n, n), -1.0)
    for cx, cy, cz, r in balls:
        d2 = (x - cx) ** 2 + (y - cy) ** 2
        z = np.where(d2 < r * r, cz + np.sqrt(np.maximum(r * r - d2, 0)), -1.0)
        m = z > h
        h = np.where(m, z, h); nx = np.where(m, (x - cx) / r, nx); ny = np.where(m, (y - cy) / r, ny)
        edge = np.maximum(edge, 1.0 - np.sqrt(d2) / r)
    # mix in the parent sphere's normal so the whole puff still reads as one ball
    nx = nx * 0.62 + x * 0.55; ny = ny * 0.62 + y * 0.55
    k = np.array([1, 4, 6, 4, 1]) / 16.0
    def blur(a):
        for _ in range(2):
            a = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), 0, a)
            a = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), 1, a)
        return a
    thick = np.clip(edge * 2.2, 0, 1) ** 0.8 * np.clip((h + 0.35) / 1.15, 0, 1)
    return blur(nx), blur(ny), blur(thick)


rng = np.random.default_rng(7)
N = 256
atlas = np.zeros((2 * N, 2 * N, 4))
grain = tile_noise(2 * N, 1.25, 4, rng)
for i in range(4):
    nx, ny, t = puff(N, rng)
    oy, ox = (i // 2) * N, (i % 2) * N
    atlas[oy:oy + N, ox:ox + N, 0] = nx * 0.5 + 0.5
    atlas[oy:oy + N, ox:ox + N, 1] = ny * 0.5 + 0.5
    atlas[oy:oy + N, ox:ox + N, 2] = t
atlas[..., 3] = grain
save_png(os.path.join(OUT, "fx_puff.png"), atlas)

a = tile_noise(N, 1.9, 2, rng); b = tile_noise(N, 1.7, 2, rng)
c = tile_noise(N, 1.6, 3, rng); d = tile_noise(N, 0.9, 8, rng)
ridge = 1.0 - np.abs(c * 2 - 1)
save_png(os.path.join(OUT, "fx_noise.png"), np.dstack([a, b, ridge ** 3, d]))
print("ok")
