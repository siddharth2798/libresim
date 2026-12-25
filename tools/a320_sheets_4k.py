"""The A320's engine and landing gear paint at 4096 px: tools/.venv/bin/python -I tools/a320_sheets_4k.py [--out <dir>]

The 2048 px sheets in models/ are the largest there are (FlightGear's A320-family), so the big ones are drawn again from them:
rivets (dark or light) are lifted off and stamped back as round dots, the rest is enlarged along its edges (a320_paint/smooth.py), and the
lettering of the engine placards is set again in type (Fira Sans, OFL, game/ui/fonts). Lamps and knurled parts, whose dots an
edge filter would run together, are enlarged plainly. Writes models/hd/: exterior_engine.png, exterior_gear.png and
exterior_engine_panels.png (the relief of the engine sheet). Used by "Aircraft textures" High and 8K (common/paint_hd.gd).
Afterwards: tools/25_a320_livery_masks.py, then the Godot import. Half a minute; Pillow, numpy, scipy."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE / "a320_paint")]
import a320_panel_normal as relief  # noqa: E402
import smooth  # noqa: E402

MODELS = HERE.parent / "game/aircraft/a320/models"
FONT = str(HERE.parent / "game/ui/fonts/FiraSans-Medium.ttf")
K = 2
SS = 4  # the lettering is drawn this much larger and reduced
# lettering on the engine sheet: box searched for the old letters (x0, y0, x1, y1), text, mirrored
WORDS = [((640, 530, 830, 580), "NO STEP", False), ((640, 675, 830, 725), "NO GRAB", False),
         ((1760, 1800, 1950, 1860), "NO STEP", True), ((1775, 1950, 1945, 1998), "NO GRAB", True)]
LIP = [(116, 0, 182, 735), (116, 1312, 182, 2048)]  # engine sheet: the polished ring, seams across a strong shine
PLAIN = [(780, 80, 1030, 505), (0, 640, 130, 800), (560, 1070, 780, 1290)]  # gear sheet: lamps, knurled sleeves, treads


def luma(a):
    return a @ np.array([.2126, .7152, .0722], np.float32)


def lift_dots(a, skip):
    """(sheet without its rivets, [(x, y, strength)]): small dark marks that stand alone on a light ground."""
    lum = luma(a)
    ground = nd.median_filter(lum, 9)
    drop = np.where(ground > 110, ground - lum, 0)
    busy = nd.maximum_filter(lum, 9) - nd.percentile_filter(lum, 30, 9) > 14  # beside an edge or a line end: no rivet
    lab, n = nd.label(drop > 5, np.ones((3, 3)))
    dots, hole = [], np.zeros(lum.shape, bool)
    for i, s in enumerate(nd.find_objects(lab), 1):
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        if h > 4 or w > 4 or any(s[1].start >= x0 and s[1].stop <= x1 and s[0].start >= y0 and s[0].stop <= y1 for x0, y0, x1, y1 in skip):
            continue
        m = lab[s] == i
        if (busy[s] & m).any():
            continue
        d = drop[s] * m
        y, x = np.mgrid[s[0], s[1]] + .5
        dots.append(((x * d).sum() / d.sum(), (y * d).sum() / d.sum(), d.sum()))
        hole[s] |= m
    out = a.copy()
    wide = nd.binary_dilation(hole, np.ones((3, 3))) & (drop < 14)
    hole |= wide & (drop > 1)
    for c in range(3):
        out[..., c][hole] = nd.median_filter(a[..., c], 9)[hole]
    return out, dots


def lift_close(a, skip):
    """The rivets `lift_dots` leaves: light ones, and rows close to an edge. A small faint mark
    whose rim is one even colour (strong ones are bolt heads, which enlarge well). Strength is negative for a light rivet."""
    lum = luma(a)
    ground = nd.median_filter(lum, 5)
    out, dots = a.copy(), []
    flat = np.stack([nd.median_filter(a[..., c], 5) for c in range(3)], -1)
    for sign in (1, -1):
        diff = np.where(ground > 110, sign * (ground - lum), 0)
        lab, _ = nd.label(diff > 2.5, np.ones((3, 3)))
        for i, s in enumerate(nd.find_objects(lab), 1):
            y0, y1, x0, x1 = s[0].start, s[0].stop, s[1].start, s[1].stop
            short, long = sorted((y1 - y0, x1 - x0))
            if long > 4 or (short == 1 and long > 2):  # a piece of a line
                continue
            if min(y0, x0) < 2 or y1 + 2 > lum.shape[0] or x1 + 2 > lum.shape[1]:
                continue
            if any(x0 >= u0 and x1 <= u1 and y0 >= v0 and y1 <= v1 for u0, v0, u1, v1 in skip):
                continue
            box = (slice(y0 - 1, y1 + 1), slice(x0 - 1, x1 + 1))
            m = lab[box] == i
            rim = lum[box][~m]
            d = diff[box] * m
            if np.percentile(rim, 85) - np.percentile(rim, 15) > 5 or np.ptp(rim) > max(12, d.max()) or not 4 <= d.max() <= 45:
                continue
            y, x = np.mgrid[box] + .5
            dots.append(((x * d).sum() / d.sum(), (y * d).sum() / d.sum(), sign * d.sum()))
            out[box][m] = flat[box][m]
    return out, dots


def stamp_dots(big, dots):
    """The rivets as round dots that darken (or lighten) by as much as the old ones did."""
    for x, y, s in dots:
        r = 1.5 if abs(s) < 90 else 2.2
        X, Y = x * K, y * K
        x0, y0 = int(X - r - 1), int(Y - r - 1)
        yy, xx = np.mgrid[y0:y0 + 8, x0:x0 + 8] + .5
        cov = np.clip(r + .5 - np.hypot(xx - X, yy - Y), 0, 1)
        part = big[y0:y0 + 8, x0:x0 + 8]
        if part.shape[:2] == cov.shape:
            part -= (cov * np.clip(s * K * K / max(cov.sum(), 1), -190, 190))[..., None]
    return big


def words(a, big):
    for (x0, y0, x1, y1), text, mirrored in WORDS:
        dark = luma(a[y0:y1, x0:x1]) < 128
        ys, xs = np.flatnonzero(dark.any(1)), np.flatnonzero(dark.any(0))
        if not len(ys):
            raise SystemExit("no lettering found for " + text)
        w, h = (xs[-1] - xs[0] + 1) * K * SS, (ys[-1] - ys[0] + 1) * K * SS
        big[y0 * K:y1 * K, x0 * K:x1 * K] = np.median(a[y0:y1, x0:x1].reshape(-1, 3), 0)
        size = 40
        while ImageFont.truetype(FONT, size).getbbox(text, anchor="ls")[1] > -h:
            size += 1
        f = ImageFont.truetype(FONT, size)
        l, t, r, b = f.getbbox(text)
        im = Image.new("L", (r - l, b - t), 0)
        ImageDraw.Draw(im).text((-l, -t), text, font=f, fill=255)
        im = im.resize((w // SS, h // SS), Image.BOX if im.width >= w else Image.LANCZOS)
        cov = np.asarray(im, np.float32)[..., None] / 255
        cov = cov[:, ::-1] if mirrored else cov
        Y, X = (y0 + ys[0]) * K, (x0 + xs[0]) * K
        big[Y:Y + cov.shape[0], X:X + cov.shape[1]] *= 1 - cov
    return big


def sheet(name, skip=(), plain=()):
    a = np.asarray(Image.open(MODELS / name).convert("RGB"), np.float32)
    clean, dots = lift_dots(a, list(skip) + list(plain))
    clean, more = lift_close(clean, list(skip) + list(plain))
    dots += more
    big = stamp_dots(smooth.enlarge(clean, K), dots)
    for x0, y0, x1, y1 in plain:
        part = Image.fromarray(a[y0:y1, x0:x1].astype(np.uint8)).resize(((x1 - x0) * K, (y1 - y0) * K), Image.BICUBIC)
        big[y0 * K:y1 * K, x0 * K:x1 * K] = np.asarray(part, np.float32)
    print(name, len(dots), "rivets")
    return a, big


def save(a, path):
    Image.fromarray(np.clip(a + .5, 0, 255).astype(np.uint8), "RGB").save(path, optimize=True)
    print(path.name, path.stat().st_size // 1024, "KB")


def main():
    out = Path(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else MODELS / "hd"
    out.mkdir(exist_ok=True)
    a, big = sheet("exterior_engine.png", [w[0] for w in WORDS], LIP)
    big = words(a, big)
    save(big, out / "exterior_engine.png")
    save(relief.panels_to_normal(np.clip(big, 0, 255).astype(np.float32) / 255, K).astype(np.float32), out / "exterior_engine_panels.png")
    save(sheet("exterior_gear.png", plain=PLAIN)[1], out / "exterior_gear.png")


if __name__ == "__main__":
    main()
