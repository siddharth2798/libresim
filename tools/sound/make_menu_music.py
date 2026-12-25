"""The music of the opening screens and the loading film (game/ui/sounds/menu_music.ogg, played by ui/menu_music.gd): slow,
quiet, no drums and no tune to get tired of. Two pieces from the same instruments, a felt piano and a small string group in a
hall, all made here with numpy: no sample or recording is used.
  first_light   felt piano over strings, D major with open ninths, 96 s
  high_cloud    strings and a low piano note now and then, B minor, 96 s
Each is a seamless loop: every note and the hall wrap round from the end to the start. 16-bit stereo WAV, 44,100 Hz; the noise is
seeded, so a re-run gives the same music. Encode with:
  ffmpeg -i first_light.wav -c:a libvorbis -q:a 4 menu_music.ogg      (without libvorbis: -c:a vorbis -strict -2 -q:a 6)
Usage: python3 -I make_menu_music.py OUTPUT_DIR [first_light | high_cloud]"""
import os
import sys
import wave

import numpy as np

SR = 44100
LOOP = 96.0  # s: 24 bars of 4 s
N = int(LOOP * SR)
RNG = np.random.default_rng(1953)
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(note):
    return 440.0 * 2.0 ** ((NAMES[note[:-1]] + 12 * (int(note[-1]) + 1) - 69) / 12.0)


def add(buf, sig, start, pan=0.0):
    """Mix a mono note into the stereo loop at `start` s, wrapping round the end. pan -1 (left) .. 1 (right), equal power."""
    i = (int(start * SR) + np.arange(len(sig))) % N
    a = (pan + 1.0) * np.pi / 4.0
    np.add.at(buf[:, 0], i, sig * np.cos(a))
    np.add.at(buf[:, 1], i, sig * np.sin(a))


def felt(freq, vel, sec=9.0):
    """A piano with felt between hammer and strings: stretched partials that fall away fast upwards (less so when played
    harder), three strings a hair apart, a quick first decay and a long second one, and the soft knock of the action."""
    t = np.arange(int(sec * SR)) / SR
    out = np.zeros_like(t)
    stretch = 0.00035 * (freq / 220.0) ** 1.2
    bright = 700.0 + 1500.0 * vel
    for k in range(1, 15):
        f = freq * k * np.sqrt(1.0 + stretch * k * k)
        if f > 9000.0:
            break
        amp = k ** -1.1 * np.exp(-f / bright) * (1.0 if k % 7 else 0.3)
        d1 = 1.5 + 0.0016 * f
        d2 = 0.28 + 0.00055 * f
        env = 0.65 * np.exp(-t * d1) + 0.35 * np.exp(-t * d2)
        tone = sum(np.sin(2 * np.pi * f * (1.0 + c) * t + RNG.uniform(0, 6.283)) for c in (-0.00022, 0.0, 0.00027)) / 3.0
        out += amp * env * tone
    out /= np.max(np.abs(out)) + 1e-9
    out *= 1.0 - np.exp(-t / 0.006)  # felt: no click at the front
    knock = band(RNG.standard_normal(int(0.09 * SR)), 70.0, 420.0) * np.exp(-np.arange(int(0.09 * SR)) / SR * 55.0)
    out[: len(knock)] += 0.05 * knock / (np.max(np.abs(knock)) + 1e-9)
    fade = int(1.5 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade) ** 2
    return out * vel


def band(x, lo, hi):
    """Gentle band-pass over the whole array (it wraps, which suits a loop)."""
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    g = 1.0 / (1.0 + (f / hi) ** 4)
    if lo > 0.0:
        r = (f / lo) ** 4
        g = g * r / (1.0 + r)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def strings(freq, sec, level, tone):
    """One string part, five players: each with their own small drift and vibrato, bowed in slowly and let go slowly. `tone`
    is where the brightness ends (Hz)."""
    t = np.arange(int(sec * SR)) / SR
    out = np.zeros_like(t)
    for _ in range(5):
        cents = RNG.uniform(-7.0, 7.0) + 3.0 * np.sin(2 * np.pi * RNG.uniform(0.07, 0.16) * t + RNG.uniform(0, 6.283))
        vib = 4.0 * np.sin(2 * np.pi * RNG.uniform(4.6, 5.4) * t + RNG.uniform(0, 6.283)) * np.clip((t - 2.0) / 3.0, 0.0, 1.0)
        ph = 2 * np.pi * np.cumsum(freq * 2.0 ** ((cents + vib) / 1200.0)) / SR + RNG.uniform(0, 6.283)
        for k in range(1, 13):
            f = freq * k
            if f > 6000.0:
                break
            out += np.sin(ph * k + RNG.uniform(0, 6.283)) * k ** -1.0 / (1.0 + (f / tone) ** 3)
    rise, fall = min(3.6, sec * 0.4), min(4.0, sec * 0.45)
    env = np.minimum(np.clip(t / rise, 0, 1), np.clip((sec - t) / fall, 0, 1))
    env = env * env * (3.0 - 2.0 * env)
    swell = 0.85 + 0.15 * np.sin(np.pi * t / sec)
    return out * env * swell * level / 5.0


