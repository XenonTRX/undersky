"""Ship, weapon and sky sounds. Each function takes (r, v): a seeded generator and the variant index."""
from parts import *
from registry import sfx


# ------------------------------------------------------------------ ship loops
@sfx("ship_engine", loop=True, loud=-21)
def ship_engine(r, v):
    n = secs(8.0)
    q = lambda f: quant(f, n)
    # Warm turbine: beating low saws under a soft lid that breathes.
    hum = sum(saw(q(f), n, r.random()) * a for f, a in
              [(D * 2, 1), (D * 2 * 1.006, 0.9), (D * 2 * 0.9945, 0.9), (D * 3, 0.45), (D * 3 * 1.004, 0.4), (D * 4, 0.35), (D * 4 * 0.997, 0.3)])
    hum = eq(hum, ("lp", 310, 0.8), ("lp", 700, 0.6), ("peak", 150, 1.0, 3), circ=True)
    hum = drive(hum / np.std(hum) * 0.35, 1.3, 0.15, circ=True)
    sub = sine(q(D), n) * 0.35 * (1 + 0.15 * wander(n, r, 0.6))
    # Air through the intake and a blade tone too soft to notice until it is gone.
    air = eq(noise(n, r, -4), ("hp", 180, 0.6), ("lp", 1500, 0.6), ("peak", 620, 1.4, 5), circ=True)
    air = air / np.std(air) * 0.11 * (1 + 0.2 * wander(n, r, 1.5))
    wob = 1 + 0.0025 * np.sin(TAU * q(0.75) * tt(n))
    blade = sum(sine(q(f) * wob, start=r.random()) * a for f, a in [(D * 24, 0.5), (D * 24.09, 0.4), (D * 36, 0.22), (D * 48.1, 0.1)])
    rock = rock_choir(n, r, [D * 8, D * 12], "u", 4, 4.6, 0.007, 0.05) * (0.8 + 0.2 * np.sin(TAU * q(0.25) * tt(n)))
    return hum + sub + air + blade * 0.022 + rock * 0.085


@sfx("ship_boost", loop=True, loud=-18)
def ship_boost(r, v):
    n = secs(5.0)
    roar = drive(eq(noise(n, r, -4), ("hp", 45, 0.7), ("peak", 95, 1.6, 8), ("peak", 240, 1.2, 5), ("lp", 2600, 0.6), circ=True) * 0.8, 1.6, circ=True)
    flutter = 1 + 0.22 * wander(n, r, 22) + 0.15 * wander(n, r, 6)
    tear = crackle(r, n, 260, 250, 3200, 3) * 0.7
    growl = saw(quant(D * 1.5, n), n) + saw(quant(D * 1.507, n), n, 0.4)
    growl = drive(eq(growl, ("lp", 420, 0.9), circ=True), 2.2, circ=True)
    hiss = eq(noise(n, r), ("hp", 2500, 0.6), ("lp", 8000, 0.6), circ=True) * 0.05
    return roar * flutter * 0.6 + tear * 0.5 + growl * 0.33 + hiss


@sfx("cruise_charge", loop=True, loud=-19, loop_from=4.0)
def cruise_charge(r, v):
    """4 s of rise (Tuning.CRUISE_CHARGE_TIME), then a 2 s loop holding at the brink."""
    rise, hold = secs(4.0), secs(2.0)
    n = rise + hold
    k = np.minimum(np.arange(n) / rise, 1.0)
    ease = k ** 1.6
    raw = np.zeros(n)
    for mult, a, det in [(2, 1.0, 0), (2, 0.8, 0.5), (3, 0.6, 0), (4, 0.55, -0.5), (6, 0.35, 0.5), (8, 0.25, 0)]:
        top = round(D * mult * 2) / 2 + det  # whole cycles in the 2 s hold
        raw += a * saw(top * 2 ** (-(1 - ease) * 0.6))  # the ship also bends the pitch up
    tonal = svf(drive(raw * 0.3, 1.5), 160 + 2900 * ease ** 1.5, 1.3)
    trem = 0.72 + 0.28 * np.sin(TAU * phase_of(3 + 13 * ease))
    wind = np.tile(eq(noise(hold, r, -3), ("bp", 900, 0.6), circ=True), 3)[:n]
    wind = wind / np.std(wind) * 0.16 * ease ** 1.4
    whine = sine(1174.0 * 2 ** (-(1 - ease) * 2.2)) * 0.05 * ease
    y = tonal * trem * (0.35 + 0.65 * ease) + wind + whine
    y[:secs(0.12)] *= np.linspace(0, 1, secs(0.12))
    # Everything repeats every 2 s once held; lean the last 60 ms into what precedes the loop point to be exact.
    m = secs(0.06)
    w = np.linspace(0, 1, m)
    y[-m:] = y[-m:] * (1 - w) + y[rise - m:rise] * w
    return y


