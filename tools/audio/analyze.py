"""What can be checked without ears: loudness, crest, DC, edges, spectral balance, loop seams, pictures.

    "$BPY" tools/audio/analyze.py [--dir=assets/audio] [--look=DIR] [ids...]
    "$BPY" tools/audio/analyze.py --music [...]      tempo, key, stereo, section loudness
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from dsp import SR, loudness, peaks_of, punch, secs, to_db  # noqa: E402
import wavio  # noqa: E402

BANDS = [(20, 60), (60, 250), (250, 1000), (1000, 4000), (4000, 10000), (10000, 18000)]


def bands(x):
    """Energy per band in dB relative to the total."""
    m = x.mean(1) if x.ndim == 2 else x
    P = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / SR)
    tot = P.sum() + 1e-20
    return [10 * np.log10(P[(f >= a) & (f < b)].sum() / tot + 1e-9) for a, b in BANDS]


def seam(x, begin=0):
    """How unusual the jump across the loop point is: 1 = like any other moment, > 4 = a click."""
    m = x if x.ndim == 1 else x.mean(1)
    y = np.concatenate([m[-secs(0.05):], m[begin:begin + secs(0.05)]])
    k = secs(0.05)
    d2 = np.abs(np.diff(y, 2))
    here = d2[k - 4:k + 3].max()
    around = np.concatenate([d2[:k - 8], d2[k + 8:]])
    return here / (np.percentile(around, 99) + 1e-6)


def loop_info(path):
    """(begin, end) from a WAV's smpl chunk, or None."""
    import struct
    b = open(path, "rb").read()
    i = 12
    while i + 8 <= len(b):
        k, n = b[i:i + 4], struct.unpack("<I", b[i + 4:i + 8])[0]
        if k == b"smpl":
            return struct.unpack("<2I", b[i + 8 + 44:i + 8 + 52])
        i += 8 + n + n % 2
    return None


def row(path):
    x = wavio.read_wav(path) if path.endswith(".wav") else wavio.read_any(path)
    lp = loop_info(path) if path.endswith(".wav") else (0, len(x))
    if lp:
        x = x[:lp[1]]
    a = np.abs(x)
    rms = np.sqrt(np.mean(x ** 2))
    flags = []
    pk = to_db(peaks_of(x).max())
    dc = np.abs(x.mean(0)).max()
    if pk > -0.3: flags.append("HOT")
    if dc > 0.003: flags.append("DC %.4f" % dc)
    if lp:
        s = seam(x, lp[0])
        if s > 4: flags.append("SEAM %.1f" % s)
    else:
        s = 0
        if a[0].max() > 0.004 or a[-1].max() > 0.004: flags.append("EDGE %.3f/%.3f" % (a[0].max(), a[-1].max()))
    lu = loudness(x) if lp else punch(x)
    return x, "%-24s %6.2fs %5s pk %5.1f lufs %6.1f crest %4.1f seam %4.1f | %s %s" % (
        os.path.basename(path), len(x) / SR, "loop" if lp else "", pk, lu, to_db(a.max()) - to_db(rms), s,
        " ".join("%4.0f" % b for b in bands(x)), " ".join(flags))


KEYS = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])


def key_of(x):
    """Krumhansl key estimate from the whole-file chroma, with how far ahead of the runner-up it is."""
    m = x.mean(1)
    n = 16384
    w = np.hanning(n)
    f = np.fft.rfftfreq(n, 1 / SR)
    ok = (f > 60) & (f < 2000)
    pc = np.round(12 * np.log2(f[ok] / 440) + 9).astype(int) % 12
    c = np.zeros(12)
    for i in range(0, len(m) - n, n):
        S = np.abs(np.fft.rfft(m[i:i + n] * w))[ok]
        c += np.bincount(pc, S / (S.sum() + 1e-9), 12)
    sc = sorted(((np.corrcoef(np.roll(p, k), c)[0, 1], KEYS[k] + q) for k in range(12) for p, q in ((MINOR, "m"), (MAJOR, ""))), reverse=True)
    return "%s %.2f (then %s %.2f)" % (sc[0][1], sc[0][0], sc[1][1], sc[1][0])


