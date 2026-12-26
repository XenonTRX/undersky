"""Build ships and write assets/models/ships/<id>.glb.

  tools/blender.sh tools/blender/ships/make_ships.py [ids...] [--render DIR] [--views chase,front,side,top,low]
                   [--variants] [--res 640x400] [--paint HEX,HEX,HEX] [--no-export]

With no ids, builds all nine. --render writes a contact sheet per ship under dusk light for review.
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import bpy  # noqa: E402
import review  # noqa: E402
import shipkit as K  # noqa: E402

ALL = ["kestrel", "marlin", "ox", "wraith", "dart", "hulk", "lancer", "ferry", "freighter"]
OUT = os.path.join(HERE, "..", "..", "..", "assets", "models", "ships")


def default_hidden(objs):
    """Every kit variant except _0."""
    return [n for n in objs if n.split("_")[0] in ("nose", "wing", "tail") and not n.endswith("_0")]


def bounds(objs, hide=()):
    lo, hi = [1e9] * 3, [-1e9] * 3
    for n, o in objs.items():
        if o.type == "MESH" and n not in hide:
            for v in o.data.vertices:
                c = o.matrix_world @ v.co
                for k in range(3):
                    lo[k], hi[k] = min(lo[k], c[k]), max(hi[k], c[k])
    return lo, hi


def report(m, objs):
    hide = default_hidden(objs)
    lo, hi = bounds(objs, hide)
    tris = {n: K.tri_count(o) for n, o in objs.items() if o.type == "MESH"}
    print("[ship] %-9s length %.2f (want %.1f)  y %.2f..%.2f  x +-%.2f  z %.2f..%.2f  tris %d (shown %d)" % (
        m.name, hi[1] - lo[1], m.length, lo[1], hi[1], hi[0], lo[2], hi[2], sum(tris.values()), sum(t for n, t in tris.items() if n not in hide)))
    print("[ship]   " + " ".join("%s:%d" % kv for kv in tris.items()))
    combos = [hide]
    for i in (1, 2):
        combos.append([n for n in objs if n.split("_")[0] in ("nose", "wing", "tail") and not (
            n.endswith("_%d" % i) or ("%s_%d" % (n.split("_")[0], i) not in objs and n.endswith("_0")))])
    seen = set()
    for h in combos:
        loose, zf = K.audit(objs, h)
        for kind, items in (("LOOSE", loose), ("ZFIGHT", zf)):
            for it in items:
                if (kind, it) not in seen and len(seen) < 60:
                    seen.add((kind, it))
                    print("[ship]   %s %s" % (kind, it))


def export(name):
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
                              export_cameras=False, export_lights=False, export_extras=False, export_texcoords=False, export_materials="EXPORT")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    opt = {}
    ids = []
    it = iter(argv)
    for a in it:
        if a in ("--variants", "--no-export"):
            opt[a[2:]] = True
        elif a.startswith("--"):
            opt[a[2:]] = next(it)
        else:
            ids.append(a)
    for name in ids or ALL:
        m = importlib.import_module(name).build()
        objs = m.finish()
        report(m, objs)
        if "no-export" not in opt:
            export(name)
        if "render" in opt:
            review.sheet(m, objs, default_hidden(objs), opt)


main()