def loud(x):
    return np.sqrt(np.mean(x ** 2)) + 1e-12


def hall(st, rt60, wet_db):
    """A large quiet hall, wrapped round the loop: a tail that swells in and whose highs die first, different left and right.
    `wet_db`: how loud the hall is against the instruments. The lowest notes stay out of it, or it turns to mud."""
    t = np.arange(N) / SR
    wet = np.empty_like(st)
    mono = st.mean(axis=1)
    for c in (0, 1):
        low = band(RNG.standard_normal(N), 220.0, 1400.0) * np.exp(-6.9 * t / rt60)
        high = band(RNG.standard_normal(N), 1200.0, 5500.0) * np.exp(-6.9 * t / (rt60 * 0.45)) * 0.5
        ir = (low + high) * np.clip(t / 0.05, 0.0, 1.0)
        src = band(0.6 * st[:, c] + 0.4 * mono, 160.0, 9000.0)
        wet[:, c] = np.fft.irfft(np.fft.rfft(src) * np.fft.rfft(np.roll(ir, int(0.03 * SR))), N)
    return st + wet * (loud(st) * 10.0 ** (wet_db / 20.0) / loud(wet))


def chords(buf, progression, level, tone):
    """Each chord lasts 8 s and leans 3 s into the next. Low parts sit in the middle, high ones wide."""
    for i, notes in enumerate(progression):
        for j, note in enumerate(notes):
            f = hz(note)
            pan = 0.0 if j == 0 else (-1.0 if j % 2 else 1.0) * 0.18 * j
            lv = level * (0.55 if j == 0 else 0.8)  # the bass is felt, not heard
            add(buf, strings(f, 11.5, lv, tone), i * 8.0 - 1.5, float(np.clip(pan, -0.7, 0.7)))


def play(buf, score, level):
    """score: (second, note, how hard 0..1). Nobody plays on the grid: each note is a few hundredths early or late."""
    for at, note, vel in score:
        f = hz(note)
        pan = float(np.clip(np.log2(f / 261.6) * 0.22, -0.4, 0.4))
        add(buf, felt(f, vel) * level, at + RNG.normal(0.0, 0.018), pan)


def air(level):
    """Very faint high wind, moving slowly."""
    t = np.arange(N) / SR
    out = np.empty((N, 2))
    for c in (0, 1):
        slow = 0.6 + 0.25 * np.sin(2 * np.pi * 3 * t / LOOP + c) + 0.15 * np.sin(2 * np.pi * 7 * t / LOOP + 2 * c)
        x = band(RNG.standard_normal(N), 250.0, 900.0)
        out[:, c] = x / np.std(x) * slow * level
    return out


def finish(path, st, rms_db=-25.0, peak=0.6):
    """Cut under 35 Hz, one loudness, round peaks."""
    for c in (0, 1):
        st[:, c] = band(st[:, c], 35.0, 9000.0)
    st = st * (10.0 ** (rms_db / 20.0) / np.sqrt(np.mean(st ** 2)))
    st = np.tanh(st / peak) * peak
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((st * 32767.0).astype("<i2").tobytes())
    print("%s %.1f s, peak %.2f, step at the loop point %.4f" % (os.path.basename(path), len(st) / SR, np.max(np.abs(st)), np.max(np.abs(st[0] - st[-1]))))


