"""Draw the ready-made liveries of the paint page (game/aircraft/common/livery_ready.gd).

Every design is drawn once per aircraft as its side view (nose left, the rectangle of "livery.view" in
aircraft.json), from the curves below and nothing else: no source pictures, no airline name, logo, tail mark
or lettering. They borrow only broad colour combinations common to many fleets (docs/LICENSING.md).
Output: game/aircraft/<id>/livery/ready/<key>.png and game/aircraft/common/livery_ready.json.
The gallery thumbnails are renders of the turntable: tests/debug_livery_thumbs.tscn (after the Godot import).
Needs Pillow + numpy. Usage: tools/.venv/bin/python -I tools/42_ready_liveries.py [key ...]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "game/aircraft"
WIDTH, SS = 2048, 3  # px of a picture, supersampling
# belly and crown of the cabin, fin leading and trailing edge [(x, y) at the root, at the tip], metres
SHAPE = {
    "c172": {"cabin": (-0.85, 0.52), "le": ((4.5, 0.14), (5.45, 1.05)), "te": ((5.68, 0.0), (6.09, 1.0))},
    "c208": {"cabin": (0.69, 2.68), "le": ((11.42, 2.98), (12.26, 4.66)), "te": ((12.88, 2.46), (12.92, 4.7))},
    "a320": {"cabin": (-2.5, 1.97), "le": ((11.8, 2.6), (16.0, 7.8)), "te": ((16.5, 1.65), (17.9, 7.8))},
}


class Side:
    """Coordinates of every (supersampled) pixel of one aircraft's side view."""

    def __init__(self, aid):
        view = json.loads((ROOT / aid / "aircraft.json").read_text())["livery"]["view"]
        sh = SHAPE[aid]
        (x0, x1), (y0, y1) = view["x"], view["y"]
        self.size = (WIDTH, round(WIDTH * (y1 - y0) / (x1 - x0)))
        w, h = self.size[0] * SS, self.size[1] * SS
        x = x0 + (np.arange(w, dtype=np.float32) + 0.5) / w * (x1 - x0)
        y = y1 - (np.arange(h, dtype=np.float32) + 0.5) / h * (y1 - y0)
        self.x, self.y = np.meshgrid(x, y)
        self.s = (self.x - x0) / (x1 - x0)  # 0 nose .. 1 tail
        lo, hi = sh["cabin"]
        self.t = (self.y - lo) / (hi - lo)  # 0 belly .. 1 crown (more on the fin)
        (ax, ay), (bx, by) = view["root"]
        root = ay + (self.x - ax) * (by - ay) / (bx - ax)
        self.fin = (self.x > ax) & (self.y > root)
        self.f = np.clip((self.y - root) / (y1 - root), 0, 1)  # 0 fin root .. 1 tip
        le = self.edge(sh["le"])
        chord = self.edge(sh["te"]) - le
        self.q = (self.x - le) / chord  # 0 leading edge .. 1 trailing edge, straight on through the fuselage
        self.k = (self.x - le) / (x1 - x0)  # the same sweep as a share of the length (negative ahead of the fin)

    def edge(self, line):
        (x0, y0), (x1, y1) = line
        return x0 + (self.y - y0) * (x1 - x0) / (y1 - y0)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def base(d, colour):
    return np.broadcast_to(rgb(colour), d.s.shape + (3,)).copy()


def put(im, mask, colour):
    im[mask] = rgb(colour)


def fade(im, mask, a, b, u):
    u = np.clip(u, 0, 1)[mask][:, None]
    im[mask] = rgb(a) * (1 - u) + rgb(b) * u


def rise(s, start, power=2.0):
    """0 up to `start`, then a curve that reaches 1 at the tail."""
    return np.clip((s - start) / (1 - start), 0, 1) ** power


