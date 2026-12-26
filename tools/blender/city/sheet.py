"""Look at the kit:  tools/blender.sh tools/blender/city/sheet.py <out folder> [name ...]   contact sheets (--close = driver's-eye views)
                     tools/blender.sh tools/blender/city/sheet.py <out folder> --street     a mock street at car height
Renders the exported .glb files, so what you see is what Godot gets."""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
CITY = os.path.abspath(os.path.join(HERE, "../../../assets/models/city"))
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
S = bpy.context.scene


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global S
    S = bpy.context.scene
    S.render.engine = "BLENDER_EEVEE"
    S.eevee.taa_render_samples = 24
    S.eevee.use_raytracing = True
    S.view_settings.view_transform = "AgX"
    S.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("dusk")
    S.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    n.clear()
    co = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    r = n.new("ShaderNodeValToRGB")
    bg = n.new("ShaderNodeBackground")
    o = n.new("ShaderNodeOutputWorld")
    l.new(co.outputs["Generated"], sep.inputs[0])
    l.new(sep.outputs["Z"], r.inputs[0])
    l.new(r.outputs[0], bg.inputs[0])
    l.new(bg.outputs[0], o.inputs[0])
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.9, 0.24, 0.2, 1)
    e[1].position, e[1].color = 0.75, (0.03, 0.018, 0.12, 1)
    for p, c in ((0.1, (0.8, 0.16, 0.28, 1)), (0.3, (0.2, 0.06, 0.28, 1))):
        x = e.new(p)
        x.color = c
    bg.inputs[1].default_value = 0.8
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.color, sun.data.angle = 2.6, (1, 0.62, 0.5), 0.02
    sun.rotation_euler = Euler((math.radians(62), 0, math.radians(140)))
    S.collection.objects.link(sun)


def material(name, color, rough=0.5, emit=None, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


CACHE = {}


def load(name):
    """Import once, then share the mesh."""
    if name in CACHE and CACHE[name].users:
        return CACHE[name]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CITY, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    me = [o for o in new if o.type == "MESH"][0].data
    for o in new:
        bpy.data.objects.remove(o)
    for m in me.materials:  # Godot multiplies albedo by vertex colour; make Blender do the same
        t = m.node_tree
        b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
        i = b.inputs["Base Color"]
        if any(x.type == "VERTEX_COLOR" for x in t.nodes):
            continue
        vc = t.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = me.color_attributes[0].name
        mix = t.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs[0].default_value = 1
        a, c = [x for x in mix.inputs if x.type == "RGBA"]
        out = next(x for x in mix.outputs if x.type == "RGBA")
        if i.is_linked:
            t.links.new(i.links[0].from_socket, a)
        else:
            a.default_value = i.default_value
        t.links.new(vc.outputs[0], c)
        t.links.new(out, i)
    CACHE[name] = me
    return me


def put(name, x=0, y=0, z=0, rz=0, s=1.0):
    """x, y as Blender ground coordinates; rz in degrees, 0 = front toward +Y."""
    o = bpy.data.objects.new(name, load(name))
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Scale(s, 4)
    S.collection.objects.link(o)
    return o


def camera(pos, look, fov=45):
    c = bpy.data.objects.get("cam")
    if not c:
        c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        S.collection.objects.link(c)
    c.data.angle = math.radians(fov)
    c.data.clip_end = 5000
    c.location = pos
    c.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    S.camera = c


def render(path, w, h):
    S.render.resolution_x, S.render.resolution_y = w, h
    S.render.filepath = path
    bpy.ops.render.render(write_still=True)


def pixels(path):
    i = bpy.data.images.load(path)
    a = np.array(i.pixels[:], dtype=np.float32).reshape(i.size[1], i.size[0], 4)[::-1, :, :3]
    bpy.data.images.remove(i)
    return a


def save(path, a):
    sys.path.insert(0, HERE)
    import textures
    textures.write_png(path, a)


def bloom(a):
    """Cheap glow so emissive parts read the way they do in game."""
    hot = np.clip(a - 0.62, 0, 1) * 1.6
    out = a.copy()
    for r, k in ((3, 0.35), (12, 0.25), (40, 0.18)):
        b = hot
        for ax in (0, 1):
            for _ in range(2):
                pad = [(0, 0)] * 3
                pad[ax] = (r + 1, r)
                c = np.cumsum(np.pad(b, pad, mode="edge"), ax)
                n = b.shape[ax]
                hi, lo = [slice(None)] * 3, [slice(None)] * 3
                hi[ax], lo[ax] = slice(2 * r + 1, 2 * r + 1 + n), slice(0, n)
                b = (c[tuple(hi)] - c[tuple(lo)]) / (2 * r + 1)
        out = out + b * k
    return np.clip(out, 0, 1)


def ground(size=4000, wet=0.25):
    me = bpy.data.meshes.new("ground")
    h = size / 2
    me.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
    me.materials.append(material("ground", (0.035, 0.035, 0.05), wet))
    o = bpy.data.objects.new("ground", me)
    o.location.z = -0.01
    S.collection.objects.link(o)


def sheets(names, cell=480):
    tiles = []
    for n in names:
        clear()
        CACHE.clear()
        ground(wet=0.2 if "--close" in ARGS else 1.0)
        o = put(n)
        bb = [Vector(c) for c in o.bound_box]
        lo = Vector([min(c[i] for c in bb) for i in range(3)])
        hi = Vector([max(c[i] for c in bb) for i in range(3)])
        mid, r = (lo + hi) / 2, (hi - lo).length / 2
        pair = []
        for az in (28, -40) if "--close" in ARGS else ():
            a = math.radians(az)
            w = max(hi.x - lo.x, 6)
            camera((math.sin(a) * w * 1.1, hi.y + math.cos(a) * w * 0.85, 1.5), (0, hi.y - 1, min(hi.z * 0.36, w * 0.28)), 62)
            f = os.path.join(OUT, "_t.png")
            render(f, 800, 480)
            pair.append(bloom(pixels(f)))
        for az, el in ((32, 9), (208, 32)) if not pair else ():
            a, e = math.radians(az), math.radians(el)
            d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
            dist = r / math.sin(math.radians(17)) * 0.95
            camera(mid + d * dist, mid, 34)
            f = os.path.join(OUT, "_t.png")
            render(f, cell, cell)
            pair.append(bloom(pixels(f)))
        tiles.append(np.concatenate(pair, 1))
    per, cols = (4, 1) if "--close" in ARGS else (6, 2)
    for i in range(0, len(tiles), per):
        t = tiles[i:i + per]
        while len(t) % cols:
            t.append(np.zeros_like(t[0]))
        rows = [np.concatenate(t[j:j + cols], 1) for j in range(0, len(t), cols)]
        p = os.path.join(OUT, "sheet_%s_%d.png" % (names[i], i // per))
        save(p, np.concatenate(rows, 0))
        print("SHEET", p, names[i:i + per])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if "--street" in ARGS:
        import importlib.util
        sys.path.insert(0, HERE)
        spec = importlib.util.spec_from_file_location("street_scene", os.path.join(HERE, "street_scene.py"))
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        m.run(sys.modules["__main__"])
    else:
        names = [a for a in ARGS[1:] if not a.startswith("-")]
        sheets(names or sorted(f[:-4] for f in os.listdir(CITY) if f.endswith(".glb")))
