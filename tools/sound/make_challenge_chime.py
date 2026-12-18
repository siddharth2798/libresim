"""Cymbals from a modal model: a few hundred inharmonic modes (low ones ring longest, high ones die first, as in a thin
bronze plate), a band of filtered noise for the wash, and a stick tick for the strike. 16-bit stereo WAV, 44,100 Hz.
Makes the "challenge complete" chime (game/training/sounds/challenge_complete.ogg, played by training/challenge_sound.gd): the
variant the user approved is cymbal_3_swell_and_crash.wav, a swell rising for 1.6 s into a crash, 4.8 s. The shipped file is that
render, encoded with: ffmpeg -i cymbal_3_swell_and_crash.wav -c:a vorbis -strict -2 -q:a 6 challenge_complete.ogg
The noise grain differs on each run, so a re-run gives the same recipe, not the same bytes. Written from scratch with numpy; no
sample or recording is used.
Usage: python3 -I make_challenge_chime.py OUTPUT_DIR"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_tools import RNG, SR, axis, fft_filter, master, place, room  # noqa: E402


def plate(sec, low, high, count, ring, bright, seed):
    """Modal plate: `count` partials spread (log-spaced, jittered) between `low` and `high` Hz; each decays at
    `ring` times a rate that grows with its frequency, so the sound starts bright and darkens."""
    r = np.random.default_rng(seed)
    t = axis(sec)
    out = np.zeros_like(t)
    freqs = np.exp(r.uniform(np.log(low), np.log(high), count))
    for f in freqs:
        decay = ring * (0.45 + (f / 1500.0) ** 0.75)
        amp = (f / 1000.0) ** (-0.35 + 0.3 * (1.0 - bright)) * r.uniform(0.3, 1.0)
        out += amp * np.sin(2 * np.pi * f * t + r.uniform(0, 6.283)) * np.exp(-t * decay)
    return out


def wash(sec, decay, lo=3000.0, hi=14000.0):
    t = axis(sec)
    n = fft_filter(fft_filter(RNG.standard_normal(len(t)), "hp", lo), "lp", hi)
    # the noise gets a little darker as it fades: blend with a darker copy
    dark = fft_filter(n, "lp", 6000.0)
    mixk = np.exp(-t * decay * 0.8)
    return (n * mixk + dark * (1 - mixk)) * np.exp(-t * decay)


def tick(level=1.0):
    t = axis(0.012)
    return fft_filter(RNG.standard_normal(len(t)), "hp", 2500.0) * np.exp(-t * 500.0) * level


def finish(sig, rt, wet):
    st = room(sig, rt, wet, pre=0.008)
    return st


def crash(d):
    """A crash: struck hard on the edge, a loud bright burst, a long wash that darkens over 3 s."""
    n = int(4.0 * SR)
    sig = np.zeros(n)
    place(sig, plate(3.8, 380.0, 11500.0, 260, 1.05, 0.9, 3) * 0.55, 0.0)
    place(sig, wash(3.8, 1.25) * 1.2, 0.0)
    place(sig, tick(0.9), 0.0)
    sig *= np.minimum(1.0, axis(4.0) / 0.0015)
    master(d + "/cymbal_1_crash.wav", finish(sig, 0.9, 0.18), limit=3.8)


def ride_bell(d):
    """A ride bell: the cup struck with the stick tip, a clear ring with a thin wash under it."""
    sig = np.zeros(int(3.6 * SR))
    place(sig, plate(3.4, 650.0, 6200.0, 70, 0.95, 0.35, 8) * 0.5, 0.0)
    t = axis(3.4)
    for f, a, dk in [(1180.0, 1.0, 1.1), (1760.0, 0.55, 1.5), (2640.0, 0.4, 2.0), (3410.0, 0.25, 2.6)]:
        place(sig, a * np.sin(2 * np.pi * f * t) * np.exp(-t * dk), 0.0)
    place(sig, wash(2.6, 2.2, 4000.0, 11000.0) * 0.18, 0.0)
    place(sig, tick(0.6), 0.0)
    sig *= np.minimum(1.0, axis(3.6) / 0.001)
    master(d + "/cymbal_2_ride_bell.wav", finish(sig, 0.8, 0.16), limit=3.4)


def swell(d):
    """A cymbal swell: a mallet rolled on a cymbal, the wash rising for 1.6 s, then a crash on the beat. About 4.5 s."""
    n = int(5.0 * SR)
    sig = np.zeros(n)
    rise = 1.6
    t = axis(rise)
    roll = plate(rise, 400.0, 9000.0, 160, 0.0, 0.7, 5) * 0.22 + wash(rise, 0.0, 2500.0, 12000.0) * 0.9
    roll *= (t / rise) ** 2.0
    place(sig, roll, 0.0)
    place(sig, plate(3.4, 380.0, 11500.0, 260, 1.0, 0.9, 6) * 0.55, rise)
    place(sig, wash(3.4, 1.2) * 1.2, rise)
    place(sig, tick(0.9), rise)
    master(d + "/cymbal_3_swell_and_crash.wav", finish(sig, 1.0, 0.2), limit=4.8)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    crash(out)
    ride_bell(out)
    swell(out)
