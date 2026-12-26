"""Build the city kit:  tools/blender.sh tools/blender/city/build.py [name ...]
Writes assets/models/city/*.glb and the shared texture atlases. No names = everything."""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
OUT = os.path.abspath(os.path.join(HERE, "../../../assets/models/city"))

import kit  # noqa: E402

GROUPS = ["towers", "blocks", "shops", "industry", "landmarks", "street", "nature"]


def models():
    out = {}
    for g in GROUPS:
        if not os.path.exists(os.path.join(HERE, g + ".py")):
            continue
        m = __import__(g)
        for name, f in vars(m).items():
            if callable(f) and getattr(f, "__module__", "") == g and not name.startswith("_"):
                out[name] = f
    return out


def main():
    want = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if not a.startswith("-")]
    os.makedirs(OUT, exist_ok=True)
    if not want or "textures" in want:
        import textures
        textures.write_all(OUT)
    all_models = models()
    for name, f in all_models.items():
        if want and name not in want and f.__module__ not in want:
            continue
        t = time.time()
        k = f()
        assert k.name == name
        kit.write_glb(k, os.path.join(OUT, name + ".glb"))
        zs = [c[2] for v in k.data.values() for c in v]
        print("%-16s %5d tris  %d surfaces  z %.2f..%.1f  %.2fs" % (name, k.count(), len(k.data), min(zs), max(zs), time.time() - t))


if __name__ == "__main__":
    main()