def monsoon(d):
    im = base(d, "#f4f5f7")
    line = 0.30 + 1.25 * rise(d.s, 0.52, 2.2) + 0.10 * np.clip(0.16 - d.s, 0, 1) / 0.16
    put(im, d.t < line + 0.075, "#58a6e0")
    put(im, d.t < line, "#1f2f86")
    put(im, d.fin, "#1f2f86")
    for a in (0.30, 0.52):
        put(im, d.fin & (np.abs(d.f - a - 0.16 * (d.q - 0.5)) < 0.045), "#58a6e0")
    return im, dict(paint="#f4f5f7", belly="#1f2f86", tip="#1f2f86", engine="#1f2f86", wing="#e6e8ea")


def vermilion(d):
    im = base(d, "#f8f4ea")
    line = 0.13 + 0.30 * rise(d.s, 0.55, 2.0)
    put(im, d.t < line + 0.055, "#d9a33b")
    put(im, d.t < line, "#c3161c")
    for off, c in ((-0.045, "#d9a33b"), (-0.032, "#c3161c")):
        put(im, d.k > off + 0.05 * (1 - np.clip(d.t, 0, 1)) ** 2, c)
    put(im, d.fin & (d.k > -0.012) & (d.q < 0.16), "#d9a33b")
    put(im, d.fin & (d.q > 0.16), "#c3161c")
    put(im, d.fin & (np.abs(d.q - 0.42) < 0.035), "#7a1040")
    return im, dict(paint="#f8f4ea", belly="#c3161c", tip="#c3161c", engine="#c3161c", wing="#e8e6e0")


def sunset(d):
    im = base(d, "#fbfaf8")
    for off, c in ((-0.17, "#ffb25e"), (-0.125, "#ff7a1a"), (-0.075, "#e4506a"), (-0.03, "#5a2a82")):
        put(im, d.k + 0.05 * (np.clip(d.t, 0, 1) - 0.5) > off, c)
    f = d.fin
    put(im, f, "#5a2a82")
    put(im, f & (d.q + 0.35 * d.f < 0.62), "#e4506a")
    put(im, f & (d.q + 0.35 * d.f < 0.38), "#ff7a1a")
    return im, dict(paint="#fbfaf8", belly="#5a2a82", tip="#ff7a1a", engine="#ff7a1a", wing="#ebebea")


def scarlet(d):
    im = base(d, "#d5121e")
    line = 0.24 - 0.05 * np.cos(d.s * 2.6)
    put(im, d.t < line, "#f6f5f3")
    put(im, np.abs(d.t - line - 0.045) < 0.016, "#f6f5f3")
    put(im, d.fin & (d.q + 0.9 * d.f > 0.86) & (d.q + 0.9 * d.f < 1.06), "#f6f5f3")
    put(im, d.fin & (d.q + 0.9 * d.f > 1.14) & (d.q + 0.9 * d.f < 1.21), "#f6f5f3")
    return im, dict(paint="#d5121e", belly="#f6f5f3", tip="#f6f5f3", engine="#d5121e", wing="#eceae8")


def plum(d):
    im = base(d, "#f7f4ef")
    line = 0.42 + 0.95 * rise(d.s, 0.60, 2.4)
    put(im, np.abs(d.t - line) < 0.020, "#b98a3e")
    put(im, d.t < line - 0.065 - 0.28 * (1 - rise(d.s, 0.40, 1.0)), "#4b1f4f")
    put(im, d.fin, "#4b1f4f")
    put(im, d.fin & (np.abs(d.q - 0.22 - 0.25 * d.f) < 0.035), "#b98a3e")
    return im, dict(paint="#f7f4ef", belly="#4b1f4f", tip="#4b1f4f", engine="#4b1f4f", wing="#e9e6e1")


