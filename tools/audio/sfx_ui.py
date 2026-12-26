"""Interface, money, law and radio sounds. All pitched ones sit in D minor, like the music."""
from parts import *
from registry import sfx
from sfx_ground import _note

# The four notes every UNDERSKY track is built on: D A G C.
MOTIF = [16, 24, 21.36, 28.54]


def _tick(r, f, dur=0.05, bite=0.4):
    n = secs(dur * 1.6)
    return mix((np.sin(TAU * f * tt(n) * (1 - 0.6 * tt(n))) * decay(n, dur, 0.0008), 0.8), (crack(r, 0.006, 2500, 9000), bite), (thump(f * 0.3, f * 0.18, 0.05, 0.008), 0.4))


def _fin(y, wet=0.16, t60=0.6, **kw):
    return reverb(y, wet, **{**dict(t60=t60, seed="ui", bright=0.7, predelay=0.006), **kw})


@sfx("ui_move", 3, loud=-27)
def ui_move(r, v):
    return _fin(_tick(r, D * [32, 33.9, 30.2][v], 0.035, 0.35), 0.08, 0.25)


@sfx("ui_accept", loud=-22)
def ui_accept(r, v):
    return _fin(mix((_tick(r, D * 24, 0.06), 0.6), (_note(D * 16, 0.22), 0.4), (_note(D * 24, 0.4), 0.5, 0.055)))


@sfx("ui_back", loud=-23)
def ui_back(r, v):
    return _fin(mix((_tick(r, D * 18, 0.05), 0.5), (_note(D * 24, 0.16), 0.35), (_note(D * 16, 0.3), 0.45, 0.055)), 0.12)


@sfx("ui_open", loud=-22)
def ui_open(r, v):
    n = secs(0.35)
    air = swept_noise(r, n, curve(n, [(0, 400), (0.2, 4200), (0.35, 2500)], "exp"), 1.2) * curve(n, [(0, 0), (0.12, 1), (0.35, 0)])
    return _fin(mix((air, 0.4), (_note(D * 12, 0.5, 0.8), 0.35, 0.04), (_note(D * 18, 0.5, 0.8), 0.3, 0.09), (thump(120, 60, 0.12), 0.4)), 0.25, 0.9)


@sfx("ui_buy", loud=-18)
def ui_buy(r, v):
    """Socket wrench, drawer, chord."""
    ratchet = [(metal(r, 1500, secs(0.05), 0.03, 6), 0.3, i * 0.035) for i in range(4)]
    drawer = [(metal(r, 2100, secs(0.5), 0.45, 7, 0.6, 0.9), 0.24, 0.16), (impact(r, 0.6), 0.5, 0.155)]
    chord = [(_note(D * m, 0.8, 0.9), 0.22, 0.18 + 0.03 * i) for i, m in enumerate([16, 24, 28.54, 36])]
    return _fin(mix(*ratchet, *drawer, *chord), 0.2, 0.9)


@sfx("ui_denied", loud=-21)
def ui_denied(r, v):
    n = secs(0.11)
    b = lambda f: lp(pulse(f, n, 0.4) * adsr(n, 0.003, 0.05, 0.8, 0.03), 1500, 1.1)
    return _fin(mix((b(D * 6), 0.5), (b(D * 5.66), 0.55, 0.13), (thump(130, 60, 0.1), 0.4)), 0.08, 0.3)


@sfx("notify_good", loud=-20)
def notify_good(r, v):
    return _fin(mix((_note(D * 16, 0.4), 0.4), (_note(D * 24, 0.4), 0.4, 0.09), (_note(D * 32, 0.8), 0.42, 0.18)), 0.25, 0.9)


@sfx("notify_bad", loud=-19)
def notify_bad(r, v):
    return _fin(mix((_note(D * 12, 0.4, 2.4, 1.41), 0.45), (_note(D * 11.33, 0.7, 2.6, 1.41), 0.5, 0.13), (thump(120, 50, 0.25), 0.6)), 0.2, 0.8)


