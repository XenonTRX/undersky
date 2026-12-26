"""Cars, streets, gadgets, heists."""
from parts import *
from registry import sfx


# ------------------------------------------------------------------ engines
def firing(n, cycles, r, order, jitter=0.05, wobble=0.0015):
    """Impulse train of a four-stroke: `order` lists (phase in cycle, strength). Wraps exactly after n samples."""
    x = np.zeros(n)
    L = n / cycles
    for c in range(cycles):
        for p, a in order:
            at = ((c + p + r.normal(0, wobble)) * L) % n
            i = int(at)
            fr = at - i
            g = a * (1 + r.normal(0, jitter))
            x[i % n] += g * (1 - fr)
            x[(i + 1) % n] += g * fr
    return x


def pulse_shape(rise_ms, fall_ms, under=0.35):
    """Blowdown: a fast push followed by a slower suck, no DC."""
    n = secs((rise_ms + fall_ms * 9) / 1000)
    t = tt(n) * 1000
    push = (1 - np.exp(-t / rise_ms)) * np.exp(-t / fall_ms)
    suck = (1 - np.exp(-t / (fall_ms * 1.2))) * np.exp(-t / (fall_ms * 2.4))
    return push - suck * push.sum() / suck.sum()


# Unequal headers: cylinders arrive slightly off the beat and at different strengths. That is the burble.
FLAT4 = [(0.0, 1.0), (0.268, 0.70), (0.5, 0.93), (0.762, 0.62)]


def engine(r, rpm, seconds, order, fall, pipe, pipe_fb, damp, body, lid, intake, rasp, grit, jitter=0.05):
    """Pulse train -> exhaust pipe and silencer resonances, plus intake honk and gas noise pumped by the same pulses."""
    cycles = max(int(round(seconds * rpm / 120)), 2)
    n = int(round(cycles * 120 / rpm * SR))
    n += n % 2
    ex = firing(n, cycles, r, order, jitter)
    p = convolve(ex, pulse_shape(0.35, fall), circ=True)
    ring = convolve(p, comb_ir(pipe, pipe_fb, damp, secs(0.25), -1.0), circ=True)
    ring = ring / np.std(ring)
    # How hard gas is flowing right now, for modulating the noises.
    flow = convolve(ex, np.exp(-tt(secs(0.05)) / (fall * 0.0028)), circ=True)
    flow = flow / flow.mean()
    gas = eq(noise(n, r, -2.5), ("hp", 160, 0.6), ("lp", 2600, 0.6), circ=True)
    gas = gas / np.std(gas) * np.clip(flow, 0, 4)
    shifted = np.roll(p / np.std(p), int(0.13 * n / cycles))
    honk = eq(shifted + 0.5 * gas, ("bp", intake, 2.2), circ=True)
    honk = honk / np.std(honk)
    tick = eq(np.roll(firing(n, cycles, r, [(q / 8 + 0.03, r.uniform(0.5, 1)) for q in range(8)], 0.3), 0), ("bp", 3300, 1.5), circ=True)
    tick = tick / (np.std(tick) + 1e-9)
    x = ring * 1.0 + honk * 0.32 + gas * rasp
    x = drive(x / np.std(x) * 0.4, grit, 0.12, circ=True)
    x = eq(x, *body, ("lp", lid, 0.6), ("lp", lid * 1.8, 0.6), ("hp", 28, 0.7), circ=True)
    x = x / np.std(x)
    return x + tick * 0.018


@sfx("car_engine_low", loop=True, loud=-20)
def car_engine_low(r, v):
    """Recorded at 2200 rpm: chesty and uneven."""
    return engine(r, 2200, 4.0, FLAT4, 2.6, 0.0104, 0.62, 700,
                  [("peak", 37, 1.4, 5), ("peak", 74, 1.1, 2), ("peak", 420, 1.0, 5), ("peak", 900, 0.9, 4)], 2300, 330, 0.16, 2.0)


