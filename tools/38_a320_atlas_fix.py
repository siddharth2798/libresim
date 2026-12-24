"""Repair the shipped A320 fuselage atlas in place: black template patches by the right wing root, and two
fin-blue spills (on the rear crown and on one tailplane tip).

tools/35_a320_textures.py whitened the belly fairing only down to row 1130, so two patches of the
right side stayed black, and its fin box reached two neighbours of the fin (both are corrected there for
the next full rebuild). This makes the same repair in the files of the repo: the atlas PNG and the copy
embedded in exterior.glb. Running it twice changes nothing. Afterwards: tools/25_a320_livery_masks.py, then the Godot import.
Needs Pillow + numpy. Usage: tools/.venv/bin/python -I tools/38_a320_atlas_fix.py
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

MODELS = Path(__file__).resolve().parents[1] / "game/aircraft/a320/models"
BOX = (1100, 1125, 2420, 1290)  # x0, y0, x1, y1
WHITE, STRIPE, STRIPE_ROWS = 232, (66, 82, 104), (1222, 1240)  # as in 35_a320_textures.py

SPILLS = [(3090, 1735, 3400, 1757), (3876, 2560, 3995, 2645)]  # x0, y0, x1, y1
SPILL_WHITE = 236.0


def repair(img):
    a = np.array(img.convert("RGBA"))
    x0, y0, x1, y1 = BOX
    part = a[y0:y1, x0:x1]
    black = part[..., :3].max(axis=2) < 25
    part[black, :3] = WHITE
    rows = np.arange(y0, y1)[:, None]
    part[black & (rows >= STRIPE_ROWS[0]) & (rows < STRIPE_ROWS[1]), :3] = STRIPE
    n = int(black.sum())
    for x0, y0, x1, y1 in SPILLS:
        part = a[y0:y1, x0:x1]
        rgb = part[..., :3].astype(np.float32)
        blue = rgb[..., 2] - rgb[..., 0] > 30
        if not blue.any():
            continue
        luma = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        shade = np.clip(luma / np.median(luma[blue]), 0.0, 1.0)  # panel lines stay
        part[blue, :3] = (SPILL_WHITE * shade[blue])[:, None]
        n += int(blue.sum())
    return Image.fromarray(a, "RGBA"), n


def swap_image(glb, name, png):
    """Replace one embedded image; every later buffer view moves by the difference (4-byte aligned)."""
    data = glb.read_bytes()
    jlen = struct.unpack_from("<I", data, 12)[0]
    js = json.loads(data[20:20 + jlen])
    blen = struct.unpack_from("<I", data, 20 + jlen)[0]
    blob = data[28 + jlen:28 + jlen + blen]
    view = js["bufferViews"][next(i for i in js["images"] if i.get("name") == name)["bufferView"]]
    start, old = view.get("byteOffset", 0), view["byteLength"]
    end = start + old + (-old) % 4
    new = png + b"\0" * ((-len(png)) % 4)
    for v in js["bufferViews"]:
        if v.get("byteOffset", 0) >= end:
            v["byteOffset"] += len(new) - (end - start)
    view["byteLength"] = len(png)
    blob = blob[:start] + new + blob[end:]
    js["buffers"][0]["byteLength"] = len(blob)
    head = json.dumps(js, separators=(",", ":"), ensure_ascii=False).encode()
    head += b" " * ((-len(head)) % 4)
    blob += b"\0" * ((-len(blob)) % 4)
    out = struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(blob))
    out += struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(blob), b"BIN\0") + blob
    glb.write_bytes(out)


def main():
    atlas = MODELS / "exterior_fuselage.png"
    img, n = repair(Image.open(atlas))
    if n == 0:
        print("nothing to repair")
        return
    buf = io.BytesIO()
    img.save(buf, "PNG", optimize=True)
    atlas.write_bytes(buf.getvalue())
    swap_image(MODELS / "exterior.glb", "fuselage", buf.getvalue())
    print(f"repaired {n} pixels in {atlas.name} and exterior.glb")


if __name__ == "__main__":
    main()
