"""The photo booth: one camera, one material, and lights tinted per character, so nine portraits read as one set."""
import bpy, math
import numpy as np
from mathutils import Matrix, Vector
from sdf import *

PIVOT = np.array([0, 0.25, -0.85], F)       # the neck joint, so head tilts stay seated in the collar
DRAFT = False


def lin(h):
    if not isinstance(h, str): return np.asarray(h, F)
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(F)


class Paint:
    """Per-vertex surface. Later layers cover earlier ones where their mask is 1."""
    def __init__(s, P, N, base, rough=0.62, metal=0.0, emit=0.0, fur=0.0, sss=0.0):
        n = P.shape[1]; s.P = P; s.N = N
        s.col = np.repeat(lin(base).reshape(3, 1), n, 1)
        s.v = {k: np.full(n, x, F) for k, x in dict(rough=rough, metal=metal, emit=emit, fur=fur, sss=sss).items()}
        s.flow = P * 6.0

    def mix(s, m, c=None, **kw):
        m = clamp(m)
        if c is not None: s.col = s.col * (1 - m) + lin(c).reshape(3, 1) * m
        for k, x in kw.items(): s.v[k] = s.v[k] * (1 - m) + x * m
        return s

    def scale(s, m, f): s.col = s.col * (1 + clamp(m) * (f - 1)); return s

    def radiate(s, c, freq=16.0):
        """Fur lies outward from c (the nose): texture coordinates that stretch the noise into strokes."""
        q = s.P - np.asarray(c, F).reshape(3, 1); r = norm(q)
        s.flow = q / r * freq + np.stack([r, r, r]) * 1.6
        return s