@sfx("car_engine_high", loop=True, loud=-19)
def car_engine_high(r, v):
    """Recorded at 5500 rpm: same engine shouting. The low end stays, or it turns into a wasp."""
    return engine(r, 5500, 3.4, FLAT4, 1.25, 0.0052, 0.5, 1300,
                  [("peak", 92, 1.2, 8), ("peak", 185, 0.9, 1), ("peak", 620, 0.9, 5), ("peak", 1300, 0.8, 3), ("high", 3200, 0.7, -4)], 3400, 520, 0.24, 2.3, 0.07)


@sfx("engine_traffic", loop=True, loud=-24)
def engine_traffic(r, v):
    """Somebody else's sensible car at 1900 rpm, windows up."""
    x = engine(r, 1900, 4.0, [(0, 1), (0.252, 0.93), (0.5, 0.98), (0.749, 0.9)], 3.0, 0.012, 0.4, 420,
               [("peak", 64, 1.0, 3), ("high", 900, 0.7, -8)], 850, 260, 0.12, 1.1)
    tyre = eq(noise(len(x), r, -3), ("hp", 300, 0.6), ("lp", 1500, 0.6), circ=True)
    return x + tyre / np.std(tyre) * 0.22


@sfx("car_shift", 3, loud=-18, bright=4)
def car_shift(r, v):
    k = [1.0, 1.08, 0.93][v]
    pop = drive(burst(r, 0.07, 90, 1300, 0.001), 2.0)
    return reverb(mix((metal(r, 520 * k, secs(0.12), 0.07, 9), 0.35), (thump(170 * k, 70, 0.09, 0.012), 0.6), (crack(r, 0.012, 1200, 6000), 0.3),
                      (pop, 0.8, 0.05), (thump(120, 55, 0.13, 0.02, 2), 0.55, 0.05)), 0.12, t60=0.4, seed="street", bright=0.3)


@sfx("car_turbo", 3, loud=-20)
def car_turbo(r, v):
    n = secs(0.6)
    t = tt(n)
    flutter = 0.55 + 0.45 * np.sign(np.sin(TAU * phase_of(27 - 16 * t / 0.6 + v * 2)))
    flutter = smooth(np.where(t < 0.09, 1.0, flutter), 6)
    y = swept_noise(r, n, 1500 + 3300 * np.exp(-t / 0.10), 1.3) * flutter * decay(n, 0.6, 0.006)
    whistle = sine(3100 * np.exp(-t * 1.6)) * decay(n, 0.3, 0.004)
    return reverb(mix((y, 0.8), (whistle, 0.05), (burst(r, 0.12, 250, 1500, 0.004), 0.5)), 0.1, t60=0.35, seed="street", bright=0.4)


@sfx("nitro_start", 2, loud=-14)
def nitro_start(r, v):
    n = secs(1.2)
    t = tt(n)
    hiss = band_noise(n, r, 1800, 9000) * curve(n, [(0, 0), (0.03, 1), (0.14, 0.35), (1.2, 0)]) * 0.28
    whoomp = swept_noise(r, n, 220 + 3600 * np.exp(-((t - 0.16) / 0.1) ** 2) + 700 * np.exp(-t / 0.5), 0.8, "lp") * curve(n, [(0, 0.1), (0.14, 1), (0.5, 0.5), (1.2, 0)])
    return reverb(mix((hiss, 0.8), (drive(whoomp, 1.8), 0.95), (thump(140, 40, 0.55, 0.05, 2.4), 1.1, 0.09)), 0.16, t60=0.7, seed="street", size=1.5)


@sfx("nitro_loop", loop=True, loud=-20)
def nitro_loop(r, v):
    n = secs(4.0)
    jet = eq(noise(n, r, -3), ("hp", 60, 0.7), ("peak", 130, 1.2, 7), ("peak", 480, 1.0, 4), ("lp", 3200, 0.6), circ=True)
    jet = drive(jet / np.std(jet) * 0.35, 1.7, circ=True) * (1 + 0.18 * wander(n, r, 26))
    hiss = eq(noise(n, r), ("hp", 2600, 0.7), ("lp", 8500, 0.6), circ=True) * 0.035
    howl = saw(quant(147, n), n) + saw(quant(148.3, n), n, 0.5)
    howl = eq(howl, ("lp", 700, 1.0), circ=True) * 0.12
    return jet + hiss + howl


