"""What is behind the cabin windows: reveals, pull-down shades at different heights, seat rows, bins and ceiling."""
import numpy as np

import parts

SEED = 320
OPEN, SHUT = .36, .24          # shares of shades fully open and fully shut; the rest hang somewhere between
ROW0, ROW1, PITCH = -11.95, 8.75, .787
FLOOR = -.58
GLOW_V = 1.1                   # glow coordinate per metre of height
WALL = .14                     # skin to cabin side


def shades():
    """{(side, i): how far window i's shade is down, 0..1}. Neighbours are independent; the two sides differ."""
    rng = np.random.default_rng(SEED)
    out = {}
    for side in (-1, 1):
        for i in range(len(parts.WIN_X)):
            a, b = rng.random(2)
            out[side, i] = 0.0 if a < OPEN else 1.0 if a > 1 - SHUT else float(np.round(.15 + .65 * b, 2))
    return out


def ring(skin, x, side, w, h, up, low=None):
    o = []
    for u, v in parts.outline(w, h):
        v = v if low is None else max(v, low)
        p, n = skin.hit(x + u, parts.WIN_Z + v, side)
        o.append(np.array(p) + np.array(n) * up)
    return np.array(o)


def closed(rings, flip):
    """Rings, the last one filled."""
    P, F = parts.grid(rings, True, flip)
    n, o = len(rings[0]), (len(rings) - 1) * len(rings[0])
    t = np.array([(o + j, o + (j + 1) % n, len(P)) for j in range(n)])
    return np.vstack([P, rings[-1].mean(0)]), np.vstack([F, t[:, ::-1] if flip else t])


def glow_uv(P):
    """Per point of all panes (parts.windows' order) both UV layers: zero, and (0, v) that tells the night glow where the shade
    ends: v (counted down, as in the game) is .5 at the shade's lower edge, less in the clear part, more behind the shade
    (FinishDetail.shades). Glass without this layer reads 0: clear."""
    out, panes = np.zeros((len(P), 4)), shades()
    n = len(P) // len(panes)
    for k, f in enumerate(panes.values()):
        H = parts.WIN_H
        low = H / 2 + .004 - (H + .008) * max(f, .05)
        out[k * n:(k + 1) * n, 3] = 1 - np.clip(.5 + (P[k * n:(k + 1) * n, 2] - parts.WIN_Z - low) * GLOW_V, .02, .98)
    return out


def windows(skin):
    """(reveals, shades) as meshes. The reveal is the moulded frame between skin and cabin wall, wider inside."""
    W, H, wells, down = parts.WIN_W, parts.WIN_H, [], []
    for (side, i), f in shades().items():
        x, flip = parts.WIN_X[i], side < 0
        wells.append(parts.grid([ring(skin, x, side, W + a, H + a, d) for a, d in ((.012, .002), (.004, -.012), (.010, -.045), (.060, -.105))], True, flip))
        f = max(f, .05)                                    # an open shade still shows its lower edge
        low = H / 2 + .004 - (H + .008) * f
        down.append(closed([ring(skin, x, side, W + .010, H + .010, -.034, low), ring(skin, x, side, W + .010, H + .010, -.030, low),
                            ring(skin, x, side, W - .03, H - .03, -.029, low + .010)], flip))
    return parts.merge(wells), parts.merge(down)


def box(a, b):
    """Axis-aligned box from corner a to corner b."""
    a, b = np.minimum(a, b), np.maximum(a, b)
    P = np.array([[(a, b)[i][0], (a, b)[j][1], (a, b)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    F = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    return P, np.array(F)


def half(skin, x, z):
    """Room inside the skin at x and height z: half width less the wall."""
    return min(abs(skin.at(x, z, s)[0][1]) for s in (-1, 1)) - WALL


def strip(skin, yz, flip=False):
    """A sheet along the cabin with the section yz, drawn in where the body tapers."""
    xs = np.linspace(-13.15, 9.25, 21)
    room_at = [{z: half(skin, x, z) for _, z in yz if z < 1.45} for x in xs]
    rows = [[(x, np.sign(y) * min(abs(y), r.get(z, 9)), z) for x, r in zip(xs, room_at)] for y, z in yz]
    return parts.grid([np.array(r) for r in rows], False, flip)


def seats(skin):
    """(seat backs, headrest covers) of three seats a side."""
    backs, covers = [], []
    for x in np.arange(ROW0, ROW1, PITCH):
        shift = min(0, half(skin, x, FLOOR + 1.02) - 1.72)
        for side in (-1, 1):
            for y in (1.50, 1.00, .50):
                y += shift
                P, F = box((x, side * (y - .215), FLOOR + .40), (x + .09, side * (y + .215), FLOOR + 1.02))
                Q, G = box((x + .005, side * (y - .13), FLOOR + 1.02), (x + .075, side * (y + .13), FLOOR + 1.19))
                for p in (P, Q):
                    p[:, 0] += (p[:, 2] - FLOOR) * .16     # reclined
                backs.append((P, F))
                covers.append((Q, G))
    return parts.merge(backs), parts.merge(covers)


def room(skin):
    """(dark parts, light parts): a middle wall that closes the view through, and the floor; bins and ceiling."""
    dark = [strip(skin, [(0, FLOOR), (0, 1.5)]), strip(skin, [(-1.80, FLOOR), (1.80, FLOOR)])]
    light = [strip(skin, [(s * 1.62, 1.00), (s * 1.10, .97), (s * .72, 1.03), (s * .62, 1.22), (s * .66, 1.42), (0, 1.50)]) for s in (-1, 1)]
    return parts.merge(dark), parts.merge(light)


def add(ctx):
    m = ctx.materials
    wells, down = windows(ctx.skin)
    dark, light = room(ctx.skin)
    backs, covers = seats(ctx.skin)
    ctx.new_object("detail_window_wells", wells, m["a320_cabin_side"], 60)
    ctx.new_object("detail_window_shades", down, m["a320_shade"], 50)
    ctx.new_object("detail_cabin_seats", backs, m["a320_cabin_seat"], 30)
    ctx.new_object("detail_cabin_headrests", covers, m["a320_cabin_cover"], 30)
    ctx.new_object("detail_cabin_room", dark, m["a320_cabin_dark"], 30)
    ctx.new_object("detail_cabin_ceiling", light, m["a320_cabin_light"], 60)
