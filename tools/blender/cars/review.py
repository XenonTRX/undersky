"""Turns Meshes into Blender objects, and renders contact sheets for judging them."""
import math
import os
import bpy
import numpy as np
from mathutils import Vector, Matrix, Euler

COL = {
    "Paint": ((0.16, 0.02, 0.42), 0.35, 0.28), "Paint2": ((0.02, 0.62, 0.85), 0.2, 0.3), "Trim": ((0.012, 0.012, 0.015), 0.0, 0.5),
    "Glass": ((0.02, 0.025, 0.035), 0.0, 0.03), "Metal": ((0.62, 0.63, 0.66), 1.0, 0.25), "Plate": ((0.8, 0.8, 0.78), 0.0, 0.45), "Rubber": ((0.02, 0.02, 0.022), 0.0, 0.8),
}
EMIT = {"LightFront": ((0.85, 0.93, 1.0), 9), "LightRear": ((1.0, 0.02, 0.03), 2.2), "Glow": ((0.05, 0.85, 1.0), 6),
        "SirenRed": ((1.0, 0.02, 0.03), 8), "SirenBlue": ((0.03, 0.15, 1.0), 8)}


def material(name, paint=None):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    if name in EMIT:
        c, e = EMIT[name]
        b.inputs["Base Color"].default_value = (*[k * 0.3 for k in c], 1)
        b.inputs["Emission Color"].default_value = (*c, 1)
        b.inputs["Emission Strength"].default_value = e
        b.inputs["Roughness"].default_value = 0.3
    else:
        c, met, ro = COL[name]
        b.inputs["Base Color"].default_value = (*c, 1)
        b.inputs["Metallic"].default_value = met
        b.inputs["Roughness"].default_value = ro
        if name.startswith("Paint"):
            b.inputs["Coat Weight"].default_value = 1.0
            b.inputs["Coat Roughness"].default_value = 0.04
        if name == "Glass":
            b.inputs["Alpha"].default_value = 0.62
            m.surface_render_method = "BLENDED" if hasattr(m, "surface_render_method") else None
    m.use_backface_culling = True
    return m


def triangulate(ps):
    """Ear clipping that prefers fat triangles. ps: 3D points of a near-planar polygon."""
    from meshkit import poly_normal
    k = len(ps)
    if k == 3:
        return [(0, 1, 2)]
    n = poly_normal(ps)
    ids = list(range(k))
    out = []

    def quality(a, b, c):
        e = (b - a).cross(c - a)
        s = e.dot(n)
        l2 = (b - a).length_squared + (c - b).length_squared + (a - c).length_squared
        return s / l2 if l2 > 0 else -1
    if k == 4:
        q1 = min(quality(ps[0], ps[1], ps[2]), quality(ps[0], ps[2], ps[3]))
        q2 = min(quality(ps[1], ps[2], ps[3]), quality(ps[1], ps[3], ps[0]))
        return [(0, 1, 2), (0, 2, 3)] if q1 >= q2 else [(1, 2, 3), (1, 3, 0)]
    while len(ids) > 3:
        best = None
        for i in range(len(ids)):
            a, b, c = ids[i - 1], ids[i], ids[(i + 1) % len(ids)]
            q = quality(ps[a], ps[b], ps[c])
            if q > 1e-7:
                for o in ids:
                    if o in (a, b, c):
                        continue
                    p = ps[o]
                    if all((ps[y] - ps[x]).cross(p - ps[x]).dot(n) > 1e-12 for x, y in ((a, b), (b, c), (c, a))):
                        q = -1
                        break
            if best is None or q > best[0]:
                best = (q, i)
        i = best[1]
        out.append((ids[i - 1], ids[i], ids[(i + 1) % len(ids)]))
        ids.pop(i)
    out.append(tuple(ids))
    return out


def plate_uv(ps, i):
    """Both ways in plate heights, so lettering keeps its shape on any plate: u is 0 in the middle and grows to the
    right as you read it, v runs 0..1 from the bottom."""
    zs = [p.z for p in ps]
    h = max(zs) - min(zs)
    behind = (ps[1] - ps[0]).cross(ps[2] - ps[0]).y < 0      # faces -Y: read from behind the car
    x = ps[i].x - sum(p.x for p in ps) / len(ps)
    return ((x if behind else -x) / h, (ps[i].z - min(zs)) / h)