@sfx("tire_screech", loop=True, loud=-20)
def tire_screech(r, v):
    """Four contact patches sticking and slipping: wandering reedy tones buried in rubber noise."""
    n = secs(5.0)
    out = np.zeros(n)
    for f, a in [(640, 0.8), (815, 1.0), (1010, 0.75), (1240, 0.4)]:
        w = 1 + 0.022 * wander(n, r, 3.5) + 0.02 * wander(n, r, 45)
        fc = f * w
        fc *= quant(fc.mean(), n) / fc.mean()
        s = np.sin(TAU * phase_of(fc) + 1.1 * np.sin(TAU * phase_of(fc)) + 0.5 * np.sin(TAU * phase_of(2 * fc)))
        out += s * a * np.clip(0.6 + 0.45 * wander(n, r, 7), 0.02, 2)
    rub = eq(noise(n, r, -1.5), ("hp", 350, 0.6), ("peak", 950, 1.4, 7), ("lp", 4500, 0.6), circ=True)
    rub = rub / np.std(rub) * np.clip(1 + 0.3 * wander(n, r, 18), 0.2, 3)
    y = drive(out * 0.34 + rub * 0.2, 1.4, circ=True)
    return eq(y, ("peak", 3000, 0.9, -4), ("lp", 6500, 0.7), circ=True)


# ------------------------------------------------------------------ contact
@sfx("car_crash", 4, loud=-13, bright=4.5)
def car_crash(r, v):
    base = [115, 138, 98, 155][v]
    crunch = scatter(r, 0.35, 26, lambda q: burst(q, q.uniform(0.02, 0.07), 200, 4200, 0.0005), 1.6)
    bits = scatter(r, 0.95, 22, lambda q: glass(q, secs(0.12), q.uniform(1700, 3600), 5, 0.1), 2.0)
    y = mix((impact(r, 1.4), 1.0), (metal(r, base, secs(0.8), 0.5, 20), 0.5), (metal(r, base * 1.9, secs(0.5), 0.3, 16), 0.3, 0.03), (crunch, 1.1), (bits, 0.32, 0.05))
    return reverb(drive(y, 1.6), 0.16, t60=0.7, seed="street", size=1.4)


@sfx("car_scrape", loop=True, loud=-20)
def car_scrape(r, v):
    n = secs(3.0)
    grind = eq(noise(n, r, -1), ("hp", 250, 0.6), ("peak", 740, 3, 9), ("peak", 1730, 4, 8), ("peak", 2900, 4, 5), ("lp", 6000, 0.6), circ=True)
    grind = grind / np.std(grind) * np.clip(1 + 0.45 * wander(n, r, 35) + 0.25 * wander(n, r, 6), 0.05, 3)
    chatter = eq(crackle(r, n, 110, 200, 3500, 1.5), ("peak", 510, 3, 9), circ=True)
    low = eq(noise(n, r, -5), ("bp", 110, 0.8), circ=True)
    return drive(grind * 0.27 + chatter * 1.2 + low / np.std(low) * 0.13, 1.4, circ=True)


@sfx("car_land", 3, loud=-16, bright=4)
def car_land(r, v):
    k = [1.0, 1.12, 0.9][v]
    return reverb(mix((thump(150 * k, 46, 0.3, 0.025, 2.4), 1.1), (burst(r, 0.12, 100, 1400), 1.1), (metal(r, 260 * k, secs(0.35), 0.18, 12), 0.22, 0.02),
                      (thump(110 * k, 50, 0.18, 0.02), 0.5, 0.13), (burst(r, 0.07, 500, 3000), 0.35, 0.13)), 0.1, t60=0.4, seed="street")