@sfx("cash", 3, loud=-18)
def cash(r, v):
    """Coins falling into a good mood."""
    coins = scatter(r, 0.6, 18, lambda q: metal(q, q.uniform(2500, 4600), secs(0.3), 0.26, 5, 0.8, 0.95), 1.5, 0.6)
    k = [1, 2 ** (2 / 12), 2 ** (-2 / 12)][v]
    chord = [(_note(D * m * k, 0.7, 0.7, 3.0), 0.2, 0.03 + 0.045 * i) for i, m in enumerate([24, 32, 36, 48])]
    return _fin(mix((coins, 0.45), (thump(240, 95, 0.09), 0.5), (crack(r, 0.012), 0.4), *chord), 0.2, 0.8)


# ------------------------------------------------------------------ law and jobs
def _brass(f, dur, bright=2600):
    n = secs(dur)
    x = saw(f, n) + saw(f * 1.006, n, 0.3) + 0.7 * saw(f * 0.5, n, 0.6)
    return svf(x, 200 + bright * decay(n, dur * 1.2, 0.05), 0.9) * adsr(n, 0.025, dur * 0.6, 0.45, min(0.25, dur * 0.4)) * 0.3


@sfx("heat_up", loud=-15, bright=4)
def heat_up(r, v):
    n = secs(0.5)
    whoop = pulse(curve(n, [(0, D * 10), (0.5, D * 20)], "exp"), width=0.4) * curve(n, [(0, 0), (0.05, 0.7), (0.45, 1), (0.5, 0)])
    return _fin(mix((lp(whoop, 2600), 0.2), (_brass(D * 4, 0.9, 3400), 0.9, 0.46), (_brass(D * 4.24, 0.9, 3000), 0.55, 0.46), (thump(170, 36, 0.8, 0.04, 2.6), 1.1, 0.46), (crack(r, 0.03), 0.6, 0.46)), 0.25, 1.3, lowcut=80)


@sfx("heat_clear", loud=-17)
def heat_clear(r, v):
    n = secs(1.4)
    air = swept_noise(r, n, 3500 * np.exp(-tt(n) / 0.5) + 250, 0.8, "lp") * decay(n, 1.3, 0.05)
    return _fin(mix((air, 0.35), *[(_note(D * m, 1.3, 0.7, attack=0.02), 0.28, 0.12 * i) for i, m in enumerate([24, 21.36, 16, 12])], (thump(90, 40, 0.5, 0.06), 0.5)), 0.4, 1.8)


@sfx("busted", loud=-13, bright=4)
def busted(r, v):
    """A cell door, then the orchestra of the damned."""
    hits = [(_brass(D * m, 1.8, 2200), 0.6, 0.32) for m in (2, 4, 4.76, 5.66)]
    return _fin(mix((metal(r, 130, secs(1.2), 0.9, 18), 0.5), (impact(r, 1.6), 1.0), (thump(110, 28, 1.6, 0.08, 2.6), 1.1, 0.32), *hits), 0.32, 2.0, lowcut=70, size=2)


@sfx("mission_start", loud=-15, bright=3)
def mission_start(r, v):
    notes = [(_brass(D * m / 2, 0.34 if i < 3 else 1.3, 3000), 0.7, t) for i, (m, t) in enumerate(zip(MOTIF, (0, 0.2, 0.4, 0.55)))]
    return _fin(mix(*notes, (_brass(D * 4, 1.4, 1500), 0.5, 0.55), (thump(150, 37, 1.0, 0.05, 2.4), 1.0, 0.55), (thump(150, 50, 0.3), 0.5), (crack(r, 0.03), 0.5, 0.55)), 0.3, 1.6, lowcut=80, size=1.6)


