#!/usr/bin/env python3
"""Original A320 warning tones: stall cricket, autopilot-off gallop, triple click, altitude chord, two fallback
beeps for a computer without a voice. Libresim's own work.

Writes 16-bit mono WAVs into game/aircraft/a320/sounds/ using the stdlib only
(wave + math). No upstream audio, and not a copy of a Honeywell or Airbus GPWS
voice or of the Airbus sound files: only the patterns are alike (a chirping cricket, a
galloping call, three clicks, a C major chord), written here from sine waves.

  python3 tools/a320_tones.py
"""
import array
import hashlib
import math
import os
import sys
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "aircraft", "a320", "sounds")
RATE = 44100
PEAK = 10 ** (-3.0 / 20.0)  # -3 dBFS, same peak as the recording cuts
MAX_BYTES = 100 * 1024


def _stall(t):
    # A cricket: two chirps in 0.40 s, each of four short pulses of a high tone. Silent at both ends, so the loop joins.
    gate = sum(_env(t, c + 0.032 * k, 0.022, 0.004, 0.012) for c in (0.01, 0.21) for k in range(4))
    return gate * (math.sin(2.0 * math.pi * 2600.0 * t) + 0.35 * math.sin(2.0 * math.pi * 3900.0 * t))


def _env(t, t0, dur, attack, release):
    u = t - t0
    if u < 0.0 or u > dur:
        return 0.0
    return min(1.0, u / attack) * min(1.0, (dur - u) / release)


def _alt(t):
    dur = 0.20
    if t >= dur:
        return 0.0
    attack = min(1.0, t / 0.012)
    release = min(1.0, (dur - t) / 0.018)
    return attack * release * math.exp(-3.6 * t / dur) * math.sin(2.0 * math.pi * 932.0 * t)


def _odd(t, freq):
    return sum(math.sin(2.0 * math.pi * freq * k * t) / k for k in (1, 3, 5, 7))


def _sink(t):
    gate = _env(t, 0.02, 0.09, 0.004, 0.012) + _env(t, 0.16, 0.09, 0.004, 0.012)
    return gate * _odd(t, 196.0)


def _ap(t):
    # A gallop: short-short-long on rising notes, twice.
    out = 0.0
    for start in (0.0, 0.42):
        for at, dur, freq in ((0.01, 0.06, 660.0), (0.09, 0.06, 660.0), (0.17, 0.09, 880.0), (0.28, 0.11, 1100.0)):
            out += _env(t, start + at, dur, 0.004, 0.015) * _odd(t, freq)
    return out


def _click(t):
    return sum(_env(t, 0.005 + 0.13 * k, 0.018, 0.001, 0.014) * (math.sin(2.0 * math.pi * 1900.0 * t)
               + 0.6 * math.sin(2.0 * math.pi * 3150.0 * t)) for k in range(3))


def _chord(t):
    # C5, E5 and G5 rounded to whole cycles in 1 s, so the loop joins.
    # Each note starts at another phase: no peak and no steep slope where they would all start together.
    return sum(math.sin(2.0 * math.pi * f * t + a) + 0.2 * math.sin(4.0 * math.pi * f * t + a)
               for f, a in ((523.0, 1.3), (659.0, 3.4), (784.0, 5.2)))


def _render(seconds, fn):
    n = int(round(RATE * seconds))
    return [fn(i / RATE) for i in range(n)]


def _write(name, samples):
    peak = max(abs(x) for x in samples)
    if peak < 1e-6:
        raise SystemExit("%s is silent" % name)
    scale = PEAK / peak * 32767.0
    pcm = array.array("h", (max(-32767, min(32767, int(round(x * scale)))) for x in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return path


def _seam(samples):
    step = sum(abs(samples[i + 1] - samples[i]) for i in range(len(samples) - 1)) / (len(samples) - 1)
    return abs(samples[0] - samples[-1]) / max(step, 1e-9)


def main():
    tones = {
        "stall_horn_loop.wav": _render(0.40, _stall),
        "gpws_alt.wav": _render(0.20, _alt),
        "gpws_sink.wav": _render(0.28, _sink),
        "gpws_ap.wav": _render(0.84, _ap),
        "gpws_click.wav": _render(0.32, _click),
        "gpws_chord_loop.wav": _render(1.0, _chord),
    }
    for name in ("stall_horn_loop.wav", "gpws_chord_loop.wav"):
        if _seam(tones[name]) > 3.0:
            raise SystemExit("%s does not join" % name)
    digests = set()
    for name, samples in tones.items():
        path = _write(name, samples)
        size = os.path.getsize(path)
        if size > MAX_BYTES:
            raise SystemExit("%s is %d bytes" % (name, size))
        digest = hashlib.sha256(open(path, "rb").read()).hexdigest()
        if digest in digests:
            raise SystemExit("%s duplicates another tone" % name)
        digests.add(digest)
        print("%s  %d bytes  %.3f s" % (name, size, len(samples) / RATE))


if __name__ == "__main__":
    main()
