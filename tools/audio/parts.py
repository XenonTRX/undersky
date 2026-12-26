"""Reusable pieces of designed sound: thumps, cracks, metal, debris, whooshes, voices of the lift rock."""
import numpy as np
from dsp import *

# Lift rock always sings in D: tonal effects and music share a key so they never fight.
D = 36.708  # D1


def thump(f0, f1, t60, glide=0.03, punchy=1.6, n=None):
    """Low body: a sine falling from f0 to f1 through a little saturation."""
    n = n or secs(t60 * 1.1)
    f = f1 + (f0 - f1) * np.exp(-tt(n) / glide)
    return drive(sine(f) * decay(n, t60, 0.0012), punchy)


def crack(r, t60=0.03, lo=1500, hi=12000):
    """Broadband transient."""
    n = secs(max(t60 * 1.2, 0.01))
    return band_noise(n, r, lo, hi) * decay(n, t60, 0.0003) * 0.5


def burst(r, t60, lo, hi, attack=0.002, colour=None):
    n = secs(t60 * 1.1 + attack)
    x = band_noise(n, r, lo, hi) if colour is None else noise(n, r, colour)
    return x * decay(n, t60, attack) * 0.4


def swept_noise(r, n, fc, q=1.2, mode="bp", colour=-3.0):
    """Noise through a moving filter; fc is a curve."""
    x = svf(noise(n, r, colour), fc, q, mode)
    return x / (np.max(np.abs(x)) + 1e-9)


def metal(r, base, n, t60=0.5, count=14, spread=1.0, bright=0.5):
    """Struck sheet metal: inharmonic plate modes, higher ones dying faster."""
    k = np.arange(1, count + 1)
    fr = base * (k ** 1.33) * (1 + spread * r.uniform(-0.09, 0.09, count))
    dec = t60 * r.uniform(0.5, 1.15, count) / (1 + 0.16 * k * (1.4 - bright))
    amp = r.uniform(0.4, 1.0, count) / k ** (1.15 - bright * 0.7)
    x = modal(n, fr, dec, amp, r)
    return fades(x / np.max(np.abs(x)), 0.0004, 0.01)


def glass(r, n, base=2400, count=10, t60=0.25):
    """Bright brittle modes."""
    fr = base * r.uniform(0.7, 3.4, count)
    x = modal(n, fr, t60 * r.uniform(0.3, 1.2, count), r.uniform(0.3, 1, count), r)
    return fades(x / np.max(np.abs(x)), 0.0004, 0.01)


def scatter(r, dur, count, make, spread=2.0, fall=1.0):
    """Many small events, dense at first and thinning out. make(r) returns one of them."""
    n = secs(dur)
    out = np.zeros(n)
    for _ in range(count):
        at = r.beta(1, spread) * dur * 0.9
        s = make(r) * (1 - at / dur) ** fall * r.uniform(0.3, 1.0)
        i = secs(at)
        s = s[:n - i]
        out[i:i + len(s)] += s
    return out


def crackle(r, n, rate, lo=1200, hi=9000, power=2.5):
    """Electric or fire crackle: sparse impulses of very uneven size, band-limited."""
    k = max(int(n / SR * rate), 1)
    x = np.zeros(n)
    x[r.integers(0, n, k)] = r.standard_normal(k) * r.random(k) ** power
    x = eq(x, ("hp", lo, 0.7), ("lp", hi, 0.7), circ=True)
    return x / (np.max(np.abs(x)) + 1e-9)


VOWELS = {  # formant centre, bandwidth, gain dB
    "a": [(760, 90, 0), (1180, 110, -5), (2600, 160, -16), (3500, 220, -22)],
    "o": [(480, 80, 0), (850, 90, -7), (2550, 160, -26), (3400, 220, -30)],
    "u": [(340, 70, 0), (720, 90, -14), (2400, 160, -34), (3300, 220, -38)],
    "e": [(520, 80, 0), (1850, 120, -9), (2550, 160, -14), (3500, 220, -20)],
    "i": [(300, 60, 0), (2250, 130, -14), (3000, 180, -15), (3700, 220, -22)],
}


