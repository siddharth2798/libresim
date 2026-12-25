"""The A320 fuselage paint redrawn with smooth edges: tools/.venv/bin/python -I tools/a320_paint_hd.py [--out <dir>]

Reads the old 4096 px sheet from git (revision SOURCE, never its own output), removes the pixel-stepped lines and the stray
template dashes, enlarges the rest along its edges (a320_paint/smooth.py) and draws the lines again as exact curves
(a320_paint/layout.py). Writes, in models/:
  exterior_fuselage.png      4096 px, also put into exterior.glb
  exterior_fuselage_8k.png   8192 px, for Ultra and Max (common/paint_pipeline.gd)
  hd/exterior_panels.png     the same relief at 8192 px, drawn from the 8192 px joints, for "Aircraft textures" 8K
  exterior_panels.png        panel joints only (tools/a320_panel_normal.py): painted lines are no longer in the relief
Text, static ports and door signs are not painted: they are decals (blender/a320_hires/decals.py).
Afterwards: tools/25_a320_livery_masks.py, tools/a320_surface_maps.py, then the Godot import. About a minute; Pillow, numpy, scipy.
"""
import importlib.util
import io
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE / "a320_paint")]
import layout as L  # noqa: E402
import smooth  # noqa: E402
import vec  # noqa: E402
import a320_panel_normal as relief  # noqa: E402

ROOT = HERE.parent
MODELS = ROOT / "game/aircraft/a320/models"
SOURCE = "43d2d21"  # the last revision with the old sheet
K = 2
KEEP = [(1560, 500, 1600, 516), (1650, 500, 1690, 516), (1560, 1256, 1600, 1272), (1650, 1256, 1690, 1272),  # vents, lights, grilles
        (1650, 795, 1710, 850), (1650, 1005, 1710, 1062), (1985, 820, 2055, 870), (1985, 900, 2055, 950), (2350, 1010, 2375, 1120)]


def source():
    raw = subprocess.run(["git", "-C", str(ROOT), "show", SOURCE + ":game/aircraft/a320/models/exterior_fuselage.png"], stdout=subprocess.PIPE, check=True).stdout
    return np.array(Image.open(io.BytesIO(raw)).convert("RGBA"))


def inpaint(a, m):
    """Masked pixels take the nearest kept colour, softened inside the hole."""
    i = nd.distance_transform_edt(m, return_distances=False, return_indices=True)
    near = a[i[0], i[1]]
    soft = np.stack([nd.gaussian_filter(near[..., c], 2.0) for c in range(3)], -1)
    return np.where(m[..., None], soft, a)


