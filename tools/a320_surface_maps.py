"""Roughness, metal and wear of the A320's paint: tools/.venv/bin/python -I tools/a320_surface_maps.py

From the paint sheet and the place of every pixel on the aircraft (a320_paint/skin_map.py). 2048 px, in models/ (the four gloss maps also at 4096 px in
models/hd/, for "Aircraft textures" High and 8K):
  exterior_panels_rm_plain.png, _rm_subtle.png, _rm.png, _rm_strong.png   R roughness, G metal; the four strengths of "Aircraft surface detail"
      (0, 0.5, 1 and 1.7 times the difference from plain paint; common/finish_detail.gd picks one)
  exterior_wear.png   R grime and streaks, G exhaust soot, B worn leading edges; weathering.gdshader multiplies it by the
      strength of "Aircraft wear". An estimate of where an airliner gets dirty, drawn by rule, not from a photograph.
Run after tools/a320_paint_hd.py and whenever the model changes. About a minute; numpy, scipy, Pillow."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE / "a320_paint")]
import a320_rough_metal as plain  # noqa: E402
import layout as L  # noqa: E402
import skin_map  # noqa: E402
import vec  # noqa: E402

MODELS = HERE.parent / "game/aircraft/a320/models"
SIZE = 2048
BIG = 4096
LEVELS = {"_rm_plain": 0, "_rm_subtle": .5, "_rm": 1.0, "_rm_strong": 1.7}
rng = np.random.default_rng(320)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(q, seed):
    """Smooth value noise 0..1 at points q (..., 3), one cell a unit; the same place gives the same value on every sheet."""
    q = q + 100.0
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        h = (i + o) @ np.array([73856093, 19349663, 83492791]) + seed * 7919
        h = (h ^ (h >> 13)) * 1274126177 & 0x7fffffff
        out = out + (h % 65536) / 65535 * np.prod(np.where(o, f, 1 - f), -1)
    return out


def streaks(P, side, at, length, width, seed):
    """Dirt carried aft from the points `at` (x, y, z): narrow at the source, wider and thinner behind, broken up by noise."""
    out = np.zeros(P.shape[:2], np.float32)
    for x, y, z in at:
        m = (P[..., 0] > x - .05) & (P[..., 0] < x + length) & (np.abs(P[..., 1] - y) < .6) & (np.abs(P[..., 2] - z) < .6) & (side == np.sign(y or 1))
        if not m.any():
            continue
        d = P[m] - (x, y, z)
        across = np.hypot(d[:, 1], d[:, 2])
        w = width * (.5 + d[:, 0].clip(0) / length * 1.6)
        v = np.exp(-(across / w) ** 2) * np.exp(-1.8 * d[:, 0].clip(0) / length) * smooth(d[:, 0], -.04, .02)
        out[m] = np.maximum(out[m], v * (.45 + .75 * noise(np.stack([d[:, 0] * .8, (d[:, 1] + d[:, 2]) * 60, 0 * d[:, 0]], -1), seed)))
    return out


def wear(P, N, part, names):
    side = np.sign(P[..., 1])
    is_ = lambda *s: np.isin(part, [i for i, n in enumerate(names) if n.startswith(s)])
    tube = (np.abs(P[..., 1]) < 2.3) & is_("body")
    down, fwd = smooth(-N[..., 2], .15, .9), -N[..., 0]
    along = noise(P * (.35, 9, 9), 1) * .6 + noise(P * (1.1, 24, 24), 2) * .4  # long streaks in the direction of flight
    cloud = noise(P * .9, 3) * .6 + noise(P * 2.7, 4) * .4
    belly = tube * down * smooth(P[..., 0], -13, 1) * (.25 + .75 * along) * (.5 + .7 * cloud)
    under = ~tube * down * (.10 + .30 * along * cloud)
    at = lambda x, y: P[int(y * len(P) / 4096), int(x * len(P) / 4096)]
    vents = [at(x, y + d) for x in (1577, 1669) for y, d in ((508, 0), (1264, 0))] + [at(x, y) for x in (1694, 2006) for y in (822, 1034, 845, 925)]
    doors = [at(x, y) for y in (506, 1266) for x in (520, 604)] + [at(x, y) for y in (496, 1276) for x in (3176, 3250)]
    masts = [(-3.2, 0, -2.05), (4.4, .3, -1.9), (4.4, -.3, -1.9), (12.6, .25, -.8), (14.2, -.2, -.3)]
    hinges = [(x0 + abs(y) * .30, y * s, -1.0 + .09 * abs(y)) for s in (-1, 1) for x0, y in [(1.9, v) for v in np.arange(3.2, 16.2, .82)]]
    s = np.maximum.reduce([streaks(P, side, vents, 2.4, .045, 5), .7 * streaks(P, side, doors, 1.5, .03, 6), streaks(P, side, masts, 4.5, .07, 7),
                           .55 * streaks(P, side, hinges, 1.1, .05, 8)])
    grime = np.clip(.62 * belly + under + .85 * s + .10 * cloud * along, 0, 1)
    soot = np.zeros_like(grime)
    for y in (-5.755, 5.755):  # behind and above each engine: pylon, wing underside, flaps and their fairings
        r = np.hypot(P[..., 1] - y, (P[..., 2] + 1.55) * .8)
        soot = np.maximum(soot, np.exp(-(r / 1.15) ** 2) * smooth(P[..., 0], -3.6, -1.6) * smooth(P[..., 0], 6.5, 1.5) * (.35 + .65 * along))
    apu = np.hypot(P[..., 1], P[..., 2] - 1.0)
    soot = np.maximum(soot, .8 * smooth(P[..., 0], 17.4, 18.6) * np.exp(-(apu / .7) ** 2))
    soot *= .12 + .88 * smooth(-N[..., 2], -.6, .2)  # the jets are under the wing: its top stays clean
    edge = smooth(fwd, .62, .97) * (is_("Slat", "Hstabs", "Rudder", "FlapL", "FlapR") | (is_("body") & ~(tube & (P[..., 0] > -14) & (P[..., 2] < 1.9))))
    edge *= smooth(noise(P * 38, 9) * .55 + noise(P * 11, 10) * .45, .42, .66) * .8 + .2
    return np.stack([grime, soot, edge], -1)


def lines(size):
    """Joints and door gaps as a coverage picture: sealant is duller than paint."""
    c = vec.Canvas(np.zeros((size, size, 3), np.float32), size / 4096)
    for x, y0, y1 in L.SEAMS:
        c.stroke([(x + .5, y0), (x + .5, y1)], 3, (1, 1, 1))
    for d in L.DOORS + L.EXITS:
        for q in (L.door(d) if d in L.DOORS else L.both(L.rr(d))):
            c.stroke(q, 6, (1, 1, 1), True)
    return c.a[..., 0]


def rough_metal(rgb, P, N, part, names, w):
    base = plain.rough_metal(rgb).astype(np.float32) / 255  # which pixels are paint, bare metal, glass
    flat = base.copy()
    paint = (base[..., 0] > .2) & (base[..., 0] < .6)
    x, y = P[..., 0], P[..., 1]
    ring = np.floor((x + 18.8) / (.533 * 4)) + 31 * np.floor(np.arctan2(y, P[..., 2]) / .7) * (np.abs(y) < 2.3) + 57 * np.floor(y / 1.9) * (np.abs(y) >= 2.3)
    panel = (np.sin(ring * 127.1) * 43758.5) % 1.0 - .5  # each skin panel was polished a little differently
    haze = noise(P * (1.6, 5, 5), 12) - .5
    fine = noise(P * (9, 40, 40), 13) - .5
    d = .055 * panel + .07 * haze + .035 * fine + .26 * w[..., 0] + .30 * w[..., 1] + .16 * w[..., 2] + .20 * lines(len(P))
    base[..., 0] += np.where(paint, d, .05 * haze)
    base[..., 1] = np.where(paint & (base[..., 1] < .1), .35 * w[..., 2], base[..., 1])  # chipped edges show some metal
    return base, flat


def main():
    (MODELS / "hd").mkdir(exist_ok=True)
    for size, folder in ((SIZE, ""), (BIG, "hd/")):
        make(size, folder)


def make(size, folder):
    P, N, part, names = skin_map.bake(MODELS / "exterior.glb", size)
    empty = part < 0
    N /= np.linalg.norm(N, axis=-1, keepdims=True).clip(1e-6)
    w = wear(P, N, part, names) * ~empty[..., None]
    w = nd.gaussian_filter(w, (.5 * size / SIZE, .5 * size / SIZE, 0))
    rgb = np.asarray(Image.open(MODELS / "exterior_fuselage.png").convert("RGB").resize((size, size), Image.BOX), np.float32) / 255
    full, flat = rough_metal(rgb, P, N, part, names, w)
    for name, k in LEVELS.items():
        a = np.clip(flat + (full - flat) * k, 0, 1)
        a[..., 0] = a[..., 0].clip(.05, .85)
        save(skin_map.spread(a, empty), folder + "exterior_panels" + name)
    if size == SIZE:
        save(skin_map.spread(w, empty), "exterior_wear")


def save(a, name):
    p = MODELS / (name + ".png")
    Image.fromarray((a * 255 + .5).astype(np.uint8), "RGB").save(p, optimize=True)
    print("%-24s %5d KB, mean %s" % (name, p.stat().st_size // 1024, (a.reshape(-1, 3).mean(0)).round(3)))


if __name__ == "__main__":
    main()
