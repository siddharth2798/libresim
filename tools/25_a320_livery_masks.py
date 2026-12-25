"""Derive the A320 livery masks from the shipped white fuselage and engine atlases.

The atlases (tools/35_a320_textures.py, GPL-2.0-only, third_party/a320-family/SOURCE.md) are not
changed. Triangles of the fuselage material (found by name, "a320_fuselage") are sorted by where
they sit on the aircraft (model frame of exterior.glb: X along the fuselage, nose at -X; Y up;
Z lateral):
  tube  the fuselage and belly fairing, |Z| <= TUBE_HALF, under the fin, and the belly gear doors
  fin   the "Rudder" mesh plus body triangles above the crown aft of FIN_X
  other wings, slats, flaps, ailerons, spoilers, tailplane, wing gear doors: the "wings" region
The fin region is the fin blue wherever it is, the cheat line the slate pixels on the tube, the fuselage
and the wings the remaining light paint of their islands (smooth ramps, so panel lines, windows, doors
and markings keep their colour). Each island is padded GUTTER px into empty atlas space so mipmaps do not
bleed unpainted texels along the UV seams. Registration boxes stay at 0 (the number is stamped
after the paint). Writes the masks and the "luma"/"default" of each region into aircraft.json.
The same masks at 8192 px, from exterior_fuselage_8k.png, go to livery/8k/ for "Aircraft textures" 8K, and the engine mask at 4096 px,
from hd/exterior_engine.png, to livery/4k/ for High and 8K (common/paint_hd.gd).
Needs Pillow + numpy. Usage: tools/.venv/bin/python -I tools/25_a320_livery_masks.py [--preview <dir>]
"""
import json
import re
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
AC = ROOT / "game/aircraft/a320"
GLB = AC / "models/exterior.glb"
OUT = AC / "livery"
# Both sides of the registration (aircraft.json "registration" erase boxes).
REG = [(2640, 440, 220, 80), (2640, 1250, 220, 80)]
TUBE_HALF = 2.3  # m: fuselage radius is about 2.0, the belly fairing a little wider; the wing is outside
FIN_X = 11.0  # m: the fin starts aft of this
CROWN_Y = 2.05  # m: above the fuselage crown
BELLY_DOORS = ("MLGGearDoor", "NLG")  # main and nose gear doors (the wing gear doors stay wing)
GUTTER = 6  # px of padding into empty atlas space
SS = 2  # supersampling of the island raster (anti-aliased island edges)


def glb_json_bin(path):
    data = path.read_bytes()
    off = 12
    clen, _ctype = struct.unpack_from("<II", data, off)
    js = json.loads(data[off + 8:off + 8 + clen])
    off2 = off + 8 + clen
    if off2 % 4:
        off2 += 4 - off2 % 4
    blen, _btype = struct.unpack_from("<II", data, off2)
    return js, data[off2 + 8:off2 + 8 + blen]