@sfx("cruise_loop", loop=True, loud=-20)
def cruise_loop(r, v):
    n = secs(9.0)
    q = lambda f: quant(f, n)
    rush = eq(noise(n, r, -4.5), ("hp", 32, 0.7), ("peak", 70, 0.9, 5), ("lp", 900, 0.5), circ=True)
    rush = rush / np.std(rush) * 0.27 * (1 + 0.16 * wander(n, r, 1.2))
    wind = eq(noise(n, r, -2), ("hp", 500, 0.6), ("peak", 1300, 1.0, 4), ("lp", 4200, 0.5), circ=True)
    wind = wind / np.std(wind) * 0.055 * (1 + 0.35 * wander(n, r, 0.7))
    drone = sum(saw(q(f), n, r.random()) * a for f, a in [(D, 1), (D * 1.008, 1), (D * 2, 0.6), (D * 2.013, 0.6), (D * 3, 0.4), (D * 4.01, 0.25)])
    drone = eq(drone, ("lp", 230, 0.9), circ=True)
    drone = drive(drone / np.std(drone) * 0.3, 1.5, circ=True) * (0.85 + 0.15 * np.sin(TAU * q(1.33) * tt(n)))
    rock = rock_choir(n, r, [D * 8, D * 12, D * 16], "o", 4, 4.2, 0.006, 0.06)
    return rush + wind + drone * 0.75 + rock * 0.06


@sfx("lift_strain", loop=True, loud=-21)
def lift_strain(r, v):
    n = secs(6.0)
    q = lambda f: quant(f, n)
    # Rock being asked to go somewhere it does not belong: grinding fundamental, a choir in pain a semitone apart.
    shake = 1 + 0.22 * np.sin(TAU * q(7.5) * tt(n)) + 0.12 * wander(n, r, 11)
    base = fm(q(D * 2), 1.0, 2.2 + 0.9 * wander(n, r, 0.8) * 0.6, n) + 0.6 * fm(q(D * 3), 0.5, 1.8, n)
    base = drive(eq(base, ("lp", 520, 0.9), circ=True), 2.0, circ=True)
    cry = rock_choir(n, r, [D * 12, D * 12.75], "a", 3, 5.8, 0.012, 0.08, 0.92)
    creak = eq(crackle(r, n, 75, 180, 1800, 2.0), ("peak", 420, 4, 12), ("peak", 910, 5, 9), circ=True)
    return base * 0.33 * shake + cry * 0.17 * (0.8 + 0.2 * shake) + creak * 0.55


# ------------------------------------------------------------------ ship one-shots
@sfx("cruise_on", loud=-13, bright=2)
def cruise_on(r, v):
    n = secs(2.6)
    t = tt(n)
    boom = sine(30 + 120 * np.exp(-t / 0.09)) * decay(n, 1.5, 0.004)
    fc = 300 + 6500 * np.exp(-((t - 0.10) / 0.16) ** 2) + 900 * np.exp(-t / 0.8)
    whoosh = swept_noise(r, n, fc, 0.8, "lp") * decay(n, 2.0, 0.05)
    bloom = rock_choir(n, r, [D * 8, D * 12, D * 16, D * 18], "a", 5, 5.0, 0.006, 0.03, quant=False, circ=False) * decay(n, 2.2, 0.06)
    tear = crackle(r, n, 300, 300, 5000) * decay(n, 0.5, 0.01)
    y = drive(boom * 1.1 + whoosh * 0.9 + tear * 0.4, 1.4) + bloom * 0.22
    return reverb(y, 0.25, t60=1.8, bright=0.4, seed="sky", size=2)


