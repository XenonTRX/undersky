"""Instruments, drum kit and mixing desk for the soundtrack.

Everything is laid on a circular tape exactly N samples long: tails, delays and reverbs that run past the end
come back in at the start, so tracks loop without a seam. Bus levels are set by measured loudness, not by guess.
"""
import re
import numpy as np
from dsp import *
from parts import VOWELS, formants, metal

# ------------------------------------------------------------------ harmony
PC = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "D#": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "Ab": 8, "G#": 8, "A": 9, "Bb": 10, "B": 11}
QUAL = {"": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7), "maj7": (0, 4, 7, 11), "maj9": (0, 4, 7, 11, 14), "m7": (0, 3, 7, 10), "m9": (0, 3, 7, 10, 14),
        "m11": (0, 3, 7, 10, 14, 17), "7": (0, 4, 7, 10), "9": (0, 4, 7, 10, 14), "13": (0, 4, 10, 14, 21), "7b9": (0, 4, 7, 10, 13), "7#9": (0, 4, 10, 15),
        "add9": (0, 4, 7, 14), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "69": (0, 4, 7, 9, 14), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "7sus4": (0, 5, 7, 10),
        "9sus4": (0, 5, 10, 14), "m7b5": (0, 3, 6, 10), "dim": (0, 3, 6), "maj7#11": (0, 4, 6, 11), "mM7": (0, 3, 7, 11), "madd9": (0, 3, 7, 14)}


def chord(name):
    """'Bbmaj9/D' -> (bass pitch class, [pitch classes])."""
    m = re.match(r"^([A-G][b#]?)([^/]*)(?:/([A-G][b#]?))?$", name)
    root = PC[m.group(1)]
    return PC[m.group(3)] if m.group(3) else root, [(root + i) % 12 for i in QUAL[m.group(2)]]


def voicings(names, centre=62, voices=4, transpose=0):
    """Voice-led chords: each picks the inversion that moves least from the last."""
    out, prev = [], None
    for name in names:
        bass, pcs = chord(name)
        pcs = [(p + transpose) % 12 for p in pcs]
        if len(pcs) > voices:  # the bass has the root, so upper voices drop it, then the fifth
            pcs = pcs[1:]
            if len(pcs) > voices:
                pcs = [p for i, p in enumerate(pcs) if i != 1]
        cands = []
        for start in range(len(pcs)):
            order = sorted(pcs, key=lambda p: (p - pcs[start]) % 12)
            for base in range(centre - 14, centre + 5):
                if base % 12 != order[0]:
                    continue
                v, last = [], base - 1
                for p in order:
                    n = last + 1 + (p - last - 1) % 12
                    v.append(n)
                    last = n
                k = 0
                while len(v) < voices:
                    v.append(v[k] + 12)
                    k += 1
                cands.append(sorted(v))
        def cost(v):
            c = 0.35 * abs(np.mean(v) - centre) + (2 if min(np.diff(v)) < 2 else 0)
            return c if prev is None else c + sum(abs(a - b) for a, b in zip(v, prev))
        prev = min(cands, key=cost)
        out.append(prev)
    return out


def bass_note(name, lo=33, transpose=0):
    """Chord's bass as a midi note in [lo, lo + 12)."""
    p = (chord(name)[0] + transpose) % 12
    return lo + (p - lo) % 12


# ------------------------------------------------------------------ pitched instruments: (midi, seconds, r, **) -> mono or stereo
def _st(l, r_):
    return np.stack([l, r_], 1)


def unison(f, n, voices, cents, r, width=1.0, wave=saw):
    """Detuned stack spread across the stereo field."""
    out = np.zeros((n, 2))
    pos = np.linspace(-1, 1, voices) if voices > 1 else np.zeros(1)
    for i, p in enumerate(pos):
        s = wave(f * 2 ** (p * cents / 1200 + r.normal(0, cents / 9000)), n, start=r.random())
        pan = p * width * (1 if i % 2 == 0 else -1)
        out[:, 0] += s * np.cos((pan + 1) * np.pi / 4)
        out[:, 1] += s * np.sin((pan + 1) * np.pi / 4)
    return out / np.sqrt(voices)


def pad(m, dur, r, a=0.6, rel=1.4, cents=13, voices=5, oct_=0.25):
    n = secs(dur + rel)
    f = midi(m)
    x = unison(f, n, voices, cents, r) + oct_ * unison(f * 2, n, 3, cents, r)
    return x * adsr(n, a, 1.5, 0.85, rel, secs(dur))[:, None]


