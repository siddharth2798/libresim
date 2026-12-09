#!/usr/bin/env python3
"""Cessna 208B Grand Caravan EX sounds, synthesised (libresim's own work, no recordings). See docs/C208-PLAN.md
(work item 3) and docs/AUDIO-PLAN.md; the layer table that plays them is aircraft.json "audio".

PT6A-140 turboprop (free turbine, 4-blade prop; gas generator Ng 100 % ~ 37,500 rpm = 625 Hz shaft; prop 1,900 rpm =
31.67 Hz shaft, 126.67 Hz blade passing). Loops are made at a reference state and pitch-scaled in game by the
drive (Ng or prop rpm) through the layer's pitch table, so the start spool-up and shutdown spool-down are the loops
themselves; one-shots mark the events.

Writes 16-bit mono 44.1 kHz WAVs, peak -3 dBFS, seeded (same bytes every run) to game/aircraft/c208/sounds/:
  pt6_whine_loop.wav      compressor whine at Ng 100 % (3.15 / 4.72 kHz + shaft orders + air rush)   pitch = Ng/100
  pt6_idle_loop.wav       ground idle: Ng 52 % whine, 1,000 rpm prop thrum, exhaust chuff             pitch ~ Ng/52
  pt6_power_loop.wav      take-off power: 1,900 rpm 4-blade buzz (BPF 126.7 Hz, harmonics), exhaust roar, whine
  prop_loop.wav           propeller alone, 1,900 rpm reference (pulsive BPF harmonic series, blade-to-blade wobble)
  pt6_beta_loop.wav       beta / reverse: broadband roar slapped at blade passing
  pt6_starter_loop.wav    starter-generator motor and gear whine (780 Hz mesh) with the compressor starting to turn
  pt6_lightoff.wav        light-off: low combustion "whump" and a rising rush (one-shot)
  pt6_shutdown.wav        fuel cut-off: roar falling away, whine gliding down (one-shot)
  prop_windmill_loop.wav  windmilling / feathered-out prop swish (soft, pulsed at blade passing)
  prop_feather.wav        prop going to feather: pitch-change clunk and a falling whoosh (one-shot)
  stall_horn_loop.wav     electric stall warning horn (470 Hz buzz)
  flap_motor_loop.wav     electric flap motor and jack screw
  g1000_caution.wav       single caution chime (original bell, 880 Hz)
  g1000_warning.wav       warning tone: three high-low pairs (original)
  avionics_fan_loop.wav   display / avionics cooling fans (490 Hz blade passing + air)

Loops join seamlessly: every tone and modulation holds a whole number of cycles in the loop and noise is band-shaped
by FFT over the loop length (periodic), as tools/29_generated_sounds.py (its helpers are reused).

  tools/.venv/bin/python tools/32_c208_sounds.py          # write all, print the check table
  tools/.venv/bin/python tools/32_c208_sounds.py --check  # print length, peak, RMS, seam and spectral peaks only
"""
import importlib.util
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("gen29", os.path.join(HERE, "29_generated_sounds.py"))
G = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(G)

OUT = os.path.join(os.path.dirname(HERE), "game", "aircraft", "c208", "sounds")
RATE = G.RATE
NG_HZ = 625.0  # gas generator shaft at 100 %
PROP_RPM = 1900.0
BLADES = 4


def _u(x):
    return x / max(np.abs(x).max(), 1e-9)


def _fm_tone(f, t, sec, dev, rate):
    """Tone of whole-cycle frequency f with a slow whole-cycle vibrato (dev = fraction): the loop still closes."""
    f = G._whole(f, sec)
    fm = G._whole(rate, sec)
    beta = dev * f / fm
    return np.sin(2 * np.pi * f * t + beta * np.sin(2 * np.pi * fm * t))