def accessor(js, blob, i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dt = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
    item = ncomp * np.dtype(dt).itemsize
    stride = bv.get("byteStride", item)
    count = a["count"]
    if stride == item:
        return np.frombuffer(blob[start:start + count * item], dtype=dt).reshape(count, ncomp).copy()
    arr = np.empty((count, ncomp), dtype=dt)
    for k in range(count):
        arr[k] = np.frombuffer(blob[start + k * stride:start + k * stride + item], dtype=dt)
    return arr


def classify(js, blob):
    """{"tube"|"fin"|"other": [(uv, tris)]} of the fuselage material."""
    mat = next(i for i, m in enumerate(js["materials"]) if m.get("name") == "a320_fuselage")
    out = {"tube": [], "fin": [], "other": []}
    for mesh in js["meshes"]:
        name = mesh.get("name") or ""
        for prim in mesh["primitives"]:
            if prim.get("material") != mat or "TEXCOORD_0" not in prim["attributes"]:
                continue
            pos = accessor(js, blob, prim["attributes"]["POSITION"])
            uv = accessor(js, blob, prim["attributes"]["TEXCOORD_0"]).astype(np.float32)
            tri = accessor(js, blob, prim["indices"]).reshape(-1, 3).astype(np.int64)
            if name == "Rudder":
                out["fin"].append((uv, tri))
                continue
            if name.startswith(BELLY_DOORS):
                out["tube"].append((uv, tri))  # gear doors in the belly carry the fuselage paint
                continue
            if name != "body":
                out["other"].append((uv, tri))
                continue
            c = pos[tri].mean(1)
            fin = (c[:, 0] > FIN_X) & (c[:, 1] > CROWN_Y) & (np.abs(c[:, 2]) < 0.8)
            tube = (np.abs(c[:, 2]) <= TUBE_HALF) & ~fin
            out["fin"].append((uv, tri[fin]))
            out["tube"].append((uv, tri[tube]))
            out["other"].append((uv, tri[~fin & ~tube]))
    return out


def raster(parts, h, w):
    """Coverage 0..1 of the UV triangles at atlas size (rendered SS times larger, then reduced)."""
    img = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(img)
    for uv, tri in parts:
        p = uv[tri] * np.array([w * SS, h * SS], np.float32)  # glTF v: 0 at the top of the image
        for t in p:
            d.polygon([tuple(t[0]), tuple(t[1]), tuple(t[2])], fill=255)
    return np.asarray(img.resize((w, h), Image.BOX), np.float32) / 255.0


def pad(field, blocked, k=1):
    """Grow `field` GUTTER px into pixels no other island uses (max filter), keeping its own values."""
    img = Image.fromarray((field * 255).astype(np.uint8))
    grown = np.asarray(img.filter(ImageFilter.MaxFilter(2 * GUTTER * k + 1)), np.float32) / 255.0
    return np.maximum(field, grown * (blocked < 0.02))


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def luma_of(rgb, mask):
    sel = mask >= 242
    px = rgb[sel].astype(np.float64) / 255.0
    lum = 0.2126 * px[:, 0] + 0.7152 * px[:, 1] + 0.0722 * px[:, 2]
    med = np.median(rgb[sel], axis=0) / 255.0
    return round(float(lum.mean()), 3), [round(float(v), 3) for v in med]


def to8(m, k=1):
    m8 = np.round(np.clip(m, 0, 1) * 255).astype(np.uint8)
    for x, y, w, h in REG:
        m8[y * k:(y + h) * k, x * k:(x + w) * k] = 0
    return m8


def fuselage_masks(rgb, isl, k=1):
    r, g, b = (rgb[..., i].astype(np.float32) for i in range(3))
    luma = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
    chroma = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    blocked_tube = np.maximum(isl["fin"], isl["other"])
    blocked_fin = np.maximum(isl["tube"], isl["other"])
    tube = pad(isl["tube"], blocked_tube, k)
    fin_isl = pad(isl["fin"], blocked_fin, k)
    wing_isl = pad(isl["other"], np.maximum(isl["tube"], isl["fin"]), k)
    # Fin blue (24, 46, 96) wherever it is: the fin, its fillet on the crown and the tailplane tips. Taking only the fin
    # island left those strips factory blue under any other fin colour. Panel lines are darker blue, still fin.
    fin = np.maximum(np.maximum(fin_isl, tube), wing_isl) * smooth(b - r, 25.0, 45.0) * smooth(58.0 - r, 0.0, 14.0)
    fin = np.maximum(fin, fin_isl * smooth(b - r, 25.0, 45.0))
    # Slate cheat line (66, 82, 104): bluish grey, between the fin blue and the white paint.
    slate = (1.0 - smooth(np.abs(r - 66) + np.abs(g - 82) + np.abs(b - 104), 30.0, 55.0))
    cheat = tube * slate * (1.0 - fin)
    # White paint: light and colourless (panel lines, windows, door outlines, red markings stay).
    light = smooth(luma, 0.62, 0.78) * (1.0 - smooth(chroma, 18.0, 40.0))
    body = tube * light * (1.0 - cheat) * (1.0 - fin)
    # Wings, flaps, slats, spoilers, flap fairings and tailplane: what is left of the light paint.
    wings = wing_isl * light * (1.0 - fin) * (1.0 - tube)
    return {"body": body, "fin": fin, "cheat": cheat, "wings": wings}


def engine_mask(rgb):
    r, g, b = (rgb[..., i].astype(np.float32) for i in range(3))
    luma = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
    chroma = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    return smooth(luma, 0.70, 0.80) * (1.0 - smooth(chroma, 18.0, 40.0))


def save(m8, name):
    path = OUT / name
    Image.fromarray(m8, "L").save(path, optimize=True)
    print(f"{name}: {path.stat().st_size // 1024} KB, cover {100 * (m8 >= 250).mean():.2f}%")


def write_json(values):
    """Replace luma and default of each region in aircraft.json by text (nothing else is reformatted)."""
    p = AC / "aircraft.json"
    s = p.read_text()
    for key, (lum, default) in values.items():
        pat = re.compile(r'(\{"key": "%s",[^\n]*?"default": )\[[^\]]*\]([^\n]*?"luma": )[0-9.]+' % key)
        s, n = pat.subn(lambda m: m.group(1) + json.dumps(default) + m.group(2) + str(lum), s, count=1)
        if n != 1:
            raise SystemExit(f"region {key} not found in aircraft.json")
    json.loads(s)
    p.write_text(s)
    print("updated luma/default in", p.relative_to(ROOT))


def main():
    preview = Path(sys.argv[sys.argv.index("--preview") + 1]) if "--preview" in sys.argv else None
    fuse = np.array(Image.open(AC / "models/exterior_fuselage.png").convert("RGB"))
    eng = np.array(Image.open(AC / "models/exterior_engine.png").convert("RGB"))
    h, w = fuse.shape[:2]
    js, blob = glb_json_bin(GLB)
    isl = {k: raster(v, h, w) for k, v in classify(js, blob).items()}
    OUT.mkdir(exist_ok=True)
    values = {}
    masks = fuselage_masks(fuse, isl)
    for key, m in masks.items():
        m8 = to8(m)
        save(m8, f"fuselage_{key}.png")
        values[key] = luma_of(fuse, m8)
        masks[key] = m8
    big = AC / "models/exterior_fuselage_8k.png"
    if big.exists():
        (OUT / "8k").mkdir(exist_ok=True)
        k = 2
        isl = {n: raster(v, h * k, w * k) for n, v in classify(js, blob).items()}
        for key, m in fuselage_masks(np.array(Image.open(big).convert("RGB")), isl, k).items():
            save(to8(m, k), f"8k/fuselage_{key}.png")
    e8 = np.round(np.clip(engine_mask(eng), 0, 1) * 255).astype(np.uint8)  # no registration on this atlas
    save(e8, "engine_engines.png")
    values["engines"] = luma_of(eng, e8)
    big = AC / "models/hd/exterior_engine.png"
    if big.exists():
        (OUT / "4k").mkdir(exist_ok=True)
        save(np.round(np.clip(engine_mask(np.array(Image.open(big).convert("RGB"))), 0, 1) * 255).astype(np.uint8), "4k/engine_engines.png")
    print(json.dumps(values))
    write_json(values)
    if preview:
        preview.mkdir(parents=True, exist_ok=True)
        col = {"body": (255, 0, 0), "fin": (0, 255, 0), "cheat": (255, 0, 255), "wings": (0, 200, 255)}
        ov = fuse.astype(np.float32) * 0.35
        for key, m8 in masks.items():
            m = m8[..., None] / 255.0
            ov = ov * (1 - m) + np.array(col[key], np.float32) * m * 0.9
        Image.fromarray(np.clip(ov, 0, 255).astype(np.uint8)).resize((2048, 2048)).save(preview / "mask_fuselage.png")
        ov = eng.astype(np.float32) * 0.35
        m = e8[..., None] / 255.0
        ov = ov * (1 - m) + np.array((255, 0, 0), np.float32) * m * 0.9
        Image.fromarray(np.clip(ov, 0, 255).astype(np.uint8)).save(preview / "mask_engine.png")


if __name__ == "__main__":
    main()
