"""Writing WAV/OGG, reading them back, and drawing spectrograms without any imaging library."""
import json
import os
import struct
import subprocess
import wave
import zlib
import numpy as np
from dsp import SR, db

LOOP_PAD = 4  # samples repeated after the loop end so interpolation across the seam reads the right values


def to_pcm(x, seed=1):
    """16-bit with TPDF dither."""
    r = np.random.default_rng(seed)
    d = (r.random(x.shape) - r.random(x.shape)) * 0.5
    return np.clip(np.round(x * 32767 + d), -32767, 32767).astype("<i2")


def write_wav(path, x, loop=False, loop_begin=0):
    """Mono WAV. A loop gets a 'smpl' chunk, which Godot's importer reads as forward looping."""
    if loop:
        x = np.concatenate([x, x[loop_begin:loop_begin + LOOP_PAD]])
    data = to_pcm(x).tobytes()
    chunks = [(b"fmt ", struct.pack("<HHIIHH", 1, 1, SR, SR * 2, 2, 16)), (b"data", data)]
    if loop:
        end = len(x) - LOOP_PAD  # Godot plays [begin, end)
        head = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        chunks.insert(1, (b"smpl", head + struct.pack("<6I", 0, 0, loop_begin, end, 0, 0)))
    body = b"".join(k + struct.pack("<I", len(v)) + v + (b"\0" if len(v) % 2 else b"") for k, v in chunks)
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(body)) + b"WAVE" + body)


def read_wav(path):
    with wave.open(str(path)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float) / 32767
        return x.reshape(-1, w.getnchannels()) if w.getnchannels() > 1 else x


def write_ogg(path, x, quality):
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-",
                        "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", str(path)], input=x.astype("<f4").tobytes())
    if p.returncode:
        raise RuntimeError("ffmpeg failed for %s" % path)


def read_any(path):
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ar", str(SR), "-"], capture_output=True, check=True)
    ch = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", str(path)],
                            capture_output=True, text=True, check=True).stdout.strip())
    x = np.frombuffer(p.stdout, dtype="<f4").astype(float)
    return x.reshape(-1, ch) if ch > 1 else x


# ------------------------------------------------------------------ pictures
def write_png(path, img):
    img = np.asarray(img, dtype=np.uint8)
    h, w, _ = img.shape
    raw = b"".join(b"\0" + img[y].tobytes() for y in range(h))

    def ck(k, v):
        return struct.pack(">I", len(v)) + k + v + struct.pack(">I", zlib.crc32(k + v))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ck(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ck(b"IDAT", zlib.compress(raw, 6)) + ck(b"IEND", b""))


_STOPS = np.array([[8, 6, 22], [50, 16, 92], [130, 32, 120], [215, 60, 90], [250, 140, 50], [255, 235, 160]], dtype=float)


def _colour(v):
    v = np.clip(v, 0, 1) * (len(_STOPS) - 1)
    i = np.minimum(v.astype(int), len(_STOPS) - 2)
    return _STOPS[i] + (_STOPS[i + 1] - _STOPS[i]) * (v - i)[..., None]


def spectrogram(x, width=420, height=200, fmin=30, fmax=18000, floor=-75):
    """Log-frequency spectrogram (top) over waveform (bottom) as an RGB array, with octave ticks at 100/1k/10k."""
    if x.ndim == 2:
        x = x.mean(1)
    n = 4096 if len(x) > SR else 2048
    p = np.concatenate([np.zeros(n // 2), x, np.zeros(n // 2)])
    at = np.linspace(0, len(p) - n, width).astype(int)
    fr = np.stack([p[a:a + n] for a in at]) * np.hanning(n)
    S = np.abs(np.fft.rfft(fr, axis=1)) / n * 4
    f = np.geomspace(fmin, fmax, height)
    bins = f * n / SR
    edges = np.sqrt(np.concatenate([[bins[0] ** 2 / bins[1]], bins]) * np.concatenate([bins, [bins[-1] ** 2 / bins[-2]]]))
    cum = np.concatenate([np.zeros((width, 1)), np.cumsum(S * S, 1)], 1)
    idx = np.arange(cum.shape[1])
    out = np.empty((height, width))
    for w in range(width):
        out[:, w] = np.diff(np.interp(edges, idx, cum[w])) / np.maximum(np.diff(edges), 1.0)
    d = 10 * np.log10(out + 1e-12)
    img = _colour((d - (d.max() + floor)) / -floor)[::-1]
    for mark in (100, 1000, 10000):
        y = height - 1 - int(np.argmin(np.abs(f - mark)))
        img[y, ::6] = 230
    wf = np.zeros((50, width, 3)) + 14
    seg = np.array_split(x, width) if len(x) >= width else [x] * width
    for i, s in enumerate(seg):
        a, b = 25 - np.max(s) * 24, 25 - np.min(s) * 24
        wf[int(np.clip(a, 0, 49)):int(np.clip(b, 0, 49)) + 1, i] = (90, 220, 230)
    return np.concatenate([img, wf], 0)


def sheet(path, images, cols=4, gap=6):
    """Tile pictures of one size into a contact sheet."""
    h, w, _ = images[0].shape
    rows = (len(images) + cols - 1) // cols
    out = np.zeros((rows * (h + gap), cols * (w + gap), 3)) + 40
    for i, im in enumerate(images):
        y, x = (i // cols) * (h + gap), (i % cols) * (w + gap)
        out[y:y + h, x:x + w] = im
    write_png(path, out)