def _prop(t, sec, rpm, n_harm, tilt, rng, wobble=0.08):
    """Pulsive blade-passing buzz: cosine harmonic series of the BPF (aligned phases = a slap per blade), amplitude
    falling as n^-tilt, with a per-revolution wobble (blades not quite equal) at the shaft rate."""
    shaft = G._whole(rpm / 60.0, sec)
    bpf = shaft * BLADES
    x = np.zeros_like(t)
    for n in range(1, n_harm + 1):
        x += n ** -tilt * np.exp(-n / (n_harm * 0.6)) * np.cos(2 * np.pi * n * bpf * t + 0.15 * n)
    x *= 1 + wobble * np.cos(2 * np.pi * shaft * t + 0.7)
    x += 0.12 * np.max(np.abs(x)) * np.sin(2 * np.pi * shaft * t)  # once-per-rev unbalance
    vortex = G._band(rng.standard_normal(len(t)), 300, 3000) * (1 + 0.6 * np.cos(2 * np.pi * bpf * t))
    return _u(x) + 0.25 * _u(vortex)


def _whine(t, sec, ng_frac, rng):
    a = _fm_tone(3150.0 * ng_frac, t, sec, 0.003, 1.0)
    b = _fm_tone(4720.0 * ng_frac, t, sec, 0.004, 2.0)
    s1 = np.sin(2 * np.pi * G._whole(NG_HZ * ng_frac, sec) * t)
    s2 = np.sin(2 * np.pi * G._whole(2 * NG_HZ * ng_frac, sec) * t)
    rush = G._band(G._pink(len(t), rng), 1800 * ng_frac + 200, 9000)
    return a + 0.5 * b + 0.15 * s1 + 0.1 * s2 + 0.35 * _u(rush)


def whine_loop(rng):
    sec = 3.0
    t = G._t(sec)
    return G._norm(_whine(t, sec, 1.0, rng))


def idle_loop(rng):
    sec = 3.0
    t = G._t(sec)
    whine = _whine(t, sec, 0.52, rng)
    prop = _prop(t, sec, 1000.0, 14, 1.1, rng)
    chuff = G._band(G._pink(len(t), rng), 60, 800) * (1 + 0.35 * np.sin(2 * np.pi * G._whole(2.0, sec) * t))
    rumble = G._band(rng.standard_normal(len(t)), 30, 200)
    return G._norm(0.35 * _u(whine) + 0.7 * _u(prop) + 0.6 * _u(chuff) + 0.35 * _u(rumble))


def power_loop(rng):
    sec = 3.0
    t = G._t(sec)
    prop = np.tanh(1.6 * _prop(t, sec, PROP_RPM, 40, 0.8, rng))  # harsher at high torque
    roar = G._band(G._pink(len(t), rng), 80, 1500)
    whine = _whine(t, sec, 1.0, rng)
    return G._norm(_u(prop) + 0.65 * _u(roar) + 0.18 * _u(whine))


def prop_loop(rng):
    sec = 3.0
    t = G._t(sec)
    return G._norm(_prop(t, sec, PROP_RPM, 32, 0.9, rng))


def beta_loop(rng):
    sec = 3.0
    t = G._t(sec)
    bpf = G._whole(PROP_RPM / 60.0, sec) * BLADES
    slap = 0.5 + 0.5 * np.cos(2 * np.pi * bpf * t) ** 8  # sharp slaps once per blade
    roar = G._band(G._pink(len(t), rng), 100, 4000) * slap
    low = G._band(rng.standard_normal(len(t)), 40, 250)
    buzz = _prop(t, sec, PROP_RPM, 24, 0.8, rng, wobble=0.15)
    return G._norm(_u(roar) + 0.45 * _u(low) + 0.4 * _u(buzz))


