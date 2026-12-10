"""c208 cockpit: the GFC 700 mode controller (a GMC 710-style block in the gap right of the MFD), its HDG / CRS / ALT SEL
knobs, the PANEL lights dimmer, an AP DISC button on each yoke and the GA button on the power lever.

build(mats) -> objects. Run after c208_controls.build (the yoke and power-lever pivots must exist); pivots go into
c208_controls.PIVOTS. Keys slide in along -NRM (pivot +X points into the panel), knobs turn about it. Labels are Blender
text turned into one static mesh on the block (one draw call); the keys carry no lamps (the real keys have none).
The block sits right of the MFD because the glareshield lip hides the panel above about z 2.016 from the eye.
"""
import math

import bpy
import numpy as np

import c208_lib as L
import c208_panel as P
from c208_controls import _pivot
from c208_gear import lathe

BLOCK_Y, BLOCK_Z, BLOCK_W, BLOCK_H, BLOCK_D = 0.215, 1.87, 0.14, 0.19, 0.012
KEY_W, KEY_H, KEY_D = 0.027, 0.013, 0.007
COLS = [0.165, 0.198, 0.231, 0.264]
ROWS = [1.885, 1.853, 1.821, 1.789]
KEYS = [  # (pivot id = afcs_<key>, label, row, column)
    ("ap", "AP", 0, 0), ("fd", "FD", 0, 1), ("yd", "YD", 0, 2), ("bank", "BANK", 0, 3),
    ("hdg", "HDG", 1, 0), ("nav", "NAV", 1, 1), ("apr", "APR", 1, 2), ("bc", "BC", 1, 3),
    ("alt", "ALT", 2, 0), ("vs", "VS", 2, 1), ("flc", "FLC", 2, 2), ("vnv", "VNV", 2, 3),
    ("nose_up", "NOSE UP", 3, 2), ("nose_dn", "NOSE DN", 3, 3),
]
KNOB_Z = 1.937
KNOBS = [("hdg_knob", "HDG", 0.168), ("crs_knob", "CRS", 0.215), ("alt_knob", "ALT SEL", 0.262)]
DIMMER = (-0.25, 1.555)


def _labels(items, mat):
    """[(text, centre, size)] on the panel face, as one MeshData (Blender's built-in font, filled)."""
    md = L.MeshData()
    dg = None
    for text, c, size in items:
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body, cu.size, cu.align_x, cu.align_y = text, size, "CENTER", "CENTER"
        ob = bpy.data.objects.new("lbl", cu)
        bpy.context.scene.collection.objects.link(ob)
        dg = bpy.context.evaluated_depsgraph_get()
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        ex, ey, ez = np.array((0, 1.0, 0)), P.UP, P.NRM
        base = len(md.v)
        for v in me.vertices:
            md.v.append(tuple(float(k) for k in (c + ex * v.co.x + ey * v.co.y + ez * v.co.z)))
        for poly in me.polygons:
            md.face([base + i for i in poly.vertices], None, mat)
        ev.to_mesh_clear()
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)
    return md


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
        txt.append((label, P.face(y, z + KEY_H / 2 + 0.006, out), 0.0058 if len(label) < 5 else 0.0043))
    for key, label, y in KNOBS:
        obs.append(_knob(m, "afcs_" + key, y, KNOB_Z, 0.011, 0.014, BLOCK_D))
        txt.append((label, P.face(y, KNOB_Z - 0.0195, out), 0.0055))
    txt.append(("GFC 700", P.face((COLS[0] + COLS[1]) / 2, ROWS[3], out), 0.006))      # the free corner of the grid
    y, z = DIMMER                                                              # PANEL lights dimmer under the switch row
    obs.append(_knob(m, "panel_lights", y, z, 0.009, 0.012, 0.0))
    txt.append(("PANEL", P.face(y, z - 0.018, 0.0004), 0.0045))               # its label shares the block's mesh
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
    for sn, y in (("L", -0.43), ("R", 0.43)):
        hub = np.array((3.93, y, 1.70))
        obs.append(_button(m, "afcs_disc_" + sn, hub + (0.015, -0.175, 0.058), (0, 0, -1), 0.011, 0.008, "knob_red",
                           "pivot_yoke_" + sn))
    obs.append(_button(m, "afcs_ga", (3.66, -0.1025, 1.615), (0, 1, 0), 0.007, 0.005, "key", "pivot_power"))
    return obs


def build(m):
    return block(m) + yoke_and_lever(m)