@sfx("cruise_off", loud=-17)
def cruise_off(r, v):
    n = secs(1.7)
    t = tt(n)
    down = saw(D * 4 * 2 ** (-2.2 * (t / 1.7) ** 0.6)) + saw(D * 4.03 * 2 ** (-2.2 * (t / 1.7) ** 0.6))
    down = svf(down, 1900 * np.exp(-t / 0.45) + 90, 1.4) * decay(n, 1.6, 0.01)
    air = swept_noise(r, n, 3800 * np.exp(-t / 0.35) + 220, 0.9, "lp") * decay(n, 1.4, 0.015)
    return reverb(mix((down, 0.35), (air, 0.7), (thump(120, 40, 0.4, 0.05), 0.55)), 0.22, t60=1.3, seed="sky", size=2)


@sfx("ship_land", loud=-16, bright=3)
def ship_land(r, v):
    clank = metal(r, 170, secs(0.9), 0.6, 16)
    hiss = burst(r, 0.75, 1400, 7500, 0.05)
    servo = pulse(curve(secs(0.42), [(0, 95), (0.3, 150), (0.42, 120)]), width=0.35) * adsr(secs(0.42), 0.03, 0.2, 0.8, 0.08)
    servo = lp(servo, 900, 1.5)
    return reverb(mix((servo, 0.16), (thump(120, 38, 0.5, 0.03, 2.4), 1.0, 0.36), (clank, 0.32, 0.365), (burst(r, 0.12, 120, 1500), 0.9, 0.36),
                      (thump(90, 42, 0.3, 0.02), 0.5, 0.52), (metal(r, 230, secs(0.5), 0.35), 0.14, 0.53), (hiss, 0.42, 0.62)),
                  0.2, t60=1.0, bright=0.4, seed="hangar", size=1.6)


@sfx("ship_launch", loud=-15)
def ship_launch(r, v):
    n = secs(2.2)
    t = tt(n)
    fc = curve(n, [(0, 250), (0.25, 900), (0.9, 3800), (2.2, 700)], "exp")
    gust = swept_noise(r, n, fc, 0.8, "lp") * curve(n, [(0, 0), (0.08, 0.8), (0.8, 1), (2.2, 0)]) ** 1.3
    lift = rock_choir(n, r, [D * 4, D * 8, D * 12], "o", 5, 5, 0.006, 0.03, quant=False, circ=False) * curve(n, [(0, 0), (0.7, 1), (2.2, 0)])
    hum = svf(saw(D * 2 * 2 ** curve(n, [(0, 0), (1.0, 1), (2.2, 1.0)])), 480, 1.0) * curve(n, [(0, 0), (0.2, 1), (1.2, 0.7), (2.2, 0)])
    return reverb(mix((thump(150, 45, 0.6, 0.05, 2), 0.9), (gust, 0.85), (lift, 0.28), (hum, 0.4), (metal(r, 210, secs(0.4), 0.25), 0.18)), 0.2, t60=1.4, seed="sky", size=2)


@sfx("shield_down", loud=-14, bright=5)
def shield_down(r, v):
    n = secs(1.5)
    t = tt(n)
    f = 1500 * 2 ** (-3.6 * (t / 1.0).clip(0, 1) ** 0.7)
    fall = np.sin(TAU * phase_of(f) + 2.5 * np.sin(TAU * phase_of(f * 1.51))) * decay(n, 1.1, 0.002)
    shards = scatter(r, 1.0, 34, lambda q: glass(q, secs(0.2), q.uniform(1300, 3000), 6, 0.16), 2.6)
    return reverb(mix((fall, 0.42), (shards, 0.5), (thump(260, 48, 0.5, 0.06, 2.2), 0.95), (crackle(r, n, 200, 900, 8000) * decay(n, 0.9), 0.45),
                      (crack(r, 0.05), 0.8)), 0.25, t60=1.1, seed="shield")


@sfx("shield_up", loud=-19)
def shield_up(r, v):
    n = secs(1.3)
    t = tt(n)
    f = D * 8 * 2 ** curve(n, [(0, -1), (0.45, 1), (1.3, 1)])
    tone = sum(np.sin(TAU * phase_of(f * m) + 1.2 * np.exp(-t / 0.5) * np.sin(TAU * phase_of(f * m * 2.0))) * a for m, a in [(1, 1), (1.5, 0.6), (2, 0.4), (3.01, 0.15)])
    env = curve(n, [(0, 0), (0.4, 1), (0.55, 0.8), (1.3, 0)]) ** 1.5
    air = swept_noise(r, n, curve(n, [(0, 500), (0.5, 5000), (1.3, 3000)], "exp"), 1.5) * env
    return reverb(mix((tone * env, 0.35), (air, 0.3), (modal(secs(0.8), [D * 32, D * 48, D * 64], [0.8, 0.6, 0.4], [1, 0.6, 0.3]), 0.08, 0.42)), 0.35, t60=1.4, bright=0.7, seed="shield")


