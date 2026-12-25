#!/usr/bin/env python3
"""Look at every frame of the loader films for blur and glitches (docs/USAGE.md "Loader films"). A new set has to pass.

    tools/.venv/bin/python tools/check_loader_films.py [FOLDER] [clip ...]      default folder: game/ui/loader

Per clip, on the frames as shipped:
  size     every frame the same size, at least MIN_W wide
  soft     the clip's sharpest detail (99th percentile of the edge strength) is under MIN_EDGE: blurred throughout
  blur     one frame clearly softer than the frames round it
  jump     one frame differs from the one before far more than its neighbours do: a stutter, a flash, a camera hop
  frozen   the same picture twice
  pop      a small patch changes at once and stays changed, while the picture round it moves smoothly: something appeared
           (a building, a tree, a terrain tile)
Prints one line per clip and one per finding; exit code 1 when anything was found. Needs numpy and Pillow (tools/.venv)."""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MIN_W = 1600
MIN_EDGE = 24.0  # grey levels per pixel
BLUR = 0.80  # of the neighbours' sharpness
JUMP = 1.8  # times the neighbours' change
FROZEN = 0.05  # grey levels, mean change
BLOCK = 24  # px of the half-size picture
POP = 14.0  # grey levels: a patch's change beyond what it does in the frames before and after


def edges(g: np.ndarray) -> np.ndarray:
    return np.maximum(np.abs(np.diff(g, axis=1))[:-1, :], np.abs(np.diff(g, axis=0))[:, :-1])


def load(path: Path) -> tuple[tuple[int, int], float, np.ndarray]:
    """(size, sharpness, half-size grey picture)"""
    im = Image.open(path).convert("L")
    g = np.asarray(im, dtype=np.float32)
    small = np.asarray(im.resize((im.width // 2, im.height // 2), Image.Resampling.BOX), dtype=np.float32)
    return im.size, float(np.percentile(edges(g), 99.0)), small


def blocks(d: np.ndarray) -> np.ndarray:
    h, w = d.shape[0] // BLOCK, d.shape[1] // BLOCK
    return d[: h * BLOCK, : w * BLOCK].reshape(h, BLOCK, w, BLOCK).mean(axis=(1, 3))


def around(x: np.ndarray, i: int, reach: int = 4) -> float:
    lo, hi = max(0, i - reach), min(len(x), i + reach + 1)
    return float(np.median(np.concatenate([x[lo:i], x[i + 1:hi]])))


def check(sizes: list, sharp: np.ndarray, small: list) -> list[str]:
    out = []
    if len(set(sizes)) > 1 or sizes[0][0] < MIN_W:
        out.append(f"size: {sorted(set(sizes))}")
    if np.median(sharp) < MIN_EDGE:
        out.append(f"soft: edge strength {np.median(sharp):.1f}, want {MIN_EDGE:.0f}")
    diffs = [np.abs(b - a) for a, b in zip(small, small[1:])]
    change = np.array([d.mean() for d in diffs])
    patch = [blocks(d) for d in diffs]
    for i in range(len(sharp)):
        if sharp[i] < BLUR * around(sharp, i):
            out.append(f"blur: frame {i:03d} ({sharp[i]:.1f} against {around(sharp, i):.1f})")
    for i, c in enumerate(change):
        near = around(change, i)
        if c < FROZEN:
            out.append(f"frozen: frames {i:03d} and {i + 1:03d}")
        elif c > JUMP * near + 0.3:
            out.append(f"jump: frame {i + 1:03d} ({c:.2f} against {near:.2f})")
        elif 0 < i < len(patch) - 1:
            extra = patch[i] - np.maximum(patch[i - 1], patch[i + 1])
            y, x = np.unravel_index(int(np.argmax(extra)), extra.shape)
            if extra[y, x] > POP:
                out.append(f"pop: frame {i + 1:03d} at {x * BLOCK * 2},{y * BLOCK * 2} ({extra[y, x]:.0f} levels)")
    return out


def clip(folder: Path) -> tuple[str, str, list[str]]:
    got = [load(f) for f in sorted(folder.glob("*.jpg"))]
    if len(got) < 3:
        return folder.name, f"{len(got)} frames", ["size: too few frames"]
    sharp = np.array([g[1] for g in got])
    mb = sum(f.stat().st_size for f in folder.glob("*.jpg")) / 1e6
    line = f"{len(got)} frames {got[0][0][0]}x{got[0][0][1]}, {mb:.1f} MB, edge strength {np.median(sharp):.0f} (lowest {sharp.min():.0f})"
    return folder.name, line, check([g[0] for g in got], sharp, [g[2] for g in got])


def main(argv: list[str]) -> int:
    base = Path(argv[0]) if argv else ROOT / "game/ui/loader"
    names = argv[1:] or sorted(d.name for d in base.iterdir() if d.is_dir())
    bad = 0
    with ProcessPoolExecutor(max_workers=3) as pool:  # a clip a process, about 400 MB each
        for name, line, found in pool.map(clip, [base / n for n in names]):
            print(f"{'BAD ' if found else 'ok  '} {name}: {line}")
            for f in found:
                print(f"       {f}")
            bad += len(found)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
