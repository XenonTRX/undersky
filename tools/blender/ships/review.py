"""Contact sheets under dusk light, for judging the ships the way players see them."""
import math
import os

import bpy
import numpy as np
from mathutils import Vector

import shipkit as K


def dusk(length):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 16
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("dusk")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out, bg = nt.nodes.new("ShaderNodeOutputWorld"), nt.nodes.new("ShaderNodeBackground")
    geo, sep, ramp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    mapr = nt.nodes.new("ShaderNodeMapRange")
    mapr.inputs[1].default_value = -1.0
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.10, 0.05, 0.16, 1)
    e[1].position, e[1].color = 1.0, (0.05, 0.05, 0.20, 1)
    for p, c in ((0.44, (0.30, 0.12, 0.28, 1)), (0.5, (1.0, 0.42, 0.30, 1)), (0.56, (0.85, 0.25, 0.40, 1)), (0.7, (0.22, 0.12, 0.38, 1))):
        n = e.new(p)
        n.color = c
    nt.links.new(geo.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mapr.inputs[0])
    nt.links.new(mapr.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    nt.links.new(bg.outputs[0], out.inputs[0])
    for rot, col, e in (((62, 0, -38), (1.0, 0.66, 0.48), 4.2), ((50, 0, 150), (0.55, 0.45, 1.0), 1.6)):
        l = bpy.data.lights.new("sun", "SUN")
        l.color, l.energy, l.angle = col, e, math.radians(2)
        o = bpy.data.objects.new("sun", l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)


VIEWS = {  # direction to the camera, distance in ship lengths, fov
    "chase": ((0, -1.45, 0.42), 1.0, 52), "front": ((0.95, 1.25, 0.42), 1.0, 46), "side": ((1, 0.0, 0.04), 2.0, 32),
    "top": ((0, -0.02, 1), 2.0, 32), "low": ((-0.8, -1.2, -0.35), 1.0, 48), "rear": ((0.75, -1.2, 0.5), 1.0, 46),
    "back": ((0, -1, 0.06), 2.0, 30), "head": ((0.25, 1.4, 0.1), 1.0, 46), "close": ((0.5, -0.75, 0.35), 0.78, 50),
    "closef": ((-0.55, 0.8, 0.28), 0.85, 50),
}


def shoot(view, length, centre, res, path, zoom=1.0):
    sc = bpy.context.scene
    d, dist, fov = VIEWS[view]
    cam = bpy.data.cameras.new("cam")
    cam.angle = math.radians(fov)
    cam.clip_end = 2000
    o = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(o)
    o.location = Vector(centre) + Vector(d) * dist * length * zoom
    look = Vector(centre) - o.location
    o.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.filepath = path
    sc.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    a = np.empty(res[0] * res[1] * 4, dtype=np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    os.remove(path)
    return a.reshape(res[1], res[0], 4)


def save(a, path):
    h, w = a.shape[:2]
    im = bpy.data.images.new("sheet", w, h)
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()


def grid(cells, cols):
    while len(cells) % cols:
        cells.append(np.zeros_like(cells[0]))
    rows = [np.concatenate(cells[i:i + cols], axis=1) for i in range(0, len(cells), cols)]
    return np.concatenate(rows[::-1], axis=0)


def show(objs, hidden):
    for n, o in objs.items():
        o.hide_render = n in hidden


def sheet(m, objs, hidden, opt):
    out = opt["render"]
    os.makedirs(out, exist_ok=True)
    res = tuple(int(x) for x in opt.get("res", "640x400").split("x"))
    dusk(m.length)
    if "paint" in opt:
        for n, h in zip(("Paint", "Paint2", "Glow"), opt["paint"].split(",")):
            b = next(x for x in bpy.data.materials[n].node_tree.nodes if x.type == "BSDF_PRINCIPLED")
            b.inputs["Base Color"].default_value = K.srgb(h)
            if n == "Glow":
                b.inputs["Emission Color"].default_value = K.srgb(h)
    if opt.get("gear") == "0" and "gear" in objs:
        hidden = hidden + ["gear"]
    tmp = os.path.join(out, "_%s.png" % m.name)
    c = (0, 0, m.length * 0.02)
    zoom = float(opt.get("zoom", 1.0))
    cols = int(opt.get("cols", 3))
    if "variants" in opt:
        cells = []
        slots = [n for n in objs if n.split("_")[0] in ("nose", "wing", "tail")]
        for n in slots:
            slot = n.split("_")[0]
            hide = [x for x in slots if (x.split("_")[0] == slot and x != n) or (x.split("_")[0] != slot and not x.endswith("_0"))]
            show(objs, hide)
            for v in opt.get("views", "chase,front").split(","):
                cells.append(shoot(v, m.length, c, res, tmp, zoom))
        save(grid(cells, int(opt.get("cols", 4))), os.path.join(out, "%s_variants.png" % m.name))
    else:
        show(objs, hidden)
        cells = [shoot(v, m.length, c, res, tmp, zoom) for v in opt.get("views", "chase,front,side,top,low,rear").split(",")]
        save(grid(cells, cols), os.path.join(out, "%s%s.png" % (m.name, opt.get("tag", ""))))
    print("[ship] sheet for %s" % m.name)