@sfx("shield_hit", 4, loud=-17)
def shield_hit(r, v):
    n = secs(0.55)
    t = tt(n)
    f0 = [220, 247, 196, 262][v]
    f = f0 * (1 + 1.4 * np.exp(-t / 0.018))
    ring = np.sin(TAU * phase_of(f) + 3.2 * np.exp(-t / 0.09) * np.sin(TAU * phase_of(f * 2.76))) * decay(n, 0.42, 0.001)
    return reverb(mix((ring, 0.6), (thump(180, 80, 0.12), 0.5), (crackle(r, n, 420, 1500, 9000) * decay(n, 0.25), 0.45), (crack(r, 0.02, 2000, 9000), 0.5)), 0.18, t60=0.6, seed="shield")


@sfx("hull_hit", 4, loud=-15, bright=5)
def hull_hit(r, v):
    base = [150, 185, 132, 210][v]
    return reverb(mix((impact(r, 1.0), 0.9), (metal(r, base, secs(0.55), 0.38, 18), 0.5), (burst(r, 0.16, 300, 3800), 0.8),
                      (scatter(r, 0.4, 7, lambda q: metal(q, q.uniform(900, 2200), secs(0.12), 0.1) * 0.5), 0.35, 0.04)), 0.15, t60=0.5, seed="hull")


@sfx("flare", 2, loud=-17)
def flare(r, v):
    n = secs(1.1)
    t = tt(n)
    sizzle = band_noise(n, r, 1800, 9500) * decay(n, 1.0, 0.03) * (1 + 0.5 * wander(n, r, 40)) * 0.25
    whistle = sine((2300 + 200 * v) * np.exp(-t * 0.55)) * decay(n, 0.8, 0.02)
    return reverb(mix((thump(320, 90, 0.12, 0.012, 2), 1.0), (crack(r, 0.03), 0.7), (sizzle, 0.75), (whistle, 0.07)), 0.18, t60=0.8, seed="sky", size=2)


@sfx("ship_explode", 3, loud=-9.5, bright=3.5)
def ship_explode(r, v):
    a = explosion(r, 1.35 + 0.1 * v, 3.2, 0.8, 0.8)
    b = explosion(r, 0.7, 1.5, 0.3, 0.3)
    groan = drive(eq(fm(D * 1.5, 1.41, 3 * np.exp(-tt(secs(1.6)) / 0.7), secs(1.6)), ("lp", 700, 0.8)), 1.5) * decay(secs(1.6), 1.6, 0.05)
    return mix((b, 0.55), (a, 1.0, 0.11 + 0.03 * v), (groan, 0.25, 0.2))


# ------------------------------------------------------------------ guns: one identity each
@sfx("gun_pulse", 4, loud=-17)
def gun_pulse(r, v):
    """Tight blue bolt: a falling chirp with a chest under it. Short, because it fires seven times a second."""
    n = secs(0.2)
    t = tt(n)
    k = [1.0, 1.05, 0.95, 1.02][v]
    f = k * (210 + 1650 * np.exp(-t / 0.016) + 420 * np.exp(-t / 0.06))
    zap = np.sin(TAU * phase_of(f) + 1.5 * np.exp(-t / 0.03) * np.sin(TAU * phase_of(f * 0.5))) * decay(n, 0.17, 0.0006)
    y = mix((drive(zap, 1.8), 0.55), (thump(230 * k, 82, 0.10, 0.012, 2.0), 0.7), (burst(r, 0.045, 700, 5200, 0.0004), 0.7))
    return reverb(lp(y, 8500), 0.12, t60=0.35, bright=0.3, seed="gun", predelay=0.004)


@sfx("gun_autocannon", 4, loud=-15, bright=5)
def gun_autocannon(r, v):
    k = [1.0, 0.94, 1.06, 0.98][v]
    y = mix((thump(300 * k, 58, 0.14, 0.014, 3.0), 1.0), (burst(r, 0.07, 250, 4200, 0.0003), 1.5), (crack(r, 0.014, 2500, 13000), 0.9),
            (metal(r, 640 * k, secs(0.12), 0.09, 12), 0.22, 0.018), (metal(r, 1250 * k, secs(0.1), 0.05, 8), 0.12, 0.062))
    return reverb(drive(y, 1.7), 0.16, t60=0.45, bright=0.35, seed="gun", predelay=0.006)