_mat = None
def material():
    global _mat
    if _mat: return _mat
    m = bpy.data.materials.new("Vinyl"); m.use_nodes = True; nt = m.node_tree; L = nt.links.new
    b = nt.nodes["Principled BSDF"]
    def attr(name):
        a = nt.nodes.new("ShaderNodeAttribute"); a.attribute_name = name; return a
    def math_(op, x, y):
        n = nt.nodes.new("ShaderNodeMath"); n.operation = op
        for i, v in enumerate((x, y)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L(v, n.inputs[i])
        return n.outputs[0]
    col, a, a2, flow = attr("Col"), attr("MatA"), attr("MatB"), attr("Flow")
    s1 = nt.nodes.new("ShaderNodeSeparateXYZ"); L(a.outputs["Vector"], s1.inputs[0])
    s2 = nt.nodes.new("ShaderNodeSeparateXYZ"); L(a2.outputs["Vector"], s2.inputs[0])
    rough, metal, emit = s1.outputs; fur, sss, _ = s2.outputs
    ns = nt.nodes.new("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 1.0; ns.inputs["Detail"].default_value = 2.0
    L(flow.outputs["Vector"], ns.inputs["Vector"])
    # strokes also tint the fur a little, otherwise bump alone looks like plastic
    tint = math_("MULTIPLY", math_("SUBTRACT", ns.outputs[0], 0.5), math_("MULTIPLY", fur, 0.7))
    hsv = nt.nodes.new("ShaderNodeHueSaturation"); L(col.outputs["Color"], hsv.inputs["Color"]); L(math_("ADD", 1.0, tint), hsv.inputs["Value"])
    L(hsv.outputs[0], b.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Distance"].default_value = 0.05
    L(ns.outputs[0], bump.inputs["Height"]); L(math_("MULTIPLY", fur, 0.35), bump.inputs["Strength"]); L(bump.outputs[0], b.inputs["Normal"])
    L(rough, b.inputs["Roughness"]); L(metal, b.inputs["Metallic"])
    L(col.outputs["Color"], b.inputs["Emission Color"]); L(emit, b.inputs["Emission Strength"])
    L(math_("MULTIPLY", fur, 0.35), b.inputs["Sheen Weight"]); b.inputs["Sheen Roughness"].default_value = 0.4
    L(sss, b.inputs["Subsurface Weight"]); b.inputs["Subsurface Radius"].default_value = (0.12, 0.05, 0.04); b.inputs["Subsurface Scale"].default_value = 1.0
    _mat = m
    return m


def add(name, V, Q, p, head=True):
    me = bpy.data.meshes.new(name)
    me.vertices.add(V.shape[1]); me.vertices.foreach_set("co", V.T.ravel())
    me.loops.add(Q.size); me.loops.foreach_set("vertex_index", Q.ravel().astype(np.int32))
    me.polygons.add(len(Q)); me.polygons.foreach_set("loop_start", np.arange(0, Q.size, 4, dtype=np.int32))
    me.update(calc_edges=True)
    me.polygons.foreach_set("use_smooth", np.ones(len(Q), bool))
    c = np.ones((V.shape[1], 4), F); c[:, :3] = p.col.T
    me.attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", c.ravel())
    for n, v in (("MatA", np.stack([p.v["rough"], p.v["metal"], p.v["emit"]])), ("MatB", np.stack([p.v["fur"], p.v["sss"], p.v["sss"]])), ("Flow", p.flow)):
        me.attributes.new(n, "FLOAT_VECTOR", "POINT").data.foreach_set("vector", v.T.astype(F).ravel())
    me.materials.append(material())
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    o["head"] = head
    return o


def sculpt(name, f, lo, hi, paint, h=0.016, head=True):
    """Mesh a field and paint it. paint(P, N) returns a Paint."""
    if DRAFT: h *= 1.7
    V, Q, N = mesh(f, lo, hi, h, 0 if DRAFT else 1)
    return add(name, V, Q, paint(V, N), head)


def matte(c, rough=0.6, metal=0.0, **kw): return lambda P, N: Paint(P, N, c, rough, metal, **kw)


CAM = Vector((0.0, -11.5, 0.15))
LIFT = 0.0
def booth(rim, rim2=None, key=1.0, zoom=1.0, look=(0.0, 0.0, -0.2), lift=0.12):
    """lift raises the shoulders toward the head: a short neck reads better at 160 px."""
    global LIFT
    LIFT = lift; s = bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    cam = bpy.data.cameras.new("Cam"); co = bpy.data.objects.new("Cam", cam); s.collection.objects.link(co); s.camera = co
    co.location = CAM; cam.lens = 100 * zoom; cam.sensor_width = 36
    co.rotation_euler = (Vector(look) - CAM).to_track_quat("-Z", "Y").to_euler()
    def area(name, pos, size, power, color, target=(0, 0, -0.1)):
        l = bpy.data.lights.new(name, "AREA"); l.size = size; l.energy = power; l.color = color
        o = bpy.data.objects.new(name, l); s.collection.objects.link(o); o.location = pos
        o.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    rim = lin(rim); rim2 = lin(rim2) if rim2 else rim
    rim = rim / rim.max(); rim2 = rim2 / rim2.max()
    area("Key", (3.2, -6.0, 4.2), 2.2, 520 * key, (1.0, 0.93, 0.86))
    area("Fill", (-5.5, -5.5, 0.6), 4.0, 170 * key, (0.72, 0.66, 1.0))
    area("RimL", (-4.6, 3.4, 2.0), 2.4, 1250, tuple(rim * 0.9 + 0.1))
    area("RimR", (4.8, 3.6, 1.2), 2.0, 900, tuple(rim2 * 0.9 + 0.1))
    area("Top", (0, 2.4, 5.5), 2.0, 260, (0.9, 0.85, 1.0))
    w = bpy.data.worlds.new("W"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.13, 0.26, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    s.render.engine = "CYCLES"
    p = bpy.context.preferences.addons["cycles"].preferences
    try:
        p.compute_device_type = "METAL"; p.get_devices()
        for d in p.devices: d.use = d.type == "METAL"
        s.cycles.device = "GPU"
    except TypeError: pass     # other platforms: the CPU gives the same picture
    s.cycles.samples = 24 if DRAFT else 72
    s.cycles.use_denoising = True; s.cycles.max_bounces = 5; s.cycles.seed = 7
    s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = 512; s.render.resolution_percentage = 100
    s.view_settings.view_transform = "Standard"; s.view_settings.look = "None"; s.view_settings.exposure = 0.0
    s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"; s.render.image_settings.compression = 90


def pose_matrix(yaw, pitch, roll):
    R = rotm(yaw, pitch, roll); return R, PIVOT - R @ PIVOT


def to_head(world, R, t): return R.T @ (np.asarray(world, F) - t)


def snap(path, R, t):
    M = Matrix.Identity(4)
    for i in range(3):
        for j in range(3): M[i][j] = float(R[i, j])
        M[i][3] = float(t[i])
    for o in bpy.data.objects:
        if o.get("head"): o.matrix_world = M
        elif o.type == "MESH": o.location.z = LIFT
    s = bpy.context.scene; s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def clear_head():
    for o in list(bpy.data.objects):
        if o.get("head"):
            me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