@sfx("mission_done", loud=-14, bright=3)
def mission_done(r, v):
    """The motif, answered: D A G C and home to D."""
    seq = list(zip(MOTIF + [32], (0, 0.15, 0.3, 0.42, 0.72)))
    lead = [(_brass(D * m, 0.24 if i < 4 else 1.7, 4200), 0.55, t) for i, (m, t) in enumerate(seq)]
    bell = [(_note(D * m * 2, 0.9, 1.0, 3.0), 0.12, t) for m, t in seq]
    pad = [(_brass(D * m, 1.9, 1800), 0.38, 0.72) for m in (4, 8, 12, 18, 20.16)]
    return _fin(mix(*lead, *bell, *pad, (thump(160, 36.7, 1.2, 0.05, 2.4), 1.0, 0.72), (burst(r, 1.2, 2500, 9000, 0.004), 0.3, 0.72)), 0.32, 1.9, lowcut=90, size=1.6)


@sfx("mission_fail", loud=-16, bright=2)
def mission_fail(r, v):
    seq = zip([16, 14.27, 12.7, 11.33], (0, 0.26, 0.52, 0.8))
    return _fin(mix(*[(_brass(D * m / 2, 0.45 if i < 3 else 1.8, 1500), 0.8, t) for i, (m, t) in enumerate(seq)], (thump(100, 30, 1.4, 0.1, 2), 0.9, 0.8), (_brass(D * 2, 1.8, 900), 0.6, 0.8)), 0.35, 2.0, lowcut=70)


@sfx("race_beep", loud=-17)
def race_beep(r, v):
    n = secs(0.2)
    return _fin(mix((np.tanh(1.5 * tri(D * 16, n)) * adsr(n, 0.002, 0.1, 0.8, 0.05), 0.5), (thump(160, 73, 0.18, 0.02), 0.8), (crack(r, 0.008, 2000, 8000), 0.3)), 0.2, 0.8)


@sfx("race_go", loud=-14, bright=3)
def race_go(r, v):
    n = secs(0.75)
    tone = sum(np.tanh(1.5 * tri(D * m, n)) for m in (32, 24, 16)) * adsr(n, 0.002, 0.3, 0.7, 0.25)
    return _fin(mix((tone, 0.2), (thump(200, 36.7, 0.9, 0.05, 2.8), 1.1), (burst(r, 0.7, 1800, 9000, 0.002), 0.5), (crack(r, 0.03), 0.6)), 0.28, 1.2, lowcut=90, size=1.5)


@sfx("checkpoint", loud=-18)
def checkpoint(r, v):
    n = secs(0.4)
    air = swept_noise(r, n, curve(n, [(0, 700), (0.15, 5200), (0.4, 1500)], "exp"), 1.2) * decay(n, 0.4, 0.03)
    return _fin(mix((_note(D * 24, 0.3), 0.4), (_note(D * 36, 0.7), 0.45, 0.07), (air, 0.3), (thump(180, 73, 0.14), 0.5)), 0.25, 0.8)


@sfx("drift_tick", 3, loud=-26)
def drift_tick(r, v):
    return _fin(_tick(r, D * [24, 28.54, 32][v], 0.04, 0.5), 0.08, 0.2)


# ------------------------------------------------------------------ radio
def _squelch(r, dur, env):
    n = secs(dur)
    return eq(noise(n, r) * env(n) * 0.25, ("hp", 500, 0.8), ("peak", 1900, 1.2, 6), ("lp", 3800, 0.8))


@sfx("radio_open", 2, loud=-23)
def radio_open(r, v):
    return fades(mix((_squelch(r, 0.13, lambda n: curve(n, [(0, 1), (0.05, 0.6), (0.13, 0)])), 0.9), (_tick(r, 1250 + 120 * v, 0.03, 0.6), 0.6), (_tick(r, 1850, 0.03, 0.2), 0.35, 0.055)), 0.001, 0.02)


@sfx("radio_close", 2, loud=-24)
def radio_close(r, v):
    return fades(mix((_squelch(r, 0.2, lambda n: curve(n, [(0, 0.3), (0.05, 1), (0.12, 0.8), (0.14, 0), (0.2, 0)])), 0.9), (_tick(r, 900 + 90 * v, 0.03, 0.7), 0.6, 0.12)), 0.002, 0.03)
