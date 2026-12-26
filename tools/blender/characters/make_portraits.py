"""Renders the radio cast. tools/blender.sh tools/blender/characters/make_portraits.py [ids|all] [frames|all] [--draft] [--out DIR]
Each character lives in cast_<id>.py and offers RIM, body() and head(mood). Frames share a camera, so they can be flipped."""
import sys, os, time, importlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import studio

ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
IDS = ["juno", "bram", "sable", "pip", "isolde", "vesper", "thorne", "rook", "dispatch"]
FRAMES = ["idle", "talk", "blink", "happy", "happy_talk", "angry", "angry_talk", "worried", "worried_talk"]

# Shared acting. Characters override any of it in MOODS. brow: lift, slope (+ = inner end down), pinch (toward the nose).
BASE = {
    "neutral": dict(yaw=27, pitch=1, roll=-3, brow=(0.0, 0.0, 0.0), eye={}, corner=0.05, ear=0.0),
    "happy": dict(yaw=25, pitch=-3, roll=5, brow=(0.06, -0.04, 0.0), eye=dict(cheek=-0.08, cut=0.66), corner=0.17, ear=4.0),
    "angry": dict(yaw=24, pitch=7, roll=-4, brow=(-0.07, 0.13, 0.05), eye=dict(cut=0.32, cut_k=0.42, cheek=-0.42), corner=-0.09, ear=-22.0),
    "worried": dict(yaw=30, pitch=3, roll=-8, brow=(0.09, -0.15, 0.03), eye=dict(cut=0.6, cut_k=-0.26), corner=-0.07, ear=-14.0),
}


def mood_for(mod, frame):
    name = frame.split("_")[0]; name = name if name in BASE else "neutral"
    m = dict(BASE[name]); m.update(getattr(mod, "MOODS", {}).get(name, {}))
    m["name"] = name; m["talk"] = 1.0 if frame.endswith("talk") else 0.0
    m["eye"] = dict(m["eye"], shut=frame == "blink")
    return m


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.join(ROOT, "assets/portraits")
    if "--out" in args: i = args.index("--out"); out = args[i + 1]; del args[i:i + 2]
    if "--draft" in args: args.remove("--draft"); studio.DRAFT = True
    ids = IDS if not args or args[0] == "all" else args[0].split(",")
    frames = FRAMES if len(args) < 2 or args[1] == "all" else args[1].split(",")
    os.makedirs(out, exist_ok=True)
    for cid in ids:
        mod = importlib.import_module("cast_" + cid); t0 = time.time()
        studio.booth(mod.RIM, getattr(mod, "RIM2", None), **getattr(mod, "BOOTH", {}))
        mod.body()
        tb = time.time() - t0
        for fr in frames:
            studio.clear_head(); m = mood_for(mod, fr)
            R, t = studio.pose_matrix(m["yaw"], m["pitch"], m["roll"])
            m["cam"] = studio.to_head(studio.CAM, R, t); t1 = time.time()
            mod.head(m); t2 = time.time()
            studio.snap(os.path.join(out, "%s_%s.png" % (cid, fr)), R, t)
            print("[portrait] %s_%s body %.1f head %.1f render %.1f" % (cid, fr, tb, t2 - t1, time.time() - t2), flush=True)


main()