def strings(m, dur, r, a=0.09, rel=0.35):
    """Bowed ensemble: saws with independent slow vibrato and a wooden box around them."""
    n = secs(dur + rel)
    out = np.zeros((n, 2))
    for i in range(5):
        f = midi(m) * 2 ** (r.normal(0, 5) / 1200) * (1 + 0.0035 * np.sin(TAU * r.uniform(4.8, 6) * tt(n) + r.uniform(0, 6)) * np.clip(tt(n) / 0.3, 0, 1))
        p = i / 4
        s = saw(f, start=r.random())
        out += _st(s * np.cos(p * np.pi / 2), s * np.sin(p * np.pi / 2))
    out = eq(out, ("peak", 290, 1.2, 3), ("peak", 1100, 1.5, -2), ("peak", 2600, 1.0, 3), ("lp", 5200, 0.7))
    return out * adsr(n, a, 0.4, 0.8, rel, secs(dur))[:, None]


def choir(m, dur, r, a=0.5, rel=1.2, vowel="a", voices=6, depth=0.006, scale=1.0):
    n = secs(dur + rel)
    out = np.zeros((n, 2))
    for i in range(voices):
        v = r.uniform(4.4, 5.6)
        f = midi(m) * 2 ** (r.normal(0, 7) / 1200) * (1 + depth * np.sin(TAU * v * tt(n) + r.uniform(0, 6)) * np.clip(tt(n) / 0.6, 0.2, 1))
        s = saw(f, start=r.random())
        p = i / max(voices - 1, 1)
        out += _st(s * np.cos(p * np.pi / 2), s * np.sin(p * np.pi / 2))
    out += r.standard_normal((n, 2)) * 0.10
    y = np.stack([formants(out[:, c], vowel, scale, circ=False) for c in range(2)], 1)
    y = eq(y, ("lp", 5500, 0.6))
    return y / (np.std(y) + 1e-9) * 0.4 * adsr(n, a, 1.0, 0.85, rel, secs(dur))[:, None]


def pluck(m, dur, r, bright=2600, dec=0.22, q=1.6, det=6, sub=0.3):
    """Filtered saw pluck for arps."""
    n = secs(max(dur, dec * 1.6))
    f = midi(m)
    x = saw(f, n, r.random()) + saw(f * 2 ** (det / 1200), n, r.random()) + sub * pulse(f / 2, n, 0.5)
    env = np.exp(-tt(n) / (dec * 0.45))
    return svf(x, 180 + f * 0.8 + bright * env, q) * decay(n, dec * 3, 0.002) * adsr(n, 0.001, 1, 1, 0.03)


def bass(m, dur, r, bright=900, dec=0.16, q=1.5, sub=0.8, grit=1.6, wide=False):
    """Mono synth bass: saw and square through a snapping filter, clean sine underneath."""
    n = secs(dur + 0.04)
    f = midi(m)
    x = saw(f, n, 0.25) + 0.6 * pulse(f * 1.003, n, 0.42)
    x = svf(x * 0.5, 90 + f + bright * np.exp(-tt(n) / dec), q)
    x = drive(x, grit) + sub * sine(f, n) * 0.8
    return x * adsr(n, 0.003, 0.3, 0.85, 0.035, secs(dur))


def reese(m, dur, r, lo=260, hi=1100, rate=0.7, cents=22, grit=2.2):
    """Phasing detuned saws, rolled by a slow filter: the sound of being followed."""
    n = secs(dur + 0.06)
    f = midi(m)
    x = sum(saw(f * 2 ** (c / 1200), n, r.random()) for c in (-cents, 0, cents * 0.86)) / 3
    x += 0.35 * saw(f * 2 * 2 ** (cents * 0.6 / 1200), n, r.random())
    lfo = 0.5 - 0.5 * np.cos(TAU * rate * tt(n))
    y = drive(svf(x, lo * (hi / lo) ** lfo, 1.4), grit)
    s = sine(f, n)
    y = hp(y, 95) + 0.75 * s
    return y * adsr(n, 0.006, 0.5, 0.95, 0.05, secs(dur))


def sub808(m, dur, r, glide_from=None, dec=0.9, grit=1.7):
    n = secs(dur + 0.05)
    f1 = midi(m)
    f0 = midi(glide_from) if glide_from is not None else f1 * 2.2
    k = 0.06 if glide_from is not None else 0.014
    f = f1 + (f0 - f1) * np.exp(-tt(n) / k)
    x = sine(f) * np.exp(-tt(n) / dec)
    return drive(x, grit) * adsr(n, 0.002, 1, 1, 0.045, secs(dur))


