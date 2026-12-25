"""Wheels and brakes: smooth nose rims, brake discs, axle nuts and cooling-fan guards, tyre lettering.

The lettering is a plain size marking of our own (nominal A320 tyre sizes, no maker), raised 1.2 mm on the sidewall.
"""
import numpy as np

import parts
import solids

MAIN = dict(cx=-1.130, cz=-3.845, wheels=((-1, "L", (-4.336, -3.406)), (1, "R", (4.315, 3.385))), text=("46 x 17.0 R 20", "30 PR   TUBELESS"), r=.468, size=.052)
NOSE = dict(cx=-13.655, cz=-3.961, text=("30 x 8.8 R 15", "16 PR   TUBELESS"), r=.292, size=.032)
FACE = [(.26, .156), (.30, .177), (.32, .183), (.35, .188), (.38, .192), (.41, .193), (.44, .190), (.47, .184), (.50, .171), (.52, .157), (.54, .102)]


def lettering(lines, r, size, cx, cz, face, out):
    """Two texts on opposite sides of a sidewall. face(r) = axle position of the rubber there, out = its side."""
    res = []
    for k, s in enumerate(lines):
        P, F = solids.text(s, size)
        P[:, 1] -= size * .35
        a = np.pi / 2 + k * np.pi - out * P[:, 0] / r      # read from outside, letters upright at the top
        q = r + P[:, 1]
        W = np.stack([cx - q * np.cos(a), [face(v) + out * .0012 for v in q], cz + q * np.sin(a)], 1)
        n = np.cross(W[F[:, 1]] - W[F[:, 0]], W[F[:, 2]] - W[F[:, 0]])[:, 1].sum()
        res.append((W, F if n * out > 0 else F[:, ::-1]))
    return parts.merge(res)


def oriented(part, out):
    """Make a face plate look outward along y."""
    P, F = part
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])[:, 1].sum()
    return (P, F) if n * out > 0 else (P, F[:, ::-1])


def guard(y, cx, cz, out):
    """Fan guard over the hub: rings and spokes round an axle nut."""
    res = []
    for r in (.094, .072, .050):
        res.append(oriented(solids.lathe([(y - out * .001, r + .0030), (y + out * .0032, r + .0014), (y + out * .0032, r - .0014), (y - out * .001, r - .0030)], cx, cz, 40), out))
    for a in np.arange(10) * np.pi / 5:
        u = np.array([np.cos(a), 0, np.sin(a)])
        res.append(solids.block(np.array([cx, y + out * .0012, cz]) + u * .062, u, (0, 1, 0), np.cross(u, (0, 1, 0)), (.068, .0036, .0032)))
    res.append(solids.disc(y, .034, cx, cz, out, 24, .008))
    res.append(solids.disc(y + out * .007, .019, cx, cz, out, 6, .009))
    return parts.merge(res)


def brake(y, cx, cz, out):
    """Stack of carbon discs just inboard of the wheel: three discs with gaps and slotted rims. y: its inboard face."""
    prof = []
    for k in range(3):
        a = y + out * (.004 + k * .0145)
        prof += [(a, .150 if k == 0 else .196), (a, .2115), (a + out * .0105, .2115), (a + out * .0105, .196)]
    P, F = oriented(solids.lathe(prof, cx, cz, 48), -out)
    res = [(P, F)]
    for a in np.arange(9) * 2 * np.pi / 9 + .2:            # drive keys across the discs
        u = np.array([np.cos(a), 0, np.sin(a)])
        res.append(solids.block(np.array([cx, y + out * .022, cz]) + u * .212, u, (0, 1, 0), np.cross(u, (0, 1, 0)), (.008, .040, .022)))
    return parts.merge(res)


def add_main(ctx):
    cx, cz = MAIN["cx"], MAIN["cz"]
    r, w = np.array(FACE).T
    for side, tag, ys in MAIN["wheels"]:
        txt, hubs, stacks = [], [], []
        for y, out in ((ys[0], side), (ys[1], -side)):     # outboard and inboard wheel; out = away from the leg
            for o in (out, -out):
                txt.append(lettering(MAIN["text"], MAIN["r"], MAIN["size"], cx, cz, lambda v: y + o * float(np.interp(v, r, w)), o))
            hubs.append(guard(ctx.reach("MLGWheels" + tag, (cx + .02, y + out * .6, cz), (0, -out, 0))[1], cx, cz, out))
            stacks.append(brake(y - out * .222, cx, cz, out))
        spin, leg = ctx.node("pivot_wheel_main_" + tag), ctx.node("pivot_gear_main_" + tag)
        ctx.new_object("detail_tyre_text_main_" + tag, parts.merge(txt), ctx.materials["a320_tyre_text"], 40, spin)
        ctx.new_object("detail_hub_main_" + tag, parts.merge(hubs), ctx.materials["a320_trim"], 40, spin)
        ctx.new_object("detail_brake_" + tag, parts.merge(stacks), ctx.materials["a320_carbon"], 40, leg)


def add_nose(ctx):
    cx, cz, spin = NOSE["cx"], NOSE["cz"], ctx.node("pivot_wheel_nose")
    txt, rims, hubs = [], [], []
    for s in (-1, 1):
        for o, y in ((s, s * .3602), (-s, s * .1395)):
            txt.append(lettering(NOSE["text"], NOSE["r"], NOSE["size"], cx, cz, lambda v: y, o))
            f = y + o * .0005
            rims.append(oriented(solids.lathe([(f - o * .001, .2235), (f + o * .003, .2215), (f + o * .0035, .198), (f + o * .002, .1885), (f - o * .004, .1835), (f - o * .055, .180)], cx, cz, 72), o))
        y = s * .341
        hubs += [solids.disc(y, .040, cx, cz, s, 24, .007), solids.disc(y + s * .006, .022, cx, cz, s, 6, .010)]
        hubs += [solids.disc(y, .0052, cx + .053 * np.cos(a), cz + .053 * np.sin(a), s, 6, .004) for a in np.arange(6) * np.pi / 3]
    ctx.new_object("detail_tyre_text_nose", parts.merge(txt), ctx.materials["a320_tyre_text"], 40, spin)
    ctx.new_object("detail_rims_nose", parts.merge(rims), ctx.materials["a320_gear_paint"], 40, spin)
    ctx.new_object("detail_hub_nose", parts.merge(hubs), ctx.materials["a320_trim"], 40, spin)
