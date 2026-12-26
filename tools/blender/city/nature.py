"""Trees and rocks."""
import math
import random

from kit import Kit, ngon
from parts import *


def tree_a():
    """Broad street tree: a leaning trunk and a handful of soft clumps. 7.5 m."""
    k = Kit("tree_a", Trim=dict(color="#5a4650", rough=0.9), Foliage=dict(color="#4f8f6a"))
    k.grime = 0.85
    rng = random.Random(3)
    k.tube("Trim", [(0, 0, -0.0), (0.08, 0, 0.5), (0.2, 0.05, 2.2), (0.05, 0.1, 3.8)], 0.3, 6, r1=0.17)
    for a, r, z in ((20, 1.5, 4.6), (150, 1.6, 4.4), (265, 1.4, 4.9)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.tube("Trim", [(0.12, 0.07, 2.7), (c * r * 0.6, s * r * 0.6, z - 0.9), (c * r, s * r, z)], 0.12, 5, r1=0.05)
    for c, r in (((0.1, 0.1, 5.9), 1.75), ((1.55, 0.5, 4.9), 1.3), ((-1.45, 0.85, 4.8), 1.35), ((-0.1, -1.45, 5.0), 1.3)):
        blob(k, "Foliage", c, r, rng, 1, 0.12, 0.82, 0.65)
    blob(k, "Foliage", (0.3, 1.5, 5.2), 1.05, rng, 1, 0.12, 0.85, 0.65)
    return k


def tree_b():
    """Mountain pine: stacked, ragged skirts. 10 m."""
    k = Kit("tree_b", Trim=dict(color="#4c3c46", rough=0.9), Foliage=dict(color="#2f6a5c"))
    k.grime = 0.85
    rng = random.Random(8)
    k.tube("Trim", [(0, 0, 0), (0.05, 0, 2.6)], 0.26, 6, r1=0.2)
    tiers = [(1.5, 2.35, 2.5), (3.2, 2.0, 2.3), (4.9, 1.6, 2.2), (6.5, 1.15, 1.9), (7.9, 0.7, 2.1)]
    for t, (z, r, h) in enumerate(tiers):
        n = 9
        ox, oy = rng.uniform(-.1, .1), rng.uniform(-.1, .1)
        rim = []
        for i in range(n * 2):
            a = math.pi * i / n + t * 0.35
            rr = r * (1.12 if i % 2 == 0 else 0.72) * rng.uniform(0.92, 1.08)
            rim.append(Vector((ox + rr * math.cos(a), oy + rr * math.sin(a), z + (-0.28 if i % 2 == 0 else 0.18) + rng.uniform(-.08, .08))))
        tip = Vector((ox, oy, z + h))
        hub = Vector((ox, oy, z + 0.55))
        for i in range(n * 2):
            a, b = rim[i], rim[(i + 1) % (n * 2)]
            with k.tint(rng.uniform(0.8, 1.0)):
                k.face("Foliage", (a, b, tip))
            if t < 4:
                with k.tint(0.45):
                    k.face("Foliage", (b, a, hub))
    return k


def rock_a():
    """Low cluster of slabs, about 6 x 5 x 3 m."""
    k = Kit("rock_a", Rock=dict(color="#7b7090"))
    k.grime, k.grime_top = 0.75, 2.0
    rng = random.Random(14)
    crag(k, -0.4, 0.2, 4.8, 3.8, 3.0, rng, 9, 3)
    crag(k, 2.1, -1.0, 2.4, 2.2, 1.5, rng, 7, 2)
    crag(k, -2.4, -1.2, 1.8, 1.6, 0.9, rng, 6, 2)
    return k


def rock_b():
    """Leaning spire, about 9 m, for skylines and corners."""
    k = Kit("rock_b", Rock=dict(color="#6e6488"))
    k.grime, k.grime_top = 0.7, 4.0
    rng = random.Random(33)
    crag(k, 0, 0.2, 5.4, 4.6, 9.0, rng, 8, 5, lean=0.22)
    crag(k, 2.0, -1.0, 3.2, 2.8, 4.6, rng, 7, 3, lean=0.2)
    crag(k, -2.2, -0.8, 2.6, 2.6, 2.2, rng, 7, 2)
    return k