def upright(m, dur, r):
    """Plucked double-bass-ish: FM body with a finger on it."""
    n = secs(dur + 0.09)
    f = midi(m)
    t = tt(n)
    x = np.sin(TAU * f * t + (1.9 * np.exp(-t / 0.07) + 0.35 * np.exp(-t / 0.5)) * np.sin(TAU * f * t)) + 0.35 * np.sin(TAU * 2 * f * t) * np.exp(-t / 0.25)
    thumb = band_noise(n, r, 500, 2600) * decay(n, 0.02, 0.001) * 0.25
    return (drive(x * np.exp(-t / 0.55), 1.2) + thumb) * adsr(n, 0.003, 1, 1, 0.08, secs(dur))


def rhodes(m, dur, r, vel=0.8):
    n = secs(dur + 0.35)
    f, t = midi(m), tt(n)
    body = np.sin(TAU * f * t + (1.3 * vel * np.exp(-t / 0.6) + 0.15) * np.sin(TAU * f * t))
    tine = np.sin(TAU * f * t + 0.8 * vel * np.exp(-t / 0.12) * np.sin(TAU * f * 14.03 * t)) * np.exp(-t / 0.25)
    x = (body * 0.85 + tine * 0.28) * np.exp(-t / (1.9 * (60 / max(m, 40)) ** 1.5))
    return lp(drive(x, 1.15, 0.12), 4300, 0.6) * adsr(n, 0.002, 1, 1, 0.3, secs(dur)) * vel


def bell(m, dur, r, ratio=3.5, index=2.0, dec=2.2):
    n = secs(max(dur, dec))
    f, t = midi(m), tt(n)
    x = np.sin(TAU * f * t + index * np.exp(-t / (dec * 0.16)) * np.sin(TAU * f * ratio * t))
    x += 0.3 * np.sin(TAU * f * 2.003 * t + 0.6 * index * np.exp(-t / (dec * 0.08)) * np.sin(TAU * f * 2 * ratio * t)) * np.exp(-t / (dec * 0.2))
    return x * decay(n, dec, 0.002)


def mallet(m, dur, r, dec=0.55):
    """Vibraphone/marimba bar."""
    n = secs(max(dec * 1.2, dur))
    f = midi(m)
    return modal(n, [f, f * 3.98, f * 9.1], [dec, dec * 0.35, dec * 0.12], [1, 0.32, 0.12]) + band_noise(n, r, 900, 4000) * decay(n, 0.012, 0.0005) * 0.12


def pizz(m, dur, r, dec=0.35, damp=2600):
    """Karplus-Strong string: a noise burst round a tuned delay."""
    n = secs(max(dec * 1.3, dur))
    f = midi(m)
    ex = np.zeros(n)
    k = max(int(SR / f), 8)
    ex[:k] = lp(r.standard_normal(k), 5000)
    fb = 10 ** (-3 / (dec * 1.6 * f))
    y = convolve(ex, comb_ir(1 / f, fb, damp * 2, n))[:n]
    y = eq(y, ("hp", 90, 0.7), ("peak", 420, 1.0, 3), ("lp", damp * 2, 0.7))
    return y / np.max(np.abs(y)) * decay(n, dec * 2.6, 0.001)


def chug(m, dur, r, mute=True):
    """Palm-muted power chord through an amp that should have been retired."""
    n = secs(dur + 0.05)
    f, t = midi(m), tt(n)
    out = []
    for ch in range(2):  # double tracked
        x = sum(a * saw(f * k * 2 ** (r.normal(0, 4) / 1200), n, r.random()) for k, a in ((1, 1), (1.4983, 0.8), (2, 0.5)))
        x *= np.exp(-t / (0.10 if mute else 1.4))
        x = lp(hp(x, 110), 2600 if mute else 4200)
        x += band_noise(n, r, 1500, 5000) * decay(n, 0.015, 0.001) * 0.3
        out.append(x)
    y = drive(_st(*out), 7.0)
    y = eq(y, ("hp", 85, 0.8), ("peak", 130, 1.1, 4), ("peak", 480, 0.8, -4), ("peak", 2100, 0.9, 4), ("lp", 4300, 0.9), ("lp", 5600, 0.7))
    return y * adsr(n, 0.002, 1, 1, 0.045, secs(dur))[:, None] * 0.5


def brass(m, dur, r, bright=3000, a=0.05):
    n = secs(dur + 0.2)
    x = unison(midi(m), n, 4, 11, r, 0.7) + 0.35 * unison(midi(m - 12), n, 2, 8, r, 0.3)
    e = adsr(n, a, 0.35, 0.6, 0.18, secs(dur))
    return svf(x, 180 + midi(m) * 0.5 + bright * e ** 1.6, 1.0) * e[:, None]