@sfx("gun_scatter", 3, loud=-14, bright=5)
def gun_scatter(r, v):
    n = secs(0.45)
    t = tt(n)
    sparks = np.zeros(n)
    for i in range(8):
        a = secs(r.uniform(0, 0.022))
        f = r.uniform(900, 2600) * np.exp(-t / r.uniform(0.05, 0.11)) + 260
        s = np.sin(TAU * phase_of(f) + 1.2 * np.sin(TAU * phase_of(f * 1.5))) * decay(n, r.uniform(0.12, 0.3), 0.0008)
        sparks[a:] += s[:n - a]
    y = mix((thump(240, 50, 0.24, 0.02, 2.8), 1.1), (burst(r, 0.16, 300, 6500, 0.0005), 1.2), (sparks, 0.17), (crack(r, 0.02), 0.6))
    return reverb(drive(y, 1.4), 0.18, t60=0.6, seed="gun", bright=0.4)


@sfx("gun_lance", 2, loud=-13, bright=2)
def gun_lance(r, v):
    """One heavy sunbeam: snap, 0.25 s of torn light, then the air closing behind it."""
    n = secs(1.3)
    t = tt(n)
    beam_env = curve(n, [(0, 0), (0.004, 1), (0.22, 0.85), (0.34, 0.12), (1.3, 0)])
    f = D * 6 * (1 + 0.5 * np.exp(-t / 0.02)) * (1 - 0.06 * t)
    beam = saw(f) + saw(f * 1.007) + 0.7 * saw(f * 1.498) + 0.5 * saw(f * 2.01)
    beam = drive(beam * 0.5 * (1 + 0.5 * np.sin(TAU * 97 * t)), 2.2)
    beam = svf(beam, 700 + 5200 * np.exp(-t / 0.16), 1.2) * beam_env
    sear = band_noise(n, r, 1600, 9000) * beam_env * 0.22 + band_noise(n, r, 900, 5000) * decay(n, 1.1, 0.02) * 0.05
    return reverb(mix((beam, 0.6), (sear, 0.8), (thump(420, 44, 0.45, 0.022, 2.6), 1.0), (crack(r, 0.03), 1.0), (sine(D * 48 * (1 - 0.1 * t)) * decay(n, 0.9, 0.1), 0.035)),
                  0.28, t60=1.4, seed="sky", size=1.6)


@sfx("gun_singer", 4, loud=-17)
def gun_singer(r, v):
    """A voice, not a gun: a short sung note that bends up as it leaves, answered by its own echo."""
    n = secs(0.62)
    t = tt(n)
    note = D * 8 * 2 ** ([0, 5, 7, 10][v] / 12)
    f = note * 2 ** ((0.9 * np.exp(-t / 0.035) + 0.35 * np.maximum(t - 0.15, 0) / 0.5 * 2) / 12) * (1 + 0.012 * np.sin(TAU * 6.5 * t) * np.clip(t / 0.15, 0, 1))
    src = saw(f) + saw(f * 1.006, start=0.3) + 0.6 * saw(f * 0.5, start=0.1)
    ah = formants(np.pad(src, (0, 1000)), "a", 1.12, circ=False)[:n]
    oo = formants(np.pad(src, (0, 1000)), "u", 1.12, circ=False)[:n]
    w = np.exp(-t / 0.12)
    voice = ah / np.std(ah) * w + oo / np.std(oo) * (1 - w)
    voice *= decay(n, 0.55, 0.006)
    shimmer = modal(n, [note * 4.02, note * 6.01, note * 8.05], [0.4, 0.3, 0.2], [1, 0.6, 0.3])
    return reverb(mix((voice, 0.3), (shimmer, 0.09), (thump(note * 0.9, note / 4, 0.13, 0.015), 0.5), (burst(r, 0.03, 1200, 6000), 0.35)), 0.4, t60=1.0, bright=0.6, seed="choir")