@sfx("car_horn", loud=-17)
def car_horn(r, v):
    n = secs(0.62)
    env = adsr(n, 0.012, 0.1, 0.9, 0.07)
    y = sum(np.tanh(2.2 * (saw(f, n, r.random()) + 0.4 * sine(f, n))) for f in (D * 12, D * 15.1))
    y = eq(y * env, ("peak", 1150, 1.6, 6), ("peak", 2300, 1.6, 3), ("lp", 4200, 0.7), ("hp", 260, 0.7))
    return reverb(y * 0.4, 0.14, t60=0.8, seed="street", size=2)


@sfx("car_explode", 2, loud=-10.5, bright=3.5)
def car_explode(r, v):
    glassy = scatter(r, 1.4, 36, lambda q: glass(q, secs(0.15), q.uniform(1500, 3500), 5, 0.12), 2.2)
    return mix((explosion(r, 1.05 + 0.1 * v, 2.6, 0.9, 0.7), 1.0), (glassy, 0.25, 0.08), (metal(r, 95, secs(1.0), 0.8, 20), 0.3, 0.02))


@sfx("siren", loop=True, loud=-19)
def siren(r, v):
    """Constabulary two-stage wail: a slow swoop with a fifth above it that only speaks at the top."""
    n = secs(3.2)
    t = tt(n)
    sweep = 0.5 - 0.5 * np.cos(TAU * t / 3.2)
    f = 470 * 2 ** (1.05 * sweep ** 0.8)
    f *= quant(f.mean(), n) / f.mean()
    a = np.tanh(1.8 * (tri(f) + 0.35 * saw(f)))
    g = f * 1.5
    g *= quant(g.mean(), n) / g.mean()
    b = tri(g) * sweep ** 3
    y = eq(a * 0.7 + b * 0.3, ("peak", 1050, 1.3, 5), ("hp", 330, 0.7), ("lp", 3600, 0.7), circ=True)
    return reverb(y, 0.3, circ=True, t60=1.3, seed="street", size=2.5, bright=0.3)


# ------------------------------------------------------------------ gadgets
@sfx("emp", loud=-13, bright=3)
def emp(r, v):
    n = secs(1.9)
    t = tt(n)
    pre = secs(0.14)
    up = np.sin(TAU * phase_of(curve(pre, [(0, 180), (0.14, 2600)], "exp"))) * np.linspace(0, 1, pre) ** 2
    f = 40 + 1500 * np.exp(-t / 0.05) + 220 * np.exp(-t / 0.35)
    wave_ = np.sin(TAU * phase_of(f) + 3.5 * np.exp(-t / 0.3) * np.sin(TAU * phase_of(f * 0.501))) * decay(n, 1.3, 0.001)
    arcs = crackle(r, n, 260, 900, 10000, 3) * decay(n, 1.7, 0.01) * (1 + wander(n, r, 14)).clip(0)
    dying = lp(crush(sine(330 * 2 ** (-2.5 * t / 1.9)) * decay(n, 1.5), 4, 9), 2600) * 0.3
    return reverb(mix((up, 0.25), (drive(wave_, 1.8), 0.75, 0.14), (arcs, 0.6, 0.14), (dying, 0.4, 0.2), (thump(200, 36, 0.8, 0.05, 2.2), 1.0, 0.14)), 0.22, t60=1.1, seed="shield")


@sfx("oil", 2, loud=-19, bright=3)
def oil(r, v):
    glugs = []
    for i in range(6):
        n = secs(0.13)
        f = r.uniform(150, 260) * 2 ** (0.9 * tt(n) / 0.13)
        glugs.append((sine(f) * decay(n, 0.12, 0.012), 0.55 * 0.9 ** i, 0.05 + i * 0.085 + r.uniform(0, 0.02)))
    splat = scatter(r, 0.6, 22, lambda q: burst(q, q.uniform(0.02, 0.05), 400, 2600, 0.002), 1.5)
    return reverb(mix((burst(r, 0.2, 700, 4500, 0.01), 0.45), (splat, 0.6, 0.1), *glugs), 0.12, t60=0.4, seed="street")


