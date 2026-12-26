"""Every effect registers itself here with its loudness target. build.py renders whatever is registered."""
SFX = {}


def sfx(name, variants=1, loop=False, loud=-18.0, loop_from=0.0, peak=-1.0, bright=0.0):
    """loud: LUFS over the loudest 120 ms (one-shots) or the whole loop. loop_from: seconds before the loop region.
    bright: high shelf in dB from 700 Hz, so impacts still read on small speakers that drop the low end."""
    def wrap(fn):
        SFX[name] = dict(fn=fn, variants=variants, loop=loop, loud=loud, loop_from=loop_from, peak=peak, bright=bright)
        return fn
    return wrap