@sfx("gun_glasswind", 3, loud=-16)
def gun_glasswind(r, v):
    n = secs(0.6)
    t = tt(n)
    k = [1.0, 1.12, 0.89][v]
    ping = modal(n, k * np.array([1175, 1760, 2637, 3322, 4699, 6272]), [0.42, 0.34, 0.26, 0.2, 0.14, 0.1], [1, 0.8, 0.6, 0.45, 0.3, 0.2], r)
    wind = swept_noise(r, n, 900 + 5200 * np.exp(-((t - 0.03) / 0.05) ** 2), 2.2) * decay(n, 0.35, 0.004)
    split = scatter(r, 0.5, 14, lambda q: glass(q, secs(0.12), q.uniform(1800, 3400), 5, 0.1) * 0.6, 1.8)
    return reverb(mix((ping, 0.2), (wind, 0.75), (split, 0.4, 0.05), (thump(260, 95, 0.12, 0.012), 0.6)), 0.25, t60=0.8, bright=0.8, seed="glass")


@sfx("gun_undertow", 2, loud=-12, bright=4)
def gun_undertow(r, v):
    """Gravity leaving the barrel: the sound is pulled in before it is let go."""
    pre = secs(0.16)
    suck = swept_noise(r, pre, curve(pre, [(0, 200), (0.16, 2400)], "exp"), 1.4) * np.linspace(0, 1, pre) ** 2.5
    n = secs(1.6)
    t = tt(n)
    f = 31 + 90 * np.exp(-t / 0.12)
    wob = 1 + 0.35 * np.sin(TAU * phase_of(3 + 9 * np.exp(-t / 0.5)))
    deep = drive((sine(f) + 0.45 * sine(f * 2.02) + 0.2 * saw(f * 3)) * decay(n, 1.5, 0.004) * wob, 2.0)
    hollow = rock_choir(n, r, [D * 4, D * 4.24], "u", 3, 4, 0.01, quant=False, circ=False) * decay(n, 1.4, 0.03)
    y = mix((suck, 0.55), (deep, 1.0, 0.16), (hollow, 0.25, 0.16), (burst(r, 0.3, 90, 900, 0.004), 0.8, 0.16))
    return reverb(y, 0.25, t60=1.6, bright=0.2, lowcut=60, seed="deep", size=2)


# ------------------------------------------------------------------ missiles
def _rocket(r, dur, f0, tone=0.12, low=1.0):
    n = secs(dur)
    t = tt(n)
    fc = f0 * (0.5 + 2.6 * np.exp(-((t - 0.09) / 0.12) ** 2) + 0.6 * np.exp(-t / 0.5))
    y = swept_noise(r, n, fc, 0.9, "lp") * decay(n, dur * 0.95, 0.02) * (1 + 0.25 * wander(n, r, 30))
    y += tone * sine(f0 * 0.42 * 2 ** (-0.9 * t / dur)) * decay(n, dur * 0.7, 0.03)
    return mix((drive(y, 1.6), 0.8), (thump(190, 52, 0.2 * low, 0.02, 2.2), 0.8 * low), (crack(r, 0.02, 900, 8000), 0.6))


@sfx("missile_dart", 2, loud=-15)
def missile_dart(r, v):
    return reverb(_rocket(r, 1.1, 1500 + 150 * v), 0.2, t60=1.2, seed="sky", size=2)


@sfx("missile_disruptor", 2, loud=-16)
def missile_disruptor(r, v):
    n = secs(1.0)
    t = tt(n)
    f = 420 * 2 ** (0.6 * np.sin(TAU * phase_of(9 + 22 * t)) * np.exp(-t / 0.6)) * np.exp(-t * 0.5)
    warble = np.sin(TAU * phase_of(f) + 2.2 * np.sin(TAU * phase_of(f * 1.5))) * decay(n, 0.95, 0.01)
    return reverb(mix((_rocket(r, 0.9, 1900, 0.0, 0.7), 0.6), (lp(warble, 3500), 0.3), (crackle(r, n, 200, 1200, 8000) * decay(n, 0.8), 0.35)), 0.22, t60=1.0, seed="shield")


@sfx("missile_swarm", 2, loud=-15)
def missile_swarm(r, v):
    parts = [(_rocket(r, 0.65, r.uniform(1600, 2700), 0.1, 0.55), 0.6 * (0.92 ** i), i * 0.068 + r.uniform(0, 0.014)) for i in range(6)]
    return reverb(mix(*parts), 0.2, t60=1.1, seed="sky", size=2)