def erase_mask(a):
    m = vec.Canvas(np.zeros(a.shape, np.float32), 1)
    one = (1, 1, 1)
    lines = [(p, 9) for p in [L.FAIR_BELLY_FWD, L.FAIR_BELLY_NOSE, L.FAIR_BELLY_AFT, L.mirror(L.FAIR_BELLY_FWD), L.mirror(L.FAIR_BELLY_AFT)]]
    lines += [(q, 9) for p in (L.FAIR_TOP, L.ROOT) for q in L.both(p)]
    lines += [(np.add(p, (dx, 0)), 8) for p in L.WING_LINES + [L.EVAC] for dx in (0, L.WING_STEP)]
    for p, w in lines:
        m.stroke(p, w, one)
    for d in L.OLD_DOORS + L.EXITS + L.HATCHES:
        g = 13 if d in L.OLD_DOORS else 5
        for q in ([L.rr(d, g)] if d in L.HATCHES else L.both(L.rr(d, g))):
            m.fill(q, one)
    for x, y0, y1 in L.SEAMS:
        m.rect(x - 4, y0 - 6, x + 5, y1 + 8, one)
    out = m.a[..., 0] > .02
    for x0, y0, x1, y1 in [(60, 543, 3420, 571), (60, 1217, 3490, 1245), (1890, 604, 1912, 618), (1890, 1154, 1912, 1168)]:
        out[y0:y1, x0:x1] = True
    r, g, b = (a[..., i] for i in range(3))
    red = (r - g > 28) & (r - b > 28)
    for dx in (0, int(L.WING_STEP)):  # arrows and the small signs of the wing
        for x0, y0, x1, y1 in [(1170, 3975, 1680, 4060), (1095, 3172, 1150, 3290), (1262, 3100, 1330, 3210), (1385, 2945, 1450, 3030), (900, 2405, 940, 2470)]:
            s = (slice(y0, y1), slice(x0 + dx, x1 + dx))
            out[s] |= nd.binary_dilation((red | (a.max(-1) < 175) | (np.ptp(a, axis=2) > 8))[s], iterations=2)
    band = np.zeros(out.shape, bool)
    band[230:1766] = True
    odd = (np.ptp(a, axis=2) > 7) & ~((abs(r - 66) + abs(g - 82) + abs(b - 104)) < 30)  # red signs, tan and blue template dashes
    box = np.zeros(out.shape, bool)
    box[480:1290, 1100:2420] = True
    odd = (odd & band) | (box & (a.max(-1) < 160) & ~out)
    for x0, y0, x1, y1 in KEEP:
        odd[y0:y1, x0:x1] = False
    for y0, y1 in ((365, 430), (1340, 1405)):  # the windows stay
        odd[y0:y1, 640:3020] &= (r - g > 28)[y0:y1, 640:3020]
    odd = nd.binary_dilation(odd, iterations=1)
    for (x0, y0, x1, y1) in ((180, 508, 218, 548), (705, 585, 752, 624), (835, 455, 868, 488), (955, 450, 985, 480), (728, 532, 761, 566)):  # static ports and their fine print
        for q in ((y0, y1), (int(L.MIRROR) - y1, int(L.MIRROR) - y0)):
            out[q[0]:q[1], x0:x1] = True
    for x0, y0, x1, y1 in L.SILLS:
        out[y0:y1, x0:x1] = out[int(L.MIRROR) - y1:int(L.MIRROR) - y0, x0:x1] = True
    wing = np.zeros(out.shape, bool)
    wing[1850:4096, 480:3130] = True  # olive template lines along the wing edges: tinted, never a real colour there
    out |= nd.binary_dilation(wing & (np.ptp(a, axis=2) > 5) & (a.min(-1) > 120) & (r - g < 20), iterations=1)
    out[1178:1206, 330:360] = out[1190:1241, 3094:3153] = True
    return out | odd


def ports(c):
    for d in L.OLD_DOORS:
        for q in L.both(L.rr(d, 9)):
            i = q.mean(0)
            c.fill(q, c.a[int((q[:, 1].max() + 6) * K), int(i[0] * K)])


def joints(c, col, w):
    """Joints of the skin: both painted and cut into the relief. Door gaps and the wing fairing's lip are real geometry."""
    for x, y0, y1 in L.SEAMS:
        c.stroke([(x + .5, y0), (x + .5, y1)], w, col)
    for d in L.HATCHES:
        c.stroke(L.rr(d), w * .8, col, True)