def ribbon(d):
    im = base(d, "#fbfaf6")
    put(im, d.t < 0.10, "#c9a45c")
    f = d.fin
    wave = 0.05 * np.sin(d.f * 5.5)
    for a, b, c in ((0.02, 0.30, "#c8202f"), (0.36, 0.62, "#c9a45c"), (0.68, 1.2, "#0f7a4a")):
        lo, hi = a + wave * (1 + a), b + wave * (1 + b)
        put(im, f & (d.q > lo) & (d.q < hi), c)
        put(im, ~f & (d.q > lo + 0.10 * (1 - d.t)) & (d.q < hi - 0.12 * (1 - d.t)) & (d.t > 0.35), c)
    return im, dict(paint="#fbfaf6", belly="#c9a45c", tip="#c8202f", engine="#fbfaf6", wing="#ebeae6")


def midnight(d):
    im = base(d, "#f5f6f7")
    put(im, d.t < 0.20, "#aeb6bf")
    edge = 0.06 * (1 - np.clip(d.t, 0, 1.0)) ** 1.5
    put(im, d.k > -0.075 + edge, "#f2b01e")
    put(im, d.k > -0.060 + edge, "#0c1c3d")
    put(im, d.fin, "#0c1c3d")
    put(im, d.fin & (d.f > 0.80) & (d.f < 0.87), "#f2b01e")
    return im, dict(paint="#f5f6f7", belly="#aeb6bf", tip="#0c1c3d", engine="#f5f6f7", wing="#dfe2e5")


def harbour(d):
    im = base(d, "#f6f7f9")
    line = 0.27 + 0.05 * np.sin(d.s * 3.2 + 0.4)
    put(im, d.t < line + 0.03, "#c4202c")
    put(im, d.t < line, "#14285c")
    f = d.fin
    put(im, f, "#14285c")
    swell = 0.30 + 0.10 * np.sin(d.q * 4.2 - 0.6)  # a swell at the foot of the fin and a light at its tip
    put(im, f & (d.f < swell + 0.05), "#8fb4d9")
    put(im, f & (d.f < swell), "#f6f7f9")
    put(im, f & (d.f < swell - 0.09), "#c4202c")
    put(im, f & (d.f > 0.90), "#c4202c")
    return im, dict(paint="#f6f7f9", belly="#14285c", tip="#14285c", engine="#14285c", wing="#e3e6ea")


def lagoon(d):
    im = base(d, "#f4f7f5")
    line = 0.16 + 0.55 * rise(d.s, 0.50, 1.8)
    put(im, d.t < line + 0.08, "#7cc7b8")
    put(im, d.t < line, "#00696b")
    f = d.fin
    put(im, f, "#00696b")
    for c0, w in ((0.36, 0.10), (0.60, 0.06), (0.76, 0.03)):
        curve = c0 + 0.45 * (d.f - 0.45) ** 2
        put(im, f & (np.abs(d.q - curve) < w * np.sin(np.pi * np.clip(d.f * 1.1, 0, 1))), "#c9ebe3")
    return im, dict(paint="#f4f7f5", belly="#00696b", tip="#00696b", engine="#00696b", wing="#e2e8e5")


def prairie(d):
    im = base(d, "#2b4fc4")
    put(im, d.t < 0.14, "#dfe3ea")
    bend = 0.05 * (1 - np.clip(d.t, 0, 1)) ** 2
    for off, c in ((-0.085, "#f7b521"), (-0.055, "#e3342b"), (-0.018, "#2b4fc4")):
        put(im, d.k > off + bend, c)
    f = d.fin
    put(im, f, "#2b4fc4")
    put(im, f & (d.q < 0.46), "#e3342b")
    put(im, f & (d.q < 0.20), "#f7b521")
    return im, dict(paint="#2b4fc4", belly="#dfe3ea", tip="#f7b521", engine="#2b4fc4", wing="#dfe3ea")