def to_object(name, mesh, uv=None, coll=None):
    """uv(P, N) -> (u, v) for Paint and Paint2 corners."""
    vs, idx, tris, mats, nor, uvs, slots = [], {}, [], [], [], [], []
    for f in mesh.F.values():
        ps = [mesh.P[i] for i in f.v]
        if f.m not in slots:
            slots.append(f.m)
        si = slots.index(f.m)
        for t in triangulate(ps):
            a, b, c = (ps[i] for i in t)
            if (b - a).cross(c - a).length < 1e-10:
                continue
            tri = []
            for i in t:
                vi = f.v[i]
                if vi not in idx:
                    idx[vi] = len(vs)
                    vs.append(tuple(mesh.P[vi]))
                tri.append(idx[vi])
                nor.append(tuple(f.n[i]))
                uvs.append(plate_uv(ps, i) if f.m == "Plate" else uv(mesh.P[vi], f.n[i]) if uv and f.m.startswith("Paint") else (0.0, 0.0))
            tris.append(tri)
            mats.append(si)
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], tris)
    for s in slots:
        me.materials.append(material(s))
    me.polygons.foreach_set("material_index", mats)
    me.polygons.foreach_set("use_smooth", [True] * len(tris))
    if uv:
        l = me.uv_layers.new(name="UVMap")
        l.data.foreach_set("uv", np.array(uvs, dtype=np.float32).ravel())
    me.normals_split_custom_set(nor)
    me.update()
    ob = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def empty(name, p, scale=1.0):
    ob = bpy.data.objects.new(name, None)
    ob.location = p
    ob.scale = (scale,) * 3
    ob.empty_display_size = 0.1
    bpy.context.scene.collection.objects.link(ob)
    return ob


# -------------------------------------------------------------------- rendering
VIEWS = {   # target, distance, azimuth (0 = behind, 90 = right side), elevation, lens
    "chase": ((0, 0.2, 0.7), 7.2, 0, 14, 45), "rear34": ((0, 0, 0.52), 7.0, 35, 11, 55), "front34": ((0, 0, 0.5), 7.0, 142, 9, 55),
    "side": ((0, 0, 0.62), 12, 90, 2, 90), "top": ((0, 0, 0.6), 12, 90, 89, 85), "front": ((0, 0, 0.55), 9, 180, 4, 85), "rear": ((0, 0, 0.55), 9, 0, 4, 85),
    "front34hi": ((0, 0, 0.5), 7.0, 150, 28, 55), "rearlow": ((0.2, -1.2, 0.5), 3.2, 28, 6, 45), "frontlow": ((0.2, 1.3, 0.5), 3.2, 150, 6, 45),
    "rear34hi": ((0, 0, 0.5), 7.0, 28, 30, 55), "cabin": ((0, 0, 0.9), 3.4, 60, 18, 45), "under": ((0, 0, 0.4), 6, 40, -25, 50),
}


def _area(loc, target, size, power, col=(1, 1, 1)):
    l = bpy.data.lights.new("a", "AREA")
    l.shape = "RECTANGLE"
    l.size, l.size_y = size
    l.energy, l.color = power, col
    o = bpy.data.objects.new("a", l)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


_rig = []


