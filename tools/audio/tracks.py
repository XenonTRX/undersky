"""The soundtrack, written out. Every track quotes the same tune in its own accent:

    D A G C  -  a leap up a fifth, a step back, then a reach past where it started. Take off, dip, climb.

Fight and race tracks are two stems: `<id>` plays on its own, `<id>_hi` is the intensity layer on top.
"""
import os
import numpy as np
from synth import *
import wavio

# The theme, 8 bars of 4/4 in eighths: (start, length, midi). The 3-3-2 rhythm is part of it.
THEME = [(0, 3, 62), (3, 3, 69), (6, 2, 67), (8, 5, 72), (13, 3, 69), (16, 3, 70), (19, 3, 69), (22, 2, 65), (24, 5, 67), (29, 3, 64),
         (32, 3, 62), (35, 3, 69), (38, 2, 67), (40, 3, 72), (43, 5, 74), (48, 3, 77), (51, 3, 76), (54, 2, 72), (56, 8, 74)]
TURN = THEME[:-1] + [(56, 5, 74), (61, 3, 73)]  # ends on C#, leaning back into D
HEAD = THEME[:4]


def tune(notes, bar, vel=1.0, up=0, step=2, r=None):
    """Theme eighths -> (step16, length16, midi, vel) from a bar; step=4 plays it at half speed."""
    return [(bar * 16 + s * step, l * step, m + up, vel * (1.0 if s % 8 == 0 else 0.88)) for s, l, m in notes]


