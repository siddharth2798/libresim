"""Helpers for the sound generators here (make_challenge_chime.py imports RNG, SR, axis, fft_filter, master, place, room): physical
models (struck bars, plucked strings, a struck bowl), a soft mallet / pick transient, a shimmer of air, a low body, and a stereo
room with early reflections, a warm tail and a pre-delay. 16-bit stereo WAV, 44,100 Hz. Run on its own it renders the four
earlier candidate sounds, which were not used.
Usage: python3 -I sound_tools.py OUTPUT_DIR"""
import sys
import wave

import numpy as np

SR = 44100
RNG = np.random.default_rng(11)


def axis(sec):
    return np.arange(int(sec * SR)) / SR


def fft_filter(x, kind, cutoff, order=2):
    n = len(x)
    size = 1 << (n - 1).bit_length()
    f = np.fft.rfftfreq(size, 1.0 / SR)
    r = (f / cutoff) ** (2 * order)
    g = 1.0 / (1.0 + r) if kind == "lp" else r / (1.0 + r)
    return np.fft.irfft(np.fft.rfft(x, size) * g, size)[:n]


def place(buf, sig, start):
    i = int(start * SR)
    n = min(len(sig), len(buf) - i)
    if n > 0:
        buf[i:i + n] += sig[:n]


def mallet_click(freq, level=1.0):
    """The strike: a few ms of band-passed noise, so a note starts like a mallet or a pick and not like a sine."""
    t = axis(0.02)
    n = RNG.standard_normal(len(t)) * np.exp(-t * 400.0)
    n = fft_filter(fft_filter(n, "hp", freq * 1.5), "lp", freq * 6.0)
    return n * level * 0.35


def vibe(freq, sec, vel=1.0, motor=4.6, depth=0.28):
    """Vibraphone bar: modes at 1 : 4 : 10, the fundamental ringing longest, a slow motor tremolo."""
    t = axis(sec)
    out = np.zeros_like(t)
    for ratio, amp, decay in [(1.0, 1.0, 1.1), (4.0, 0.30, 2.6), (10.0, 0.07, 6.0)]:
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * decay)
    out *= 1.0 - depth * 0.5 * (1.0 - np.cos(2 * np.pi * motor * t))
    out *= np.minimum(1.0, t / 0.002)
    click = mallet_click(freq, vel)
    out[: len(click)] += click
    return out * vel


def pluck(freq, sec, vel=1.0, damp=0.4965):
    """Plucked string (Karplus-Strong with a two-point average and a little detuned twin): a harp-like pick and decay."""
    out = np.zeros(int(sec * SR))
    for d in (0.9992, 1.0008):
        n = int(SR / (freq * d))
        buf = RNG.uniform(-1, 1, n) * 0.6
        buf = fft_filter(buf, "lp", freq * 5.0)  # a rounder first moment, less hiss
        y = np.empty(len(out))
        for i in range(len(out)):
            k = i % n
            nxt = (i + 1) % n
            v = buf[k]
            y[i] = v
            buf[k] = damp * 2.0 * 0.5 * (v + buf[nxt]) * 0.9997
        out += y * 0.5
    out *= np.minimum(1.0, axis(sec) / 0.003)
    return out * vel


def bowl(freq, sec):
    """Struck singing bowl: modes at 1 : 2.71 : 5.15 : 8.4, each a close pair that beats slowly, plus a soft octave below."""
    t = axis(sec)
    out = np.zeros_like(t)
    for ratio, amp, decay, beat in [(1.0, 1.0, 0.7, 1.6), (2.71, 0.5, 1.0, 2.3), (5.15, 0.22, 1.6, 3.1), (8.4, 0.08, 2.8, 4.0)]:
        for sign in (-1, 1):
            out += amp * 0.5 * np.sin(2 * np.pi * (freq * ratio + sign * beat * 0.5) * t) * np.exp(-t * decay)
    out += 0.35 * np.sin(2 * np.pi * freq * 0.5 * t) * np.exp(-t * 1.2)
    out *= np.minimum(1.0, t / 0.012)
    click = mallet_click(freq * 1.5, 0.8)
    out[: len(click)] += click
    return out


def shimmer(sec, level, centre=7000.0):
    """A breath of high air that blooms and fades with the note: filtered noise with a soft envelope."""
    t = axis(sec)
    n = fft_filter(fft_filter(RNG.standard_normal(len(t)), "hp", centre * 0.6), "lp", centre * 1.8)
    env = np.minimum(1.0, t / 0.05) * np.exp(-t * 2.4)
    return n * env * level


def sub(sec, f0, f1, level):
    """A low body: a sine gliding down a little, so the sound sits in the speaker and not only in the treble."""
    t = axis(sec)
    f = f1 + (f0 - f1) * np.exp(-t * 9.0)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 3.2) * np.minimum(1.0, t / 0.006) * level