def supersaw(m, dur, r, bright=6500, voices=7, cents=19, rel=0.25):
    n = secs(dur + rel)
    x = unison(midi(m), n, voices, cents, r) + 0.3 * unison(midi(m - 12), n, 3, 9, r, 0.4)
    e = adsr(n, 0.006, 0.5, 0.75, rel, secs(dur))
    return lp(hp(x, 140), bright, 0.7) * e[:, None]


def stab(notes, dur, r, bright=3800, dec=0.18):
    n = secs(dur + 0.12)
    x = sum(unison(midi(m), n, 4, 14, r) for m in notes) / np.sqrt(len(notes))
    e = np.exp(-tt(n) / dec)
    return svf(x, 250 + bright * e, 1.3) * (e * adsr(n, 0.002, 1, 1, 0.08))[:, None]


# ------------------------------------------------------------------ singing lines: one continuous oscillator per phrase
def line(notes, s16, r, tone="soft", glide=0.045, vib=0.0045, bright=2400, tail=0.5, legato=0.96):
    """notes: [(step16, length16, midi, vel)] rising in time. One voice glides through them. Returns (audio, start step)."""
    t0 = notes[0][0]
    n = int((notes[-1][0] + notes[-1][1] - t0) * s16) + secs(tail)
    target = np.zeros(n)
    amp = np.zeros(n)
    age = np.zeros(n)
    for i, (s, l, m, v) in enumerate(notes):
        a = int((s - t0) * s16)
        b = n if i == len(notes) - 1 else int((notes[i + 1][0] - t0) * s16)
        off = min(int((s + l * legato - t0) * s16), n)
        target[a:b] = m
        e = np.exp(-tt(b - a) * 0.9) * 0.3 + 0.7
        k = min(secs(0.012), b - a)
        e[:k] *= np.linspace(0.25, 1, k)
        if off < b:
            e[off - a:] *= np.exp(-tt(b - off) / 0.07)
        amp[a:b] = e * v
        age[a:b] = tt(b - a)
    # Exponential glide between notes, in semitones.
    c = np.exp(-1 / (glide * SR / 3))
    g = np.empty(n)
    y = target[0]
    tl = target.tolist()
    out = []
    for v in tl:
        y = v + (y - v) * c
        out.append(y)
    g[:] = out
    g += vib * 12 / np.log(2) * np.sin(TAU * 5.3 * tt(n)) * np.clip((age - 0.16) / 0.35, 0, 1)
    amp = smooth(amp, 7)
    amp[-secs(0.01):] *= np.linspace(1, 0, secs(0.01))
    f = midi(g)
    if tone == "soft":  # round, hollow, a little breath
        x = _st(tri(f) + 0.35 * pulse(f, width=0.35), tri(f, start=0.1) + 0.35 * pulse(f * 1.002, width=0.35, start=0.2))
        x = svf(x, np.clip(f * 2.2 + bright * amp, 100, 9000), 0.8)
    elif tone == "saw":
        x = sum(_st(saw(f * 2 ** (d / 1200), start=r.random()) * (1 - p), saw(f * 2 ** (d / 1200), start=r.random()) * p) for d, p in ((-13, 0.2), (-5, 0.65), (4, 0.35), (12, 0.8)))
        x = x + 0.4 * _st(*[pulse(f * 0.5, width=0.5)] * 2)
        x = svf(x * 0.5, np.clip(f * 1.5 + bright * (0.35 + 0.65 * amp), 100, 12000), 1.1, drive=0.4)
    elif tone == "voice":  # the rock: no words, no lungs
        x = np.zeros((n, 2))
        for i in range(6):
            w = 1 + 0.004 * wander(n, r, 3.0)
            s = saw(f * 2 ** (r.normal(0, 6) / 1200) * w, start=r.random())
            x += _st(s * np.cos(i / 5 * np.pi / 2), s * np.sin(i / 5 * np.pi / 2))
        x += r.standard_normal((n, 2)) * 0.12
        a = np.stack([formants(x[:, c_], "a", 1.0, False) for c_ in range(2)], 1)
        u = np.stack([formants(x[:, c_], "u", 1.0, False) for c_ in range(2)], 1)
        w = np.clip(0.5 + 0.5 * wander(n, r, 0.5), 0, 1)[:, None]
        x = a / np.std(a) * w + u / np.std(u) * (1 - w)
    elif tone == "talk":  # formant-swept saw, all swagger
        s = saw(f, start=0.1) + 0.5 * saw(f * 0.5) + 0.5 * saw(f * 1.004)
        s = drive(lp(s * 0.5, 5000), 1.6)
        mouth = np.clip(age / 0.16, 0, 1)
        f1 = 330 + 430 * np.sin(np.pi * mouth * 0.75)
        f2 = 780 + 1000 * mouth
        y = svf(s, f1, 5, "bp") + 0.65 * svf(s, f2, 7, "bp") + 0.18 * svf(s, 2700.0, 6, "bp")
        x = _st(y, y)
    else:
        raise ValueError(tone)
    return x * amp[:, None], t0