def draw(c):
    c.fill(L.CHEAT_L, L.SLATE)
    c.fill(L.CHEAT_R, L.SLATE)
    for p in L.both(L.FAIR_TOP):  # the shadow at the foot of the fairing's lip
        c.stroke(vec.curve(p, soft=6), 2.6, L.GREY)
    c.stroke(vec.curve(L.FAIR_BELLY_FWD + L.FAIR_BELLY_NOSE[1:-1] + [tuple(p) for p in L.mirror(L.FAIR_BELLY_FWD)[::-1]]), 2.6, L.GREY)
    c.stroke(vec.curve(L.FAIR_BELLY_AFT + [tuple(p) for p in L.mirror(L.FAIR_BELLY_AFT)[::-1][1:]], soft=9), 2.6, L.GREY)
    for p in L.both(L.ROOT):
        c.stroke(vec.curve(p), 3.2, L.GREY)
    for d in L.DOORS:
        for q in L.door(d, 3.2):  # the band round a door, just outside its gap
            c.stroke(q, 5.2, L.BAND, True)
    for d in L.EXITS:
        for q in L.both(L.rr(d, 2.2)):
            c.stroke(q, 3.2, L.BAND, True)
    for d in L.DOORS + L.EXITS:  # under the real gap (9 mm, thinner than a pixel from a few metres): keeps it whole without anti-aliasing
        for q in (L.door(d, -.7) if d in L.DOORS else L.both(L.rr(d, -.6))):
            c.stroke(q, 2.0, L.GAP, True)
    for d in L.HATCHES:
        c.stroke(L.rr(d), 3.0, (194, 194, 192), True)
    for x, y, r in L.DOOR_PORT:
        for p in L.both([(x, y)]):
            o = vec.circle(*p[0], r)
            c.fill(o, (26, 27, 29))
            c.stroke(o, 1.6, (172, 173, 175), True)
    for dx in (0, L.WING_STEP):
        at = np.array([dx, 0.0])
        for p in L.WING_LINES:
            c.stroke(np.array(p) + at, 2.9, L.BLACK)
        c.stroke(np.array(L.EVAC) + at, 2.7, L.RED)
        for x, bend in L.EVAC_ARROWS:
            t = np.array([x, 3988.0]) + at
            c.fill(t + [(0, 0), (15.5, -8.5), (15.5, 8.5)], L.RED)
            a = np.linspace(0, np.pi / 2, 24)
            shaft = np.stack([36 + 62 * np.sin(a), 60 - 60 * np.cos(a)], 1) if bend else np.array([(34, 0)])
            c.stroke(t + np.vstack([[(13, 0)], shaft]), 6.2, L.RED)
    joints(c, (92, 94, 97), 1.1)


def swap_in_glb(png):
    sp = importlib.util.spec_from_file_location("fix", HERE / "41_a320_atlas_fix.py")
    fix = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(fix)
    fix.swap_image(MODELS / "exterior.glb", "fuselage", png)


def main():
    out = Path(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else MODELS
    src = source()
    a = src[..., :3].astype(np.float32)
    base = smooth.enlarge(inpaint(a, erase_mask(a.astype(int))), K)
    c = vec.Canvas(base, K)
    ports(c)
    flat = c.a.copy()
    draw(c)
    big = np.clip(c.a + .5, 0, 255).astype(np.uint8)
    alpha = Image.fromarray(src[..., 3])
    img8 = Image.fromarray(big, "RGB")
    img8.save(out / "exterior_fuselage_8k.png", optimize=True)
    img4 = img8.resize((4096, 4096), Image.BOX)
    img4.putalpha(alpha)
    buf = io.BytesIO()
    img4.save(buf, "PNG", optimize=True)
    (out / "exterior_fuselage.png").write_bytes(buf.getvalue())
    m = vec.Canvas(flat, K)
    joints(m, (120, 120, 120), 1.6)
    marks8 = Image.fromarray(np.clip(m.a + .5, 0, 255).astype(np.uint8), "RGB")
    (out / "hd").mkdir(exist_ok=True)
    Image.fromarray(relief.panels_to_normal(np.asarray(marks8, np.float32) / 255, K), "RGB").save(out / "hd/exterior_panels.png", optimize=True)
    marks = np.asarray(marks8.resize((4096, 4096), Image.BOX), np.float32) / 255
    Image.fromarray(relief.panels_to_normal(marks), "RGB").save(out / "exterior_panels.png", optimize=True)
    if out == MODELS:
        swap_in_glb(buf.getvalue())
    for f in ("exterior_fuselage_8k", "exterior_fuselage", "exterior_panels", "hd/exterior_panels"):
        print(f, (out / (f + ".png")).stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
