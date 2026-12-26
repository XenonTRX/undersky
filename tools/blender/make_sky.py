"""Everything that floats in the sky and is not a ship. Regenerate with:
    tools/blender.sh tools/blender/make_sky.py [preview.png dir]
Writes assets/models/sky/{islets,beacon,mine,relics,swarm,leviathan}.glb. Nose is +Y, up +Z (-Z / +Y in Godot).
Vertex colour "Col" carries masks for the shaders in assets/shaders/sky, not colour:
  rocks/props  R ambient occlusion, G glow, B top surface
  creatures    R part (see PART), G glow pattern strength, B flap weight, A unused
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "sky")
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return m


def obj_from_bm(bm, name, smooth=False, material="Sky"):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    me.materials.append(mat(material))
    me.color_attributes.active_color_index = 0   # or the exporter writes white instead
    me.color_attributes.render_color_index = 0
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True,
                              use_selection=True, export_apply=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False)


def hull(points):
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in points]
    r = bmesh.ops.convex_hull(bm, input=vs)
    junk = [g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.delete(bm, geom=list(set(junk)), context="VERTS")
    return bm


def paint(bm, fn):
    lay = bm.loops.layers.float_color.get("Col") or bm.loops.layers.float_color.new("Col")
    bm.normal_update()
    for f in bm.faces:
        for l in f.loops:
            l[lay] = fn(l.vert.co, f.normal, f)


def add_crystal(bm, at, direction, length, width, rng, tag):
    """Six-sided spike joined into bm; faces are remembered in tag."""
    d = direction.normalized()
    side = d.orthogonal().normalized()
    up = d.cross(side)
    base, mid = [], []
    for i in range(6):
        a = math.tau * i / 6 + 0.3
        r = width * (0.8 + 0.3 * rng.random())
        off = side * math.cos(a) * r + up * math.sin(a) * r
        base.append(bm.verts.new(at - d * length * 0.2 + off * 0.7))
        mid.append(bm.verts.new(at + d * length * (0.55 + 0.12 * rng.random()) + off))
    tip = bm.verts.new(at + d * length)
    for i in range(6):
        j = (i + 1) % 6
        tag.add(bm.faces.new((base[i], base[j], mid[j], mid[i])))
        tag.add(bm.faces.new((mid[i], mid[j], tip)))


# ---------------------------------------------------------------- islets: chunks that broke off something bigger
def islets():
    reset()
    specs = [("rock_0", 11, 1.0, 1.0), ("rock_1", 23, 1.35, 0.75), ("rock_2", 37, 0.8, 1.5), ("rock_3", 5, 1.6, 0.55), ("rock_4", 71, 0.7, 2.1)]
    for name, seed, wide, tall in specs:
        rng = random.Random(seed)
        pts = []
        for i in range(34):
            a = rng.random() * math.tau
            h = rng.random()
            # flat-ish crown, ragged keel: the same profile as the big islands
            prof = (0.55 + 0.45 * h ** 0.5) if h < 0.8 else 1.0 - (h - 0.8) * 1.1
            r = prof * (0.82 + 0.28 * rng.random()) * wide
            z = (h - 0.78) * 1.5 * tall
            pts.append(Vector((math.cos(a) * r, math.sin(a) * r * (0.8 + 0.2 * rng.random()), z)))
        for i in range(5):
            pts.append(Vector(((rng.random() - 0.5) * 0.5 * wide, (rng.random() - 0.5) * 0.5 * wide, -1.35 * tall * (0.8 + 0.3 * rng.random()))))
        bm = hull(pts)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        # Chip the big facets so the silhouette is chunky rather than smooth.
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.45], cuts=1, use_grid_fill=False)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for v in bm.verts:
            n = noise.noise_vector(v.co * 1.7 + Vector((seed, 0, 0)))
            v.co += n * 0.16 * (0.5 if v.co.z > 0.1 * tall else 1.0)
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > 0.55], offset=0.028, segments=1, affect="EDGES", profile=0.6)
        glow = set()
        for i in range(rng.randint(4, 7)):
            a = rng.random() * math.tau
            z = -0.25 * tall - rng.random() * 0.75 * tall
            d = Vector((math.cos(a), math.sin(a), -0.55 - rng.random() * 0.8))
            reach = 0.62 * wide * (1.0 + z / (1.7 * tall))
            add_crystal(bm, Vector((math.cos(a) * reach, math.sin(a) * reach, z)), d, 0.34 + 0.4 * rng.random(), 0.06 + 0.05 * rng.random(), rng, glow)
        top = max(v.co.z for v in bm.verts)
        def col(co, n, f):
            if f in glow:
                return (1, 1, 0, 1)
            ao = 0.55 + 0.45 * max(min((co.z + 1.2 * tall) / (1.6 * tall), 1.0), 0.0)
            return (ao, 0, 1.0 if n.z > 0.62 and co.z > top - 0.55 * tall else 0.0, 1)
        paint(bm, col)
        obj_from_bm(bm, name)
    export("islets")


# ---------------------------------------------------------------- sky-lane beacon: a captive shard in two brass arms
def ring_loft(bm, rings, close=True):
    prev = None
    faces = []
    for ring in rings:
        vs = [bm.verts.new(p) for p in ring]
        if prev:
            n = len(vs)
            for i in range(n if close else n - 1):
                faces.append(bm.faces.new((prev[i], prev[(i + 1) % n], vs[(i + 1) % n], vs[i])))
        prev = vs
    return faces


def beacon():
    reset()
    bm = bmesh.new()
    glow = set()
    # the shard
    n = 5
    mid = [bm.verts.new((math.cos(math.tau * i / n) * 1.25, math.sin(math.tau * i / n) * 1.25, 0.6)) for i in range(n)]
    t = bm.verts.new((0, 0, 4.6)); b = bm.verts.new((0, 0, -3.8))
    for i in range(n):
        glow.add(bm.faces.new((mid[i], mid[(i + 1) % n], t)))
        glow.add(bm.faces.new((mid[(i + 1) % n], mid[i], b)))
    # two arms curving around it, heavier at the bottom
    for s in (-1, 1):
        rings = []
        for k in range(15):
            u = k / 14
            a = -1.95 + u * 3.35
            r = 3.1 + 0.9 * math.sin(u * math.pi)
            c = Vector((s * math.cos(a) * r * 0.86, 0, math.sin(a) * (r + 3.0)))
            tan = Vector((-s * math.sin(a), 0, math.cos(a) * 1.6)).normalized()
            out = Vector((tan.z, 0, -tan.x))
            w = 0.62 * (1.0 - 0.72 * u); d = 1.05 * (1.0 - 0.6 * u)
            rings.append([c + out * w + Vector((0, d * 0.5, 0)), c + out * w - Vector((0, d * 0.5, 0)), c - out * w - Vector((0, d * 0.32, 0)), c - out * w + Vector((0, d * 0.32, 0))])
        fs = ring_loft(bm, rings)
        for i, f in enumerate(fs):
            if i % 4 == 2 and 10 < i < 46:
                glow.add(f)
    # keel
    fs = ring_loft(bm, [[Vector((math.cos(math.tau * i / 6) * r, math.sin(math.tau * i / 6) * r, z)) for i in range(6)] for r, z in ((0.05, -11.5), (0.5, -9.0), (0.95, -6.8), (0.5, -5.6), (0.04, -5.2))])
    paint(bm, lambda co, nn, f: (1, 1, 0, 1) if f in glow else (0.9, 0, 0, 1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "beacon")
    export("beacon")


# ---------------------------------------------------------------- drifting mine: a rusted urchin
def mine():
    reset()
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=2.1)
    rng = random.Random(8)
    glow = set()
    dirs = [v.co.normalized() for v in bm.verts][:]
    picks = []
    for d in dirs:
        if all(d.angle(p) > 0.75 for p in picks):
            picks.append(d)
    for f in bm.faces:
        if abs(f.calc_center_median().normalized().z) < 0.16:
            glow.add(f)
    inset = bmesh.ops.inset_individual(bm, faces=[f for f in bm.faces if f not in glow], thickness=0.10, depth=-0.10)
    for d in picks:
        side = d.orthogonal().normalized(); up = d.cross(side)
        L = 1.7 + rng.random() * 0.5
        rings = []
        for r, h in ((0.55, 1.8), (0.42, 2.1), (0.26, 2.1 + L * 0.5), (0.30, 2.1 + L * 0.55), (0.02, 2.1 + L)):
            rings.append([d * h + (side * math.cos(math.tau * i / 5) + up * math.sin(math.tau * i / 5)) * r for i in range(5)])
        fs = ring_loft(bm, rings)
        for f in fs[-5:]:
            glow.add(f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    paint(bm, lambda co, n, f: (1, 1, 0, 1) if f in glow else (0.55 + 0.25 * min(co.length / 3.0, 1.0), 0, 0, 1))
    obj_from_bm(bm, "mine")
    export("mine")


# ---------------------------------------------------------------- relics, about 9 m across
def relics():
    reset()
    rng = random.Random(3)
    # The Singer: a bell-mouthed double helix of crystal reeds, like organ pipes grown in a spiral.
    bm = bmesh.new(); glow = set()
    for i in range(14):
        a = math.tau * i / 14 * 2.0
        r = 1.4 + 1.5 * (i / 13)
        h = 5.2 - 3.4 * (i / 13)
        add_crystal(bm, Vector((math.cos(a) * r, math.sin(a) * r, -1.2 + i * 0.12)), Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, 1)), h, 0.42, rng, glow)
        add_crystal(bm, Vector((math.cos(a) * r, math.sin(a) * r, -1.0 + i * 0.12)), Vector((math.cos(a) * 0.30, math.sin(a) * 0.30, -1)), h * 0.55, 0.34, rng, glow)
    add_crystal(bm, Vector((0, 0, -3.0)), Vector((0, 0, 1)), 8.4, 0.7, rng, glow)
    paint(bm, lambda co, n, f: (1, 1, 0, 1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "singer")
    # Glasswind: three interlocked triangular prisms.
    bm = bmesh.new()
    for k in range(3):
        rot = Matrix.Rotation(math.tau * k / 3, 4, "Z") @ Matrix.Rotation(0.95, 4, "X")
        L, R = 5.0, 1.55
        ends = []
        for s in (-1, 1):
            ends.append([rot @ Vector((math.cos(math.tau * i / 3) * R, math.sin(math.tau * i / 3) * R, s * L)) for i in range(3)])
        tips = [rot @ Vector((0, 0, -L - 1.6)), rot @ Vector((0, 0, L + 1.6))]
        fs = ring_loft(bm, ends)
        for e, t in zip(ends, tips):
            vs = [bm.verts.new(p) for p in e]; tv = bm.verts.new(t)
            for i in range(3):
                bm.faces.new((vs[i], vs[(i + 1) % 3], tv))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    paint(bm, lambda co, n, f: (1, 1, 0, 1))
    obj_from_bm(bm, "glasswind")
    # Undertow Heart: a cleft lump of lift rock, almost anatomical, split by light.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for v in bm.verts:
        p = v.co.copy()
        lobe = 1.0 + 0.28 * math.exp(-((p.x - 0.55) ** 2 + (p.z - 0.6) ** 2) * 3) + 0.34 * math.exp(-((p.x + 0.5) ** 2 + (p.z - 0.65) ** 2) * 3)
        taper = 1.0 - 0.42 * max(-p.z, 0)
        q = Vector((p.x * taper, p.y * 0.82 * taper, p.z * (1.32 if p.z < 0 else 1.0))) * lobe
        cleft = math.exp(-((p.x + 0.04 + 0.10 * math.sin(p.z * 4)) ** 2) * 60) * max(p.z + 0.5, 0)
        q *= 1.0 - 0.20 * cleft
        q += noise.noise_vector(p * 2.4) * 0.10
        v.co = q * 3.6
    paint(bm, lambda co, n, f: (0.8, min(max(1.0 - abs(co.x / 3.6 + 0.04 + 0.10 * math.sin(co.z / 3.6 * 4)) * 9.0, 0), 1), 0, 1))
    obj_from_bm(bm, "undertow", smooth=False)
    # Stormseed: a black pod of overlapping plates with the storm showing through the seams.
    bm = bmesh.new(); glow = set()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=2.5)
    for f in bm.faces: glow.add(f)
    for v in bm.verts: v.co.z *= 1.45
    for ring in range(6):
        z = -3.2 + ring * 1.15
        rr = 3.15 * math.sqrt(max(1 - (z / 4.6) ** 2, 0.05))
        cnt = 7
        for i in range(cnt):
            a = math.tau * (i + 0.5 * (ring % 2)) / cnt
            c = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
            out = Vector((math.cos(a), math.sin(a), z * 0.14)).normalized()
            tang = Vector((-math.sin(a), math.cos(a), 0))
            up = out.cross(tang) * -1
            if up.z < 0: up = -up
            w = rr * 0.40; h = 1.15
            outer = [c + tang * w * 0.72 - up * h * 0.55, c + tang * w + up * h * 0.15, c + up * h * 1.15 + out * 0.42, c - tang * w + up * h * 0.15, c - tang * w * 0.72 - up * h * 0.55]
            vo = [bm.verts.new(p + out * 0.22) for p in outer]
            vi = [bm.verts.new(p - out * 0.10) for p in outer]
            bm.faces.new(vo); bm.faces.new(list(reversed(vi)))
            for j in range(5):
                bm.faces.new((vi[j], vi[(j + 1) % 5], vo[(j + 1) % 5], vo[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    paint(bm, lambda co, n, f: (0.6, 1, 0, 1) if f in glow else (0.8, 0, 0, 1))
    obj_from_bm(bm, "stormseed")
    export("relics")


# ---------------------------------------------------------------- creatures
PART = {"hide": 0.0, "fin": 0.2, "tooth": 0.4, "eye": 0.6, "gum": 0.8, "lure": 1.0}


def tube(bm, lay, uv, sections, seg, part, glow, jaw=0.0, uv2=None):
    """sections: [(centre, half width, half height up, half height down, v)]"""
    prev = None
    for c, w, hu, hd, v in sections:
        ring = []
        for i in range(seg):
            a = math.tau * i / seg
            z = math.sin(a)
            ring.append((bm.verts.new((c[0] + math.cos(a) * w, c[1], c[2] + z * (hu if z > 0 else hd))), i / seg, v))
        if prev:
            for i in range(seg):
                j = (i + 1) % seg
                f = bm.faces.new((prev[i][0], prev[j][0], ring[j][0], ring[i][0]))
                f.smooth = True
                for l, (vv, uu, vv2) in zip(f.loops, ((prev[i]), (prev[j][0], prev[i][1] + 1 / seg, prev[j][2]), (ring[j][0], ring[i][1] + 1 / seg, ring[j][2]), ring[i])):
                    l[lay] = (PART[part], glow, 0, 1)
                    l[uv].uv = (uu, vv2)
                    l[uv2].uv = (jaw, 0)
        prev = ring
    return prev


def poly(bm, lay, uv, uv2, pts, part, glow, flap=None, jaw=0.0, uvs=None, smooth=False):
    vs = [bm.verts.new(p) for p in pts]
    f = bm.faces.new(vs)
    f.smooth = smooth
    for k, l in enumerate(f.loops):
        l[lay] = (PART[part], glow, flap[k] if flap else 0, 1)
        l[uv].uv = uvs[k] if uvs else (0, 0)
        l[uv2].uv = (jaw, 0)
    return f


def fin(bm, lay, uv, uv2, root, span, chord, sweep, side, droop, part="fin", glow=0.6, n=9, m=5, vertical=False):
    """A sail between the root line (along -Y) and a swept tip. flap weight grows outward."""
    grid = []
    for i in range(n + 1):
        u = i / n
        row = []
        for j in range(m + 1):
            w = j / m
            out = span * u
            ch = chord * (1 - u) ** 0.75 * (1.0 if j else 1.0) + 0.02 * chord
            y = root[1] - sweep * u ** 1.5 - ch * (w - 0.35) + (math.sin(u * 9) * 0.02 * chord if w > 0.9 else 0)
            z = root[2] - droop * u * u
            row.append(((root[0] + side * out, y, z) if not vertical else (root[0], y, root[2] + out), u, w))
        grid.append(row)
    for i in range(n):
        for j in range(m):
            q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
            if side < 0 and not vertical:
                q.reverse()
            poly(bm, lay, uv, uv2, [Vector(a[0]) for a in q], part, glow, flap=[(a[1] * a[1]) if not vertical else 0.0 for a in q], uvs=[(a[2], a[1]) for a in q], smooth=True)


def layers(bm):
    lay = bm.loops.layers.float_color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    uv2 = bm.loops.layers.uv.new("UV2")
    return lay, uv, uv2


LEV_LENGTH = 380.0  # behind the skull; keep in step with leviathan_body.gd


def leviathan():
    reset()
    bm = bmesh.new()
    lay, uv, uv2 = layers(bm)
    # Body. y = 0 is the back of the skull; the tail runs to -LEV_LENGTH. Bent along its spine in the shader.
    secs = []
    N = 84
    for i in range(N + 1):
        s = i / N
        r = 25.0 * (0.90 + 0.42 * math.exp(-((s - 0.22) / 0.16) ** 2)) * (1 - s) ** 0.62 + 0.9
        r *= 1.0 - 0.16 * math.exp(-((s - 0.035) / 0.03) ** 2)   # neck
        ridge = 1.0 + 0.05 * math.sin(s * 160)
        secs.append(((0, -s * LEV_LENGTH, 0), r * 1.02 * ridge, r * 0.86, r * 0.98 * ridge, s))
    tube(bm, lay, uv, secs, 26, "hide", 1.0, uv2=uv2)
    # Skull and lower jaw: two wedges that part at the hinge (UV2.x: -1 upper, +1 lower).
    up, lo = [], []
    H = 74.0
    for i in range(19):
        u = i / 18
        y = -7 + u * H
        w = 25.5 * (1 - u ** 2.6) ** 0.55 * (1 + 0.10 * math.sin(u * math.pi)) + 0.3
        up.append(((0, y, 1.0 - 2.2 * u), w, 19.5 * (1 - u ** 1.9) ** 0.75 + 0.6, 2.6 * (1 - u) + 0.6, 0))
        lo.append(((0, y - 1.5, -4.2 - 0.6 * u), w * 0.95, 1.6, 15.5 * (1 - u ** 1.5) ** 0.8 + 0.6, 0))
    tube(bm, lay, uv, up, 26, "hide", 0.55, jaw=-1.0, uv2=uv2)
    tube(bm, lay, uv, lo, 26, "hide", 0.35, jaw=1.0, uv2=uv2)
    # Throat: a funnel into the dark, lit from behind when it charges.
    th = [((0, 60 - 62 * (i / 8) - 4, -2.0), 21.5 * (1 - 0.72 * (i / 8) ** 1.4) * (1 - ((1 - i / 8) ** 3) * 0.55), 7.5 * (1 - 0.35 * i / 8), 7.5 * (1 - 0.35 * i / 8), i / 8) for i in range(9)]
    # only shown from inside, so wind it backwards
    before = set(bm.faces)
    tube(bm, lay, uv, th, 20, "gum", 1.0, uv2=uv2)
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f not in before])
    # Teeth: long, uneven, needle rows on both jaws.
    rng = random.Random(77)
    for jaw, sec in ((-1.0, up), (1.0, lo)):
        for row in range(2):
            for k in range(26):
                u = 0.16 + 0.82 * (k / 25)
                i = min(int(u * 18), 17); f = u * 18 - i
                c = Vector(sec[i][0]).lerp(Vector(sec[i + 1][0]), f)
                w = (sec[i][1] * (1 - f) + sec[i + 1][1] * f) * (0.93 - 0.13 * row)
                for side in (-1, 1):
                    L = (5.5 + 7.5 * rng.random()) * (0.75 + 0.6 * u) * (1.0 - 0.35 * row)
                    if rng.random() < 0.12: L *= 1.7
                    base = Vector((side * w, c.y + rng.random() * 1.2, c.z + (0.6 if jaw > 0 else -0.6)))
                    tip = base + Vector((-side * (1.0 + 1.5 * rng.random()), 1.5 - 3.5 * rng.random(), L * (1 if jaw > 0 else -1)))
                    r = 0.85 + 0.5 * rng.random()
                    ring = [base + Vector((math.cos(math.tau * q / 4) * r, math.sin(math.tau * q / 4) * r, 0)) for q in range(4)]
                    for q in range(4):
                        tri = [ring[q], ring[(q + 1) % 4], tip]
                        if jaw < 0: tri.reverse()
                        poly(bm, lay, uv, uv2, tri, "tooth", 0.0, jaw=jaw)
    # Eyes: four pairs of small ones and one pair that is too big.
    for side in (-1, 1):
        for y, z, r in ((22, 13.2, 3.6), (34, 11.0, 1.5), (40, 9.4, 1.1), (14, 12.5, 1.3), (45, 7.6, 0.8)):
            i = min(int((y + 7) / H * 18), 17)
            w = up[i][1]; hu = up[i][2]; zc = up[i][0][2]
            x = side * w * math.sqrt(max(1 - ((z - zc) / hu) ** 2, 0.05)) * 0.985
            e = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
            c = Vector((x, y, z))
            for v in e["verts"]:
                v.co = v.co + c
            for f in {f for v in e["verts"] for f in v.link_faces}:
                f.smooth = True
                for l in f.loops:
                    l[lay] = (PART["eye"], 1, 0, 1); l[uv2].uv = (-1.0, 0); l[uv].uv = (0.5, 0.5)
    # Fins: three pairs of sails, a ragged dorsal crest and a tall fluke.
    for y, span, chord, sweep in ((-52, 92, 58, 62), (-128, 62, 40, 46), (-196, 40, 28, 32)):
        s = -y / LEV_LENGTH
        r = 25.0 * (0.90 + 0.42 * math.exp(-((s - 0.22) / 0.16) ** 2)) * (1 - s) ** 0.62
        for side in (-1, 1):
            fin(bm, lay, uv, uv2, (side * r * 0.8, y, -r * 0.25), span, chord, sweep, side, span * 0.18)
    for k in range(13):
        y = -24 - k * 24
        s = -y / LEV_LENGTH
        r = 25.0 * (0.90 + 0.42 * math.exp(-((s - 0.22) / 0.16) ** 2)) * (1 - s) ** 0.62
        fin(bm, lay, uv, uv2, (0, y, r * 0.72), 24 * (1 - s) ** 0.5 + 5, 24, 20, 1, 0, vertical=True, n=5, m=3, glow=0.9)
    for sgn in (-1, 1):
        fin(bm, lay, uv, uv2, (0, -LEV_LENGTH + 34, 0), 46, 30, 44, sgn, -6, glow=1.0)
    # Barbels under the chin.
    for side in (-1, 1):
        for k in range(3):
            c0 = Vector((side * (6 + 5 * k), 44 - 13 * k, -15.0))
            rings = [((c0.x + side * q * 0.5, c0.y - q * 5.5, c0.z - 1 - 3.4 * q ** 0.8 * 1.6), 0.9 * (1 - q / 9.0) + 0.1, 0.9 * (1 - q / 9.0) + 0.1, 0.9 * (1 - q / 9.0) + 0.1, q / 8.0) for q in range(9)]
            tube(bm, lay, uv, rings, 5, "hide", 1.0, jaw=1.0, uv2=uv2)
    # The lure: a stalk from the brow, and at the end of it something that looks like what you came for.
    st = []
    for q in range(17):
        u = q / 16
        st.append(((0, 26 + 78 * u, 17 + 34 * math.sin(u * 2.35) - 6 * u), 1.5 * (1 - u) + 0.35, 1.5 * (1 - u) + 0.35, 1.5 * (1 - u) + 0.35, u))
    tube(bm, lay, uv, st, 6, "hide", 0.8, jaw=-2.0, uv2=uv2)
    e = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=3.4)
    for v in e["verts"]:
        v.co = v.co * (1.0 + 0.10 * math.sin(v.co.x * 3) * math.cos(v.co.z * 2)) + Vector(st[-1][0]) + Vector((0, 1.5, -1.0))
    for f in {f for v in e["verts"] for f in v.link_faces}:
        for l in f.loops:
            l[lay] = (PART["lure"], 1, 0, 1); l[uv2].uv = (-2.0, 0); l[uv].uv = (0.5, 1.0)
    print("lure at", st[-1][0], "tris", sum(len(f.verts) - 2 for f in bm.faces))
    obj_from_bm(bm, "leviathan", smooth=False)
    o = bpy.data.objects["leviathan"]
    for p in o.data.polygons:
        p.use_smooth = True
    export("leviathan")


def swarm():
    """Small things that live in the other clouds, 6-9 m across, nose +Y."""
    reset()
    # Chorister: a sail-winged ray with a hollow, glowing throat.
    bm = bmesh.new(); L = layers(bm)
    secs = [((0, 3.4 - 7.2 * u, 0.1 * math.sin(u * 3)), 1.15 * math.sin(min(u * 1.25 + 0.12, 1) * math.pi) ** 0.7 * (1 - u * 0.55) + 0.05, 0.62 * math.sin(min(u + 0.1, 1) * math.pi) + 0.05, 0.5 * math.sin(min(u + 0.1, 1) * math.pi) + 0.05, u) for u in [i / 10 for i in range(11)]]
    tube(bm, L[0], L[1], secs, 8, "hide", 1.0, uv2=L[2])
    for side in (-1, 1):
        fin(bm, *L, (side * 0.7, 1.0, 0.1), 5.6, 4.0, 3.4, side, 0.4, n=6, m=3, glow=0.9)
        fin(bm, *L, (side * 0.2, -3.0, 0.0), 1.8, 1.4, 2.6, side, 0.2, n=3, m=2, glow=1.0)
    tube(bm, L[0], L[1], [((0, -3.4 - 6.5 * u, -0.2 * u), 0.16 * (1 - u) + 0.02, 0.16 * (1 - u) + 0.02, 0.16 * (1 - u) + 0.02, u) for u in [i / 5 for i in range(6)]], 4, "hide", 1.0, uv2=L[2])
    obj_from_bm(bm, "chorister")
    # Splinter: a hunting shard, all edges.
    bm = bmesh.new(); L = layers(bm)
    def spike(base, tip, w, glow):
        d = (tip - base).normalized(); s = d.orthogonal().normalized(); u = d.cross(s)
        mid = base.lerp(tip, 0.32)
        ring = [mid + s * w, mid + u * w * 0.45, mid - s * w, mid - u * w * 0.45]
        for i in range(4):
            poly(bm, *L, [ring[i], ring[(i + 1) % 4], tip], "hide", glow)
            poly(bm, *L, [ring[(i + 1) % 4], ring[i], base], "eye", glow)
    spike(Vector((0, -2.5, 0)), Vector((0, 5.5, 0)), 1.0, 1.0)
    for side in (-1, 1):
        spike(Vector((side * 0.6, 0.8, 0.1)), Vector((side * 3.6, -4.2, 0.9)), 0.55, 0.6)
        spike(Vector((side * 0.4, -0.6, -0.1)), Vector((side * 1.9, -4.8, -1.4)), 0.42, 0.6)
    spike(Vector((0, -0.4, 0.3)), Vector((0, -4.0, 2.4)), 0.4, 0.6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "splinter")
    # Scrapmoth: plates and rags on a hot core.
    bm = bmesh.new(); L = layers(bm)
    tube(bm, L[0], L[1], [((0, 2.0 - 4.6 * u, 0), 0.75 * math.sin(u * math.pi) ** 0.5 + 0.08, 0.75 * math.sin(u * math.pi) ** 0.5 + 0.08, 0.6 * math.sin(u * math.pi) ** 0.5 + 0.08, u) for u in [i / 7 for i in range(8)]], 6, "eye", 1.0, uv2=L[2])
    for side in (-1, 1):
        fin(bm, *L, (side * 0.4, 1.4, 0.3), 4.6, 3.0, 0.6, side, -0.9, n=4, m=2, glow=0.7)
        fin(bm, *L, (side * 0.4, -0.8, 0.1), 3.2, 2.4, 1.8, side, 0.7, n=3, m=2, glow=0.7)
    for f in bm.faces: f.smooth = False
    obj_from_bm(bm, "scrapmoth")
    export("swarm")


JOBS = {"islets": islets, "beacon": beacon, "mine": mine, "relics": relics, "leviathan": leviathan, "swarm": swarm}
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name in (args or JOBS):
    JOBS[name]()
    print("made", name)