# ------------------------------------------------------------------ drums: (r) -> mono
def kick(r, f=48, click=0.5, t60=0.42, punchy=2.4, knock=1.0):
    n = secs(t60 * 1.15)
    t = tt(n)
    fr = f * (1 + 5.5 * knock * np.exp(-t / 0.0065) + 1.5 * np.exp(-t / 0.032))
    x = drive(sine(fr) * decay(n, t60, 0.0008, 0.9), punchy)
    c = band_noise(n, r, 1800, 9000) * decay(n, 0.012, 0.0002) * click * 0.5
    return fades(x + c, 0.0003, 0.01)


def snare(r, f=186, t60=0.2, tone=0.6, snap=1.0, lo=1100, hi=9500, room=0.18):
    n = secs(t60 * 1.6 + 0.05)
    t = tt(n)
    body = sine(f * (1 + 0.7 * np.exp(-t / 0.009))) * decay(n, 0.13, 0.0006) + 0.55 * sine(f * 1.78 * (1 + 0.3 * np.exp(-t / 0.01))) * decay(n, 0.09, 0.0006)
    wires = band_noise(n, r, lo, hi) * (0.7 * decay(n, t60, 0.0008) + 0.3 * decay(n, t60 * 1.6, 0.004))
    x = body * tone + wires * 0.33 * snap + band_noise(n, r, 2500, 12000) * decay(n, 0.014, 0.0002) * 0.45
    return reverb(drive(x, 1.7), room, t60=0.35, bright=0.6, lowcut=250, seed="drumroom", stereo=False)


def clap(r, t60=0.2):
    n = secs(0.36)
    x = np.zeros(n)
    for at in (0, 0.0105, 0.021, 0.0305):
        i = secs(at + r.uniform(0, 0.0015))
        d = 0.016 if at < 0.03 else t60
        x[i:] += (band_noise(n, r, 850, 5500) * decay(n, d, 0.0004))[:n - i]
    return reverb(eq(x * 0.35, ("peak", 1250, 1.2, 5)), 0.2, t60=0.4, bright=0.6, lowcut=300, seed="drumroom", stereo=False)


_HAT = np.array([2.0, 3.0, 4.16, 5.43, 6.79, 8.21]) * 1.0


def hat(r, t60=0.06, base=1010, lo=6500):
    n = secs(t60 * 1.3 + 0.01)
    m = sum(np.sign(np.sin(TAU * base * k * tt(n) + r.uniform(0, 6))) for k in _HAT)
    x = m * 0.10 + r.standard_normal(n) * 0.35
    x = eq(x, ("hp", lo, 0.9), ("hp", lo * 0.7, 0.7), ("lp", 14500, 0.7))
    return x * decay(n, t60, 0.0008)


def ride(r, t60=0.9, ping=1.0):
    n = secs(t60)
    fr = 420 * np.array([1, 2.07, 3.41, 4.9, 6.3, 7.77, 9.3, 11.2, 13.9, 17.1, 21.0]) * r.uniform(0.99, 1.01, 11)
    x = modal(n, fr, t60 * np.linspace(0.8, 1.0, 11), [0.05, 0.1, 0.25, 0.4, 0.6, 0.8, 1, 0.9, 0.8, 0.6, 0.4], r) * 0.14
    x += band_noise(n, r, 5000, 13000) * decay(n, t60 * 0.7, 0.001) * 0.1 + modal(n, [3150 * ping], [0.12], [0.3], r)
    return hp(x, 1800)


def crash(r, t60=2.4):
    n = secs(t60)
    fr = r.uniform(900, 11000, 60)
    x = modal(n, fr, t60 * r.uniform(0.3, 0.9, 60), r.uniform(0.2, 1, 60), r) * 0.06
    x += band_noise(n, r, 2500, 15000) * (0.5 * decay(n, t60 * 0.8, 0.002) + 0.5 * decay(n, 0.3, 0.001)) * 0.35
    return hp(x, 700)


def tom(r, f=95, t60=0.4):
    n = secs(t60 * 1.2)
    x = sine(f * (1 + 0.8 * np.exp(-tt(n) / 0.02))) * decay(n, t60, 0.001)
    return drive(x + band_noise(n, r, 300, 3000) * decay(n, 0.04, 0.0005) * 0.25, 1.9)