def starter_loop(rng):
    sec = 2.0
    t = G._t(sec)
    mesh = G._whole(780.0, sec)
    motor = np.sin(2 * np.pi * mesh * t) + 0.5 * np.sin(2 * np.pi * 2 * mesh * t) + 0.25 * np.sin(2 * np.pi * 3 * mesh * t)
    motor *= 1 + 0.1 * np.sin(2 * np.pi * G._whole(13.0, sec) * t)
    brushes = G._band(rng.standard_normal(len(t)), 3000, 8000)
    comp = _whine(t, sec, 0.15, rng)  # the gas generator turning at ~15 %
    return G._norm(_u(motor) + 0.3 * _u(brushes) + 0.4 * _u(comp))


def lightoff(rng):
    sec = 2.5
    t = G._t(sec)
    whump = G._band(rng.standard_normal(len(t)), 35, 220) * np.minimum(1, t / 0.03) * np.exp(-t / 0.55)
    rush_env = np.minimum(1, t / 1.2) * np.exp(-np.maximum(t - 1.2, 0) / 0.6)
    rush = G._band(G._pink(len(t), rng), 300, 4000) * rush_env
    crackle = G._band(rng.standard_normal(len(t)), 1500, 6000) * (rng.random(len(t)) > 0.997) * np.exp(-t / 0.8)
    return G._fades(G._norm(_u(whump) + 0.55 * _u(rush) + 0.3 * _u(crackle)), 0.002, 0.3)


def shutdown(rng):
    sec = 6.0
    t = G._t(sec)
    roar = G._band(G._pink(len(t), rng), 80, 2000) * np.exp(-t / 0.9)
    f = 1600.0 * np.exp(-t / 2.6) + 250.0  # the whine gliding down as Ng decays
    glide = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 2.2)
    sigh = G._band(rng.standard_normal(len(t)), 400, 3000) * np.minimum(1, t / 0.05) * np.exp(-t / 0.35)
    return G._fades(G._norm(_u(roar) + 0.5 * _u(glide) + 0.4 * _u(sigh)), 0.005, 0.5)


def windmill_loop(rng):
    sec = 3.0
    t = G._t(sec)
    bpf = G._whole(PROP_RPM / 60.0, sec) * BLADES
    swish = G._band(G._pink(len(t), rng), 200, 2500) * (0.4 + 0.6 * (0.5 + 0.5 * np.cos(2 * np.pi * bpf * t)) ** 4)
    thrum = _prop(t, sec, PROP_RPM, 6, 1.4, rng)
    return G._norm(_u(swish) + 0.3 * _u(thrum))


def feather(rng):
    sec = 1.8
    t = G._t(sec)
    clunk = np.sin(2 * np.pi * 62 * t) * np.exp(-t / 0.12) * np.minimum(1, t / 0.002)
    knock = G._band(rng.standard_normal(len(t)), 500, 3000) * np.exp(-t / 0.03)
    noise = G._pink(len(t), rng)
    whoosh = np.zeros_like(t)
    for i, lo in enumerate((1200, 800, 500, 300)):  # the swish falling as the blades turn edge-on
        seg = (t >= i * 0.35) & (t < (i + 1) * 0.35 + 0.2)
        whoosh += G._band(noise, lo, lo * 3) * seg * np.exp(-np.maximum(t - i * 0.35, 0) / 0.5)
    return G._fades(G._norm(_u(clunk) + 0.5 * _u(knock) + 0.5 * _u(whoosh)), 0.001, 0.25)


def stall_horn(rng):
    sec = 1.0
    t = G._t(sec)
    f = G._whole(470.0, sec)
    saw = sum(np.sin(2 * np.pi * n * f * t) / n for n in range(1, 9))
    rough = 1 + 0.2 * np.sin(2 * np.pi * G._whole(30.0, sec) * t)
    return G._norm(G._band(saw * rough, 300, 4000))


def flap_motor(rng):
    sec = 2.0
    t = G._t(sec)
    f = G._whole(940.0, sec)
    whine = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * 2 * f * t)
    gear = np.sin(2 * np.pi * G._whole(310.0, sec) * t) * (1 + 0.3 * np.sin(2 * np.pi * G._whole(9.0, sec) * t))
    brush = G._band(rng.standard_normal(len(t)), 2500, 7000)
    return G._norm(0.6 * _u(whine) + 0.5 * _u(gear) + 0.3 * _u(brush))