def room(x, rt60, wet, pre=0.016, damp_ratio=0.45):
    """Stereo room: early reflections, then a diffuse tail whose highs die faster than its lows, with a pre-delay."""
    n = int(rt60 * 1.4 * SR)
    t = np.arange(n) / SR
    outs = []
    for side in (0, 1):
        lo = fft_filter(RNG.standard_normal(n), "lp", 1800.0) * np.exp(-6.9 * t / rt60)
        hi = fft_filter(fft_filter(RNG.standard_normal(n), "hp", 1800.0), "lp", 9000.0) * np.exp(-6.9 * t / (rt60 * damp_ratio)) * 0.45
        ir = (lo + hi) * np.minimum(1.0, t / 0.03)  # the tail swells in, so the first echoes stay clean
        for k, (dt, g) in enumerate([(0.007, 0.7), (0.013, 0.55), (0.021, 0.5), (0.034, 0.4), (0.047, 0.3), (0.062, 0.25)]):
            j = int((dt + 0.0021 * ((k + side) % 3)) * SR)
            ir[j] += g * (1.0 if (k + side) % 2 == 0 else -0.8) * np.max(np.abs(ir)) * 3.0
        ir = np.concatenate([np.zeros(int(pre * SR)), ir])
        size = len(x) + len(ir)
        y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)
        outs.append(y * (np.max(np.abs(x)) / (np.max(np.abs(y)) + 1e-9)) * wet)
    dry = np.pad(x, (0, len(outs[0]) - len(x)))
    return np.stack([dry + outs[0], dry + outs[1]], axis=1)


def master(path, st, peak=0.7, limit=3.0):
    """A low cut under 40 Hz, the same loudness for every sound (RMS), gentle saturation to round the peaks, a cut to
    `limit` seconds with a smooth fade (the room tail past that is below hearing anyway)."""
    st = st[: int(limit * SR)].copy()
    for c in (0, 1):
        st[:, c] = st[:, c] - fft_filter(st[:, c], "lp", 40.0, order=2)
    st = st * (0.085 / (np.sqrt(np.mean(st ** 2)) + 1e-9))
    st = np.tanh(st * 1.4) / 1.4
    st = st * min(1.0, peak / np.max(np.abs(st)))
    fade = int(0.6 * SR)
    st[-fade:] *= (np.linspace(1, 0, fade) ** 1.5)[:, None]
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((st * 32767).astype("<i2").tobytes())
    print(path.split("/")[-1], "%.1f s" % (len(st) / SR), "rms %.3f" % float(np.sqrt(np.mean(st ** 2))))


def s1_vibraphone(d):
    """Three vibraphone notes rising in an open D major (D5, A5, F#6): quick, even, the last one ringing out."""
    buf = np.zeros(int(3.0 * SR))
    for start, f, v in [(0.0, 587.33, 0.85), (0.15, 880.0, 0.9), (0.30, 1479.98, 1.0)]:
        place(buf, vibe(f, 2.6, v), start)
    place(buf, shimmer(2.0, 0.05), 0.30)
    place(buf, sub(1.0, 110.0, 73.4, 0.18), 0.0)
    master(d + "/sound_5_vibraphone.wav", room(buf, 1.7, 0.40))


def s2_harp(d):
    """A harp-like sweep up a D major 9th chord with a very soft pad of air under it."""
    buf = np.zeros(int(3.6 * SR))
    for i, (f, v) in enumerate([(293.66, 0.7), (440.0, 0.75), (587.33, 0.8), (739.99, 0.85), (880.0, 0.9), (1108.73, 0.8)]):
        place(buf, pluck(f, 3.0, v), 0.07 * i)
    place(buf, shimmer(2.6, 0.04, 6000.0), 0.2)
    place(buf, sub(1.2, 98.0, 73.4, 0.14), 0.0)
    master(d + "/sound_6_harp_sweep.wav", room(buf, 2.2, 0.42), limit=3.4)


def s3_bowl(d):
    """One struck bowl with a slow shimmer and a low body: calm, expensive, long."""
    buf = np.zeros(int(4.2 * SR))
    place(buf, bowl(392.0, 4.0), 0.0)
    place(buf, shimmer(3.2, 0.05, 5500.0), 0.02)
    place(buf, sub(1.6, 98.0, 65.4, 0.22), 0.0)
    master(d + "/sound_7_singing_bowl.wav", room(buf, 2.6, 0.38), limit=4.0)


def s4_stinger(d):
    """A cinematic resolve: the reversed tail of the bell swells in, then the bell and a soft low hit land together."""
    hit = np.zeros(int(3.0 * SR))
    place(hit, vibe(783.99, 2.6, 0.95, motor=3.8), 0.0)
    place(hit, vibe(1174.66, 2.4, 0.55, motor=3.8), 0.02)
    place(hit, sub(1.4, 90.0, 55.0, 0.30), 0.0)
    wet = room(hit, 2.4, 0.55)
    tail = wet[int(0.35 * SR): int(1.75 * SR)][::-1].copy()  # reversed room tail
    tail *= np.linspace(0, 1, len(tail))[:, None] ** 1.6 * 0.55
    lead = int(1.4 * SR)
    total = np.zeros((lead + len(wet), 2))
    total[:len(tail)] += tail
    total[lead:] += wet
    air = np.zeros(lead)
    place(air, shimmer(lead / SR, 0.025, 6500.0), 0.0)
    total[:lead] += np.stack([air * np.linspace(0, 1, lead) ** 2] * 2, axis=1)
    master(d + "/sound_8_resolve_stinger.wav", total, limit=4.0)


if __name__ == "__main__":
    out = sys.argv[1]
    s1_vibraphone(out)
    s2_harp(out)
    s3_bowl(out)
    s4_stinger(out)