def harmony(notes, prog):
    """A second voice under a tune: the nearest chord tone at least a third below each note."""
    out = []
    for s, l, m, v in notes:
        bass, pcs = chord(prog[int(s) // 16 % len(prog)])
        pcs = set(pcs) | {bass}
        out.append((s, l, next(k for k in range(m - 3, m - 13, -1) if k % 12 in pcs), v * 0.8))
    return out


def rng_bars(*spans):
    return [b for a, z in spans for b in range(a, z)]


# ================================================================== menu
def menu():
    """Dusk from the hangar door. 84 bpm, D minor, half-time."""
    t = Track("menu", 84, 32, lufs=-17.5)
    r = t.r
    A = ["Dm9", "Dm9", "Bbmaj9", "Bbmaj9", "Gm9", "Gm9", "A7sus4", "A7"]
    B = ["Dm9", "Fmaj9", "Bbmaj9", "Cadd9", "Dm9", "Am7", "Bbmaj9", "A5"]  # bare fifth: the tune brings the C#
    C = ["Bbmaj9", "C6", "Dm9", "Fmaj9/A", "Gm9", "Bbmaj9", "Cadd9", "A5"]
    prog = A + B + C + A
    v = voicings(prog, 62, 4)
    t.bus("pad", -25, rev=0.5, duck=0.25, sweep=([(0, 620), (7, 1500), (8, 900), (15, 1800), (18, 2600), (23, 2300), (27, 700)], 0.8), width=1.25)
    t.chords("pad", 0, prog, v, pad, a=0.9, rel=1.8)
    t.bus("choir", -31, rev=0.9)
    for b, m in [(4, 74), (6, 76), (16, 74), (18, 81), (20, 77), (22, 79), (26, 77), (28, 74), (30, 76)]:
        t.note("choir", b * 16, choir, m, 30, vowel="u", a=1.4, rel=2.0)
    t.bus("sub", -23.5, duck=0.4)
    for b, name in enumerate(prog):
        m = bass_note(name, 33)
        if 8 <= b < 24:
            for s, l, vl in [(0, 5, 1), (6, 3, .8), (10, 4, .9), (14, 2, .7)]:
                t.note("sub", b * 16 + s, sub808, m, l, vl, dec=1.6, grit=1.4)
        else:
            t.note("sub", b * 16, sub808, m, 15, 0.9, dec=3.0, grit=1.2)
    t.bus("pulse", -29, rev=0.25, dly=0.25, sweep=([(0, 260), (4, 300), (8, 700), (16, 1500), (23, 1300), (24, 420), (31, 240)], 1.4), duck=0.35)
    for b in rng_bars((3, 31)):
        m = bass_note(prog[b], 45)
        for s in range(0, 16, 2):
            t.note("pulse", b * 16 + s, bass, m + (12 if s in (6, 14) else 0), 1.4, 0.95 if s % 4 == 0 else 0.7, pan=0.25 if s % 4 else -0.25, bright=1800, sub=0.0, dec=0.12)
    # The tune: hinted, said, then left hanging.
    t.bus("bell", -27.5, rev=0.8, dly=0.7)
    for bar in (2, 26):
        for s, l, m, vl in tune(HEAD, bar, up=12):
            t.note("bell", s, bell, m, l, vl, dec=2.6, index=1.4)
    for bar, ms in ((5, (77, 74)), (29, (70, 69)), (7, (76, 73))):
        for i, m in enumerate(ms):
            t.note("bell", bar * 16 + i * 6, bell, m, 6, 0.7, dec=2.6, index=1.2)
    for b in range(16, 24):
        for i, s in enumerate((0, 3, 6, 8, 11, 14)):
            t.note("bell", b * 16 + s, bell, v[b][(i * 2 + b) % 4] + 12, 2, 0.42, pan=0.5 * (-1) ** i, dec=0.9, index=1.0)
    t.bus("lead", -21.5, rev=0.45, dly=0.35)
    t.sing("lead", tune(TURN, 8), tone="soft", glide=0.07, bright=1700)
    t.sing("lead", [(16 * 16, 12, 74, .9), (16 * 16 + 12, 4, 72, .8), (17 * 16, 14, 76, .9), (18 * 16, 10, 77, 1), (18 * 16 + 10, 6, 76, .8), (19 * 16, 14, 72, .85),
                    (20 * 16, 6, 70, .85), (20 * 16 + 6, 6, 74, .9), (20 * 16 + 12, 4, 77, .9), (21 * 16, 14, 81, 1), (22 * 16, 10, 79, .95), (22 * 16 + 10, 6, 76, .85), (23 * 16, 10, 74, .9), (23 * 16 + 10, 5, 73, .8)],
           tone="soft", glide=0.07, bright=2100)
    d = rng_bars((8, 24))
    t.bus("kick", -23, eq=[("low", 60, 0.7, 2)])
    t.drum("kick", kick, "X.........x..... X......x..x.....", d, is_kick=True, f=44, click=0.25, t60=0.55)
    t.bus("snare", -25.5, rev=0.75)
    t.drum("snare", snare, "........X.......", d, f=172, t60=0.26, snap=0.8)
    t.drum("snare", snare, "...............-", [b for b in d if b % 4 == 3], f=172, t60=0.1)
    t.bus("hats", -34, rev=0.15)
    t.drum("hats", hat, "x.-.o.-.x.-.o.--", d, t60=0.045)
    t.drum("hats", shaker, "o'-'o'-'o'-'o'-'", rng_bars((12, 26)), pan=0.4)
    t.bus("air", -33, rev=0.6)
    wind = eq(noise(t.N, r, -2.5), ("hp", 300, 0.6), ("lp", 2600, 0.6), circ=True) * np.clip(1 + 0.5 * wander(t.N, r, 0.12), 0.1, 3)
    t.put("air", 0, np.stack([wind, np.roll(wind, 9001)], 1))
    t.bus("fx", -31, rev=0.7)
    t.put("fx", 6 * 16, riser(t.sec(32), r, 200, 5000), 0.5)
    t.put("fx", 8 * 16, boom(r, 36), 1.0)
    t.put("fx", 16 * 16, crash(r, 3.0), 0.8, 0.2)
    t.put("fx", 24 * 16, downer(4.0, r), 0.8)
    t.scene = [(0, -3.5), (7.9, -2), (8, 0), (23.9, 0.5), (24, -2.5)]
    return t, dict(space=dict(t60=3.4, bright=0.45, seed="hall", predelay=0.03, size=2.5), echo=3)


# ================================================================== flight
def flight():
    """Open sky. 104 bpm; the tune over major chords. The hi stem is what cruise speed feels like."""
    t = Track("flight", 104, 40, lufs=-17)
    r = t.r
    A = ["Bbmaj9", "Fmaj9/A", "Gm9", "Cadd9"] * 2
    B = ["Bbmaj9", "Fmaj9/A", "Gm9", "Cadd9", "Dm9", "Am7", "Bbmaj9", "C6"]
    C = ["Dm9", "Cadd9", "Bbmaj9", "Fmaj9", "Gm9", "Am7", "Bbmaj9", "C7sus4"]
    E = ["Bbmaj9", "Bbmaj9", "Fmaj9", "Fmaj9", "Gm9", "Gm9", "C7sus4", "Cadd9"]
    prog = A + B + C + B + E
    v = voicings(prog, 63, 4)
    t.bus("pad", -25, rev=0.45, duck=0.15, width=1.3, sweep=([(0, 900), (8, 1700), (16, 2300), (24, 3000), (31, 3200), (33, 1100)], 0.75))
    t.chords("pad", 0, prog, v, pad, a=0.5, rel=1.2, oct_=0.35)
    t.bus("arp", -27, rev=0.3, dly=0.45, duck=0.2)
    order = [0, 2, 1, 3, 2, 0, 3, 1]
    for b in range(40):
        ns = v[b] + [v[b][0] + 12, v[b][1] + 12]
        g = 0.7 if b < 8 or b >= 32 else 1.0
        for s in range(16):
            if b >= 34 and s % 2:
                continue
            i = order[(s + (b % 2) * 3) % 8] + (2 if s % 8 >= 5 else 0)
            t.note("arp", b * 16 + s, pluck, ns[i % 6] + 12, 1, g * (1.0 if s % 4 == 0 else 0.62), pan=0.55 * np.sin(s * 1.9), bright=1500 + 500 * (b in range(16, 32)), dec=0.2, q=1.2)
    t.bus("bass", -22.5, duck=0.3)
    for b, name in enumerate(prog):
        m = bass_note(name, 34)
        if b >= 32:
            t.note("bass", b * 16, bass, m, 15, 0.8, bright=250, dec=0.8, grit=1.2)
        else:
            for s, l, vl in [(0, 5.5, 1), (6, 3.5, .8), (10, 3.5, .85), (14, 1.8, .7)]:
                t.note("bass", b * 16 + s, bass, m + (12 if s == 14 and b % 2 else 0), l, vl, bright=480, dec=0.25, grit=1.3)
    t.bus("lead", -21.5, rev=0.4, dly=0.4)
    t.sing("lead", tune(THEME, 8, up=12), tone="soft", glide=0.05, bright=2600)
    t.sing("lead", tune(THEME, 24, up=12), tone="soft", glide=0.05, bright=3200)
    t.sing("lead", [(16 * 16 + s, l, m, .85) for s, l, m in [(0, 10, 77), (10, 6, 76), (16, 14, 79), (32, 6, 77), (38, 6, 74), (44, 4, 72), (48, 14, 69), (64, 6, 70), (70, 6, 74), (76, 4, 77), (80, 14, 76), (96, 10, 74), (106, 6, 77), (112, 14, 79)]],
           tone="soft", glide=0.06, bright=2200)
    t.bus("strings", -28, rev=0.5, width=1.2)
    for b in rng_bars((16, 32)):
        t.note("strings", b * 16, strings, v[b][3] + 12, 15, 0.8, a=0.25, rel=0.8)
        t.note("strings", b * 16, strings, v[b][1] + 12, 15, 0.6, a=0.25, rel=0.8)
    t.bus("bell", -31, rev=0.8, dly=0.5)
    for bar in (3, 34):
        for s, l, m, vl in tune(HEAD, bar, up=12):
            t.note("bell", s, bell, m, l, vl, dec=2.4, index=1.2)
    t.bus("kick", -25.5)
    t.drum("kick", kick, "X.......o.o.....", rng_bars((4, 32)), is_kick=True, f=46, click=0.2, t60=0.4, punchy=1.8)
    t.bus("perc", -32, rev=0.25)
    t.drum("perc", shaker, "x-o-x-o-x-o-x-oo", rng_bars((2, 34)), pan=0.3)
    t.drum("perc", rim, "......-......-.. ......-...-..-..", rng_bars((8, 32)), pan=-0.4)
    # --- cruise layer
    t.bus("h_kick", -21.5, hi=True)
    t.drum("h_kick", kick, "X...X...X...X...", range(40), is_kick=True, f=47, click=0.55, t60=0.36)
    t.bus("h_clap", -25.5, hi=True, rev=0.4)
    t.drum("h_clap", clap, "....X.......X...", range(40))
    t.drum("h_clap", snare, "....x.......x... ....x.......x..o", range(40), f=190, t60=0.18, tone=0.4)
    t.bus("h_hat", -30, hi=True, rev=0.1)
    t.drum("h_hat", hat, "--x---x---x---x-", range(40), t60=0.05, pan=0.15)
    t.drum("h_hat", hat, "..o...o...o...o.", range(40), t60=0.22, pan=-0.15, gain=0.8)
    t.bus("h_bass", -23.5, hi=True, duck=0.6)
    for b, name in enumerate(prog):
        m = bass_note(name, 34)
        for s in range(16):
            if s % 4:
                t.note("h_bass", b * 16 + s, bass, m + (12 if s % 4 == 2 else 0), 0.9, 0.95 if s % 4 == 2 else 0.6, bright=1300, dec=0.09, sub=0.5)
    t.bus("h_saw", -24.5, hi=True, rev=0.35, duck=0.65, width=1.3)
    for b in range(40):
        for s, l, vl in [(0, 5, 1), (6, 3, .8), (10, 5, .9)]:
            for m in v[b]:
                t.note("h_saw", b * 16 + s, supersaw, m + 12, l, vl / 2, bright=5200)
    t.bus("h_fx", -30, hi=True, rev=0.5)
    for b in (0, 8, 16, 24, 32):
        t.put("h_fx", b * 16, crash(rng("fc%d" % b), 2.6), 0.9, 0.25 * (-1) ** (b // 8))
        t.put("h_fx", ((b - 2) % 40) * 16, riser(t.sec(32), r, 400, 9000), 0.45)
    t.scene = [(0, -3), (7.9, -1.5), (8, -0.5), (16, 0), (24, 0.8), (31.9, 0.8), (32, -3)]
    return t, dict(space=dict(t60=2.8, bright=0.6, seed="hall", predelay=0.025, size=2.2), echo=3)


# ================================================================== combat
def combat():
    """Dogfight. 144 bpm, D minor; the bass line is the engine, the theme comes in as brass."""
    t = Track("combat", 144, 48, lufs=-14.5)
    r = t.r
    A = ["Dm", "Dm", "Dm", "Dm", "Bb", "Bb", "C", "A"]
    B = ["Dm", "F", "Bb", "C", "Dm", "Am", "Bb", "A5"]
    X = ["Gm", "Gm", "Eb", "Eb", "Bb", "Bb", "A7sus4", "A7"]
    prog = A + B + B + X + B + B
    v = voicings(prog, 62, 3)
    riff = [(0, 0, 1), (2, 0, .7), (3, 0, .85), (4, 12, .9), (6, 0, .7), (7, 0, .8), (8, 3, 1), (10, 0, .7), (11, 0, .8), (12, 5, .9), (13, 3, .8), (14, 0, .75), (15, -2, .85)]
    t.bus("bass", -19.5, duck=0.45, eq=[("peak", 900, 0.8, 2)])
    for b, name in enumerate(prog):
        root = bass_note(name, 33)
        half = 24 <= b < 32
        for s, o, vl in ([(0, 0, 1), (6, 0, .8), (8, 0, .9), (14, 7, .8)] if half and b % 2 == 0 else [(0, 0, 1), (3, 0, .8), (6, 0, .8), (10, 0, .8), (12, 12, .7)] if half else riff):
            if o == 3 and name in ("F", "Bb", "C", "Am", "A", "A5"):
                o = 7
            t.note("bass", b * 16 + s, bass, root + o, 3.5 if half else 0.92, vl, bright=1500 + (500 if b >= 32 else 0), dec=0.085, q=2.2, grit=2.6)
    t.bus("strings", -24.5, rev=0.3, width=1.15)
    for b in range(48):
        if 24 <= b < 32:
            for m in v[b]:
                t.note("strings", b * 16, strings, m + 12, 15.5, 0.7, a=0.3, rel=0.4)
        else:
            for s, vl in [(0, 1), (3, .8), (6, .9), (10, .75), (12, .85)]:
                for m in v[b][-2:]:
                    t.note("strings", b * 16 + s, strings, m + 12, 1.2, vl * 0.7, a=0.012, rel=0.09)
    t.bus("arp", -29, rev=0.2, dly=0.3)
    for b in rng_bars((8, 24), (32, 48)):
        for s in range(16):
            t.note("arp", b * 16 + s, pluck, v[b][(0, 1, 2, 1, 0, 2, 1, 2)[s % 8]] + 12 * (1 + (s % 8 > 4)), 1, 1 if s % 4 == 0 else 0.6, pan=0.5 * (-1) ** s, bright=1900, dec=0.1)
    t.bus("kick", -20.5)
    body = rng_bars((0, 24), (32, 48))
    t.drum("kick", kick, "X..x..X...x..x.. X..x..X...X.x...", body, is_kick=True, f=49, click=0.7, t60=0.3, punchy=3)
    t.drum("kick", kick, "X.........x.....", range(24, 30), is_kick=True, f=49, click=0.7, t60=0.3, punchy=3)
    t.bus("perc", -25, rev=0.2)
    t.drum("perc", rim, "..x..x.x..x..x.x", body, pan=0.35, gain=0.6)
    t.drum("perc", tom, "......x...o..... ......x...o..oxx", body, f=88, pan=-0.3, gain=0.9)
    t.drum("perc", tom, "..............oo ............xoxX", rng_bars((6, 8), (14, 16), (22, 24), (38, 40), (46, 48)), f=130, pan=0.35, gain=0.9)
    t.bus("hat", -29)
    t.drum("hat", hat, "x-o-x-o-x-o-x-oo", body, t60=0.04)
    t.drum("hat", tick, "x...-...x...-...", range(24, 32), gain=0.8, pan=-0.3)
    t.bus("lead", -23, rev=0.35, dly=0.25)
    for b in (8, 16):  # short calls in the calm stem
        t.sing("lead", tune(HEAD, b), tone="saw", bright=2300)
        t.sing("lead", tune([(0, 3, 65), (3, 3, 72), (6, 2, 69), (8, 6, 72)], b + 4), tone="saw", bright=2300)
    t.bus("fx", -29, rev=0.6)
    t.put("fx", 24 * 16, boom(r, 32, 3.0), 1)
    t.put("fx", 24 * 16, downer(3.5, r), 0.5)
    t.put("fx", 28 * 16, riser(t.sec(64), r, 250, 9000, tone=50), 0.8)
    # --- intensity
    t.bus("h_snare", -20.5, hi=True, rev=0.3)
    t.drum("h_snare", snare, "....X.......X... ....X..-....X.-o", body, f=196, t60=0.2, tone=0.7)
    t.drum("h_snare", clap, "....x.......x...", body, gain=0.6)
    t.drum("h_snare", snare, "X...X...X...X... X.X.X.X.X.X.X.X. xxxxxxxxxXxXXXXX", [29, 30, 31], f=210, t60=0.13, gain=0.7)
    t.bus("h_ride", -28.5, hi=True)
    t.drum("h_ride", ride, "x.o.x.o.x.o.x.o.", rng_bars((8, 24), (32, 48)), t60=0.5, pan=0.3)
    t.drum("h_ride", hat, "..x...x...x...x.", rng_bars((0, 8), (32, 48)), t60=0.2, pan=-0.2)
    t.bus("h_chug", -21.5, hi=True, duck=0.25, width=1.2)
    for b, name in enumerate(prog):
        root = bass_note(name, 38)
        if 24 <= b < 32:
            t.note("h_chug", b * 16, chug, root, 15, 0.9, mute=False)
        else:
            for s, vl in [(0, 1), (2, .7), (3, .85), (6, .9), (8, .8), (10, .75), (11, .85), (14, .9)]:
                t.note("h_chug", b * 16 + s, chug, root, 1.2, vl)
    t.bus("h_brass", -20.5, hi=True, rev=0.35)
    for b0, up in ((8, 0), (32, 0), (40, 0)):
        for s, l, m, vl in tune(TURN, b0, up=up):
            t.note("h_brass", s, brass, m, l * 0.94, vl)
            if b0 >= 32:
                t.note("h_brass", s, brass, m - 12, l * 0.94, vl * 0.6)
        if b0 == 40:
            for s, l, m, vl in harmony(tune(TURN, b0), prog):
                t.note("h_brass", s, brass, m, l * 0.94, vl * 0.75)
    for b in (16, 18, 20, 22):
        t.note("h_brass", b * 16, brass, v[b][2], 3, 0.9)
        t.note("h_brass", b * 16 + 3, brass, v[b][2], 9, 0.9)
        t.note("h_brass", b * 16 + 3, brass, v[b][0], 9, 0.7)
    t.bus("h_fx", -27.5, hi=True, rev=0.4)
    for b in (0, 8, 16, 24, 32, 40):
        t.put("h_fx", b * 16, crash(rng("cc%d" % b), 2.2), 0.9, 0.3 * (-1) ** (b // 8))
    t.put("h_fx", 32 * 16, boom(r, 34, 2.0), 0.9)
    t.scene = [(0, -2), (7.9, -1), (8, 0), (23.9, 0), (24, -4), (31.8, -2), (32, 0.8), (47.9, 0.8)]
    return t, dict(space=dict(t60=1.5, bright=0.5, seed="hall", predelay=0.015, size=1.6), echo=3)


# ================================================================== cloud
def cloud():
    """Inside the Weeping Choir. 66 bpm and you will not find the beat; the rock is singing the tune, very slowly."""
    t = Track("cloud", 66, 24, lufs=-20, tilt=-0.3)
    r = t.r
    t.bus("drone", -26, rev=0.3, sweep=([(0, 240), (6, 420), (11, 260), (16, 620), (21, 300)], 1.1))
    for b, ms in ((0, (38, 45)), (6, (38, 46)), (12, (36, 43, 50)), (18, (38, 45, 51))):
        for m in ms:
            t.note("drone", b * 16, pad, m, 96, 0.8, a=3.0, rel=3.5, cents=17, voices=5, oct_=0.15)
    t.bus("sub", -27)
    for b, m in ((0, 26), (6, 26), (12, 24), (18, 26)):
        t.note("sub", b * 16, pad, m, 88, 1, a=2.5, rel=3, cents=4, voices=2, oct_=0)
    # The voice. Twelve bars for four notes and what comes after them.
    t.bus("voice", -23, rev=1.0, dly=0.25)
    solo = [(0, 14, 62), (14, 18, 69), (32, 12, 67), (44, 30, 72), (76, 14, 70), (90, 20, 69)]
    t.sing("voice", [(16 + s, l, m, .9) for s, l, m in solo], tone="voice", glide=0.35, vib=0.007, tail=2.5, legato=1.0)
    solo = [(0, 14, 62), (14, 18, 69), (32, 12, 68), (44, 26, 75), (70, 12, 74), (82, 26, 69)]
    t.sing("voice", [(13 * 16 + s, l, m, .9) for s, l, m in solo], tone="voice", glide=0.4, vib=0.008, tail=2.5, legato=1.0)
    t.bus("answer", -28.5, rev=1.2)
    for b, m, l in [(5, 74, 24), (6.5, 73, 20), (9, 77, 30), (17, 81, 24), (18.5, 80, 24), (20.5, 74, 34), (23, 75, 20)]:
        t.note("answer", b * 16, choir, m, l, 0.8, pan=0.5 * np.sin(b), vowel="u", a=1.6, rel=2.6, depth=0.012)
    t.bus("cluster", -30, rev=0.8, automation=[(0, 0.2), (4, 0.9), (7, 0.3), (10, 1), (12, 0.2), (15, 1), (19, 0.4), (22, 1)], width=1.3)
    for b, ms in ((3, (62, 63, 69)), (9, (65, 66, 72)), (14, (60, 61, 67)), (21, (62, 63, 70))):
        for m in ms:
            t.note("cluster", b * 16, strings, m, 46, 0.6, a=2.6, rel=2.6)
    t.bus("glass", -29, rev=1.0, dly=0.8)
    for i in range(26):
        at = r.uniform(0, 24 * 16)
        t.note("glass", round(at, 1), bell, int(r.choice([74, 75, 81, 82, 86, 87, 93])), 4, r.uniform(0.25, 0.9), pan=r.uniform(-0.8, 0.8), ratio=2.76, index=1.1, dec=3.2)
    t.bus("metal", -29.5, rev=1.1)
    for b, f, g in [(2.3, 92, .9), (7.6, 131, .6), (11.1, 78, 1), (15.8, 110, .6), (19.4, 87, .9)]:
        x = metal(rng("cm%d" % f), f, secs(4), 3.2, 18, 1.0, 0.3)
        k = secs(1.4)
        t.put("metal", b * 16, x, g, 0.4 * np.sin(b * 3))
        t.put("metal", b * 16 - 1.4 / t.sec(1), fades(x[:k][::-1] * np.linspace(0, 1, k) ** 2, 0.01, 0.003), g * 0.7, -0.4 * np.sin(b * 3))
    t.bus("air", -32, rev=0.4)
    for ch in (-0.8, 0.8):
        w = noise(t.N, r, -3)
        w = eq(w, ("hp", 260, 0.6), ("peak", 780, 2, 7), ("lp", 2500, 0.6), circ=True) * np.clip(1 + 0.7 * wander(t.N, r, 0.15), 0.05, 3)
        t.put("air", 0, w, 1, ch)
    # --- something has noticed you
    t.bus("h_heart", -24, hi=True, rev=0.35)
    t.drum("h_heart", tom, "X..x............ X..x......-.....", range(24), f=52, t60=0.55)
    t.bus("h_tick", -32, hi=True, rev=0.5, dly=0.4)
    t.drum("h_tick", tick, "x.-.x.-.x.-.x.--", range(24), f=3900, pan=0.4)
    t.drum("h_tick", rim, "......-.....-...", range(24), pan=-0.5)
    t.bus("h_reese", -26, hi=True, rev=0.2, automation=[(0, 0.4), (5, 1), (6, 0.4), (11, 1), (12, 0.4), (17, 1), (18, 0.5), (23, 1)])
    for b, m in ((0, 38), (3, 39), (6, 38), (9, 41), (12, 36), (15, 37), (18, 38), (21, 39)):
        t.note("h_reese", b * 16, reese, m, 47, 0.9, lo=130, hi=520, rate=0.18, cents=16)
    t.bus("h_pulse", -29, hi=True, dly=0.5, rev=0.3, sweep=([(0, 400), (11, 1400), (12, 400), (23, 1600)], 2.0))
    for b in range(24):
        for s in (0, 3, 6, 8, 11, 14):
            t.note("h_pulse", b * 16 + s, bass, 50 + (1 if b % 6 >= 4 and s >= 8 else 0), 1, 0.9 if s in (0, 8) else 0.6, bright=2400, sub=0.0, dec=0.1)
    return t, dict(space=dict(t60=5.5, bright=0.5, seed="cathedral", predelay=0.045, size=4), echo=5, echo_fb=0.55)


# ================================================================== island cruise
def island_cruise():
    """Two in the morning, wet road, nowhere to be. 96 bpm, swung."""
    t = Track("island_cruise", 96, 36, swing=0.17, lufs=-15.5)
    r = t.r
    A = ["Dm9", "Dm9", "Gm9", "A7#9", "Dm9", "Dm9", "Bbmaj9", "A7#9"]
    B = ["Bbmaj9", "C9", "Am7", "Dm9", "Gm9", "Am7", "Bbmaj9", "A7#9"]
    K = ["Dm9", "Dm9", "Bbmaj9", "A7#9"]
    prog = A + B + A + K + B
    v = voicings(prog, 62, 4)
    sect = lambda b: "A" if b < 8 else "B" if b < 16 else "A2" if b < 24 else "K" if b < 28 else "B2"
    t.bus("keys", -24, rev=0.25, dly=0.12, duck=0.2, width=1.2)
    comp = [[(0, 5, 1), (7, 2, .7), (10, 4, .85)], [(0, 3, .9), (3, 3, .7), (10, 5, .9)], [(2, 4, .9), (7, 2, .65), (11, 4, .85)], [(0, 5, 1), (6, 2, .7), (9, 2, .65), (12, 3, .8)]]
    for b in range(36):
        for s, l, vl in comp[b % 4]:
            for j, m in enumerate(v[b]):
                t.note("keys", b * 16 + s + 0.05 * j, rhodes, m, l, vl * 0.6, pan=(j - 1.5) * 0.22)
    t.bus("bass", -19.5, duck=0.35)
    grooves = [[(0, 0, 3, 1), (3, 0, 1, .7), (6, 12, 1, .7), (7, 10, 1.5, .8), (10, 0, 2, .95), (13, 7, 1, .75), (14, 10, 2, .8)],
               [(0, 0, 2.5, 1), (4, 0, 1, .6), (7, 0, 2, .9), (10, 3, 1.5, .85), (12, 5, 2, .85), (14, 7, 2, .8)]]
    for b, name in enumerate(prog):
        root = bass_note(name, 33)
        g = [(0, 0, 14, 1)] if sect(b) == "K" and b < 26 else grooves[b % 2]
        for s, o, l, vl in g:
            if name.startswith(("A7", "C9")) and o == 3: o = 4
            if name.startswith("Bbmaj") and o in (3, 10): o = {3: 4, 10: 9}[o]
            t.note("bass", b * 16 + s, bass, root + o, l, vl, bright=750, dec=0.13, q=2.0, grit=1.9, sub=1.0)
    d = [b for b in range(36) if sect(b) != "K"]
    t.bus("kick", -20.5)
    t.drum("kick", kick, "X......x..X..... X..x...x..X...-. X......x..X..... X..x..x...X..x..", d, is_kick=True, f=46, click=0.45, t60=0.42, punchy=2.6)
    t.drum("kick", kick, "X...............", [24, 26], is_kick=True, f=46, click=0.45, t60=0.42, punchy=2.6)
    t.bus("snare", -21.5, rev=0.22)
    t.drum("snare", snare, "....X.......X... ....X..-.-..X..-", d, f=192, t60=0.17, tone=0.55)
    t.drum("snare", clap, "....x.......x...", rng_bars((8, 24), (28, 36)), gain=0.7)
    t.drum("snare", snare, "............x.xX", [7, 15, 27, 35], f=205, t60=0.11, gain=0.7)
    t.bus("hat", -28.5)
    t.drum("hat", hat, "x-o-x-oxx-o-xxo-", d, t60=0.045, pan=0.12)
    t.drum("hat", hat, "..............x.", [b for b in d if b % 2], t60=0.26, pan=0.12)
    t.drum("hat", shaker, "'-o-'-o-'-o-'-o-", rng_bars((8, 24), (28, 36)), pan=-0.45)
    t.drum("hat", hat, "x...x...x...x...", range(24, 28), t60=0.03, gain=0.8)
    t.bus("perc", -31, rev=0.35, dly=0.2)
    t.drum("perc", rim, "..o....o..o..... ..o....o.....o..", rng_bars((0, 28)), pan=-0.4)
    t.drum("perc", tom, "...........o.x..", [3, 11, 19, 31], f=150, t60=0.22, pan=0.4)
    # Hook: the tune, slouching.
    t.bus("talk", -21.5, rev=0.2, dly=0.35)
    hook = [(0, 2, 62), (3, 3, 69), (6, 3, 67), (10, 5, 72), (16, 2, 72), (19, 2, 69), (22, 3, 67), (26, 4, 64), (32, 2, 62), (35, 3, 69), (38, 3, 67), (42, 5, 74), (48, 3, 72), (52, 3, 69), (56, 6, 65)]
    t.sing("talk", [(8 * 16 + s, l, m, .9) for s, l, m in hook] + [(12 * 16 + s, l, m, .9) for s, l, m in hook[:8]] + [(14 * 16 + s, l, m, .9) for s, l, m in ((0, 3, 74), (4, 2, 77), (7, 3, 74), (12, 3, 72), (16, 6, 73), (23, 2, 69))],
           tone="talk", glide=0.06, vib=0.006)
    t.sing("talk", [(28 * 16 + s, l, m, .9) for s, l, m in hook] + [(32 * 16 + s, l, m, .9) for s, l, m in hook[:8]] + [(34 * 16 + s, l, m, .9) for s, l, m in ((0, 3, 74), (4, 2, 77), (7, 3, 81), (12, 3, 77), (16, 6, 76), (23, 2, 73))],
           tone="talk", glide=0.06, vib=0.006)
    t.bus("stab", -27, rev=0.4, dly=0.45, width=1.3)
    for b in rng_bars((16, 24)):
        for s in ((3, 11) if b % 2 else (3, 6)):
            t.put("stab", b * 16 + s, stab([m + 12 for m in v[b]], 0.12, rng("st%d%d" % (b, s)), bright=2600), 0.8)
    t.bus("pad", -29, rev=0.5, duck=0.3, width=1.35, sweep=([(0, 700), (8, 1500), (16, 900), (24, 500), (27, 2600), (28, 1600), (35, 1000)], 0.8))
    t.chords("pad", 0, prog, v, pad, a=0.4, rel=0.9)
    t.bus("fx", -32, rev=0.5)
    t.put("fx", 26 * 16, riser(t.sec(32), r, 300, 8000), 0.8)
    t.put("fx", 24 * 16, downer(3.5, r), 0.6)
    for b in (8, 28):
        t.put("fx", b * 16, crash(rng("ic%d" % b), 2.4), 0.8, -0.2)
    t.scene = [(0, -1.5), (7.9, -1), (8, 0.5), (15.9, 0.5), (16, -0.8), (23.9, -0.5), (24, -4), (27.8, -2), (28, 0.8), (35.9, 0.5)]
    return t, dict(space=dict(t60=1.6, bright=0.45, seed="plate", predelay=0.02, size=1.2), echo=3)


# ================================================================== island chase
BREAKS = ["X.....x...X..... ....X..-.-..X..-", "X.x.......X..x.. ....X..-.-..X.-."]


def island_chase():
    """Blue lights in every mirror. 172 bpm breaks, D minor, the tune at half speed over the top."""
    t = Track("island_chase", 172, 64, lufs=-14)
    r = t.r
    A = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Gm", "A"]   # two bars each
    B = ["Dm", "F", "Bb", "C", "Dm", "Am", "Bb", "A5"]
    H = ["Dm", "Bb", "Gm", "A"]
    prog = [c for c in A + B + H + H + B for _ in range(2)]
    v = voicings(prog, 62, 3)
    halftime = range(32, 40)
    build = range(40, 48)
    full = [b for b in range(64) if b < 32 or b >= 48]
    t.bus("reese", -19.5, duck=0.4, eq=[("peak", 500, 0.8, 1)])
    for b in range(0, 64, 2):
        root = bass_note(prog[b], 33)
        if b in halftime:
            t.note("reese", b * 16, reese, root, 30, 1, lo=160, hi=700, rate=0.35)
        elif b in build:
            for s in range(0, 32, 4 if b < 44 else 2):
                t.note("reese", b * 16 + s, reese, root, 1.6, 0.8, lo=220 + 60 * (b - 40), hi=700 + 250 * (b - 40), rate=1.4)
        else:
            for s, o, l, vl in [(0, 0, 5, 1), (6, 0, 3, .85), (10, 0, 5, .9), (16, 0, 5, 1), (22, 3 if prog[b] in ("Dm", "Gm", "Am") else 4, 3, .85), (26, -2 if b % 4 else 7, 5, .9)]:
                t.note("reese", b * 16 + s, reese, root + o, l, vl, lo=230, hi=1250, rate=2.4)
    t.bus("kick", -20.5)
    t.drum("kick", kick, "X.........x..... X..x......x..... X.........x..... X.x.......X..x..", full, is_kick=True, f=52, click=0.8, t60=0.26, punchy=3)
    t.drum("kick", kick, "X............... ..........x.....", halftime, is_kick=True, f=46, click=0.6, t60=0.5)
    t.drum("kick", kick, "X...X...X...X...", build, is_kick=True, f=50, click=0.6, t60=0.25)
    t.bus("snare", -20.5, rev=0.16)
    t.drum("snare", snare, "....X..-.-..X..- ....X..-.-..X.-- ....X..-.-..X..- ....X.-..-x.X-.x", full, f=212, t60=0.15, tone=0.65, lo=1300)
    t.drum("snare", snare, "........X.......", halftime, f=180, t60=0.28, tone=0.7)
    t.drum("snare", snare, "o.......o....... o...o...o...o... o...o...o...o... x.x.x.x.x.x.x.x. x.x.x.x.x.x.x.x. x.x.x.x.x.x.x.x. xxxxxxxxxxxxxxxx xxxxxxxxXXXXXXXX", build, f=215, t60=0.1, gain=0.8)
    t.bus("hat", -28)
    t.drum("hat", hat, "x.o.x.o-x.o.x.oo", full, t60=0.04, pan=0.15)
    t.drum("hat", hat, "x...x...x...x...", halftime, t60=0.04, pan=0.15)
    t.bus("stab", -25, rev=0.35, dly=0.35, width=1.3)
    for b in range(0, 32):
        for s in ((0, 6) if b % 4 == 0 else (3,) if b % 4 == 1 else (0, 6, 12) if b % 4 == 2 else (6, 10)):
            if b < 16 or b % 2 == 0:
                t.put("stab", b * 16 + s, stab([m + 12 for m in v[b]], 0.1, rng("ch%s%d" % (prog[b], s)), bright=3200, dec=0.12), 0.8)
    t.bus("pad", -27.5, rev=0.5, width=1.35, duck=0.3, sweep=([(0, 500), (16, 1100), (31, 1700), (32, 2400), (39, 1400), (40, 500), (47, 4200), (48, 1800), (62, 1200)], 0.8))
    t.chords("pad", 0, prog, v, pad, a=0.25, rel=0.5)
    t.bus("alarm", -27, rev=0.4, dly=0.4)
    for b in rng_bars((8, 16), (40, 48)):  # two notes that mean police without being a siren
        t.note("alarm", b * 16, bass, 76 if prog[b] == "A" else 74, 7, 0.9, pan=-0.3, bright=1800, sub=0.0, dec=0.4)
        t.note("alarm", b * 16 + 8, bass, 73 if prog[b] in ("A",) else 77, 7, 0.9, pan=0.3, bright=1800, sub=0.0, dec=0.4)
    t.bus("voice", -26, rev=0.9)
    t.sing("voice", [(32 * 16 + s * 4, l * 4, m, .9) for s, l, m in ((0, 6, 62), (6, 6, 69), (12, 4, 67), (16, 8, 70), (24, 4, 69), (28, 4, 73))], tone="voice", glide=0.12, tail=1.5)
    # --- they brought friends
    t.bus("h_break", -23.5, hi=True, rev=0.12)
    t.drum("h_break", ride, "x.x.x.x.x.x.x.x.", full, t60=0.35, pan=0.3, gain=0.7)
    t.drum("h_break", hat, "-x-x-x-x-x-x-x-x", full, t60=0.035, lo=7500, pan=-0.35)
    t.drum("h_break", snare, "..-..-....-..... ..-....-..-...o.", full, f=250, t60=0.08, tone=0.4, gain=0.8, pan=-0.1)
    t.drum("h_break", tom, ".............ox. ..........x.o.xX", [b for b in full if b % 8 in (3, 7)], f=120, t60=0.2, pan=0.2)
    t.bus("h_bass", -21.5, hi=True, duck=0.45)
    for b in full:
        root = bass_note(prog[b], 33)
        for s, o, vl in [(0, 0, 1), (3, 0, .8), (5, 12, .7), (6, 0, .8), (9, 0, .7), (11, 0, .8), (13, 12, .7), (14, 0, .8)]:
            t.note("h_bass", b * 16 + s, bass, root + o, 0.95, vl, bright=2600, dec=0.07, q=2.6, grit=3.2, sub=0.3)
    t.bus("h_lead", -20.5, hi=True, rev=0.3, dly=0.3)
    t.sing("h_lead", tune(TURN, 16, up=12, step=4), tone="saw", bright=3400, vib=0.006)
    t.sing("h_lead", tune(TURN, 48, up=12, step=4), tone="saw", bright=4000, vib=0.006)
    t.sing("h_lead", harmony(tune(TURN, 48, up=12, step=4), prog), 0.7, tone="saw", bright=3000, vib=0.006)
    t.bus("h_chug", -25, hi=True, duck=0.3)
    for b in rng_bars((8, 16), (48, 64)):
        for s in (0, 3, 6, 10, 12, 14):
            t.note("h_chug", b * 16 + s, chug, bass_note(prog[b], 38), 1.3, 0.9)
    t.bus("h_fx", -27, hi=True, rev=0.4)
    for b in (0, 16, 32, 48):
        t.put("h_fx", b * 16, crash(rng("ck%d" % b), 2.2), 0.9, 0.2)
    t.put("h_fx", 44 * 16, riser(t.sec(64), r, 300, 10000, tone=50), 0.9)
    t.put("h_fx", 48 * 16, boom(r, 34, 1.8), 1)
    t.scene = [(0, -1.5), (15.9, -1), (16, 0), (31.9, 0), (32, -4.5), (39.9, -4), (40, -3.5), (47.7, -0.5), (48, 0.8), (63.9, 0.8)]
    return t, dict(space=dict(t60=1.4, bright=0.5, seed="hall", predelay=0.012, size=1.4), echo=3)


# ================================================================== race
def race():
    """The big one with the lasers. 130 bpm, E minor, two drops."""
    t = Track("race", 130, 56, lufs=-13.5)
    r = t.r
    UP = 2  # the theme lives in D; racing happens a tone higher
    A = ["Em", "Em", "C", "D"] * 2
    D_ = ["Em", "G", "C", "D", "Em", "Bm", "C", "B5"]
    P = ["Cmaj9", "Gmaj9", "Am9", "D6", "Em9", "Bm7", "Cmaj9", "B7sus4"]
    prog = A + A + D_ + D_ + P + D_ + D_
    v = voicings(prog, 64, 4)
    groove, build, drop, brk = range(0, 8), range(8, 16), rng_bars((16, 32), (40, 56)), range(32, 40)
    t.bus("kick", -18.5)
    four = [b for b in range(56) if b not in brk and b != 15]
    t.drum("kick", kick, "X...X...X...X...", four, is_kick=True, f=50, click=0.7, t60=0.34, punchy=3.2)
    t.drum("kick", kick, "X.......X.......", (32, 34), is_kick=True, f=46, click=0.3, t60=0.5)
    t.bus("clap", -22.5, rev=0.25)
    t.drum("clap", clap, "....X.......X...", four)
    t.drum("clap", snare, "....x.......x... ....x.......x.-o", drop, f=200, t60=0.17)
    roll = "x...x...x...x... x...x...x...x... x...x...x...x... x...x...x...x... x.x.x.x.x.x.x.x. x.x.x.x.x.x.x.x. xxxxxxxxxxxxxxxx xxxxxxxxXX......"
    t.bus("roll", -26, rev=0.3, automation=[(0, 0.6), (8, 0.3), (15, 1.2), (16, 0.6), (36, 0.3), (39.6, 1.2), (40, 0.6)])
    t.drum("roll", snare, roll, build, f=230, t60=0.1, tone=0.4)
    t.drum("roll", snare, roll[-68:], range(36, 40), f=230, t60=0.1, tone=0.4)
    t.bus("hat", -27.5)
    t.drum("hat", hat, "..X...X...X...X.", [b for b in four], t60=0.17, pan=-0.1)
    t.drum("hat", hat, "x-o-x-o-x-o-x-ox", drop + list(build), t60=0.035, pan=0.25)
    t.bus("bass", -19.5, duck=0.75)
    seq = [(0, 0), (2, 0), (3, 0), (4, 12), (6, 0), (7, 0), (8, 0), (10, 12), (11, 0), (12, 0), (14, 7), (15, 10)]
    for b, name in enumerate(prog):
        if b == 15:  # the floor goes away before the drop
            continue
        if b in brk:
            t.note("bass", b * 16, bass, bass_note(name, 35), 15, 0.9, bright=260, dec=1.0, grit=1.4)
            continue
        root = bass_note(name, 33)
        for s, o in seq:
            o = {10: 10 if name in ("Em", "Bm") else 9}.get(o, o)
            t.note("bass", b * 16 + s, bass, root + o, 0.95, 0.95 if s % 4 else 0.8, bright=1100 + (900 if b in drop else 160 * (b % 8) if b in build else 0), dec=0.1, q=2.0, grit=2.4)
    t.bus("saw", -21.5, rev=0.3, duck=0.7, width=1.3, sweep=([(0, 900), (8, 600), (15.6, 9000), (16, 12000), (31, 12000), (32, 2500), (36, 1200), (39.8, 11000), (40, 13000), (55.5, 9000)], 0.8))
    for b in range(56):
        hits = [(0, 16, .8)] if b in brk else [(0, 2.5, 1), (3, 2.5, .9), (6, 3.5, .95), (10, 2, .9), (12, 3.5, .95)] if b in drop else [(2, 1.5, .8), (6, 1.5, .8), (10, 1.5, .8), (14, 1.5, .8)]
        for s, l, vl in hits:
            for m in v[b]:
                t.note("saw", b * 16 + s, supersaw, m + (12 if b in drop else 0), l, vl / 2, bright=9000, cents=21)
    t.bus("arp", -26.5, rev=0.25, dly=0.4, duck=0.4, sweep=([(0, 1800), (15, 6000), (16, 4000), (32, 1500), (39, 7000), (40, 5000)], 0.8))
    for b in range(56):
        for s in range(16):
            if (s * 3) % 8 in (0, 3, 6, 1, 4):
                t.note("arp", b * 16 + s, pluck, v[b][(s * 3 // 2) % 4] + 12 + 12 * (s % 3 == 2), 1, 0.9 if s % 4 == 0 else 0.65, pan=0.6 * np.cos(s * 2.1), bright=3500, dec=0.14)
    t.bus("lead", -20.5, rev=0.3, dly=0.35, duck=0.3)
    t.sing("lead", tune(TURN, 16, up=12 + UP), tone="saw", bright=5200, vib=0.006)
    t.sing("lead", tune(TURN, 40, up=12 + UP), tone="saw", bright=5800, vib=0.006)
    t.bus("bell", -26, rev=0.7, dly=0.6)
    for s, l, m, vl in tune(THEME, 32, up=12 + UP):
        t.note("bell", s, bell, m, l, vl, dec=1.8, index=1.6)
    for s, l, m, vl in tune(HEAD, 6, up=12 + UP):
        t.note("bell", s, bell, m, l, vl, dec=1.4, index=1.6)
    t.bus("fx", -26, rev=0.4)
    t.put("fx", 12 * 16, riser(t.sec(60), r, 250, 11000, tone=52), 0.9)
    t.put("fx", 36 * 16, riser(t.sec(62), r, 250, 11000, tone=52), 0.9)
    for b in (0, 16, 24, 32, 40, 48):
        t.put("fx", b * 16, crash(rng("rc%d" % b), 2.6), 1, 0.2 * (-1) ** (b // 8))
    for b in (16, 40):
        t.put("fx", b * 16, boom(r, 36, 1.6), 1.2)
    t.put("fx", 32 * 16, downer(4, r), 0.7)
    t.scene = [(0, -2), (7.9, -1.5), (8, -3), (15.9, -1.5), (16, 0.8), (31.9, 0.8), (32, -5), (36, -4.5), (39.9, -2), (40, 1), (55.9, 1)]
    # --- last lap
    t.bus("h_perc", -25, hi=True, rev=0.15)
    t.drum("h_perc", ride, "x.x.x.x.x.x.x.x.", rng_bars((0, 32), (40, 56)), t60=0.4, pan=0.3)
    t.drum("h_perc", tom, "..x..x..o..x..x. ..x..x..o..xo.xx", rng_bars((0, 32), (40, 56)), f=140, t60=0.18, pan=-0.35, gain=0.8)
    t.drum("h_perc", shaker, "xoxoxoxoxoxoxoxo", range(56), pan=-0.2, gain=0.35)
    t.bus("h_growl", -22, hi=True, duck=0.7)
    for b in range(56):
        for s, l, vl in [(2, 2, .9), (6, 1, .8), (7, 1, .8), (10, 2, .9), (14, 2, .9)]:
            t.note("h_growl", b * 16 + s, reese, bass_note(prog[b], 40), l, vl, lo=350, hi=2600, rate=4.3, grit=3.5)
    t.bus("h_oct", -23.5, hi=True, rev=0.35, dly=0.2, duck=0.3)
    for b0 in (16, 24, 40, 48):
        top = tune(TURN, b0, up=24 + UP) if b0 % 16 == 8 else harmony(tune(TURN, b0, up=12 + UP), prog)
        t.sing("h_oct", top, tone="saw", bright=5000, vib=0.006)
    t.sing("h_oct", tune(HEAD, 0, up=12 + UP) + tune(HEAD, 4, up=12 + UP), tone="saw", bright=2600)
    return t, dict(space=dict(t60=1.9, bright=0.6, seed="hall", predelay=0.016, size=1.8), echo=3)


# ================================================================== heist
def heist():
    """Soft shoes, loud heartbeat. 108 bpm, D minor with a flat fifth that knows something."""
    t = Track("heist", 108, 40, swing=0.12, lufs=-17)
    r = t.r
    A = ["Dm6", "Dm6", "Dm6", "Dm6", "Gm6", "Gm6", "Dm6", "A7b9"]
    B = ["Bb7", "A7b9", "Dm6", "Dm6", "Bb7", "A7b9", "Dm6", "Dm6"]
    C = ["Gm6", "Gm6", "Dm6", "Dm6", "Em7b5", "A7b9", "Dm6", "A7b9"]
    prog = A + B + C + ["Dm", "DmM7", "Dm7", "Dm6", "Bbmaj7", "Bb7", "A7sus4", "A7b9"] + B
    v = voicings(prog, 60, 3)
    walk = {"m": [(0, 0, 2.5, 1), (3, 0, 1, .7), (6, 3, 1.5, .85), (8, 5, 1.5, .9), (10, 6, 1.5, 1), (12, 5, 1.5, .85), (14, 3, 1.5, .8)],
            "m2": [(0, 0, 2.5, 1), (3, 0, 1, .7), (6, -2, 1.5, .8), (8, -1, 1.2, .8), (10, 0, 3, .95), (14, 7, 1, .7)],
            "d": [(0, 0, 2.5, 1), (4, 0, 1, .7), (6, 4, 1.5, .85), (8, 7, 1.5, .85), (10, 10, 2, .95), (13, 7, 1, .7), (14, 4, 1.5, .8)],
            "s": [(0, 0, 6, 1), (8, 0, 4, .8), (14, -1, 1.5, .7)]}
    t.bus("bass", -19)
    for b, name in enumerate(prog):
        kind = "s" if 24 <= b < 32 else ("m" if b % 2 == 0 else "m2") if "m" in name and "maj" not in name else "d"
        for s, o, l, vl in walk[kind]:
            if b in (7, 23, 39) and s >= 8:  # hold your breath
                continue
            t.note("bass", b * 16 + s, upright, bass_note(name, 33) + o, l, vl)
    t.bus("snap", -28, rev=0.35)
    t.drum("snap", snap, "....X.......X...", [b for b in range(40) if b % 8 != 7])
    t.drum("snap", snap, "....X...........", [b for b in range(40) if b % 8 == 7])
    t.bus("hat", -32)
    t.drum("hat", hat, "o.-x..-xo.-x..-x", rng_bars((4, 24), (32, 40)), t60=0.035, pan=0.3)
    t.drum("hat", tick, "x-'-x-'-x-'-x-'-", range(40), f=4300, pan=-0.35, gain=0.8)
    t.bus("rim", -31, rev=0.3)
    t.drum("rim", rim, "..........o..-.. ...o......o.....", rng_bars((8, 24), (32, 40)), pan=-0.2)
    t.bus("vibes", -27, rev=0.45, dly=0.3)
    for b in range(40):
        for s in ((6, 14) if b % 2 else (3,)):
            for j, m in enumerate(v[b]):
                t.note("vibes", b * 16 + s, mallet, m + 12, 3, 0.55, pan=(j - 1) * 0.35, dec=0.7)
    # The tune on tiptoe.
    t.bus("pizz", -24, rev=0.35, dly=0.3)
    for b0, up in ((2, 12), (18, 5)):
        for s, l, m, vl in tune(HEAD, b0, up=up):
            t.note("pizz", s, pizz, m, 2, vl, pan=-0.2)
    sneaky = [(0, 62), (3, 69), (6, 67), (8, 68), (10, 67), (13, 65), (16, 64), (19, 61), (22, 64), (24, 67), (27, 70), (30, 69)]
    for b0 in (8, 12, 32, 36):
        for s, m in sneaky:
            t.note("pizz", b0 * 16 + s, pizz, m + (12 if b0 % 8 else 0), 2, 0.95 if s % 8 == 0 else 0.75, pan=0.25 if b0 % 8 else -0.2)
        for i, s in enumerate((36, 38, 39, 46, 52, 54, 55)):
            t.note("pizz", b0 * 16 + s, pizz, (74, 72, 69, 68, 67, 65, 62)[i], 2, 0.6, pan=-0.35)
    t.bus("strings", -28.5, rev=0.5, width=1.25)
    for b in rng_bars((24, 32)):
        for m in v[b]:
            t.note("strings", b * 16, strings, m + 12, 15.5, 0.7, a=0.35, rel=0.5)
    for b, m in ((6, 81), (22, 82), (38, 81)):
        t.note("strings", b * 16, strings, m, 22, 0.6, a=1.2, rel=0.3)
    t.bus("flute", -25, rev=0.5, dly=0.3)
    t.sing("flute", [(24 * 16 + s, l, m, .85) for s, l, m in ((0, 10, 74), (10, 5, 77), (16, 14, 76), (32, 10, 74), (42, 5, 72), (48, 14, 71), (64, 10, 70), (74, 5, 74), (80, 14, 77), (96, 14, 76), (112, 13, 73))], tone="soft", glide=0.05, bright=1300)
    # --- alarm tripped
    t.bus("h_kick", -21, hi=True)
    t.drum("h_kick", kick, "X.....x.X.....x.", range(40), is_kick=True, f=48, click=0.5, t60=0.32)
    t.bus("h_snare", -23.5, hi=True, rev=0.25)
    t.drum("h_snare", snare, "....X.......X..- ....X.-.....X.-o", range(40), f=188, t60=0.16)
    t.bus("h_shake", -29.5, hi=True)
    t.drum("h_shake", shaker, "x-o-x-o-x-o-x-o-", range(40), pan=0.35)
    t.bus("h_pulse", -23.5, hi=True, duck=0.45, rev=0.12, sweep=([(0, 500), (7, 1600), (8, 700), (23, 2200), (24, 400), (31, 2600), (32, 1200)], 1.8))
    for b, name in enumerate(prog):
        for s in range(16):
            t.note("h_pulse", b * 16 + s, bass, bass_note(name, 45) + (12 if s in (3, 6, 11, 14) else 0), 0.8, 1 if s % 4 == 0 else 0.7, bright=2400, dec=0.08, sub=0.25)
    t.bus("h_str", -25, hi=True, rev=0.3, width=1.2)
    for b in range(40):
        for s in (0, 3, 6, 8, 11, 14):
            for m in v[b][-2:]:
                t.note("h_str", b * 16 + s, strings, m + 12, 1.1, 0.8 if s in (0, 8) else 0.55, a=0.012, rel=0.08)
    t.bus("h_fx", -29, hi=True, rev=0.5)
    for b in (8, 16, 24, 32):
        t.put("h_fx", b * 16, crash(rng("hc%d" % b), 2.0), 0.7, 0.2)
        t.put("h_fx", (b - 1) * 16, riser(t.sec(16), r, 400, 8000), 0.6)
    t.scene = [(0, -2), (7.9, -1), (8, 0), (23.9, 0.3), (24, -2.5), (31.9, -1), (32, 0.6), (39.9, 0)]
    return t, dict(space=dict(t60=1.5, bright=0.4, seed="plate", predelay=0.02, size=1.3), echo=3, echo_fb=0.35)


# ================================================================== garage
def garage():
    """Bram's radio, turned down low. 82 bpm, F major, heavily swung."""
    t = Track("garage", 82, 32, swing=0.27, lufs=-18, tilt=-0.4)
    r = t.r
    A = ["Fmaj9", "Em7b5", "Dm9", "Cm9", "Bbmaj9", "Am7", "Gm9", "C13"]
    A2 = ["Fmaj9", "A7b9", "Dm9", "F13", "Bbmaj9", "Bbm6", "Am7", "Gm9"]
    prog = A + A2 + A + A2
    v = voicings(prog, 60, 4)
    t.bus("keys", -23, rev=0.25, eq=[("lp", 3600, 0.7)], width=1.25)
    for b in range(32):
        hits = [(0, 7, 1), (7, 3, .55), (11, 4, .7)] if b % 2 == 0 else [(0, 6, .95), (6, 3, .6), (13, 3, .6)]
        for s, l, vl in hits:
            for j, m in enumerate(v[b]):
                t.note("keys", b * 16 + s + 0.09 * j, rhodes, m, l, vl * 0.6, pan=(j - 1.5) * 0.25)
    t.bus("bass", -21, duck=0.25)
    for b, name in enumerate(prog):
        root, nxt = bass_note(name, 33), bass_note(prog[(b + 1) % 32], 33)
        lead_in = nxt + (1 if nxt <= root else -1)
        for s, m, l, vl in [(0, root, 5, 1), (6, root, 1.5, .6), (8, root + 7, 3, .8), (11, root + 12 if b % 2 else root + 7, 2, .65), (14, lead_in, 2, .75)]:
            t.note("bass", b * 16 + s, upright, m, l, vl)
    d = [b for b in range(32) if b not in (15, 31)]
    t.bus("kick", -22, eq=[("lp", 6000, 0.7)])
    t.drum("kick", kick, "X......x.x...... X..x......x.....", d, is_kick=True, f=45, click=0.2, t60=0.36, punchy=2.2, human=0.005)
    t.drum("kick", kick, "X...............", (15, 31), is_kick=True, f=45, click=0.2, t60=0.36, punchy=2.2)
    t.bus("snare", -24, rev=0.15, eq=[("lp", 7000, 0.7)])
    t.drum("snare", snare, "....X.......X..' ....X..'....X.'.", d, f=176, t60=0.15, tone=0.7, snap=0.8, human=0.009)
    t.drum("snare", rim, "....x..o....x.o.", (15, 31), human=0.006)
    t.bus("hat", -31, eq=[("lp", 9500, 0.7)])
    t.drum("hat", hat, "x.o'x.o-x.o'x.o.", range(32), t60=0.05, pan=0.2, human=0.006)
    t.drum("hat", shaker, "..-...-...-...-.", rng_bars((8, 32)), pan=-0.4, human=0.006)
    # Whoever is under the car is whistling the tune.
    t.bus("gtr", -24.5, rev=0.35, dly=0.3)
    lick = [(0, 3, 65), (3, 3, 72), (6, 2, 69), (8, 5, 76), (14, 2, 74), (16, 3, 72), (19, 3, 69), (24, 6, 67)]
    for b0 in (0, 4, 16, 20):
        for s, l, m in lick:
            if b0 % 8 == 4:
                m = {76: 74, 74: 72, 67: 64}.get(m, m)
            t.note("gtr", b0 * 16 + s, pizz, m, l, 0.9 if s % 8 == 0 else 0.7, pan=-0.15, dec=0.8, damp=2000)
    t.bus("whistle", -26, rev=0.45, dly=0.35)
    t.sing("whistle", [(8 * 16 + s * 2, l * 2, m + 12, .8) for s, l, m in ((0, 3, 65), (3, 3, 72), (6, 2, 69), (8, 5, 73), (13, 3, 70), (16, 3, 69), (19, 3, 72), (22, 2, 69), (24, 6, 67), (32, 3, 65), (35, 3, 74), (38, 2, 72), (40, 5, 73), (45, 3, 70), (48, 3, 72), (51, 3, 69), (54, 2, 64), (56, 6, 67))],
           tone="soft", glide=0.08, bright=700, vib=0.008)
    t.bus("pad", -31, rev=0.4, width=1.3, sweep=([(0, 500), (12, 1000), (16, 550), (28, 1100)], 0.7))
    t.chords("pad", 0, prog, v, pad, a=0.7, rel=1.2, cents=9)
    t.bus("dust", -42)
    dust = np.zeros(t.N)
    k = r.integers(0, t.N, 900)
    dust[k] = r.standard_normal(900) * r.random(900) ** 3 * 3
    dust = eq(dust, ("hp", 700, 0.7), ("lp", 6000, 0.7), circ=True) + eq(noise(t.N, r, -3), ("hp", 300, 0.7), ("lp", 4000, 0.7), circ=True) * 0.006
    t.put("dust", 0, dust)
    return t, dict(space=dict(t60=1.3, bright=0.35, seed="plate", predelay=0.015, size=1.0), echo=3, echo_fb=0.35)


# ================================================================== finale
def finale():
    """The Keystone. Everything the other tracks were holding back: choir, breaks, brass, and the tune in full. 152 bpm."""
    t = Track("finale", 152, 72, lufs=-13.5)
    r = t.r
    I = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"]
    B = ["Dm", "F", "Bb", "C", "Dm", "Am", "Bb", "A5"]
    M = ["Bbmaj9", "C6", "Dm9", "Dm9", "Gm9", "Am7", "Bbmaj9", "A7sus4"]
    E = ["Em", "G", "C", "D", "Em", "Bm", "C"]  # up a tone; the last A pulls back to D for the loop
    prog = I + I + B + B + M + M + E + ["B5"] + E + ["A"] + ["Dm", "Dm", "Bb", "C", "Gm", "Gm", "A", "A"]
    HOME = THEME[:-1] + [(56, 5, 74), (61, 3, 71)]
    v = voicings(prog, 62, 4)
    hold = range(32, 48)
    full = rng_bars((16, 32), (48, 64))
    drv = [b for b in range(72) if b not in hold]
    t.bus("bass", -19.5, duck=0.45)
    for b, name in enumerate(prog):
        root = bass_note(name, 33)
        if b in hold:
            for s, l in ((0, 7), (8, 5), (14, 2)):
                t.note("bass", b * 16 + s, bass, root, l, 0.9, bright=350, dec=0.5, grit=1.5)
        else:
            for s, o, vl in [(0, 0, 1), (2, 0, .75), (3, 0, .85), (4, 12, .8), (6, 0, .85), (8, 0, .95), (10, 0, .75), (11, 0, .85), (12, 12, .8), (14, 7, .85), (15, 0, .7)]:
                t.note("bass", b * 16 + s, bass, root + o, 0.93, vl, bright=1700, dec=0.085, q=2.0, grit=2.7)
    t.bus("strings", -23.5, rev=0.35, width=1.2)
    for b in range(72):
        if b in hold:
            for m in v[b]:
                t.note("strings", b * 16, strings, m + 12, 15.5, 0.7, a=0.25, rel=0.6)
        else:
            for s, vl in [(0, 1), (2, .6), (3, .75), (6, .9), (8, .8), (10, .65), (11, .75), (14, .85)]:
                for m in v[b][-2:]:
                    t.note("strings", b * 16 + s, strings, m + 12, 1.1, vl * 0.75, a=0.012, rel=0.09)
    t.bus("choir", -23, rev=0.7, width=1.2)
    for b in range(0, 72):
        if b < 16 and b % 2 == 0 or b >= 16:
            for m in v[b][1:]:
                t.note("choir", b * 16, choir, m, 31 if b < 16 else 15.5, 0.7, vowel="a" if b in full else "o", a=0.12 if b in full else 0.5, rel=0.7)
    t.bus("kick", -19.5)
    t.drum("kick", kick, "X..x..x.X..x..x. X..x..x.X..x.xx.", [b for b in drv if b < 48 or b >= 64], is_kick=True, f=49, click=0.7, t60=0.28, punchy=3)
    t.drum("kick", kick, "X...X...X...X...", range(48, 64), is_kick=True, f=50, click=0.8, t60=0.28, punchy=3)
    t.drum("kick", kick, "X.........x.....", hold, is_kick=True, f=45, click=0.4, t60=0.5)
    t.bus("snare", -21, rev=0.3)
    t.drum("snare", snare, "....X.......X... ....X..-....X.-o", full, f=196, t60=0.2, tone=0.7)
    t.drum("snare", snare, "........X.......", hold, f=176, t60=0.3, tone=0.7)
    t.drum("snare", snare, "x...x...x...x... x.x.x.x.x.x.x.x. x.x.x.x.x.x.x.x. xxxxxxxxxXxXXXXX", rng_bars((12, 16), (44, 48)), f=212, t60=0.12, gain=0.6)
    t.bus("tom", -24.5, rev=0.35)
    t.drum("tom", tom, "X..x..x...x..x.. X..x..x...x.xxXX", rng_bars((0, 16), (64, 72)), f=82, t60=0.45)
    t.drum("tom", tom, "..............ox ............xoxX", rng_bars((22, 24), (30, 32), (54, 56), (62, 64)), f=125, pan=0.3)
    t.bus("hat", -28.5)
    t.drum("hat", hat, "x-o-x-o-x-o-x-oo", rng_bars((8, 32), (48, 72)), t60=0.04, pan=0.15)
    t.bus("lead", -20.5, rev=0.35, dly=0.3)
    t.sing("lead", tune(TURN, 16), tone="saw", bright=2800)
    t.sing("lead", tune(TURN, 24, up=12), tone="saw", bright=3600)
    t.sing("lead", tune(TURN, 48, up=14), tone="saw", bright=4400)
    t.sing("lead", tune(HOME, 56, up=14), tone="saw", bright=4800)
    t.bus("voice", -22.5, rev=0.9)
    t.sing("voice", [(32 * 16 + s * 4, l * 4, m, .9) for s, l, m in ((0, 6, 62), (6, 6, 69), (12, 4, 67), (16, 10, 72), (26, 6, 69), (32, 6, 70), (38, 6, 72), (44, 4, 76), (48, 4, 77), (52, 4, 76), (56, 4, 74), (60, 4, 76))], tone="voice", glide=0.12, tail=2)
    t.bus("bell", -27.5, rev=0.7, dly=0.5)
    for b in rng_bars((0, 16), (40, 48), (64, 72)):
        for i, s in enumerate((0, 3, 6, 8, 11, 14)):
            t.note("bell", b * 16 + s, bell, v[b][(i + b) % 4] + 12, 2, 0.8 if s in (0, 8) else 0.55, pan=0.5 * (-1) ** i, dec=1.0, index=1.5)
    t.bus("fx", -26.5, rev=0.5)
    for b in (0, 16, 24, 32, 48, 56, 64):
        t.put("fx", b * 16, crash(rng("fz%d" % b), 2.6), 1, 0.25 * (-1) ** (b // 8))
    for b in (12, 44):
        t.put("fx", b * 16, riser(t.sec(64), r, 250, 10000, tone=50), 0.9)
    for b in (16, 32, 48):
        t.put("fx", b * 16, boom(r, 34, 2.4), 1.2)
    t.scene = [(0, -3), (12, -2.5), (15.9, -1), (16, 0), (31.9, 0), (32, -4), (44, -3), (47.8, -1), (48, 1), (63.9, 1), (64, -2)]
    # --- everything
    t.bus("h_chug", -21.5, hi=True, duck=0.25, width=1.2)
    for b, name in enumerate(prog):
        root = bass_note(name, 38)
        if b in hold:
            t.note("h_chug", b * 16, chug, root, 15, 0.9, mute=False)
        else:
            for s, vl in [(0, 1), (2, .7), (3, .85), (6, .9), (8, .8), (10, .75), (11, .85), (14, .9)]:
                t.note("h_chug", b * 16 + s, chug, root, 1.2, vl)
    t.bus("h_brass", -20.5, hi=True, rev=0.35)
    for b0, notes in ((0, HEAD + [(16, 14, 70)] + [(32 + s, l, m) for s, l, m in HEAD] + [(48, 7, 69), (56, 7, 73)]), (8, HEAD + [(16, 14, 74), (32, 14, 70), (48, 7, 69), (56, 7, 73)]),
                      (16, TURN), (24, TURN), (64, HEAD + [(16, 14, 74), (32, 14, 70), (48, 7, 69), (56, 7, 73)])):
        for s, l, m, vl in tune(notes, b0):
            t.note("h_brass", s, brass, m, l * 0.94, vl)
            t.note("h_brass", s, brass, m - 12, l * 0.94, vl * 0.6)
    for b0, notes in ((48, TURN), (56, HOME)):
        base = tune(notes, b0, up=2)
        for s, l, m, vl in base + harmony(base, prog):
            t.note("h_brass", s, brass, m, l * 0.94, vl * 0.85)
    t.bus("h_break", -25, hi=True, rev=0.15)
    t.drum("h_break", ride, "x.x.x.x.x.x.x.x.", drv, t60=0.35, pan=0.3)
    t.drum("h_break", snare, "..-..-.-..-..... ..-....-..-..-..", drv, f=245, t60=0.08, tone=0.4, pan=-0.15)
    t.drum("h_break", clap, "....X.......X...", drv, gain=0.8)
    t.bus("h_saw", -24, hi=True, rev=0.3, duck=0.6, width=1.3)
    for b in range(16, 64):
        for s, l, vl in ([(0, 15, .8)] if b in hold else [(0, 5, 1), (6, 3, .85), (10, 5, .9)]):
            for m in v[b]:
                t.note("h_saw", b * 16 + s, supersaw, m + 12, l, vl / 2, bright=6500 if b in full else 2600)
    return t, dict(space=dict(t60=2.4, bright=0.55, seed="hall", predelay=0.02, size=2.2), echo=3)


TRACKS = {f.__name__: f for f in (finale, race, island_chase, combat, flight, island_cruise, heist, menu, cloud, garage)}
QUALITY = 4  # libvorbis -q:a, about 130 kbps


def render(name, out):
    t, desk = TRACKS[name]()
    base, hi = t.mixdown(**desk)
    wavio.write_ogg(os.path.join(out, name + ".ogg"), base, QUALITY)
    if hi is not None:
        wavio.write_ogg(os.path.join(out, name + "_hi.ogg"), hi, QUALITY)
    corr = " ".join("%+.0f" % c for c in t.eq_applied)
    print("  %-14s %.2f bpm %d bars %.1fs  master eq [%s] dB, limiter up to %.1f dB" % (name, t.bpm, t.bars, t.N / SR, corr, t.limited), flush=True)