@sfx("missile_stormseed", loud=-14, bright=4)
def missile_stormseed(r, v):
    n = secs(2.2)
    t = tt(n)
    hum = rock_choir(n, r, [D * 4, D * 6, D * 8.48], "o", 4, 5, 0.012, quant=False, circ=False) * curve(n, [(0, 0), (0.5, 1), (2.2, 0)])
    sparks = crackle(r, n, 130, 800, 9000, 3) * curve(n, [(0, 0.2), (0.6, 1), (2.2, 0)])
    low = drive(sine(D * (1 + 0.8 * np.exp(-t / 0.1))) * decay(n, 1.6, 0.003), 2)
    return reverb(mix((low, 0.9), (metal(r, 120, secs(0.9), 0.7, 10), 0.3), (hum, 0.32), (sparks, 0.5)), 0.3, t60=1.8, seed="deep", bright=0.4, size=2)


@sfx("explosion", 4, loud=-11, bright=3.5)
def explosion_(r, v):
    return explosion(r, [1.0, 0.85, 1.15, 0.95][v], 2.4, 0.35, 0.5)


@sfx("lock_on", loud=-20)
def lock_on(r, v):
    n = secs(0.09)
    b = lambda f: (np.sin(TAU * f * tt(n) + 0.9 * np.sin(TAU * 2 * f * tt(n)))) * adsr(n, 0.002, 0.03, 0.6, 0.03)
    return reverb(mix((b(D * 24), 0.5), (b(D * 24), 0.5, 0.1), (b(D * 32), 0.62, 0.2), (crack(r, 0.006, 2000, 8000), 0.2)), 0.15, t60=0.4, seed="cockpit", bright=0.6)


@sfx("lock_warning", loop=True, loud=-19)
def lock_warning(r, v):
    """Two uneasy tones a semitone apart, close enough to a heartbeat to raise yours."""
    n = secs(0.8)
    out = np.zeros(n)
    for at, f, g in [(0.0, D * 20.4, 1.0), (0.13, D * 19.25, 0.85), (0.4, D * 20.4, 1.0), (0.53, D * 19.25, 0.85)]:
        k = secs(0.105)
        s = pulse(f, k, 0.3) * adsr(k, 0.003, 0.05, 0.75, 0.025)
        s = lp(s, 3400, 0.8) + 0.4 * sine(f / 2, k) * adsr(k, 0.004, 0.04, 0.6, 0.03)
        out[secs(at):secs(at) + k] += s * g
    return reverb(out, 0.12, circ=True, t60=0.35, seed="cockpit", bright=0.5)


# ------------------------------------------------------------------ sky and clouds
@sfx("cloud_wind", loop=True, loud=-25)
def cloud_wind(r, v):
    n = secs(12.0)
    low = eq(noise(n, r, -5), ("hp", 40, 0.7), ("lp", 500, 0.6), circ=True)
    out = low / np.std(low) * 0.3 * (1 + 0.3 * wander(n, r, 0.4))
    # Several hollow resonances drifting on their own: the cloud has a shape. Two passes, keep the settled one.
    for i, f in enumerate([230, 410, 690, 1150]):
        fc = f * 2 ** (0.2 * wander(n, r, 0.25))
        y = svf(np.tile(noise(n, r, -2), 2), np.tile(fc, 2), 11, "bp")[n:]
        out += y / np.std(y) * 0.10 / (1 + i * 0.5) * np.clip(1 + 0.6 * wander(n, r, 0.35), 0.05, 3)
    return out


@sfx("wind_high", loop=True, loud=-26)
def wind_high(r, v):
    n = secs(11.0)
    a = eq(noise(n, r, -3.5), ("hp", 120, 0.6), ("lp", 1200, 0.5), circ=True)
    b = eq(noise(n, r, -2), ("hp", 900, 0.6), ("lp", 5200, 0.5), circ=True)
    return a / np.std(a) * 0.25 * np.clip(1 + 0.3 * wander(n, r, 0.45), 0.2, 3) + b / np.std(b) * 0.055 * np.clip(1 + 0.55 * wander(n, r, 0.7), 0.05, 3)