@sfx("ram", loud=-12, bright=4)
def ram(r, v):
    n = secs(1.2)
    t = tt(n)
    wave_ = swept_noise(r, n, 200 + 5000 * np.exp(-t / 0.07), 0.8, "lp") * decay(n, 0.9, 0.002)
    return reverb(mix((burst(r, 0.12, 1500, 8000, 0.03), 0.4), (thump(260, 34, 0.8, 0.04, 3), 1.3, 0.06), (wave_, 1.0, 0.06), (metal(r, 105, secs(1.0), 0.7, 18), 0.4, 0.06), (crack(r, 0.03), 0.9, 0.06)), 0.22, t60=1.0, seed="street", size=2)


@sfx("jammer", loud=-18)
def jammer(r, v):
    n = secs(1.5)
    t = tt(n)
    steps = r.uniform(300, 2400, 40)[np.minimum((t * 26).astype(int), 39)]
    chirps = pulse(steps * (1 - 0.35 * np.mod(t * 26, 1)), width=0.3) * decay(n, 1.4, 0.01)
    garble = lp(crush(chirps, 5, 5), 4200)
    stat = band_noise(n, r, 700, 6000) * (r.random(n // 900 + 1) > 0.45).astype(float).repeat(900)[:n]
    stat = stat * decay(n, 1.4, 0.02) * 0.2
    sweep = sine(900 * 2 ** (-3.2 * t / 1.5)) * decay(n, 1.4, 0.01)
    return reverb(mix((garble, 0.28), (stat, 0.45), (sweep, 0.35), (thump(180, 55, 0.3), 0.6)), 0.15, t60=0.6, seed="cockpit")


@sfx("spike", 2, loud=-16, bright=6)
def spike(r, v):
    clinks = scatter(r, 0.75, 20, lambda q: metal(q, q.uniform(1300, 2600), secs(0.16), 0.13, 7, 1.0, 0.8), 1.7)
    n = secs(0.5)
    leak = band_noise(n, r, 1500, 7000) * decay(n, 0.5, 0.004) * 0.2
    return reverb(mix((clinks, 0.55), (thump(280, 70, 0.16, 0.015, 2.6), 1.0, 0.02), (crack(r, 0.03), 1.0, 0.02), (leak, 0.7, 0.03)), 0.14, t60=0.5, seed="street", bright=0.5)


# ------------------------------------------------------------------ places
@sfx("rain", loop=True, loud=-26)
def rain(r, v):
    n = secs(9.0)
    hiss = eq(noise(n, r, -2), ("hp", 700, 0.6), ("lp", 7500, 0.5), circ=True)
    hiss = hiss / np.std(hiss) * 0.13 * (1 + 0.10 * wander(n, r, 0.6))
    out = hiss
    drops = np.zeros(n)
    for lo, hi, count, amp in [(2200, 5200, 2400, 0.09), (900, 2100, 520, 0.12), (420, 800, 60, 0.1)]:
        for _ in range(count):
            m = secs(r.uniform(0.004, 0.022))
            f = r.uniform(lo, hi)
            s = np.sin(TAU * f * tt(m) * (1 + 6 * tt(m))) * decay(m, m / SR, 0.0006) * amp * r.random() ** 2
            i = r.integers(0, n)
            k = min(m, n - i)
            drops[i:i + k] += s[:k]
            drops[:m - k] += s[k:]
    low = eq(noise(n, r, -4), ("bp", 220, 0.6), circ=True)
    return reverb(out + drops, 0.12, circ=True, t60=0.5, seed="street", size=1.5) + low / np.std(low) * 0.05


@sfx("city_ambience", loop=True, loud=-27)
def city_ambience(r, v):
    n = secs(16.0)
    q = lambda f: quant(f, n)
    rumble = eq(noise(n, r, -6), ("hp", 35, 0.7), ("lp", 260, 0.6), circ=True)
    out = rumble / np.std(rumble) * 0.3 * (1 + 0.2 * wander(n, r, 0.3))
    wash = eq(noise(n, r, -3.5), ("hp", 250, 0.6), ("lp", 1600, 0.5), circ=True)
    out += wash / np.std(wash) * 0.085 * np.clip(1 + 0.4 * wander(n, r, 0.25), 0.2, 3)
    # Transformers and neon.
    out += sum(sine(q(f), n, r.random()) * a for f, a in [(D * 3, 0.035), (D * 6, 0.02), (D * 12.02, 0.008), (D * 24, 0.004)])
    far = np.zeros(n)

    def put(s, at, g):
        idx = (np.arange(len(s)) + secs(at)) % n
        np.add.at(far, idx, s * g)
    for at in (1.8, 5.9, 9.4, 13.1):  # cars passing a few streets over
        m = secs(3.2)
        e = np.exp(-((tt(m) - 1.6) / 0.65) ** 2)
        put(swept_noise(r, m, 380 + 420 * e, 0.9) * e, at + r.uniform(-0.4, 0.4), 0.42)
    for at, f in ((3.6, D * 12), (3.95, D * 12), (11.2, D * 10)):
        m = secs(0.24)
        put(lp(np.tanh(2 * saw(f, m)) * adsr(m, 0.02, 0.1, 0.9, 0.06), 900), at, 0.09)
    beat = thump(95, 45, 0.25, 0.02)  # someone's party, through three walls
    for i in range(32):
        put(beat, i * 0.5, 0.05 * (0.75 + 0.25 * np.sin(TAU * i / 32)))
    return out + convolve(far, reverb_ir(2.4, 0.03, 0.15, 90, "valley", False, size=3), circ=True) * 0.8 + far * 0.25


# ------------------------------------------------------------------ heists
@sfx("alarm", loop=True, loud=-18)
def alarm(r, v):
    n = secs(1.2)
    out = np.zeros(n)
    for at, f in [(0.0, D * 16), (0.3, D * 21.36), (0.6, D * 16), (0.9, D * 21.36)]:
        k = secs(0.27)
        s = np.tanh(1.6 * (tri(f, k) + 0.5 * pulse(f * 1.005, k, 0.4))) * adsr(k, 0.004, 0.1, 0.85, 0.03)
        out[secs(at):secs(at) + k] += s
    y = eq(out, ("peak", 1300, 1.3, 4), ("hp", 300, 0.7), ("lp", 4200, 0.7), circ=True)
    return reverb(y, 0.35, circ=True, t60=1.1, seed="hangar", size=2, bright=0.4)


@sfx("hack_loop", loop=True, loud=-24)
def hack_loop(r, v):
    """Data chatter on a 16th grid, pentatonic so it sits inside the heist music."""
    step = secs(0.0694444)
    n = step * 32
    out = np.zeros(n + step * 4)
    scale = [D * 16, D * 19.03, D * 21.36, D * 24, D * 28.54, D * 32]
    for i in range(32):
        if r.random() < 0.24:
            continue
        m = secs(r.choice([0.02, 0.03, 0.05]))
        f = scale[r.integers(0, 6)] * r.choice([1, 1, 2])
        s = np.sin(TAU * f * tt(m) + 1.4 * np.sin(TAU * f * 2 * tt(m))) * adsr(m, 0.001, 0.02, 0.4, 0.008)
        out[i * step:i * step + m] += s * r.uniform(0.35, 1.0) * (1.25 if i % 4 == 0 else 1)
        if r.random() < 0.3:
            c = crack(r, 0.006, 2500, 8000)
            out[i * step:i * step + len(c)] += c * 0.3
    y = out[:n]
    bed = eq(noise(n, r, -2), ("bp", 1500, 0.8), circ=True)
    return reverb(eq(y, ("lp", 6000, 0.6), circ=True), 0.18, circ=True, t60=0.5, seed="cockpit", bright=0.6) + bed / np.std(bed) * 0.012 + sine(quant(D * 3, n), n) * 0.05


def _note(f, dur, index=1.2, ratio=2.0, attack=0.002, fall=None):
    n = secs(dur)
    return np.sin(TAU * f * tt(n) + index * decay(n, dur * 0.5) * np.sin(TAU * f * ratio * tt(n))) * decay(n, fall or dur, attack)


@sfx("hack_done", loud=-19)
def hack_done(r, v):
    return reverb(mix(*[(_note(D * m, 0.35 if i < 4 else 0.9), 0.4, i * 0.065) for i, m in enumerate([16, 24, 21.36, 28.54, 32])],
                      (thump(180, 60, 0.3), 0.5, 0.26), (crack(r, 0.01, 2000, 9000), 0.3)), 0.25, t60=0.9, seed="cockpit", bright=0.7)


@sfx("vault_open", loud=-13, bright=4)
def vault_open(r, v):
    n = secs(2.0)
    t = tt(n)
    bolts = [(metal(r, 210 + 20 * i, secs(0.5), 0.3, 14), 0.4, 0.13 * i) for i in range(4)] + [(impact(r, 0.8), 0.7, 0.13 * i) for i in range(4)]
    f = 58 * (1 + 0.05 * wander(n, r, 6))
    groan = drive(formants(np.pad(saw(f) + 0.5 * saw(f * 2.03), (0, 2000)), "o", 0.75, circ=False)[:n], 1.2)
    groan = groan / np.std(groan) * 0.2 * curve(n, [(0, 0), (0.35, 1), (1.3, 0.8), (2, 0)])
    roll = eq(noise(n, r, -5), ("lp", 300, 0.7))
    roll = roll / np.std(roll) * 0.25 * curve(n, [(0, 0), (0.2, 1), (1.5, 0.7), (2, 0)])
    return reverb(mix(*bolts, (groan, 0.6, 0.55), (roll, 0.9, 0.55), (burst(r, 0.7, 1200, 7000, 0.05), 0.35, 0.55), (thump(100, 32, 0.9, 0.05, 2.4), 1.2, 2.3), (metal(r, 90, secs(1.2), 1.0, 18), 0.35, 2.3)),
                  0.35, t60=1.8, bright=0.3, seed="hangar", size=2.5, lowcut=70)


@sfx("loot_bag", 2, loud=-19)
def loot_bag(r, v):
    n = secs(0.34)
    t = tt(n)
    zip_ = band_noise(n, r, 1500, 6500) * (0.4 + 0.6 * (np.sin(TAU * phase_of(70 + 150 * t / 0.34)) > 0)) * curve(n, [(0, 0), (0.05, 0.6), (0.3, 1), (0.34, 0)])
    coins = scatter(r, 0.55, 16, lambda q: metal(q, q.uniform(2400, 4300), secs(0.2), 0.18, 5, 1.0, 0.9), 1.8)
    return reverb(mix((zip_, 0.2), (burst(r, 0.14, 160, 1300, 0.012), 1.0, 0.3), (thump(140, 65, 0.16), 0.7, 0.31), (coins, 0.35, 0.3)), 0.1, t60=0.4, seed="cockpit", bright=0.5)


@sfx("crate_pickup", 2, loud=-18, bright=4)
def crate_pickup(r, v):
    k = 2 ** (v * 2 / 12)
    chime = [(_note(D * m * k, 0.7, 0.8, 3.0), 0.26, 0.05 + 0.055 * i) for i, m in enumerate([16, 24, 32])]
    return reverb(mix((thump(210, 72, 0.16, 0.015, 2), 0.9), (metal(r, 430, secs(0.2), 0.12, 10), 0.25), (burst(r, 0.05, 500, 4000), 0.6), *chime), 0.22, t60=0.8, seed="cockpit", bright=0.7)
