"""Procedural tiling surface-detail maps for the c208 cockpit (original, generated here; no photos or borrowed art).

Each map is one seamless RGBA tile: R, G = the detail normal's x and y (0.5 = flat), B = albedo variation (0.5 =
none), A = roughness variation (0.5 = none). The game samples it triplanar in each part's own space
(aircraft/common/cockpit_surface.gdshaderinc, CKPT_DETAIL; aircraft.json cockpit.surface_detail says which material
uses which map, how many tiles a metre and how strongly). Everything is built from periodic noise (white noise filtered
in the Fourier domain, so the tile wraps) and periodic Worley cells, seeded, so a rebuild gives the same pixels.

    leather  pebbled grain (cells) with fine pores: seats, armrests, glareshield pad, kick panels
    paint    crinkle / stipple finish: instrument panel, pedestal, bezels, overhead console
    fabric   fine woven headliner and wall cloth
    carpet   looped pile
    metal    satin, brushed one way
    plastic  bead-blasted texture: knobs, keys, yokes, handles
write(models_dir) saves detail_<name>.png (512 px; carpet and fabric 256 px).
"""
import bpy
import numpy as np

SIZES = {"leather": 512, "paint": 512, "fabric": 256, "carpet": 256, "metal": 512, "plastic": 256}


def _band(rng, n, lo, hi):
    """Periodic noise with spatial frequencies between lo and hi cycles per tile, scaled to 0..1."""
    f = np.fft.fftfreq(n) * n
    r = np.hypot(*np.meshgrid(f, f, indexing="ij"))
    spec = np.fft.fft2(rng.standard_normal((n, n))) * ((r >= lo) & (r <= hi))
    x = np.real(np.fft.ifft2(spec))
    return (x - x.min()) / max(float(x.max() - x.min()), 1e-9)


def _cells(rng, n, count):
    """Periodic Worley F1 (distance to the nearest of `count` random points, wrapping), 0 at the cell centres."""
    pts = rng.random((count, 2)) * n
    yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    best = np.full((n, n), np.inf)
    for px, py in pts:
        dx = np.abs(xx - px)
        dy = np.abs(yy - py)
        dx, dy = np.minimum(dx, n - dx), np.minimum(dy, n - dy)
        best = np.minimum(best, dx * dx + dy * dy)
    d = np.sqrt(best)
    return d / float(d.max())


def _blur_x(x, r):
    out = np.zeros_like(x)
    for k in range(-r, r + 1):
        out += np.roll(x, k, axis=1)
    return out / (2 * r + 1)


def heights(name, n, rng):
    """(height 0..1, albedo variation 0..1, roughness variation 0..1) for map `name`."""
    if name == "leather":
        c = _cells(rng, n, 900)
        pebble = 1.0 - np.clip(c * 2.2, 0, 1) ** 0.6                         # round pebbles, creases between
        pores = _band(rng, n, 120, 250)
        h = 0.8 * pebble + 0.2 * pores
        return h, 0.5 + 0.35 * (pebble - 0.5), 0.5 - 0.4 * (pebble - 0.5)      # creases darker, pebble tops shinier
    if name == "paint":
        crinkle = np.abs(_band(rng, n, 30, 90) - 0.5) * 2.0
        stip = _band(rng, n, 100, 250)
        h = 0.6 * (1.0 - crinkle) + 0.4 * stip
        return h, 0.5 + 0.2 * (stip - 0.5), 0.5 + 0.3 * (crinkle - 0.5)
    if name == "fabric":
        yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
        k = 2 * np.pi * 48 / n
        weave = 0.5 + 0.25 * np.sin(xx * k) * np.sign(np.sin(yy * k / 2)) + 0.25 * np.sin(yy * k) * np.sign(np.sin(xx * k / 2))
        fuzz = _band(rng, n, 8, 60)
        return 0.6 * weave + 0.4 * fuzz, 0.5 + 0.3 * (fuzz - 0.5), 0.5 + 0.2 * (fuzz - 0.5)
    if name == "carpet":
        loops = 1.0 - _cells(rng, n, 700) ** 0.7
        mott = _band(rng, n, 3, 20)
        return loops, 0.5 + 0.3 * (loops - 0.5) + 0.25 * (mott - 0.5), 0.5 - 0.2 * (loops - 0.5)
    if name == "metal":
        brush = _blur_x(_band(rng, n, 60, 250), 12)
        brush = (brush - brush.min()) / max(float(brush.max() - brush.min()), 1e-9)
        return brush, 0.5 + 0.15 * (brush - 0.5), 0.5 + 0.5 * (brush - 0.5)
    stip = _band(rng, n, 40, 128)                                              # plastic
    return stip, 0.5 + 0.1 * (stip - 0.5), 0.5 + 0.3 * (stip - 0.5)


def tile(name, seed):
    n = SIZES[name]
    rng = np.random.default_rng(seed)
    h, alb, rough = heights(name, n, rng)
    k = {"leather": 6.0, "paint": 3.0, "fabric": 2.5, "carpet": 5.0, "metal": 1.5, "plastic": 2.5}[name]
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * k             # wraps: the tile stays seamless
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * k
    nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0)
    rgba = np.stack([0.5 - 0.5 * gx * nz, 0.5 - 0.5 * gy * nz, np.clip(alb, 0, 1), np.clip(rough, 0, 1)], -1)
    return rgba.astype(np.float32)


def write(models_dir):
    out = {}
    for i, name in enumerate(SIZES):
        px = tile(name, 208 + i)
        n = px.shape[0]
        img = bpy.data.images.new("detail_" + name, n, n, alpha=True)
        img.colorspace_settings.name = "Non-Color"
        img.alpha_mode = "STRAIGHT"
        img.pixels.foreach_set(px[::-1].ravel())                               # Blender rows run bottom-up
        path = str(models_dir / ("detail_%s.png" % name))
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)
        out[name] = path
        print("DETAIL", name, n, "px")
    return out
