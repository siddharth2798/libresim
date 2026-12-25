"""Edge-directed enlargement: every remaining line and border of the atlas is averaged along its own direction, never across
it, so stair-steps turn into straight anti-aliased edges and lines keep their width. Works in tiles on several processes."""
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy import ndimage as nd

PAD, TILE = 24, 512  # source pixels


def _tile(job):
    src, k, reach = job
    h, w = src.shape[:2]
    if np.ptp(src.reshape(-1, 3), axis=0).max() < 1:
        return np.repeat(np.repeat(src, k, 0), k, 1)
    gy, gx = np.mgrid[0:h * k, 0:w * k].astype(np.float32)
    at = [(gy + .5) / k - .5, (gx + .5) / k - .5]
    up = np.stack([nd.map_coordinates(src[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
    E = np.zeros((3, h * k, w * k), np.float32)
    for c in range(3):  # structure tensor: the direction of the edge, from a neighbourhood wider than one stair-step
        g = nd.gaussian_filter(up[..., c], .7 * k)
        dy, dx = np.gradient(g)
        E += np.stack([dx * dx, dx * dy, dy * dy])
    E = np.stack([nd.gaussian_filter(e, 2.6 * k) for e in E])
    d = np.sqrt((E[0] - E[2]) ** 2 + 4 * E[1] ** 2)
    ang = .5 * np.arctan2(2 * E[1], E[0] - E[2]) + np.pi / 2
    coh = np.clip((d / (E[0] + E[2] + 1e-3)) * 1.5 - .5, 0, 1)
    tx, ty = np.cos(ang), np.sin(ang)
    out, tot = up.copy(), np.ones(gx.shape, np.float32)
    for sg in (-1, 1):
        px, py, ux, uy = gx.copy(), gy.copy(), tx * sg, ty * sg
        for i in range(1, reach * k + 1):
            px += ux
            py += uy
            ix, iy = np.clip(px + .5, 0, w * k - 1).astype(np.int32), np.clip(py + .5, 0, h * k - 1).astype(np.int32)
            vx, vy = tx[iy, ix], ty[iy, ix]
            f = np.where(vx * ux + vy * uy < 0, -1, 1)
            ux, uy = vx * f, vy * f
            wt = coh * np.exp(-.5 * (i / (.45 * reach * k)) ** 2)
            for c in range(3):
                out[..., c] += wt * nd.map_coordinates(up[..., c], [py, px], order=1, mode="nearest")
            tot += wt
    out /= tot[..., None]
    for c in range(3):  # crisp again across the edge, without overshoot
        o = out[..., c]
        lo, hi = nd.minimum_filter(o, 2 * k + 1), nd.maximum_filter(o, 2 * k + 1)
        out[..., c] = np.clip(o + 1.6 * (o - nd.gaussian_filter(o, .8 * k)), lo, hi)
    return out


def enlarge(rgb, k, reach=7, workers=8):
    """rgb float32 (h, w, 3) -> (k h, k w, 3)."""
    h, w = rgb.shape[:2]
    p = np.pad(rgb, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")
    at = [(y, x) for y in range(0, h, TILE) for x in range(0, w, TILE)]
    out = np.empty((h * k, w * k, 3), np.float32)
    with ProcessPoolExecutor(workers) as ex:
        jobs = [(p[y:y + min(TILE, h - y) + 2 * PAD, x:x + min(TILE, w - x) + 2 * PAD], k, reach) for y, x in at]
        for (y, x), t in zip(at, ex.map(_tile, jobs)):
            t = t[PAD * k:-PAD * k, PAD * k:-PAD * k]
            out[y * k:y * k + t.shape[0], x * k:x * k + t.shape[1]] = t
    return out
