"""Signal toolkit for UNDERSKY's audio: numpy only, no samples.

Two ideas carry most of the weight:
* Static filters, reverb and loudness run in the frequency domain. With circ=True they wrap around, so a loop
  filtered or reverberated here is seamless by construction rather than by crossfade.
* Time-varying filters run as a plain Python per-sample loop, which is quick enough (~0.4 us a sample).
"""
import zlib
import numpy as np

SR = 44100
TAU = 2 * np.pi


def rng(name):
    """Stable random generator per name, so rebuilding a sound gives the same file."""
    return np.random.default_rng(zlib.crc32(str(name).encode()))


def secs(t):
    return int(round(t * SR))


def tt(n):
    return np.arange(n) / SR


def db(x):
    return 10.0 ** (np.asarray(x) / 20.0)


def to_db(x):
    return 20 * np.log10(np.maximum(np.abs(x), 1e-9))


def midi(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69) / 12)


# ------------------------------------------------------------------ frequency-domain filters
def _good(n):
    """Next length that is 2^a * 3 or 2^a: fast FFTs."""
    p = 1 << int(np.ceil(np.log2(max(n, 2))))
    return p * 3 // 4 if p * 3 // 4 >= n else p


def _real(x):
    """Keep float32 as it is (whole tracks are big), everything else becomes float64."""
    x = np.asarray(x)
    return x if x.dtype == np.float32 else x.astype(float, copy=False)


def spectral(x, h, circ=False, tail=0.25):
    """Multiply by response h(freqs) -> complex or real. Linear mode zero-pads by tail seconds first."""
    x = _real(x)
    n = len(x)
    m = n if circ else _good(n + secs(tail))
    H = h(np.fft.rfftfreq(m, 1 / SR))
    X = np.fft.rfft(x, m, axis=0)
    X *= H[:, None] if x.ndim == 2 else H
    return np.fft.irfft(X, m, axis=0)[:n]


def _biquad(kind, fc, q, g=0.0):
    w = TAU * min(fc, SR * 0.49) / SR
    c, s = np.cos(w), np.sin(w)
    a = s / (2 * q)
    A = 10 ** (g / 40)
    if kind == "lp":
        b, d = [(1 - c) / 2, 1 - c, (1 - c) / 2], [1 + a, -2 * c, 1 - a]
    elif kind == "hp":
        b, d = [(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + a, -2 * c, 1 - a]
    elif kind == "bp":
        b, d = [a, 0, -a], [1 + a, -2 * c, 1 - a]
    elif kind == "notch":
        b, d = [1, -2 * c, 1], [1 + a, -2 * c, 1 - a]
    elif kind == "peak":
        b, d = [1 + a * A, -2 * c, 1 - a * A], [1 + a / A, -2 * c, 1 - a / A]
    elif kind == "low":
        r = 2 * np.sqrt(A) * a
        b = [A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r)]
        d = [(A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r]
    elif kind == "high":
        r = 2 * np.sqrt(A) * a
        b = [A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)]
        d = [(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r]
    else:
        raise ValueError(kind)
    return b, d


def response(kind, fc, q=0.707, g=0.0):
    b, a = _biquad(kind, fc, q, g)

    def h(f):
        z = np.exp(-1j * TAU * f / SR)
        return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)
    return h


def eq(x, *stages, circ=False, tail=0.25):
    """eq(x, ("hp", 80), ("peak", 400, 1.2, -3), ("lp", 5000, 0.9)): (kind, fc, q, gain_db)."""
    hs = [response(*s) for s in stages]

    def h(f):
        out = np.ones(len(f), dtype=complex)
        for one in hs:
            out *= one(f)
        return out
    return spectral(x, h, circ, tail)


def lp(x, fc, q=0.707, circ=False, order=1):
    return eq(x, *([("lp", fc, q)] * order), circ=circ)


def hp(x, fc, q=0.707, circ=False, order=1):
    return eq(x, *([("hp", fc, q)] * order), circ=circ)


