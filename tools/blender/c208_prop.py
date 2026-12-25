"""c208 exterior: the McCauley four-blade propeller (102 in, 4HFR34C778) and its polished spinner.

build(mats) -> (objects, pivots): pivot_prop +X aft (spin sign -1 turns it clockwise seen from behind).
"""
import math

import numpy as np

import c208_lib as L
import c208_shape as S
from c208_solids import add, prop, solids

PITCH = 2.6                                             # geometric pitch (m a turn) the blades are drawn at
CHORD = [(0.16, 0.100), (0.24, 0.115), (0.34, 0.175), (0.50, 0.222), (0.62, 0.225), (0.80, 0.200), (1.0, 0.150)]
THICK = [(0.16, 0.95), (0.22, 0.62), (0.30, 0.30), (0.45, 0.15), (0.70, 0.085), (1.0, 0.055)]
MARK_R = 0.62                                           # thin white mark near mid-span


def slots(P):
    """0 black, 1 white, 2 red by distance from the hub."""
    r = np.hypot(P[:, 1], P[:, 2] - S.THRUST_Z)
    out = np.zeros(len(P), int)
    e = S.PROP_R - r
    out[e < 0.16] = 1
    out[(e > 0.055) & (e < 0.107)] = 2
    out[np.abs(r - MARK_R) < 0.012] = 1
    return out


def build(mats):
    md = L.MeshData()
    c = np.array((S.PROP_X, 0.0, S.THRUST_Z))
    for k in range(4):
        add(md, prop.blade(c, S.PROP_R, PITCH, 0.19, CHORD, THICK, math.pi / 4 + k * math.pi / 2, tip=0.09, n=52, k=14), slots)
    base = S.SPINNER_TIP_X + S.SPINNER_L
    add(md, prop.spinner((S.SPINNER_TIP_X, 0.0, S.THRUST_Z), base, S.SPINNER_R, 72, 24, 0.66), 3)
    for k in range(4):                                                        # dark blade openings round the roots
        q = math.pi / 4 + k * math.pi / 2
        d = np.array((0.0, math.sin(q), math.cos(q)))
        r = S.SPINNER_R * 0.955
        add(md, solids.lathe(c + d * (r - 0.02), d, [(0, 0.078), (0.028, 0.078), (0.032, 0.070)], 32), 0)
    ob = L.make_object("propeller", md, [mats["prop"], mats["prop_tip"], mats["prop_red"], mats["spinner"]], 40.0)
    p1, p2 = (S.SPINNER_TIP_X, 0.0, S.THRUST_Z), (S.SPINNER_TIP_X + 1.0, 0.0, S.THRUST_Z)
    e = L.empty("pivot_prop", p1, p2)
    L.reparent([ob], e)
    return [ob], {"prop": {"p1": list(p1), "p2": list(p2)}}
