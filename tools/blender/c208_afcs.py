"""c208 cockpit: the GFC 700 mode controller (a GMC 710-style block across the centre, under the displays and above
the pedestal: two rows of seven keys, HDG knob at its left, CRS and ALT SEL at its right), an AP DISC button on each
yoke and the GA button on the power lever. The PANEL lights dimmer is on the overhead (c208_overhead.py).

build(mats) -> objects. Run after c208_controls.build (the yoke and power-lever pivots must exist); pivots go into
c208_controls.PIVOTS. Keys slide in along -NRM (pivot +X points into the panel), knobs turn about it. Labels are Blender
text turned into one static mesh on the block (one draw call); the keys carry no lamps (the real keys have none).
"""
import math

import bpy
import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T
import c208_yoke as Y
from c208_controls import GA_AT, _pivot
from c208_gear import lathe

BLOCK_Y, BLOCK_Z, BLOCK_W, BLOCK_H, BLOCK_D = 0.01, 1.781, 0.39, 0.086, 0.012   # just under the display bezels
KEY_W, KEY_H, KEY_D = 0.026, 0.013, 0.007
COLS = [-0.093 + i * 0.031 for i in range(7)]
ROWS = [1.802, 1.770]
KEYS = [  # (pivot id = afcs_<key>, label, row, column)
    ("ap", "AP", 0, 0), ("fd", "FD", 0, 1), ("hdg", "HDG", 0, 2), ("apr", "APR", 0, 3), ("alt", "ALT", 0, 4),
    ("vs", "VS", 0, 5), ("nose_up", "NOSE UP", 0, 6),
    ("yd", "YD", 1, 0), ("bank", "BANK", 1, 1), ("nav", "NAV", 1, 2), ("bc", "BC", 1, 3), ("vnv", "VNV", 1, 4),
    ("flc", "FLC", 1, 5), ("nose_dn", "NOSE DN", 1, 6),
]
KNOB_Z = 1.778
KNOBS = [("hdg_knob", "HDG", -0.150), ("crs_knob", "CRS", 0.130), ("alt_knob", "ALT SEL", 0.172)]


def _labels(items, mat):
    """[(text, centre, size)] on the panel face, as one MeshData (Blender's built-in font, filled)."""
    return T.labels(items, mat, (0, 1.0, 0), P.UP, P.NRM)


def _knob_mesh(c, r, h, mat_body, mat_mark):
    md = L.MeshData()
    lathe(md, c, P.NRM, [(r, 0.0), (r, h * 0.85), (r * 0.85, h), (0.001, h)], 18, mat_body)
    P.box(md, c + P.NRM * (h + 0.0008) + P.UP * r * 0.55, (0.0025, r * 0.7, 0.0016), mat_mark, ex=(0, 1, 0), ey=P.UP, ez=P.NRM)
    return md


def _knob(m, name, y, z, r, h, out):
    c = P.face(y, z, out)
    ob = L.make_object(name, _knob_mesh(c, r, h, 0, 1), [m["key"], m["knob_white"]], 40.0)
    _pivot(name, c, c - P.NRM, [ob])                                         # +X into the panel: + angle = clockwise
    return ob


def block(m):
    obs = []
    md = L.MeshData()
    P.on_face(md, BLOCK_Y, BLOCK_Z, BLOCK_W, BLOCK_H, BLOCK_D, 0)
    txt = []
    out = BLOCK_D + 0.0004
    for key, label, r, k in KEYS:
        y, z = COLS[k], ROWS[r]
        kmd = L.MeshData()
        P.on_face(kmd, y, z, KEY_W, KEY_H, KEY_D, 0, BLOCK_D)
        ob = L.make_object("afcs_key_" + key, kmd, [m["key"]], 40.0)
        base = P.face(y, z, BLOCK_D)
        _pivot("afcs_" + key, base, base - P.NRM, [ob])                       # pressed in along -NRM
        obs.append(ob)
        txt.append((label, P.face(y, z + KEY_H / 2 + 0.0055, out), 0.005 if len(label) < 5 else 0.0038))
    for key, label, y in KNOBS:
        obs.append(_knob(m, "afcs_" + key, y, KNOB_Z, 0.011, 0.014, BLOCK_D))
        txt.append((label, P.face(y, KNOB_Z + 0.0245, out), 0.0048))
    txt.append(("GFC 700", P.face(COLS[3], BLOCK_Z - BLOCK_H / 2 + 0.0075, out), 0.0048))   # under the keys
    md.merge(_labels(txt, 1))
    obs.append(L.make_object("afcs_block", md, [m["bezel"], m["knob_white"]], 40.0))
    return obs


def _button(m, name, c, axis, r, h, mat, parent):
    """A round pushbutton standing h out of the surface at c; `axis` is the press direction (into the part)."""
    md = L.MeshData()
    a = np.asarray(axis, float)
    lathe(md, c, -a, [(r, 0.0), (r, h * 0.8), (r * 0.8, h), (0.001, h)], 12, 0)
    ob = L.make_object(name, md, [m[mat]], 40.0)
    _pivot(name, c, np.asarray(c, float) + a, [ob], parent=bpy.data.objects[parent])
    return ob


def yoke_and_lever(m):
    """AP DISC (red) on top of each yoke's left horn; GA on the left end of the power lever's T handle."""
    obs = []
    for sn, y in (("L", -Y.HUB_Y), ("R", Y.HUB_Y)):
        hub = np.array((Y.HUB_X, y, Y.HUB_Z))
        obs.append(_button(m, "afcs_disc_" + sn, hub + np.array(Y.DISC), (0, 0, -1), 0.0085, 0.006, "knob_red",
                           "pivot_yoke_" + sn))
    obs.append(_button(m, "afcs_ga", GA_AT, (0, 1, 0), 0.007, 0.005, "key", "pivot_power"))
    return obs


def build(m):
    return block(m) + yoke_and_lever(m)
