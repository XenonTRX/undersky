"""Radio babble: nobody speaks English on this frequency, but everybody sounds like themselves.
Each file is a syllable or two of formant synthesis. Sfx.babble() strings them into a line.
Pitch from Db.CHARACTERS is baked in, so play these at pitch 1."""
from parts import *
from registry import sfx

BASE = 158.0  # Hz at pitch 1.0

# pitch: Db value. tract: vocal tract scale (small animal = high formants). growl: amplitude roughness (depth, Hz).
# sub: period doubling (gravel). breath: noise in the voice. bend: contour size in semitones. low: radio high-pass.
CAST = {
    "juno": dict(pitch=1.12, tract=1.08, growl=(0.22, 27), sub=0.0, breath=0.10, bend=3.5, pace=1.0, low=230, tilt=2600),
    "bram": dict(pitch=0.72, tract=0.93, growl=(0.45, 38), sub=0.35, breath=0.16, bend=2.0, pace=1.0, low=130, tilt=1800),
    "sable": dict(pitch=1.30, tract=1.22, growl=(0.92, 46), sub=0.6, breath=0.22, bend=0.8, pace=0.92, low=330, tilt=3400),
    "pip": dict(pitch=1.55, tract=1.34, growl=(0.0, 30), sub=0.0, breath=0.07, bend=6.5, pace=0.78, low=300, tilt=3600),
    "isolde": dict(pitch=1.38, tract=1.18, growl=(0.12, 17), sub=0.0, breath=0.08, bend=5.0, pace=0.95, low=240, tilt=2700, bubbles=True),
    "vesper": dict(pitch=1.02, tract=1.04, growl=(0.10, 24), sub=0.0, breath=0.24, bend=2.2, pace=1.12, low=200, tilt=2200),
    "thorne": dict(pitch=0.62, tract=0.84, growl=(0.55, 31), sub=0.55, breath=0.12, bend=1.8, pace=1.12, low=100, tilt=1700),
    "rook": dict(pitch=0.55, tract=0.78, growl=(0.62, 23), sub=0.75, breath=0.20, bend=3.2, pace=1.3, low=85, tilt=1600, hiss=True),
    "dispatch": dict(pitch=0.95, tract=1.0, growl=(0.06, 30), sub=0.0, breath=0.06, bend=0.9, pace=0.74, low=420, tilt=3000, clipped=True),
}
LOCUS = {"b": (300, 800, 2200), "d": (300, 1700, 2700), "g": (280, 2100, 2400), "m": (260, 1000, 2100), "n": (260, 1500, 2500),
         "w": (320, 650, 2200), "y": (290, 2250, 2950), "r": (330, 1150, 1600), "k": (300, 2000, 2500)}
# (consonant, vowel, vowel it slides to, seconds, contour start -> end in units of bend)
WORDS = [
    [("b", "a", "e", 0.17, 0.2, -0.4)],
    [("d", "o", "u", 0.11, -0.2, 0.3), ("n", "a", "a", 0.14, 0.6, -0.5)],
    [("w", "e", "i", 0.18, -0.4, 0.9)],
    [("g", "a", "o", 0.11, 0.5, 0.1), ("y", "o", "a", 0.13, -0.1, -0.8)],
]


def syllable(r, c, cons, v1, v2, dur, p0, p1):
    n = secs(dur * c["pace"])
    t = tt(n) / (n / SR)
    f0 = BASE * c["pitch"]
    arc = p0 + (p1 - p0) * t + 0.5 * np.sin(np.pi * t)
    f = f0 * 2 ** (c["bend"] * arc / 12) * (1 + 0.006 * wander(n, r, 25))
    # Voice source: a saw is close enough to a glottal flow derivative; doubling adds gravel.
    src = saw(f, start=0.2)
    if c["sub"]:
        src = src * (1 - 0.4 * c["sub"]) + c["sub"] * saw(f * 0.5, start=0.1)
    depth, rate = c["growl"]
    am = 1 - depth * (0.5 + 0.5 * np.sin(TAU * phase_of(rate * (1 + 0.25 * wander(n, r, 9))))) ** 1.5
    air = noise(n, r) * c["breath"] * (0.5 + 0.5 * np.abs(src))
    src = lp(src, c["tilt"], 0.6) * am + air
    # Formants travel locus -> vowel -> vowel.
    k = c["tract"]
    on = {"w": 0.06, "y": 0.06, "r": 0.05}.get(cons, 0.032)
    out = np.zeros(n)
    tail_src = np.concatenate([src, np.zeros(1)])[:n]
    for i in range(4):
        a, b = VOWELS[v1][i], VOWELS[v2][i]
        start = LOCUS[cons][i] if i < 3 else 3400
        path = curve(n, [(0, start), (on, a[0]), (n / SR * 0.55, a[0]), (n / SR, 0.35 * a[0] + 0.65 * b[0])]) * k
        gain = curve(n, [(0, db(a[2])), (n / SR, db(0.35 * a[2] + 0.65 * b[2]))])
        out += (-1) ** i * svf(tail_src, np.minimum(path, 9000), path / (a[1] * 1.5 * k), "bp") * gain
    if cons in "mn":
        k2 = np.clip((tt(n) - 0.045) / 0.02, 0, 1)
        out = lp(tail_src, 380 * k, 1.5) * 0.5 * (1 - k2) + out * k2
    env = curve(n, [(0, 0), (0.012, 1), (n / SR * 0.6, 0.9), (n / SR - 0.004, 0.0), (n / SR, 0)]) ** (0.7 if c.get("clipped") else 1.0)
    y = out * env
    if cons in "bdgk":
        pop = burst(r, 0.018, *{"b": (250, 1400), "d": (1800, 6000), "g": (900, 3200), "k": (1200, 4000)}[cons], 0.0005)
        y = mix((pop * np.std(out) * 2.2, 0.8), (y, 1.0, 0.007))
    return y


def babble(r, name, v):
    c = CAST[name]
    y, at = [], 0.0
    for w in WORDS[v]:
        s = syllable(r, c, *w)
        y.append((s, 1.0, at))
        at += len(s) / SR * (0.9 if not c.get("clipped") else 1.0)
    y = mix(*y)
    if c.get("bubbles"):
        n = len(y)
        b = np.zeros(n + secs(0.1))
        for _ in range(9):
            m = secs(r.uniform(0.018, 0.04))
            i = r.integers(0, n - 200)
            f = r.uniform(420, 1100) * 2 ** (1.1 * tt(m) / (m / SR))
            b[i:i + m] += sine(f) * decay(m, m / SR, 0.004) * r.uniform(0.4, 1)
        y = mix((y * (1 + 0.35 * np.sin(TAU * 19 * tt(n))), 1.0), (b, 0.55 * np.max(np.abs(y))))
    if c.get("hiss"):
        n = secs(0.16)
        y = mix((y, 1.0), (band_noise(n, r, 1800, 5200) * decay(n, 0.16, 0.05), 0.05 * np.max(np.abs(y)), len(y) / SR - 0.07))
    y = y / np.max(np.abs(y))
    # Through a cockpit speaker.
    y = eq(np.pad(y, (0, secs(0.02))), ("hp", c["low"], 0.7), ("peak", 1700, 0.8, 3), ("lp", 4600, 0.8))
    return fades(drive(y, 1.6 if name != "dispatch" else 2.4), 0.002, 0.012)


def _register(name):
    sfx("voice_" + name, 4, loud=-20)(lambda r, v: babble(r, name, v))


for _name in CAST:
    _register(_name)