def bp(x, fc, q=1.0, circ=False, order=1):
    return eq(x, *([("bp", fc, q)] * order), circ=circ)


def convolve(x, ir, circ=False):
    """x mono or stereo, ir mono or stereo; circular keeps the length and wraps the tail onto the start."""
    x = _real(x)
    ir = ir.astype(x.dtype, copy=False)
    if ir.ndim == 2 and x.ndim == 1:
        x = np.stack([x, x], 1)
    if ir.ndim == 1 and x.ndim == 2:
        ir = np.stack([ir, ir], 1)
    n = len(x)
    if circ:
        if len(ir) > n:  # fold a tail longer than the loop
            pad = np.zeros((int(np.ceil(len(ir) / n)) * n,) + ir.shape[1:], dtype=ir.dtype)
            pad[:len(ir)] = ir
            ir = pad.reshape((-1, n) + ir.shape[1:]).sum(0)
        return np.fft.irfft(np.fft.rfft(x, n, axis=0) * np.fft.rfft(ir, n, axis=0), n, axis=0)
    m = _good(n + len(ir))
    return np.fft.irfft(np.fft.rfft(x, m, axis=0) * np.fft.rfft(ir, m, axis=0), m, axis=0)[:n + len(ir) - 1]


# ------------------------------------------------------------------ time-varying filter
def svf(x, fc, q=0.9, mode="lp", drive=0.0):
    """Zero-delay state variable filter, cutoff may be a curve. drive > 0 softly saturates the input stage."""
    x = np.asarray(x, dtype=float)
    if x.ndim == 2:
        return np.stack([svf(x[:, i], fc, q, mode, drive) for i in range(x.shape[1])], 1)
    if drive > 0:
        x = np.tanh(x * (1 + drive)) / np.tanh(1 + drive) if drive > 0.01 else x
    n = len(x)
    g = np.tan(np.pi * np.clip(np.broadcast_to(np.asarray(fc, dtype=float), n), 12, SR * 0.45) / SR)
    k = np.broadcast_to(1.0 / np.asarray(q, dtype=float), n)
    a1 = 1 / (1 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    s1 = s2 = 0.0
    band = np.empty(n)
    low = np.empty(n)
    bl, ll = [], []
    for v0, c1, c2, c3 in zip(x.tolist(), a1.tolist(), a2.tolist(), a3.tolist()):
        v3 = v0 - s2
        v1 = c1 * s1 + c2 * v3
        v2 = s2 + c2 * s1 + c3 * v3
        s1 = 2 * v1 - s1
        s2 = 2 * v2 - s2
        bl.append(v1)
        ll.append(v2)
    band[:] = bl
    low[:] = ll
    if mode == "lp":
        return low
    if mode == "bp":
        return band * k
    if mode == "hp":
        return x - k * band - low
    return x - k * band  # notch


# ------------------------------------------------------------------ sources
def noise(n, r, colour=0.0):
    """Gaussian noise with a spectral slope: 0 white, -3 pink, -6 brown (dB/oct). Circular, so it loops."""
    x = r.standard_normal(n)
    if colour != 0.0:
        X = np.fft.rfft(x)
        f = np.fft.rfftfreq(n, 1 / SR)
        X *= (np.maximum(f, 18.0) / 1000.0) ** (colour / 6.0206)
        X[0] = 0
        x = np.fft.irfft(X, n)
    return x / (np.std(x) + 1e-12)


def band_noise(n, r, lo, hi, soft=0.25):
    """Noise between two frequencies with raised-cosine (log f) skirts. Circular."""
    X = np.fft.rfft(r.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1.0)
    up = np.clip((np.log2(f / lo) / soft + 1) / 1, 0, 1)
    dn = np.clip((np.log2(hi / f) / soft + 1) / 1, 0, 1)
    x = np.fft.irfft(X * np.sin(up * np.pi / 2) ** 2 * np.sin(dn * np.pi / 2) ** 2, n)
    return x / (np.std(x) + 1e-12)


def wander(n, r, rate, circ=True):
    """Smooth random curve, unit variance, moving at about rate Hz. Circular."""
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(r.standard_normal(n)) * np.exp(-0.5 * (f / rate) ** 2)
    X[0] = 0
    x = np.fft.irfft(X, n)
    return x / (np.std(x) + 1e-12)


def phase_of(f, n=None, start=0.0):
    f = np.broadcast_to(np.asarray(f, dtype=float), n) if n else np.asarray(f, dtype=float)
    p = np.cumsum(f) / SR
    return p - p[0] + start


def sine(f, n=None, start=0.0):
    return np.sin(TAU * phase_of(f, n, start))


def _blep(t, dt):
    y = np.zeros_like(t)
    a = t < dt
    u = t[a] / dt[a]
    y[a] = u + u - u * u - 1
    b = t > 1 - dt
    u = (t[b] - 1) / dt[b]
    y[b] = u * u + u + u + 1
    return y


def saw(f, n=None, start=0.0):
    f = np.broadcast_to(np.asarray(f, dtype=float), n) if n else np.asarray(f, dtype=float)
    t = np.mod(phase_of(f, None, start), 1.0)
    return 2 * t - 1 - _blep(t, np.maximum(f / SR, 1e-7))


def pulse(f, n=None, width=0.5, start=0.0):
    """Band-limited pulse, DC removed."""
    a = saw(f, n, start)
    b = saw(f, n, start + width)
    return (b - a) * 0.5 if np.isscalar(width) else (b - a) * 0.5


def tri(f, n=None, start=0.0):
    t = np.mod(phase_of(f, n, start), 1.0)
    return 4 * np.abs(t - 0.5) - 1


def fm(fc, ratio, index, n=None, fb=0.0, start=0.0):
    """Two-operator FM; index may be an envelope."""
    p = phase_of(fc, n, start)
    m = np.sin(TAU * p * ratio)
    return np.sin(TAU * p + index * m)


def modal(n, freqs, decays, amps, r=None, start_spread=0.0):
    """Struck resonator: a sum of decaying partials. decays are t60 in seconds."""
    t = tt(n)
    y = np.zeros(n)
    for i, (f, d, a) in enumerate(zip(freqs, decays, amps)):
        if f >= SR * 0.46:
            continue
        ph = r.uniform(0, TAU) if r is not None else 0.0
        y += a * np.sin(TAU * f * t + ph) * np.exp(-6.91 * t / d)
    return y


# ------------------------------------------------------------------ envelopes
def decay(n, t60, attack=0.001, curve=1.0):
    """Fast attack then exponential decay reaching -60 dB at t60."""
    t = tt(n)
    e = np.exp(-6.91 * np.maximum(t - attack, 0) / t60) ** curve
    a = max(secs(attack), 1)
    e[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(min(a, n)) / a)
    return e


def adsr(n, a, d, s, r_, gate=None):
    """Exponential-ish ADSR. gate = samples held; the release follows it and must fit in n."""
    gate = n - secs(r_) if gate is None else gate
    gate = max(int(gate), 1)
    t = tt(n)
    an = max(secs(a), 1)
    e = s + (1 - s) * np.exp(-np.maximum(t - a, 0) * 4.0 / max(d, 1e-4))
    e[:an] = np.sin(np.arange(min(an, n)) / an * np.pi / 2) ** 1.5
    if gate < n:
        e[gate:] = e[gate - 1] * np.exp(-6.0 * (t[gate:] - t[gate]) / max(r_, 1e-4))
        k = min(secs(0.004), n - gate)
        e[n - k:] *= np.linspace(1, 0, k)
    return e


def curve(n, points, kind="lin"):
    """Breakpoints [(t, v), ...]; kind exp interpolates in log space (frequencies)."""
    x = np.array([p[0] for p in points]) * SR
    v = np.array([p[1] for p in points], dtype=float)
    i = np.arange(n)
    if kind == "exp":
        return np.exp(np.interp(i, x, np.log(np.maximum(v, 1e-6))))
    return np.interp(i, x, v)


def smooth(x, ms, circ=False):
    """Symmetric (zero phase) Hann smoothing of a control signal."""
    x = np.asarray(x, dtype=float)
    k = max(int(ms * SR / 1000) | 1, 3)
    w = np.hanning(k + 2)[1:-1]
    w /= w.sum()
    n = len(x)
    if circ:
        ir = np.zeros(n)
        idx = (np.arange(k) - k // 2) % n
        np.add.at(ir, idx, w)
        return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir), n)
    m = _good(n + 2 * k)
    p = np.concatenate([np.full(k, x[0]), x, np.full(k, x[-1])])
    m = _good(len(p) + k)
    y = np.fft.irfft(np.fft.rfft(p, m) * np.fft.rfft(w, m), m)
    return y[k + k // 2:k + k // 2 + n]


# ------------------------------------------------------------------ colour
def upsample2(x, circ=False):
    n = len(x)
    X = np.fft.rfft(x, axis=0)
    Y = np.zeros((n + 1,) + x.shape[1:], dtype=X.dtype)
    Y[:len(X)] = X
    return np.fft.irfft(Y, 2 * n, axis=0) * 2


def downsample2(y):
    n = len(y) // 2
    Y = np.fft.rfft(y, axis=0)[:n // 2 + 1]
    return np.fft.irfft(Y, n, axis=0) / 2


def drive(x, amount, bias=0.0, circ=False):
    """tanh saturation at 2x rate. amount is input gain; bias adds even harmonics. Output level stays similar."""
    x = np.asarray(x, dtype=float)
    pad = 0 if circ else 256
    if pad:
        z = np.zeros((pad,) + x.shape[1:])
        x = np.concatenate([z, x, z])
    if len(x) % 2:
        x = np.concatenate([x, x[-1:]])
        odd = 1
    else:
        odd = 0
    y = np.tanh(upsample2(x) * amount + bias) - np.tanh(bias)
    y = downsample2(y) / np.tanh(max(amount, 0.2))
    if odd:
        y = y[:-1]
    return y[pad:len(y) - pad] if pad else y


def crush(x, bits, hold):
    """Sample-and-hold plus quantising, for the electronic debris."""
    i = (np.arange(len(x)) // hold) * hold
    q = 2.0 ** (bits - 1)
    return np.round(x[i] * q) / q


def pitch_curve(x, ratio):
    """Resample along a varying playback ratio."""
    ratio = np.broadcast_to(np.asarray(ratio, dtype=float), len(x))
    pos = np.cumsum(ratio) - ratio[0]
    pos = pos[pos < len(x) - 1]
    return np.interp(pos, np.arange(len(x)), x)


def comb_ir(delay_s, fb, damp, n, sign=1.0):
    """Impulse response of a damped feedback comb: a pipe, a can, a tube."""
    ir = np.zeros(n)
    k = np.zeros(65)
    k[32] = 1.0
    D = max(delay_s * SR, 2.0)
    g = 1.0
    f = np.fft.rfftfreq(_good(n), 1 / SR)
    H = np.ones(len(f), dtype=complex)
    d = np.exp(-1j * TAU * f * D / SR) * fb * sign / np.sqrt(1 + (f / damp) ** 2)
    H = 1 / (1 - d)
    return np.fft.irfft(H, _good(n))[:n]


# ------------------------------------------------------------------ space
_IR = {}


def reverb_ir(t60=1.5, predelay=0.012, bright=0.45, lowcut=160, seed="room", stereo=True, early=8, size=1.0):
    """Synthetic room: early taps, then diffuse noise whose highs die sooner than its lows. bright 0..1."""
    key = (t60, predelay, bright, lowcut, seed, stereo, early, size)
    if key in _IR:
        return _IR[key]
    n = secs(t60 * 1.15 + predelay + 0.05)
    out = []
    for ch in range(2 if stereo else 1):
        r = rng("%s%d" % (seed, ch))
        y = np.zeros(n)
        t = np.maximum(tt(n) - predelay, 0)
        edges = [60, 250, 700, 1800, 4200, 9000, 16000]
        for i in range(len(edges) - 1):
            k = i / (len(edges) - 2)
            dec = t60 * (1.0 - (1 - bright) * 0.85 * k)
            amp = 1.0 * (1 - (1 - bright) * 0.7 * k)
            y += band_noise(n, r, edges[i], edges[i + 1], 0.2) * np.exp(-6.91 * t / dec) * amp * (edges[i + 1] / edges[i]) ** 0.35
        y *= 1 - np.exp(-t / (0.012 * size))
        y[:secs(predelay)] = 0
        y /= np.sqrt(np.sum(y * y))
        rr = rng("%s-early%d" % (seed, ch))
        for _ in range(early):
            d = secs(predelay * 0.4 + rr.uniform(0.002, 0.045) * size)
            if d < n:
                y[d] += rr.choice([-1, 1]) * 0.22 * np.exp(-d / (0.03 * SR * size))
        y = eq(y, ("hp", lowcut, 0.6))
        out.append(y / np.sqrt(np.sum(y * y)))
    ir = np.stack(out, 1) if stereo else out[0]
    _IR[key] = ir
    return ir


def reverb(x, wet=0.25, circ=False, **kw):
    """Dry + wet. In linear mode the result is longer by the tail."""
    ir = reverb_ir(**{**dict(stereo=np.asarray(x).ndim == 2), **kw})
    w = convolve(x, ir, circ)
    y = w * wet
    y[:len(x)] += x if y.ndim == np.asarray(x).ndim else np.stack([x, x], 1)
    return y


# ------------------------------------------------------------------ arranging
def mix(*parts):
    """Sum of (signal, gain) or (signal, gain, offset seconds), as long as the longest."""
    items = [(np.asarray(p[0], dtype=float), p[1], secs(p[2]) if len(p) > 2 else 0) for p in parts]
    n = max(len(s) + o for s, _, o in items)
    out = np.zeros(n)
    for s, g, o in items:
        out[o:o + len(s)] += s * g
    return out


def fades(x, a=0.0005, b=0.01):
    """Raised-cosine edges so nothing clicks. In place safe copy."""
    x = np.array(x, dtype=float)
    na, nb = min(secs(a), len(x) // 2), min(secs(b), len(x) // 2)
    fa = 0.5 - 0.5 * np.cos(np.pi * np.arange(na) / max(na, 1))
    fb_ = 0.5 + 0.5 * np.cos(np.pi * np.arange(1, nb + 1) / max(nb, 1))
    x[:na] *= fa if x.ndim == 1 else fa[:, None]
    x[len(x) - nb:] *= fb_ if x.ndim == 1 else fb_[:, None]
    return x


def make_loop(x, overlap):
    """Turn a texture that is not circular into a loop by an equal-power overlap of its end onto its start."""
    k = secs(overlap)
    n = len(x) - k
    y = np.array(x[:n], dtype=float)
    w = np.sin(np.linspace(0, np.pi / 2, k))
    y[:k] = x[:k] * w + x[n:] * np.cos(np.linspace(0, np.pi / 2, k))
    return y


def trim_tail(x, floor_db=-62):
    """Cut trailing near-silence."""
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    hot = np.nonzero(a > a.max() * db(floor_db))[0]
    return x[:min(hot[-1] + secs(0.02), len(x))]


# ------------------------------------------------------------------ dynamics
def _sliding_min(x, k, circ):
    """Minimum over a centred window of k samples (van Herk, vectorised)."""
    h = k // 2
    p = np.concatenate([x[-h:], x, x[:h]]) if circ else np.pad(x, h, mode="edge")
    m = int(np.ceil(len(p) / k)) * k
    q = np.pad(p, (0, m - len(p)), constant_values=np.inf).reshape(-1, k)
    f = np.minimum.accumulate(q, 1).ravel()
    b = np.minimum.accumulate(q[:, ::-1], 1)[:, ::-1].ravel()
    return np.minimum(b[:len(x)], f[k - 1:k - 1 + len(x)]) if k % 2 else None


def limit_gain(peaks, ceiling, look_ms=3.0, release_ms=60.0, circ=False):
    """Gain curve that keeps |x| under ceiling: look-ahead, smooth, no overshoot. peaks = max |x| per sample."""
    need = np.minimum(1.0, ceiling / np.maximum(peaks, 1e-9))
    if need.min() >= 1.0:
        return np.ones(len(peaks))
    k = secs(look_ms / 1000) | 1
    g = _sliding_min(need, k, circ)
    # Slow recovery: a second, wider minimum smoothed over the release, never above the fast one.
    kr = secs(release_ms / 1000) | 1
    slow = smooth(_sliding_min(need, kr, circ), release_ms, circ)
    g = np.minimum(g, 0.65 * slow + 0.35)
    w = np.hanning(k + 2)[1:-1]
    w /= w.sum()
    p = np.concatenate([g[-k:], g, g[:k]]) if circ else np.pad(g, k, mode="edge")
    m = _good(len(p) + k)
    y = np.fft.irfft(np.fft.rfft(p, m) * np.fft.rfft(w, m), m)
    return np.minimum(y[k + k // 2:k + k // 2 + len(g)], 1.0)


def peaks_of(x, circ=False):
    """Per-sample peak including the midpoints a DAC would reconstruct (2x oversampled)."""
    y = np.abs(upsample2(x if len(x) % 2 == 0 else np.concatenate([x, x[-1:]])))
    if y.ndim == 2:
        y = y.max(1)
    return np.maximum(y[0::2], y[1::2])[:len(x)]


def limiter(x, ceiling_db=-1.0, circ=False, **kw):
    g = limit_gain(peaks_of(x), db(ceiling_db) * 0.995, circ=circ, **kw)
    return x * (g[:, None] if x.ndim == 2 else g)


def compress(x, thresh_db, ratio, attack_ms=8.0, circ=False, key=None, makeup=0.0):
    """Feed-forward RMS compressor with a symmetric detector (looks ahead by half its window)."""
    k = x if key is None else key
    e = np.mean(k * k, axis=1) if k.ndim == 2 else k * k
    e = 10 * np.log10(np.maximum(smooth(e, attack_ms * 4, circ), 1e-10))
    over = e - thresh_db
    knee = 6.0
    o = np.where(over < -knee / 2, 0, np.where(over > knee / 2, over, (over + knee / 2) ** 2 / (2 * knee)))
    g = db(-o * (1 - 1 / ratio) + makeup)
    return x * (g[:, None] if x.ndim == 2 else g)


# ------------------------------------------------------------------ loudness (ITU-R BS.1770 weighting)
def k_weight(x, circ=False):
    return eq(x, ("high", 1681.97, 0.7072, 4.0), ("hp", 38.13, 0.5003), circ=circ)


def loudness(x, circ=False):
    """Gated integrated loudness in LUFS. A mono file counts as one channel."""
    y = k_weight(x, circ)
    p = y * y if y.ndim == 1 else (y * y).sum(1)
    w, h = secs(0.4), secs(0.1)
    if len(p) <= w:
        return -0.691 + 10 * np.log10(np.mean(p) + 1e-12)
    c = np.concatenate([[0], np.cumsum(p, dtype=float)])
    s = np.arange(0, len(p) - w + 1, h)
    z = (c[s + w] - c[s]) / w
    z = z[-0.691 + 10 * np.log10(z + 1e-12) > -70]
    if len(z) == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(z.mean()) - 10
    z = z[-0.691 + 10 * np.log10(z) > rel]
    return -0.691 + 10 * np.log10(z.mean())


def punch(x, window=0.12):
    """Loudest short window in LUFS: how loud a one-shot feels."""
    y = k_weight(np.concatenate([x, np.zeros(secs(window))]))
    c = np.concatenate([[0], np.cumsum(y * y)])
    w = secs(window)
    return -0.691 + 10 * np.log10(np.max(c[w:] - c[:-w]) / w + 1e-12)