def rim(r, f=1720):
    n = secs(0.06)
    return modal(n, [f, f * 0.31, f * 1.62], [0.035, 0.05, 0.02], [1, 0.8, 0.5]) + band_noise(n, r, 2000, 8000) * decay(n, 0.008, 0.0002) * 0.4


def snap(r):
    n = secs(0.16)
    return eq(band_noise(n, r, 1100, 7000) * (decay(n, 0.02, 0.0003) + 0.25 * decay(n, 0.13, 0.002)), ("peak", 2100, 2.2, 8)) * 0.4


def shaker(r, t60=0.07):
    n = secs(t60 * 1.5)
    return band_noise(n, r, 5200, 12500) * np.sin(np.linspace(0, np.pi, n)) ** 1.6 * np.exp(-tt(n) / t60) * 0.5


def tick(r, f=5200):
    n = secs(0.03)
    return modal(n, [f, f * 1.47], [0.02, 0.012], [1, 0.6]) + band_noise(n, r, 4000, 12000) * decay(n, 0.005, 0.0002) * 0.4


def riser(dur, r, lo=300, hi=9000, tone=None):
    """Noise (and optionally a tone) climbing to a cut-off."""
    n = secs(dur)
    k = tt(n) / dur
    fc = lo * (hi / lo) ** (k ** 1.3)
    x = np.stack([svf(noise(n, r, -1), fc, 1.6, "bp") for _ in range(2)], 1) * (0.05 + k[:, None] ** 2.2)
    if tone is not None:
        s = saw(midi(tone) * 2 ** (k ** 1.5 * 2)) + saw(midi(tone) * 1.007 * 2 ** (k ** 1.5 * 2))
        x += (lp(s, 3500) * k ** 2 * 0.25)[:, None]
    return fades(x, 0.01, 0.006)


def downer(dur, r):
    n = secs(dur)
    fc = 7000 * np.exp(-tt(n) / (dur * 0.22)) + 130
    return np.stack([svf(noise(n, r, -1), fc, 1.0) for _ in range(2)], 1) * decay(n, dur, 0.004)[:, None]


def boom(r, f=34, dur=2.2):
    n = secs(dur)
    return drive(sine(f * (1 + 2.6 * np.exp(-tt(n) / 0.05))) * decay(n, dur, 0.002), 1.8)


VEL = {"X": 1.0, "x": 0.8, "o": 0.55, "-": 0.32, "'": 0.18}


def _smooth(want):
    """Nearest whole number with no prime factor above 7: whole-tape FFTs are several times faster."""
    def ok(n):
        for p in (2, 3, 5, 7):
            while n % p == 0:
                n //= p
        return n == 1
    return min((n for n in range(int(want * 0.96), int(want * 1.04)) if ok(n)), key=lambda n: abs(n - want))


