"""A mock port street for judging the kit from the driver's seat. Run through sheet.py --street."""
import math
import os
import random

import bpy





def quad(S, name, pts, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(pts, [], [tuple(range(len(pts)))])
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    S.collection.objects.link(o)


def box(S, x0, y0, z0, x1, y1, z1, mat):
    v = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    me = bpy.data.meshes.new("box")
    me.from_pydata(v, [], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)])
    me.materials.append(mat)
    S.collection.objects.link(bpy.data.objects.new("box", me))


def run(h):
    h.clear()
    h.CACHE.clear()
    S = h.S
    rng = random.Random(2)
    road = h.material("road", (0.022, 0.022, 0.032), 0.16)
    walk = h.material("walk", (0.10, 0.09, 0.12), 0.45)
    paint = h.material("paint", (0.55, 0.5, 0.55), 0.35)
    h.ground(3000, 0.3)
    quad(S, "road", [(-8, -60, 0), (8, -60, 0), (8, 420, 0), (-8, 420, 0)], road)
    quad(S, "cross", [(-200, 92, 0.004), (200, 92, 0.004), (200, 108, 0.004), (-200, 108, 0.004)], road)
    for y0, y1 in ((-60, 91), (109, 420)):
        for s in (-1, 1):
            box(S, min(s * 8, s * 42), y0, 0, max(s * 8, s * 42), y1, 0.16, walk)
    for i in range(-6, 50):
        if not 90 < i * 8 + 2 < 110:
            quad(S, "dash", [(-0.1, i * 8, 0.008), (0.1, i * 8, 0.008), (0.1, i * 8 + 4, 0.008), (-0.1, i * 8 + 4, 0.008)], paint)
    for i in range(8):
        x = -7 + i * 2
        for y in (88.5, 110):
            quad(S, "zebra", [(x - 0.5, y - 1.6, 0.009), (x + 0.5, y - 1.6, 0.009), (x + 0.5, y + 1.6, 0.009), (x - 0.5, y + 1.6, 0.009)], paint)

    def left(name, y, front=13.0, depth=None):
        me = h.load(name)
        d = depth or max(v.co.y for v in me.vertices)
        h.put(name, -front - d, y, 0.16, -90)

    def right(name, y, front=13.0, depth=None):
        me = h.load(name)
        d = depth or max(v.co.y for v in me.vertices)
        h.put(name, front + d, y, 0.16, 90)
    # block one
    left("shop_a", 12)
    left("midrise_a", 30)
    left("lowrise_a", 49)
    left("midrise_c", 69)
    right("garage_building", 16, 14)
    right("lowrise_b", 41)
    right("shop_b", 58)
    right("midrise_b", 78)
    # over the junction
    left("tower_a", 128)
    right("midrise_a", 122)
    left("lowrise_b", 154)
    right("lowrise_a", 142)
    right("tower_c", 168)
    left("midrise_b", 175)
    left("vault_building", 208)
    right("shop_a", 192)
    right("midrise_c", 212)
    h.put("tower_b", 52, 250, 0, 90)
    h.put("tower_b", -60, 262, 0, -60)
    h.put("tower_a", 70, 150, 0, 90)
    h.put("tower_c", -70, 90, 0, -90)
    h.put("tower_a", 0, 440, 0, 180)
    h.put("bridge_pylon", 0, 320, 0, 180)
    h.put("crane", -95, 330, 0, 30)
    h.put("factory_a", 92, 330, 0, 90)
    # street furniture
    for i, y in enumerate(range(6, 260, 24)):
        if 90 < y < 110:
            continue
        s = 1 if i % 2 else -1
        h.put("street_lamp", s * 8.8, y, 0.16, 90 * s)
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SPOT"))
        l.data.energy, l.data.color, l.data.spot_size, l.data.shadow_soft_size = 2600, (1, 0.72, 0.42), 2.2, 0.4
        l.location = (s * 5.6, y, 8.8)
        S.collection.objects.link(l)
    h.put("traffic_light", 9.0, 111, 0.16, 180)
    h.put("traffic_light", -9.0, 89, 0.16, 0)
    for y, x, n in ((22, -10.2, "tree_a"), (58, -10.0, "tree_a"), (68, 10.2, "tree_a"), (134, 10.2, "tree_a"), (142, -10.2, "tree_a")):
        h.put(n, x, y, 0.16, y * 7, 0.85)
    h.put("bench", -10.4, 40, 0.16, -90)
    h.put("terminal_kiosk", 10.6, 50, 0.16, 90)
    h.put("neon_sign_a", 10.2, 34, 0.16, 180)
    h.put("neon_sign_b", -10.4, 82, 0.16, 180)
    h.put("neon_sign_c", 22, 41, 9.3, 180, 0.8)
    h.put("billboard_b", -13, 114, 0.16, 180)
    h.put("billboard_a", 24, 104, 0, 160)
    for i in range(3):
        h.put("barrier", 4.4 + i * 0.9, 66 + i * 3.1, 0, 72)
    for x, y in ((3.6, 62), (4.0, 58), (5.2, 55), (6.6, 53.5)):
        h.put("cone", x, y, 0, rng.uniform(0, 90))
    for x, y, r in ((-9.9, 19.2, 10), (-10.3, 20.7, 40)):
        h.put("crate", x, y, 0.16, r)

    c = [("street_day", (2.6, -6, 1.25), (0.4, 40, 5.2), 62), ("street_corner", (-5.6, 44, 1.2), (6, 92, 9), 66), ("street_garage", (-6.2, 1, 1.4), (15, 18, 5.2), 62), ("street_high", (-34, -30, 46), (10, 120, 8), 55)]
    only = [a for a in h.ARGS if a.startswith("--cam=")]
    for name, pos, look, fov in c:
        if only and only[0][6:] not in name:
            continue
        h.camera(pos, look, fov)
        f = os.path.join(h.OUT, "_t.png")
        h.render(f, 1600, 900)
        p = os.path.join(h.OUT, name + ".png")
        h.save(p, h.bloom(h.pixels(f)))
        print("SHEET", p)
