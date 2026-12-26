"""Renders every sound and track. Run through Blender's Python, which has numpy:

    source tools/env.sh && "$BPY" tools/audio/build.py              everything (~2 min)
    "$BPY" tools/audio/build.py sfx                                  effects only
    "$BPY" tools/audio/build.py music combat race                    just these tracks
    "$BPY" tools/audio/build.py gun_pulse siren                      just these effects
    "$BPY" tools/audio/build.py imports                              only fix Godot's .import settings (after adding a new id)
    --out=DIR writes elsewhere.
"""
import multiprocessing as mp
import os
import sys
import time
import warnings

os.environ.setdefault("VECLIB_MAXIMUM_THREADS", "1")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
JOBS = 3  # a track peaks near 2 GB

import numpy as np  # noqa: E402
from dsp import SR, db, eq, fades, limiter, loudness, punch, rng, secs, trim_tail  # noqa: E402
import wavio  # noqa: E402


def finish_sfx(x, spec):
    """DC out, category loudness, true-peak ceiling, clean edges."""
    loop, start = spec["loop"], secs(spec["loop_from"])
    x = np.asarray(x, dtype=float)
    whole = loop and start == 0
    x = eq(x, ("hp", 22, 0.7), ("high", 700, 0.6, spec["bright"]), circ=whole) if whole or not loop else x - x.mean()
    if not loop:
        x = fades(trim_tail(x), 0.0004, 0.012)
    measure = (lambda s: loudness(np.tile(s[start:], 2)[:secs(12)])) if loop else punch
    for _ in range(3):  # limiting costs a little loudness, so close in on the target
        x = limiter(x * db(spec["loud"] - measure(x)), spec["peak"], circ=whole)
    if not loop:
        x = fades(x, 0.0004, 0.012)
    return x


def render_sfx(job):
    import registry
    import sfx_air, sfx_ground, sfx_ui, sfx_voice  # noqa: F401
    warnings.simplefilter("error")
    name, v, out = job
    t0 = time.time()
    spec = registry.SFX[name]
    x = finish_sfx(spec["fn"](rng("%s/%d" % (name, v)), v), spec)
    path = os.path.join(out, "sfx", "%s%s.wav" % (name, "_%d" % (v + 1) if spec["variants"] > 1 else ""))
    wavio.write_wav(path, x, spec["loop"], secs(spec["loop_from"]))
    return path, time.time() - t0


def render_track(job):
    import tracks
    name, out = job
    t0 = time.time()
    tracks.render(name, os.path.join(out, "music"))
    return name, time.time() - t0


def patch_imports(out):
    """Godot writes a .import beside each file on first import. Loops want uncompressed samples, music wants loop on."""
    import glob
    import registry
    for path in glob.glob(os.path.join(out, "*", "*.import")):
        name = os.path.basename(path).split(".")[0]
        text = open(path).read()
        new = text
        if path.endswith(".ogg.import"):
            new = text.replace("loop=false", "loop=true")
        elif registry.SFX.get(name, {}).get("loop"):
            new = text.replace("compress/mode=2", "compress/mode=0")
        if new != text:
            open(path, "w").write(new)


def _run(job):
    return render_sfx(job[1:]) if job[0] == "sfx" else render_track(job[1:])


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    out = opts.get("out", os.path.join(ROOT, "assets", "audio"))
    os.makedirs(os.path.join(out, "sfx"), exist_ok=True)
    os.makedirs(os.path.join(out, "music"), exist_ok=True)
    import registry
    import sfx_air, sfx_ground, sfx_ui, sfx_voice  # noqa: F401
    import tracks
    if args == ["imports"]:
        return patch_imports(out)
    names = set(args) - {"sfx", "music"}
    unknown = names - set(registry.SFX) - set(tracks.TRACKS)
    if unknown:
        sys.exit("unknown ids: %s" % ", ".join(sorted(unknown)))
    want_sfx = not args or "sfx" in args
    want_music = not args or ("music" in args and not names & set(tracks.TRACKS))
    jobs = [("music", t, out) for t in tracks.TRACKS if want_music or t in names]
    for name, spec in registry.SFX.items():
        if want_sfx or name in names:
            jobs += [("sfx", name, v, out) for v in range(spec["variants"])]
    t0 = time.time()
    with mp.get_context("spawn").Pool(min(JOBS, len(jobs))) as pool:
        for what, took in pool.imap_unordered(_run, jobs):
            if took > 4 or len(jobs) < 12:
                print("  %-28s %.1fs" % (os.path.basename(what), took), flush=True)
    patch_imports(out)
    print("[audio] %d files in %.0fs" % (len(jobs), time.time() - t0))


if __name__ == "__main__":
    main()