@sfx("thunder", 3, loud=-11, bright=3)
def thunder(r, v):
    dur = [4.5, 5.2, 3.8][v]
    n = secs(dur)
    t = tt(n)
    crackling = np.zeros(n)
    for i in range(7 + 2 * v):
        at = secs(r.uniform(0, 0.35) * (i > 0))
        b = burst(r, r.uniform(0.05, 0.2), 500, 9000, 0.0005)
        crackling[at:at + len(b)] += b * r.uniform(0.4, 1)
    roll = noise(n, r, -6)
    env = sum(np.exp(-((t - c) / w) ** 2) * a for c, w, a in [(0.15, 0.2, 1.0)] + [(r.uniform(0.4, dur * 0.7), r.uniform(0.15, 0.5), r.uniform(0.35, 0.8)) for _ in range(6)])
    roll = svf(roll, 90 + 900 * np.exp(-t / 0.7), 0.8) * env * np.exp(-t / (dur * 0.45))
    y = mix((crackling, 0.8), (drive(roll / np.max(np.abs(roll)), 1.8), 1.0), (thump(110, 30, 1.2, 0.1, 2.2), 0.8))
    return reverb(y, 0.4, t60=3.0, bright=0.12, lowcut=45, seed="valley", size=3)


@sfx("leviathan_call", 2, loud=-14, bright=3)
def leviathan_call(r, v):
    n = secs(5.0)
    t = tt(n)
    f = curve(n, [(0, 62), (0.8, 98), (1.9, 74), (2.6, 132), (3.4, 88), (5, 41)] if v == 0 else [(0, 118), (0.7, 70), (2.0, 82), (2.9, 49), (5, 36)], "exp")
    f = f * (1 + 0.015 * np.sin(TAU * 5.2 * t) + 0.006 * wander(n, r, 8))
    env = curve(n, [(0, 0), (0.5, 1), (1.7, 0.6), (2.5, 1), (3.6, 0.7), (5, 0)]) ** 1.3
    throat = saw(f) + 0.6 * saw(f * 0.5) + 0.5 * np.sin(TAU * phase_of(f * 1.5) + 2 * np.sin(TAU * phase_of(f * 0.25)))
    y = svf(throat, 260 + 420 * env, 2.6) + 0.8 * svf(throat, 620 + 500 * np.sin(TAU * 0.3 * t), 5, "bp")
    y = drive(y * env * 0.7, 1.8)
    sub = sine(f * 0.5) * env
    breath = swept_noise(r, n, 300 + 500 * env, 1.4) * env
    return reverb(mix((y, 0.5), (sub, 0.6), (breath, 0.18)), 0.75, t60=4.0, bright=0.18, lowcut=40, seed="valley", size=3)


@sfx("creature_hit", 3, loud=-15, bright=3)
def creature_hit(r, v):
    n = secs(0.8)
    t = tt(n)
    f = [150, 125, 175][v] * (1 + 0.9 * np.exp(-((t - 0.09) / 0.07) ** 2)) * np.exp(-t * 0.6) * (1 + 0.03 * wander(n, r, 30))
    cry = drive(formants(np.pad(saw(f) + 0.7 * saw(f * 0.503), (0, 2000)), "o", 0.7, circ=False)[:n], 1.0)
    cry = cry / np.max(np.abs(cry)) * adsr(n, 0.03, 0.2, 0.4, 0.4)
    return reverb(mix((thump(150, 48, 0.25, 0.02, 2), 1.0), (burst(r, 0.12, 120, 1400), 1.2), (cry, 0.55, 0.02)), 0.3, t60=1.6, bright=0.2, seed="deep", size=2)


@sfx("relic_hum", loop=True, loud=-22)
def relic_hum(r, v):
    n = secs(8.0)
    q = lambda f: quant(f, n)
    bowl = sum(sine(q(f), n, r.random()) * a * (0.7 + 0.3 * np.sin(TAU * q(b) * tt(n) + p)) for f, a, b, p in
               [(D * 8, 1, 0.5, 0), (D * 8.03, 0.8, 0.375, 1), (D * 12, 0.7, 0.25, 2), (D * 12.03, 0.5, 0.625, 3), (D * 18, 0.35, 0.375, 4), (D * 24.06, 0.2, 0.5, 5), (D * 36, 0.1, 0.25, 1)])
    sing = rock_choir(n, r, [D * 8, D * 12, D * 16], "a", 5, 4.8, 0.008, 0.05)
    low = sine(q(D * 2), n) + 0.6 * sine(q(D * 2.02), n)
    return reverb(bowl * 0.13 + sing * 0.33 + low * 0.2, 0.5, circ=True, t60=2.6, bright=0.6, seed="choir")