# ------------------------------------------------------------------ the desk
class Track:
    """bpm is snapped so a 16th is a whole number of samples; N = bars * bar exactly."""

    def __init__(self, name, bpm, bars, swing=0.0, lufs=-16.0, tilt=0.0):
        self.name, self.bars, self.swing, self.lufs, self.tilt = name, bars, swing, lufs, tilt
        self.s16 = _smooth(SR * 60 / bpm / 4)
        self.bpm = SR * 60 / self.s16 / 4
        self.bar = self.s16 * 16
        self.N = self.bar * bars
        self.r = rng("track-" + name)
        self.buses = {}
        self.kicks = {False: [], True: []}
        self.cache = {}
        self.scene = None  # [(bar, dB)]: the shape of the whole piece

    def sec(self, steps):
        return steps * self.s16 / SR

    def bus(self, name, lu, hi=False, rev=0.0, dly=0.0, duck=0.0, eq=None, width=None, automation=None, sweep=None):
        """lu: loudness this bus is set to. hi: belongs to the intensity stem. sweep: (cutoff curve per bar, q)."""
        self.buses[name] = dict(events=[], lu=lu, hi=hi, rev=rev, dly=dly, duck=duck, eq=eq, width=width, automation=automation, sweep=sweep)

    def put(self, bus, step, a, gain=1.0, pan=0.0, nudge=0.0):
        """Lay audio at a 16th step (float allowed), wrapping round the end of the tape."""
        g = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414 if np.ndim(a) == 1 else np.array([min(1, 1 - pan), min(1, 1 + pan)])
        sw = self.swing if int(np.floor(step)) % 2 == 1 else 0.0
        i = int(round((step + sw) * self.s16 + nudge * SR)) % self.N
        self.buses[bus]["events"].append((i, a, (g * gain).astype(np.float32)))

    def _tape(self, events):
        """Lay a bus down. One at a time: a whole track of float buffers would not fit next to everyone else's work."""
        x = np.zeros((self.N, 2), dtype=np.float32)
        for i, a, g in events:
            a = np.asarray(a, dtype=np.float32)
            a = a[:, None] * g if a.ndim == 1 else a * g
            while len(a):
                k = min(len(a), self.N - i)
                x[i:i + k] += a[:k]
                a = a[k:]
                i = 0
        return x

    def note(self, bus, step, fn, m, dur16, vel=1.0, pan=0.0, legato=1.0, **kw):
        key = (fn.__name__, m, round(dur16 * legato, 3), tuple(sorted(kw.items())))
        if key not in self.cache:
            self.cache[key] = fn(m, self.sec(dur16) * legato, rng("%s%s" % (self.name, key)), **kw).astype(np.float32)
        self.put(bus, step, self.cache[key], vel, pan)

    def chords(self, bus, start_bar, names, voices, fn, bars_each=1.0, vel=1.0, hold=1.0, pattern=None, **kw):
        """Sustained, or struck on a 16-step pattern of (step, length, vel)."""
        for i, v in enumerate(voices):
            at = (start_bar + i * bars_each) * 16
            hits = pattern or [(0, 16 * bars_each * hold, 1.0)]
            for s, l, g in hits:
                for j, m in enumerate(v):
                    self.note(bus, at + s, fn, m, l, vel * g / np.sqrt(len(v)), 0.0, **kw)

    def drum(self, bus, make, pattern, bars, gain=1.0, pan=0.0, variants=4, is_kick=False, human=0.0015, **kw):
        """pattern: 16 chars (or multiples) from VEL, '.' rests; repeats over `bars` (iterable of bar numbers)."""
        pattern = pattern.replace(" ", "")
        key = (make.__name__, tuple(sorted(kw.items())))
        if key not in self.cache:
            self.cache[key] = [make(rng("%s%s%d" % (self.name, key, v)), **kw) for v in range(variants)]
        hits = self.cache[key]
        bars = list(bars)
        for i, b in enumerate(bars):
            seg = pattern[(i * 16) % len(pattern):(i * 16) % len(pattern) + 16]
            for s, c in enumerate(seg):
                if c in VEL:
                    v = VEL[c] * (1 + self.r.normal(0, 0.05))
                    self.put(bus, b * 16 + s, hits[self.r.integers(0, variants)], gain * v, pan, abs(self.r.normal(0, human)))
                    if is_kick:
                        self.kicks[self.buses[bus]["hi"]].append((b * 16 + s, min(v, 1.0)))

    def sing(self, bus, notes, gain=1.0, pan=0.0, **kw):
        a, at = line(notes, self.s16, self.r, **kw)
        self.put(bus, at, a, gain, pan)

    # -------------------------------------------------------------- mixdown
    def _duck(self, hi, depth, release=0.17):
        """Sidechain shape: dips with every kick, back up in time for the off-beat."""
        d = np.zeros(self.N)
        L = secs(release * 2.2)
        t = tt(L)
        shape = np.exp(-((t / release) ** 1.7))
        k = secs(0.004)
        for step, v in self.kicks[False] + (self.kicks[True] if hi else []):
            i = int(round(step * self.s16)) - k
            idx = np.arange(i, i + L) % self.N
            d[idx] = np.maximum(d[idx], shape * v)
        return 1 - depth * smooth(d, 5, circ=True)

    def _curve(self, points, exp=False):
        """[(bar, value), ...] -> per-sample curve, wrapping from the last point to the first."""
        p = sorted(points)
        xs = np.array([b * self.bar for b, _ in p] + [p[0][0] * self.bar + self.N], dtype=float)
        ys = np.array([v for _, v in p] + [p[0][1]], dtype=float)
        i = np.arange(self.N, dtype=float)
        i = np.where(i < xs[0], i + self.N, i)
        return np.exp(np.interp(i, xs, np.log(ys))) if exp else np.interp(i, xs, ys)

    def mixdown(self, space=None, echo=3, echo_fb=0.42, verbose=False):
        """-> (base, hi) stems, N x 2, mastered together: same gain curve, so base + hi never clips."""
        space = space or dict(t60=1.8, bright=0.5, seed="hall", predelay=0.018, size=1.5)
        blank = lambda: {hi: np.zeros((self.N, 2), dtype=np.float32) for hi in (False, True)}
        stems, rev, dly = blank(), blank(), blank()
        for name, b in self.buses.items():
            x = self._tape(b.pop("events"))
            if not np.any(x):
                raise RuntimeError("%s: bus %s is empty" % (self.name, name))
            if b["sweep"]:
                fc, q = b["sweep"]
                pre = min(secs(0.6), self.N)
                fc = self._curve(fc, exp=True)
                x = svf(np.concatenate([x[-pre:], x]), np.concatenate([fc[-pre:], fc]), q)[pre:].astype(np.float32)
            if b["eq"]:
                x = eq(x, *b["eq"], circ=True)
            if b["width"] is not None:
                m, s = x.mean(1), (x[:, 0] - x[:, 1]) * 0.5 * b["width"]
                x = np.stack([m + s, m - s], 1)
            g = db(b["lu"] - loudness(x, circ=True))
            x = x * g
            if b["automation"]:
                x = x * self._curve(b["automation"])[:, None]
            if b["duck"]:
                x = x * self._duck(b["hi"], b["duck"])[:, None]
            x = x.astype(np.float32, copy=False)
            stems[b["hi"]] += x
            if b["rev"]: rev[b["hi"]] += x * np.float32(b["rev"])
            if b["dly"]: dly[b["hi"]] += x * np.float32(b["dly"])
            if verbose:
                print("   bus %-10s %+.1f dB" % (name, 20 * np.log10(g)))
        for hi in stems:
            if np.any(dly[hi]):
                ir = np.zeros((min(self.s16 * echo * 9, self.N), 2))
                for k in range(1, 9):  # ping-pong, each repeat quieter
                    ir[self.s16 * echo * k, k % 2] = echo_fb ** (k - 1)
                e = convolve(dly[hi], ir, circ=True)
                e = eq(e, ("hp", 320, 0.7), ("lp", 3800, 0.7), circ=True)
                stems[hi] += e
                rev[hi] += e * 0.25
            if np.any(rev[hi]):
                w = convolve(rev[hi], reverb_ir(**space), circ=True)
                stems[hi] += eq(w, ("hp", 180, 0.7), circ=True)
        self.cache.clear()
        del rev, dly
        if self.scene:
            g = db(smooth(self._curve(self.scene), 40, circ=True)).astype(np.float32)[:, None]
            stems = {hi: x * g for hi, x in stems.items()}
        return self._master(stems[False], stems[True])

    # Octave-band balance of a full modern mix (dB), centre frequencies 31 Hz .. 16 kHz.
    TARGET = [-18.0, 0.0, -0.5, -4.0, -7.0, -9.5, -12.0, -15.5, -20.0, -28.0]

    def _master(self, base, hi):
        full = base + hi
        cent = 31.25 * 2.0 ** np.arange(10)
        X = np.abs(np.fft.rfft(full.mean(1))) ** 2 + np.abs(np.fft.rfft((full[:, 0] - full[:, 1]) / 2)) ** 2
        f = np.fft.rfftfreq(self.N, 1 / SR)
        lv = np.array([10 * np.log10(X[(f >= c / 1.414) & (f < c * 1.414)].sum() + 1e-12) for c in cent])
        want = np.array(self.TARGET) + self.tilt * (np.arange(10) - 4.5)
        d = want - lv
        d -= np.average(d, weights=[0.3, 1, 1, 1, 1, 1, 1, 1, 0.7, 0.3])
        corr = np.clip(d * 0.75, -5, 5)
        self.eq_applied = corr

        def tone(fr):
            g = np.interp(np.log2(np.maximum(fr, 5)), np.log2(cent), corr)
            return db(g) * response("hp", 27, 0.7)(fr)
        base, hi = (spectral(s, tone, circ=True) for s in (base, hi))
        # Low end in mono.
        out = []
        for s in (base, hi):
            m, sd = s.mean(1), hp((s[:, 0] - s[:, 1]) * 0.5, 130, circ=True)
            out.append(np.stack([m + sd, m - sd], 1))
        base, hi = out
        full = base + hi
        # Glue: gentle bus compression driven by the full mix, applied to both stems alike.
        lvl = loudness(full, circ=True)
        e = 10 * np.log10(np.maximum(smooth((full ** 2).sum(1), 60, True), 1e-10))
        over = np.maximum(e - (lvl + 2.0), 0)
        glue = db(-smooth(over * 0.4, 30, True))
        base, hi = base * glue[:, None], hi * glue[:, None]
        self.limited = 0.0
        for _ in range(3):
            g = db(self.lufs - loudness(base + hi, circ=True))
            base, hi = base * g, hi * g
            need = np.maximum(np.maximum(peaks_of(base + hi), peaks_of(base)), peaks_of(hi) * 0.9)
            lim = limit_gain(need, db(-1.2), 4.0, 90.0, circ=True)[:, None]
            base, hi = (base * lim).astype(np.float32), (hi * lim).astype(np.float32)
            self.limited += 20 * np.log10(lim.min())
        return base, (hi if np.any(hi) else None)