def burgundy(d):
    im = base(d, "#dcdde0")
    u = (d.k + 0.17 + 0.05 * (np.clip(d.t, 0, 1) - 0.5)) / 0.012
    for i, c in enumerate(("#b9a3ab", "#97687a", "#7b3a52")):
        put(im, (u > 2.0 * i) & (u < 2.0 * i + 1.1), c)
    put(im, u > 6.0, "#5d0f2e")
    put(im, d.fin, "#5d0f2e")
    put(im, d.fin & (d.q > 0.86), "#97687a")
    return im, dict(paint="#dcdde0", belly="#dcdde0", tip="#5d0f2e", engine="#dcdde0", wing="#d6d8db")


def dusk(d):
    im = base(d, "#faf9f6")
    belt = 0.36 + 0.42 * rise(d.s, 0.66, 1.6)
    put(im, np.abs(d.t - belt) < 0.085, "#14213f")
    put(im, np.abs(d.t - belt + 0.125) < 0.022, "#d79a2b")
    put(im, np.abs(d.t - belt - 0.125) < 0.022, "#d79a2b")
    f = d.fin
    put(im, f, "#14213f")
    put(im, f & (d.f > 0.10) & (d.f < 0.15), "#d79a2b")
    put(im, f & (d.f > 0.19) & (d.f < 0.22), "#d79a2b")
    put(im, f & (np.abs(d.q - 0.30 - 0.30 * d.f ** 2) < 0.05) & (d.f > 0.30), "#d79a2b")
    return im, dict(paint="#faf9f6", belly="#14213f", tip="#14213f", engine="#14213f", wing="#e9e8e4")


DESIGNS = [
    ("monsoon", "Monsoon", "White over deep blue, sky-blue edge", monsoon),
    ("vermilion", "Vermilion", "Ivory with a red and gold tail", vermilion),
    ("sunset", "Sunset", "White into orange, coral and violet", sunset),
    ("scarlet", "Scarlet", "All red with white sweeps", scarlet),
    ("plum", "Plum and Brass", "Warm white, plum tail, brass line", plum),
    ("ribbon", "Desert Ribbon", "White with red, sand and green ribbons", ribbon),
    ("midnight", "Midnight", "White and grey, midnight tail, amber line", midnight),
    ("harbour", "Harbour", "Navy with a red and white swell", harbour),
    ("lagoon", "Lagoon", "Teal and mint brush strokes", lagoon),
    ("prairie", "Prairie Sky", "Bright blue with red and yellow bands", prairie),
    ("burgundy", "Burgundy", "Silver grey into burgundy", burgundy),
    ("dusk", "Golden Dusk", "White with navy and gold lines", dusk),
]


def regions(aid, c):
    """The colours for the regions of the paint page (what the side view does not show, and no leftover stripes)."""
    if aid == "a320":
        return {"body": c["paint"], "fin": c["tip"], "cheat": c["paint"], "wings": c["wing"], "engines": c["engine"]}
    return {"body": c["paint"], "accent": c["tip"], "stripe": c["paint"], "struts": c["paint"]}


def main():
    only = set(sys.argv[1:])
    sides = {aid: Side(aid) for aid in SHAPE}
    out, total = [], 0
    for key, name, note, draw in DESIGNS:
        entry = {"key": key, "name": name, "note": note, "colors": {}}
        for aid, d in sides.items():
            im, colours = draw(d)
            entry["colors"][aid] = regions(aid, colours)
            if only and key not in only:
                continue
            w, h = d.size
            small = im.reshape(h, SS, w, SS, 3).mean((1, 3))
            path = ROOT / aid / "livery/ready" / f"{key}.png"
            path.parent.mkdir(parents=True, exist_ok=True)
            Image.fromarray(np.round(small).astype(np.uint8), "RGB").save(path, optimize=True)
            total += path.stat().st_size
        out.append(entry)
    (ROOT / "common/livery_ready.json").write_text(json.dumps({"designs": out}, indent="\t") + "\n")
    print(f"{len(out)} designs, {total // 1024} KB written")


if __name__ == "__main__":
    main()
