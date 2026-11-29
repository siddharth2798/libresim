#!/usr/bin/env python3
"""Roughness / metal map for the A320 fuselage atlas (exterior_fuselage.png, not modified).

Writes exterior_panels_rm.png (1024 px, R = roughness, G = metallic, B = 0), read by
aircraft/common/material_finish.gd on the a320_fuselage material (one texture, two channels).
The atlas regions are the same for every livery (the paint pipeline changes colour only), so
the map is made from the layout, with the albedo only telling windows and dark trim apart:

  fuselage band (top 43 %)        gloss paint 0.28
  wings, tail, stabilisers        satin paint 0.42
  slat strips (left 10.5 %)       painted metal leading edges 0.32, metal 0.55
  small dark marks (windows)      glass 0.06
  large dark areas (fairing gaps) matte 0.72

    tools/.venv/bin/python tools/a320_rough_metal.py
"""
import hashlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "game/aircraft/a320/models"
SRC = MODELS / "exterior_fuselage.png"
DST = MODELS / "exterior_panels_rm.png"
SIZE = 1024

FUSELAGE_V = 0.43   # image rows above this fraction are the fuselage band
SLAT_U = 0.105      # columns left of this fraction (below the band) are the slat strips
SLAT_V = 0.445
PAINT_GLOSS = 0.28
PAINT_SATIN = 0.42
SLAT_ROUGH, SLAT_METAL = 0.32, 0.55
GLASS = 0.06
MATTE = 0.72
DARK = 0.22         # luminance below this is a window or trim, not paint
LARGE_DARK = 0.30   # ... and a blur this dark means a large area, not a window


def rough_metal(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    v = (np.arange(h, dtype=np.float32)[:, None] + 0.5) / h
    u = (np.arange(w, dtype=np.float32)[None, :] + 0.5) / w
    lum = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    blur = np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6)), np.float32) / 255.0
    navy = (rgb[..., 2] - rgb[..., 0] > 0.18)  # the fin's livery colour is paint, however dark
    rough = np.where(v < FUSELAGE_V, PAINT_GLOSS, PAINT_SATIN).astype(np.float32)
    rough = np.broadcast_to(rough, lum.shape).copy()
    metal = np.zeros_like(lum)
    slat = (u < SLAT_U) & (v > SLAT_V)
    slat = np.broadcast_to(slat, lum.shape)
    rough[slat] = SLAT_ROUGH
    metal[slat] = SLAT_METAL
    dark = (lum < DARK) & ~navy
    large = dark & (blur < LARGE_DARK)
    rough[dark & ~large & (v < FUSELAGE_V)] = GLASS  # windows; thin dark lines on the wing stay paint
    metal[dark] = 0.0
    rough[large] = MATTE
    out = np.zeros((h, w, 3), np.uint8)
    out[..., 0] = np.clip(rough * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out[..., 1] = np.clip(metal * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return out


def main() -> None:
    before = hashlib.md5(SRC.read_bytes()).hexdigest()
    img = Image.open(SRC).convert("RGB").resize((SIZE, SIZE), Image.BOX)
    out = rough_metal(np.asarray(img, np.float32) / 255.0)
    Image.fromarray(out, "RGB").save(DST, optimize=True)
    if hashlib.md5(SRC.read_bytes()).hexdigest() != before:
        raise SystemExit("source atlas was modified")
    r = out[..., 0] / 255.0
    print("%s: %d px, roughness %.2f..%.2f (mean %.2f), metal on %.1f %%" % (
        DST.name, SIZE, r.min(), r.max(), r.mean(), 100.0 * (out[..., 1] > 0).mean()))


if __name__ == "__main__":
    main()