def first_light(d):
    buf = air(0.004)
    chords(buf, [
        ["D2", "A2", "F#3", "C#4", "E4"], ["B1", "F#2", "D3", "A3", "E4"], ["G1", "D2", "B2", "F#3", "A3"], ["A1", "E2", "B2", "D3", "F#3"],
        ["F#1", "C#2", "A2", "E3", "B3"], ["G1", "D2", "B2", "F#3", "C#4"], ["E2", "B2", "G3", "D4", "F#4"], ["A1", "E2", "B2", "D3", "G3"],
        ["B1", "F#2", "C#3", "D3", "A3"], ["G1", "D2", "A2", "B2", "F#3"], ["E2", "B2", "D3", "F#3", "A3"], ["A1", "G2", "B2", "E3", "F#3"],
    ], 0.050, 850.0)
    play(buf, [
        (0.0, "D3", 0.45), (0.9, "A3", 0.38), (2.0, "F#4", 0.55), (4.5, "E4", 0.42), (6.0, "C#4", 0.34),
        (8.0, "B2", 0.42), (9.0, "F#3", 0.34), (10.1, "D4", 0.48), (13.0, "A4", 0.46),
        (16.0, "G2", 0.44), (17.0, "D3", 0.34), (18.1, "B3", 0.42), (20.0, "F#4", 0.52), (22.0, "A4", 0.38),
        (24.0, "A2", 0.40), (26.0, "E4", 0.46), (28.1, "D4", 0.36),
        (32.0, "F#2", 0.42), (33.0, "C#3", 0.32), (34.2, "A3", 0.40), (36.0, "B4", 0.50), (38.5, "A4", 0.36),
        (40.0, "G2", 0.44), (42.0, "C#5", 0.44), (44.1, "B4", 0.38), (46.0, "F#4", 0.34),
        (48.0, "E3", 0.42), (49.0, "B3", 0.34), (50.2, "G4", 0.46), (53.0, "F#4", 0.42),
        (56.0, "A2", 0.38), (58.0, "D4", 0.42), (60.2, "E4", 0.36),
        (64.0, "B2", 0.44), (65.1, "F#3", 0.34), (66.2, "C#4", 0.42), (68.0, "D4", 0.46), (71.0, "F#4", 0.36),
        (72.0, "G2", 0.42), (74.0, "A3", 0.38), (76.2, "B3", 0.44),
        (80.0, "E3", 0.40), (82.1, "F#4", 0.46), (84.5, "D4", 0.36),
        (88.0, "A2", 0.38), (90.0, "B3", 0.38), (92.2, "E4", 0.32),
    ], 0.42)
    finish(d + "/first_light.wav", hall(buf, 3.6, -5.0))


def high_cloud(d):
    buf = air(0.006)
    chords(buf, [
        ["B1", "F#2", "D3", "A3", "C#4"], ["B1", "F#2", "D3", "A3", "E4"], ["G1", "D2", "B2", "A3", "D4"], ["G1", "D2", "B2", "F#3", "C#4"],
        ["E2", "B2", "F#3", "G3", "D4"], ["E2", "B2", "F#3", "A3", "C#4"], ["F#1", "C#2", "A2", "E3", "B3"], ["F#1", "C#2", "B2", "E3", "A3"],
        ["D2", "A2", "E3", "F#3", "C#4"], ["G1", "D2", "A2", "F#3", "B3"], ["E2", "B2", "D3", "F#3", "G3"], ["F#1", "C#2", "B2", "E3", "F#3"],
    ], 0.055, 680.0)
    play(buf, [
        (0.0, "B1", 0.42), (4.0, "F#4", 0.40), (6.3, "D4", 0.30), (12.0, "C#4", 0.36),
        (16.0, "G1", 0.40), (20.2, "A4", 0.38), (22.5, "F#4", 0.28), (32.0, "E2", 0.40), (36.1, "D4", 0.36), (44.0, "C#5", 0.34),
        (48.0, "F#2", 0.40), (52.2, "B3", 0.36), (54.4, "E4", 0.30), (64.0, "D2", 0.42), (68.1, "E4", 0.38), (70.3, "A4", 0.30),
        (72.0, "G1", 0.36), (76.2, "B3", 0.34), (80.0, "E2", 0.38), (84.1, "F#4", 0.34), (88.0, "F#1", 0.36), (92.2, "C#4", 0.28),
    ], 0.34)
    finish(d + "/high_cloud.wav", hall(buf, 5.0, -3.0))


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for piece in sys.argv[2:] or ["first_light", "high_cloud"]:  # name one to make only that
        {"first_light": first_light, "high_cloud": high_cloud}[piece](out)
