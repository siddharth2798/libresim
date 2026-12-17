"""c208 cockpit: the two G1000-style display bezels (GDU 1040A size, 0.300 x 0.196 m round a 10.4 in screen; PFD left
of centre, MFD right of it): rounded frame,
twelve softkeys, and the side columns of knobs. Working parts (pivots, aircraft.json cockpit.levers g1000_*) on the PFD:
NAV and COM dual knobs (outer MHz, inner kHz) with their transfer keys, BARO (outer) and CRS (inner), map RANGE; on the
MFD the RANGE knob.
The other knobs (volume, HDG, ALT, FMS) and the softkeys are static, in the bezel mesh.

build(mats) -> objects. Run after c208_controls.build (its PIVOTS dict collects these pivots too).
"""
import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T
from c208_controls import _pivot
from c208_gear import lathe

BEZEL_W, BEZEL_H, BEZEL_D = 0.300, 0.196, 0.028   # GDU 1040A housing 11.8 x 7.7 in; its 10.4 in glass is P.SCREEN_W/H
BEZEL_DZ = -0.009        # bezel centre below the screen centre: 1 cm of frame over the glass, the softkey row under it
COL_DY = 0.128           # side column centre from the screen centre (in the 4.5 cm of frame beside the glass)
# Column heights from the screen centre, top to bottom: VOL, the <-> key, NAV / COM dual knob, HDG or CRS/BARO,
# ALT or RANGE, FMS (as on the real unit)
VOL_DZ, SWAP_DZ, DUAL_DZ, MID_DZ, LOW_DZ, FMS_DZ = 0.0765, 0.058, 0.022, -0.016, -0.052, -0.088
OUTER_R, INNER_R, OUTER_H, INNER_H = 0.0115, 0.0072, 0.009, 0.017
SIDE = {"pfd_l": "L", "mfd": "mfd"}


def _ring(c, mat):
    md = L.MeshData()
    lathe(md, c, P.NRM, [(OUTER_R, 0.0), (OUTER_R, OUTER_H * 0.8), (OUTER_R - 0.0015, OUTER_H), (INNER_R + 0.0008, OUTER_H),
                         (INNER_R + 0.0008, 0.0)], 20, mat)
    return md


def _knob(c, r, h, mat_body, mat_mark):
    md = L.MeshData()
    lathe(md, c, P.NRM, [(r, 0.0), (r, h * 0.85), (r * 0.85, h), (0.001, h)], 16, mat_body)
    P.box(md, c + P.NRM * (h + 0.0006) + P.UP * r * 0.5, (0.0018, r * 0.6, 0.0012), mat_mark, ex=(0, 1, 0), ey=P.UP, ez=P.NRM)
    return md


def _key(y, z, w, h, mat):
    md = L.MeshData()
    P.on_face_round(md, y, z, w, h, 0.006, 0.0015, mat, BEZEL_D)
    return md


def _part(m, name, md, mats, c):
    """A working part: its own mesh under pivot_<name>; +X into the panel (knob + angle = clockwise, key pressed in)."""
    ob = L.make_object(name, md, mats, 40.0)
    _pivot(name, c, c - P.NRM, [ob])
    return ob


