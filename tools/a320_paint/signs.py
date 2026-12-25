"""The A320's signs: what each one is (size in metres) and where it goes. Plain data, used by tools/a320_decals.py (the art)
and tools/blender/a320_hires/decals.py (the quads on the skin). Wording and drawing are our own; positions are those of the
old painted sheet. Places are atlas pixels (4096 px fuselage sheet) with the reading direction in degrees, or a point near
the skin with a reading direction in model metres (engines)."""
import math

import sheet as L

ATLAS = (2048, 1024)
GAP = 6
FINER = 1.4  # all densities below times this: fills the sheet
RED, DARK = (0.80, 0.05, 0.04), (0.05, 0.055, 0.065)
# name: (width m, height m, pixels per metre, ink)
SIGNS = {
    "static_square": (.36, .46, 800, RED), "vent_box": (.46, .38, 640, RED), "static_ring": (.25, .25, 720, RED), "wing_light": (.16, .16, 800, DARK),
    "door_handle": (.27, .30, 900, RED), "door_exit": (.24, .075, 1000, RED), "door_window": (.27, .10, 1000, RED),
    "exit_push": (.18, .085, 1100, RED), "exit_text": (.30, .05, 1100, RED), "exit_lower": (.16, .045, 1100, RED),
    "walk": (1.30, .075, 620, DARK), "fuel": (.62, .32, 620, DARK), "intake": (.56, .50, 640, RED), "exhaust": (.62, .20, 640, RED),
    "power": (.40, .10, 760, DARK), "drain": (.28, .07, 800, DARK),
}


def _sides(name, x, y, deg=0.0):
    """Both sides of the fuselage: the right side of the sheet is the left one turned over."""
    return [(name, x, y, deg), (name, x, L.MIRROR - y, deg + 180)]


def placed():
    out = []
    out += _sides("static_square", 198, 519) + _sides("wing_light", 969, 464)
    out += _sides("vent_box", 728.5, 604.5) + _sides("static_ring", 851.5, 471.5)
    out += [("static_ring", 744.5, 548.5, 0), ("static_ring", 344.5, 1191.5, 180), ("vent_box", 3123, 1215, 180)]
    for dx, dy in ((0, 0), (2651, -10)):  # both cabin doors; the handle itself is at 549.5, 395
        out += _sides("door_exit", 562 + dx, 340 + dy) + _sides("door_handle", 584 + dx, 432 + dy) + _sides("door_window", 582 + dx, 406 + dy)
    for x in (1574, 1666):
        out += _sides("exit_push", x, 361) + _sides("exit_text", x, 373.5) + _sides("exit_lower", x, 426)
    a = math.degrees(math.atan2(4048 - 1948, 1774 - 690.5))
    b = math.degrees(math.atan2(3690 - 1948, 1284.5 - 635))
    for dx in (0, L.WING_STEP):
        for t, line, deg, off in ((.22, 0, a, -11), (.60, 0, a, -11), (.28, 1, b, 11), (.72, 1, b, 11)):  # inside the walkway
            p, q = [((690.5, 1948), (1774, 4048)), ((635, 1948), (1284.5, 3690))][line]
            nx, ny = math.sin(math.radians(deg)), -math.cos(math.radians(deg))
            out.append(("walk", p[0] + (q[0] - p[0]) * t + nx * off + dx, p[1] + (q[1] - p[1]) * t + ny * off, deg + (180 if line else 0)))
        out.append(("fuel", 1421 + dx, 2985, 62.7))
    out.append(("power", 330, 886, 0))
    out.append(("drain", 3010, 886, 0))
    return out


def placed_3d():
    """(sign, point near the skin, reading direction): the outer cowl of both engines. Model metres, nose at -x, left at -y."""
    out = []
    for s in (-1, 1):
        for side in (-1, 1):  # both flanks of the cowl; read from outside, the text runs aft on the left flank, forward on the right
            out.append(("intake", (-7.10, s * 5.755 + side * 1.35, -2.1), (-side, 0, 0)))
            out.append(("exhaust", (-6.0, s * 5.755 + side * 1.3, -2.35), (-side, 0, 0)))  # ahead of the reverser doors, which move
    return out


def cells():
    """{sign: (x, y, w, h)} in decal sheet pixels: shelves, tallest first."""
    size = {n: (round(w * k * FINER), round(h * k * FINER)) for n, (w, h, k, _) in SIGNS.items()}
    x = y = GAP
    shelf, out = 0, {}
    for n in sorted(size, key=lambda n: -size[n][1]):
        w, h = size[n]
        if x + w + GAP > ATLAS[0]:
            x, y, shelf = GAP, y + shelf + GAP, 0
        out[n] = (x, y, w, h)
        x, shelf = x + w + GAP, max(shelf, h)
    assert y + shelf + GAP <= ATLAS[1], "the decal sheet is full"
    return out