def tempo_of(x, lo=60, hi=190):
    """Autocorrelation of the onset envelope."""
    m = x.mean(1)
    h = 441
    k = len(m) // h
    fr = np.stack([m[i * h:i * h + 1024] for i in range(k - 3)]) * np.hanning(1024)
    S = np.log1p(200 * np.abs(np.fft.rfft(fr, axis=1)))
    o = np.maximum(np.diff(S, axis=0), 0).sum(1)
    o -= o.mean()
    n = 1 << int(np.ceil(np.log2(len(o) * 2)))
    ac = np.fft.irfft(np.abs(np.fft.rfft(o, n)) ** 2)
    lags = np.arange(len(o))
    bpm = 6000.0 / np.maximum(lags, 1)
    ok = (bpm >= lo) & (bpm <= hi)
    best = lags[ok][np.argmax(ac[:len(o)][ok])]
    a, b, c = ac[best - 1:best + 2]
    return 6000.0 / (best + 0.5 * (a - c) / (a - 2 * b + c)), ac[best] / ac[0]


def music(files, look):
    for f in files:
        x = wavio.read_any(f)
        name = os.path.basename(f)
        l, r = x[:, 0], x[:, 1]
        low = np.abs(np.fft.rfft(l - r)), np.abs(np.fft.rfft(l + r))
        fr = np.fft.rfftfreq(len(x), 1 / SR)
        w = lambda a, b: 20 * np.log10(np.sqrt((low[0][(fr > a) & (fr < b)] ** 2).sum() / (low[1][(fr > a) & (fr < b)] ** 2).sum()))
        bpm, sure = tempo_of(x)
        sec = np.array_split(x, 16)
        print("%-20s %6.2fs lufs %5.1f pk %5.1f crest %4.1f corr %.2f side/mid <120 %.0f, >300 %.0f dB seam %.1f tempo %.1f (%.2f) key %s" % (
            name, len(x) / SR, loudness(x), to_db(peaks_of(x).max()), to_db(np.abs(x).max()) - to_db(np.sqrt(np.mean(x ** 2))),
            np.corrcoef(l, r)[0, 1], w(20, 120), w(300, 12000), seam(x), bpm, sure, key_of(x)))
        cent = 31.25 * 2.0 ** np.arange(10)
        P = low[1] ** 2 + low[0] ** 2
        o = np.array([10 * np.log10(P[(fr >= c / 1.414) & (fr < c * 1.414)].sum()) for c in cent])
        print("    octaves " + " ".join("%5.0f" % v for v in o - o[1]) + "   sixteenths " + " ".join("%.0f" % loudness(s) for s in sec))
        if look:
            os.makedirs(look, exist_ok=True)
            wavio.write_png(os.path.join(look, name + ".png"), wavio.spectrogram(x, 1500, 420, 28, 18000, -80))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    root = opts.get("dir", os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))
    files = sorted(glob.glob(os.path.join(root, "sfx", "*.wav")) + glob.glob(os.path.join(root, "music", "*.ogg")))
    if args:
        files = [f for f in files if any(os.path.basename(f).startswith(a) for a in args)]
    if "music" in opts:
        return music([f for f in files if f.endswith(".ogg")], opts.get("look"))
    pics = []
    print("%-24s %s" % ("", "bands: <60 60-250 250-1k 1-4k 4-10k 10k+ (dB of total)"))
    for f in files:
        x, line = row(f)
        print(line)
        if "look" in opts:
            pics.append(wavio.spectrogram(x))
    if pics:
        os.makedirs(opts["look"], exist_ok=True)
        for i in range(0, len(pics), 16):
            names = [os.path.basename(f) for f in files[i:i + 16]]
            p = os.path.join(opts["look"], "sheet_%02d.png" % (i // 16))
            wavio.sheet(p, pics[i:i + 16])
            print(p, " ".join(names))


if __name__ == "__main__":
    main()