def caution():
    t = G._t(1.2)
    return G._fades(G._norm(G._bell(880.0, t, 0.3)), 0.001, 0.05)


def warning():
    t = G._t(2.4)
    out = np.zeros_like(t)
    for k in range(3):
        for j, f in enumerate((1000.0, 800.0)):
            s0 = k * 0.8 + j * 0.3
            u = t - s0
            on = (u >= 0) & (u < 0.28)
            tone = np.sin(2 * np.pi * f * u[on]) + 0.3 * np.sin(2 * np.pi * 2 * f * u[on])
            out[on] += tone * np.minimum(1, u[on] / 0.01) * np.minimum(1, (0.28 - u[on]) / 0.02)
    return G._fades(G._norm(out), 0.001, 0.05)


def avionics_fan(rng):
    sec = 4.0
    t = G._t(sec)
    air = G._band(G._pink(len(t), rng), 400, 6000)
    bpf = G._whole(490.0, sec)
    hum = np.sin(2 * np.pi * bpf * t) + 0.35 * np.sin(2 * np.pi * 2 * bpf * t)
    return G._norm(_u(air) + 0.15 * _u(hum))


FILES = [
    ("pt6_whine_loop.wav", whine_loop, True),
    ("pt6_idle_loop.wav", idle_loop, True),
    ("pt6_power_loop.wav", power_loop, True),
    ("prop_loop.wav", prop_loop, True),
    ("pt6_beta_loop.wav", beta_loop, True),
    ("pt6_starter_loop.wav", starter_loop, True),
    ("pt6_lightoff.wav", lightoff, False),
    ("pt6_shutdown.wav", shutdown, False),
    ("prop_windmill_loop.wav", windmill_loop, True),
    ("prop_feather.wav", feather, False),
    ("stall_horn_loop.wav", stall_horn, True),
    ("flap_motor_loop.wav", flap_motor, True),
    ("g1000_caution.wav", lambda r: caution(), False),
    ("g1000_warning.wav", lambda r: warning(), False),
    ("avionics_fan_loop.wav", avionics_fan, True),
]


def _peaks(x, n=3, lo=20.0):
    """The n strongest spectral peaks above lo Hz (Hz), one per 5 % band so harmonics of one tone are not repeated."""
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    fr = np.fft.rfftfreq(len(x), 1 / RATE)
    spec[fr < lo] = 0
    out = []
    for i in np.argsort(spec)[::-1]:
        if all(abs(fr[i] - f) > 0.05 * f for f in out):
            out.append(float(fr[i]))
        if len(out) == n:
            break
    return out


def _check(name, x, loop):
    peak = 20 * np.log10(np.abs(x).max())
    rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)))
    # loop seam: the jump across the join relative to the 99th-percentile sample-to-sample step inside the loop
    # (below 1 = the join is no bigger than an ordinary step: no click)
    seam = abs(float(x[-1] - x[0])) / max(float(np.percentile(np.abs(np.diff(x)), 99)), 1e-9) if loop else float("nan")
    pk = ", ".join("%.0f" % f for f in _peaks(x))
    print("%-24s %5.2f s  peak %5.1f dBFS  rms %5.1f dBFS  seam %5.2f  peaks Hz: %s" % (name, len(x) / RATE, peak, rms, seam, pk))


def main():
    check = "--check" in sys.argv
    for i, (name, fn, loop) in enumerate(FILES):
        x = fn(np.random.default_rng(32000 + i))
        _check(name, x, loop)
        if not check:
            os.makedirs(OUT, exist_ok=True)
            G._write(os.path.join(OUT, name), x)


if __name__ == "__main__":
    main()