def light(kind):
    global _rig
    for o in _rig:
        try:
            bpy.data.objects.remove(o)
        except ReferenceError:      # the scene was rebuilt for the next car
            pass
    _rig = []
    sc = bpy.context.scene
    w = sc.world or bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    nt.links.new(bg.outputs[0], out.inputs[0])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs[1].default_value, mr.inputs[2].default_value = -1, 1
    nt.links.new(sep.outputs["Z"], mr.inputs[0])
    nt.links.new(mr.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    e = ramp.color_ramp.elements
    if kind == "studio":
        stops = [(0.0, (0.05, 0.05, 0.055)), (0.495, (0.10, 0.10, 0.11)), (0.505, (0.55, 0.57, 0.6)), (0.62, (0.22, 0.23, 0.26)), (0.8, (0.12, 0.12, 0.14)), (1.0, (0.4, 0.4, 0.42))]
        _rig += [_area((0, 0, 5), (0, 0, 0), (1.6, 7), 150), _area((5, 2, 2.5), (0, 0, 0.5), (5, 0.8), 140), _area((-5, -3, 2.5), (0, 0, 0.5), (5, 0.8), 140)]
    elif kind == "zebra":
        stops = []
        for i in range(12):
            a = 0.5 + 0.5 * i / 12
            v = 1.0 if i % 2 else 0.0
            stops += [(a + 0.002, (v,) * 3), (a + 0.5 / 12 - 0.002, (v,) * 3)]
        stops = [(0, (0.2,) * 3)] + stops
    else:
        stops = [(0.0, (0.02, 0.012, 0.03)), (0.495, (0.05, 0.02, 0.06)), (0.505, (1.0, 0.42, 0.16)), (0.56, (0.95, 0.16, 0.34)), (0.68, (0.24, 0.07, 0.34)), (1.0, (0.05, 0.03, 0.15))]
        _rig += [_area((-4, -4, 3), (0, 0, 0.5), (0.4, 4), 120, (1, 0.15, 0.6)), _area((4, -3, 2.6), (0, 0, 0.5), (0.4, 4), 120, (0.1, 0.8, 1)), _area((3, 5, 3.5), (0, 0, 0.5), (0.4, 4), 120, (1, 0.75, 0.4))]
    while len(e) > 1:
        e.remove(e[-1])
    e[0].position, e[0].color = stops[0][0], (*stops[0][1], 1)
    for p, c in stops[1:]:
        x = e.new(p)
        x.color = (*c, 1)
    bg.inputs[1].default_value = 1.0 if kind != "dusk" else 0.9


def setup(size=(640, 400), samples=24):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = samples
    sc.eevee.use_raytracing = True
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.image_settings.file_format = "PNG"
    if "floor" not in bpy.data.objects:
        me = bpy.data.meshes.new("floor")
        me.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)])
        m = bpy.data.materials.new("floor")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (0.09, 0.09, 0.10, 1)
        b.inputs["Roughness"].default_value = 0.35
        me.materials.append(m)
        o = bpy.data.objects.new("floor", me)
        sc.collection.objects.link(o)
    if not sc.camera:
        c = bpy.data.cameras.new("cam")
        o = bpy.data.objects.new("cam", c)
        sc.collection.objects.link(o)
        sc.camera = o


def shot(view, path):
    sc = bpy.context.scene
    tgt, dist, az, el, lens = VIEWS[view] if isinstance(view, str) else view
    a, e = math.radians(az), math.radians(el)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam = sc.camera
    cam.data.lens = lens
    cam.location = Vector(tgt) + d * dist
    if view == "top":
        cam.rotation_euler = Matrix(((0, 1, 0), (-1, 0, 0), (0, 0, 1))).to_euler()
        cam.location = Vector(tgt) + Vector((0, 0, dist))
    else:
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    bpy.data.objects["floor"].hide_render = el < 0
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def pixels(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.empty(w * h * 4, dtype=np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    return a.reshape(h, w, 4)


def sheet(cells, cols, out):
    """cells: image paths in reading order."""
    ims = [pixels(c) for c in cells]
    h, w = ims[0].shape[:2]
    rows = (len(ims) + cols - 1) // cols
    big = np.zeros((h * rows, w * cols, 4), dtype=np.float32)
    big[..., 3] = 1
    for i, im in enumerate(ims):
        r, c = divmod(i, cols)
        big[h * (rows - 1 - r):h * (rows - r), w * c:w * (c + 1)] = im
    im = bpy.data.images.new("sheet", w * cols, h * rows)
    im.pixels.foreach_set(big.ravel())
    im.filepath_raw = out
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)
    for c in cells:
        os.remove(c)


def contact(out, views, kind="studio", cols=2, size=(640, 400)):
    setup(size)
    light(kind)
    cells = []
    for i, v in enumerate(views):
        p = "%s.%d.png" % (out, i)
        shot(v, p)
        cells.append(p)
    sheet(cells, cols, out)