def formants(x, vowel, scale=1.0, circ=True, sharp=1.0):
    """Static vocal tract, frequency domain."""
    v = VOWELS[vowel]

    def h(f):
        out = np.zeros(len(f), dtype=complex)
        for i, (c, w, g) in enumerate(v):
            c = c * scale
            w = w * scale / sharp
            out += db(g) * (-1) ** i / (1 + 1j * (f - c) / (w / 2 + 0.03 * c) - 0) * (f > 0)
        return out
    return spectral(x, h, circ)


def rock_choir(n, r, notes, vowel="a", voices=5, vibrato=5.1, depth=0.006, breath=0.04, scale=1.0, circ=True, quant=True):
    """The lift rock singing: detuned glottal saws through a vowel, slow independent vibrato. Loops when quant."""
    T = n / SR
    out = np.zeros(n)
    for f0 in notes:
        for _ in range(voices):
            f = f0 * 2 ** (r.normal(0, 0.05) / 12)
            v = vibrato * r.uniform(0.85, 1.15)
            if quant:
                f, v = max(round(f * T), 1) / T, max(round(v * T), 1) / T
            curve_ = f * (1 + depth * np.sin(TAU * v * tt(n) + r.uniform(0, TAU)))
            curve_ *= f / curve_.mean()
            out += saw(curve_, start=r.random()) / np.sqrt(voices)
    out += noise(n, r) * breath * np.std(out) * 4
    y = formants(out, vowel, scale, circ)
    y = eq(y, ("lp", 5200, 0.6), circ=circ)
    return y / (np.max(np.abs(y)) + 1e-9)


def quant(f, n):
    """Nearest frequency that completes whole cycles in n samples."""
    T = n / SR
    return max(round(f * T), 1) / T


def explosion(r, size=1.0, dur=2.4, metalness=0.4, crackly=0.5):
    """Layered blast: click, sub drop, driven body, rolling noise that darkens, debris, room."""
    n = secs(dur)
    t = tt(n)
    f_sub = 34 / size ** 0.4
    sub = sine(f_sub + 95 * np.exp(-t / 0.045) + 26 * np.exp(-t / 0.3)) * decay(n, 1.1 * size + 0.3, 0.002)
    body = drive(noise(n, r, -4.5) * decay(n, 0.55 * size + 0.15, 0.001), 1.8)
    fc = 260 + 7000 * np.exp(-t / (0.09 * size)) + 1100 * np.exp(-t / (0.45 * size))
    roll = svf(noise(n, r, -1.5), fc, 0.7) * decay(n, 1.7 * size, 0.002) * (1 + 0.35 * wander(n, r, 9))
    roll = drive(roll, 1.5)
    out = sub * 1.25 + body * 0.5 + roll * 0.62
    out += np.pad(crack(r, 0.05, 900, 14000), (0, n))[:n] * 1.1
    if metalness:
        m = scatter(r, dur * 0.9, int(16 * metalness * size + 4), lambda q: metal(q, q.uniform(240, 900), secs(0.35), 0.3) * 0.5, 2.2)
        out[:len(m)] += m * metalness * 0.55
    if crackly:
        out += crackle(r, n, 90, 700, 7000) * decay(n, dur * 0.9, 0.05) * crackly * 0.5
    out = drive(out, 1.35)
    return reverb(out, 0.3, t60=1.6 * size, bright=0.25, lowcut=70, seed="field", predelay=0.02, size=2.2)


def impact(r, weight=1.0, dur=0.5):
    """Solid object against solid object."""
    n = secs(dur)
    return mix((thump(190, 62, 0.22 * weight, 0.02, 2.2), 0.9), (burst(r, 0.09, 180, 2600, 0.001), 1.0),
               (crack(r, 0.018), 0.7), (np.zeros(n), 0))