def bezel(m, k):
    y0, z0 = P.SCREENS[k]
    md = L.MeshData()
    BZ, KY, LB, MK = 0, 1, 2, 3
    P.on_face_round(md, y0, z0 + BEZEL_DZ, BEZEL_W, BEZEL_H, BEZEL_D, 0.007, BZ)
    P.on_face(md, y0, z0 - 0.003, P.SCREEN_W + 0.008, P.SCREEN_H + 0.008, 0.002, MK, BEZEL_D - 0.0015)  # screen surround
    for i in range(12):                                                         # softkeys
        P.on_face(md, y0 - 0.0935 + i * 0.017, z0 - 0.0935, 0.013, 0.0085, 0.005, KY, BEZEL_D)
    out = BEZEL_D + 0.0004
    lbl = []
    fixed = {"L": [(VOL_DZ, "VOL"), (MID_DZ, "HDG"), (LOW_DZ, "ALT")], "R": [(VOL_DZ, "VOL"), (FMS_DZ, "FMS")]}
    for side, items in fixed.items():
        yc = y0 + (-COL_DY if side == "L" else COL_DY)
        for dz, name in items:
            c = P.face(yc, z0 + dz, BEZEL_D)
            if name == "VOL":
                lathe(md, c, P.NRM, [(0.0058, 0.0), (0.0058, 0.008), (0.001, 0.009)], 12, KY)
            else:
                lathe(md, c, P.NRM, [(OUTER_R, 0.0), (OUTER_R, OUTER_H), (0.001, OUTER_H)], 16, KY)
                lathe(md, c + P.NRM * OUTER_H, P.NRM, [(INNER_R, 0.0), (INNER_R, INNER_H - OUTER_H), (0.001, INNER_H - OUTER_H)],
                      14, KY)
            lbl.append((name, P.face(yc, z0 + dz + 0.0165 if name != "VOL" else z0 + dz + 0.0105, out), 0.0038))
    if k == "mfd":                                                              # the MFD's NAV / COM / BARO: static
        for side, dzs in (("L", (DUAL_DZ,)), ("R", (DUAL_DZ, MID_DZ))):
            yc = y0 + (-COL_DY if side == "L" else COL_DY)
            for dz in dzs:
                c = P.face(yc, z0 + dz, BEZEL_D)
                lathe(md, c, P.NRM, [(OUTER_R, 0.0), (OUTER_R, OUTER_H), (0.001, OUTER_H)], 16, KY)
                lathe(md, c + P.NRM * OUTER_H, P.NRM, [(INNER_R, 0.0), (INNER_R, INNER_H - OUTER_H), (0.001, INNER_H - OUTER_H)],
                      14, KY)
            md.merge(_key(yc, z0 + SWAP_DZ, 0.02, 0.009, KY))
    for side, names in (("L", ("NAV",)), ("R", ("COM", "CRS / BARO", "RANGE"))):
        yc = y0 + (-COL_DY if side == "L" else COL_DY)
        for name, dz in zip(names, (DUAL_DZ, MID_DZ, LOW_DZ)):
            lbl.append((name, P.face(yc, z0 + dz + 0.0165, out), 0.0034 if len(name) > 5 else 0.0038))
        lbl.append(("<->", P.face(yc, z0 + SWAP_DZ - 0.0105, out), 0.0038))
    md.merge(T.labels(lbl, LB, (0, 1.0, 0), P.UP, P.NRM))
    obs = [L.make_object("bezel_" + k, md, [m["bezel"], m["key"], m["label"], m["black"]], 40.0)]
    sn = SIDE[k]
    if k == "mfd":
        c = P.face(y0 + COL_DY, z0 + LOW_DZ, BEZEL_D)
        obs.append(_part(m, "g1000_range_mfd", _knob(c, 0.009, 0.013, 0, 1), [m["key"], m["knob_white"]], c))
        return obs
    yl, yr = y0 - COL_DY, y0 + COL_DY
    for radio, yc in (("nav", yl), ("com", yr)):
        c = P.face(yc, z0 + DUAL_DZ, BEZEL_D)
        obs.append(_part(m, "g1000_%s_outer_%s" % (radio, sn), _ring(c, 0), [m["key"]], c))
        obs.append(_part(m, "g1000_%s_inner_%s" % (radio, sn), _knob(c, INNER_R, INNER_H, 0, 1), [m["key"], m["knob_white"]], c))
        s = P.face(yc, z0 + SWAP_DZ, BEZEL_D)
        obs.append(_part(m, "g1000_%s_swap_%s" % (radio, sn), _key(yc, z0 + SWAP_DZ, 0.02, 0.009, 0), [m["key"]], s))
    c = P.face(yr, z0 + MID_DZ, BEZEL_D)
    obs.append(_part(m, "g1000_baro_" + sn, _ring(c, 0), [m["key"]], c))
    obs.append(_part(m, "g1000_crs_" + sn, _knob(c, INNER_R, INNER_H, 0, 1), [m["key"], m["knob_white"]], c))
    c = P.face(yr, z0 + LOW_DZ, BEZEL_D)
    obs.append(_part(m, "g1000_range_" + sn, _knob(c, 0.009, 0.013, 0, 1), [m["key"], m["knob_white"]], c))
    return obs


def build(m):
    obs = []
    for k in P.SCREENS:
        obs += bezel(m, k)
    return obs
