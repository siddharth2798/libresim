"""The engine spinner's spiral, drawn from its formula: tools/.venv/bin/python -I tools/a320_spinner.py

The old picture was 96 px with stair-stepped edges. Same design (two arms, angle = 137.5 deg - 231 deg x r/R, each arm 0.86 rad
wide), 512 px, edges averaged over 6 x 6 samples. Writes models/exterior_a320_spinner_tex.png and puts it into exterior.glb."""
import importlib.util
import io
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
MODELS = HERE.parent / "game/aircraft/a320/models"
SIZE, SS = 512, 6
WHITE, DARK, RIM = np.array([237, 237, 232.]), np.array([58, 60, 63.]), np.array([41, 43, 46.])


def picture():
    n = SIZE * SS
    y, x = (np.mgrid[0:n, 0:n] + .5) / n * 2 - 1
    r, t = np.hypot(x, y), np.arctan2(y, x)
    off = (t - np.radians(137.5 - 231.4 * r) + np.pi / 2) % np.pi - np.pi / 2  # two arms: the pattern repeats every half turn
    arm = (np.abs(off) < .43 * np.clip(r / .12, .6, 1)) & (r < 1)
    base = DARK + (np.array([48, 51, 54.]) - DARK) * r.clip(0, 1)[..., None]
    a = np.where(arm[..., None], WHITE, np.where(r[..., None] < 1, base, RIM))
    return a.reshape(SIZE, SS, SIZE, SS, 3).mean((1, 3))


def main():
    buf = io.BytesIO()
    Image.fromarray((picture() + .5).astype(np.uint8), "RGB").save(buf, "PNG", optimize=True)
    (MODELS / "exterior_a320_spinner_tex.png").write_bytes(buf.getvalue())
    sp = importlib.util.spec_from_file_location("fix", HERE / "41_a320_atlas_fix.py")
    fix = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(fix)
    fix.swap_image(MODELS / "exterior.glb", "a320_spinner_tex", buf.getvalue())
    print("spinner", SIZE, "px,", len(buf.getvalue()) // 1024, "KB")


if __name__ == "__main__":
    main()
