"""c208 seats: two crew seats (black leather cushions with side bolsters, stitched charcoal inserts, headrest, inboard
armrest, seat rails) and four rows of cabin seats (cushion, back, headrest). Rounded boxes, two materials (leather, the
insert) plus the frame.

build(mats) -> objects.
"""
import math

import numpy as np

import c208_lib as L
import c208_panel as P
import c208_text as T

FLOOR_Z = 1.06


def _axes(deg):
    r = math.radians(deg)
    return np.array((math.cos(r), 0, math.sin(r))), np.array((-math.sin(r), 0, math.cos(r)))


def crew_seat(md, x_back, y, side):
    """x_back = the foot of the back; side -1 left seat, +1 right (armrest inboard)."""
    LE, IN, FR = 0, 1, 2
    T.roundbox(md, (x_back - 0.25, y, 1.43), (0.50, 0.50, 0.10), 0.04, LE)               # cushion
    P.box(md, (x_back - 0.25, y, 1.481), (0.40, 0.30, 0.012), IN)                        # insert
    for s in (-1, 1):                                                                       # cushion bolsters
        T.roundbox(md, (x_back - 0.25, y + s * 0.22, 1.475), (0.46, 0.07, 0.06), 0.025, LE)
    ex, ez = _axes(14)
    b = np.array((x_back + 0.07, y, 1.80))
    T.roundbox(md, b, (0.11, 0.50, 0.66), 0.045, LE, ex=ex, ez=ez)                      # back
    P.box(md, b - ex * 0.053, (0.01, 0.30, 0.5), IN, ex=ex, ez=ez)
    for k in range(5):                                                                      # stitched channels
        P.box(md, b - ex * 0.0585 + ez * (-0.2 + k * 0.1), (0.002, 0.30, 0.006), LE, ex=ex, ez=ez)
    for k in range(3):
        P.box(md, (x_back - 0.37 + k * 0.1, y, 1.4875), (0.006, 0.30, 0.002), LE)
    for s in (-1, 1):
        T.roundbox(md, b - ex * 0.04 + np.array((0, s * 0.22, 0)), (0.08, 0.07, 0.58), 0.03, LE, ex=ex, ez=ez)
    T.roundbox(md, b + ez * 0.43 + ex * 0.02, (0.10, 0.30, 0.18), 0.045, LE, ex=ex, ez=ez)  # headrest
    for s in (-1, 1):
        P.box(md, b + ez * 0.34 + ex * 0.02 + np.array((0, s * 0.1, 0)), (0.012, 0.012, 0.06), FR, ex=ex, ez=ez)
    ai = -side
    T.roundbox(md, (x_back - 0.12, y + ai * 0.29, 1.68), (0.32, 0.06, 0.05), 0.022, LE)  # inboard armrest
    P.box(md, (x_back + 0.02, y + ai * 0.29, 1.58), (0.03, 0.03, 0.2), FR)
    for dy in (-0.18, 0.18):                                                                # pan, legs and rails
        P.box(md, (x_back - 0.25, y + dy, 1.255), (0.42, 0.03, 0.25), FR)
        P.box(md, (x_back - 0.25, y + dy, FLOOR_Z + 0.012), (0.9, 0.035, 0.024), FR)


def cabin_seat(md, x_back, y):
    LE, IN, FR = 0, 1, 2
    T.roundbox(md, (x_back - 0.22, y, 1.42), (0.44, 0.44, 0.09), 0.035, LE, seg=1)       # seen from afar: chamfered
    ex, ez = _axes(12)
    b = np.array((x_back + 0.06, y, 1.77))
    T.roundbox(md, b, (0.09, 0.44, 0.62), 0.04, LE, ex=ex, ez=ez, seg=1)
    P.box(md, b - ex * 0.043, (0.008, 0.28, 0.46), IN, ex=ex, ez=ez)
    T.roundbox(md, b + ez * 0.38, (0.09, 0.26, 0.14), 0.04, LE, ex=ex, ez=ez, seg=1)
    for dy in (-0.17, 0.17):
        P.box(md, (x_back - 0.2, y + dy, 1.22), (0.04, 0.03, 0.34), FR)


def build(m):
    md = L.MeshData()
    for y, side in ((-0.43, -1), (0.43, 1)):
        crew_seat(md, 4.38, y, side)  # moved forward with the eye (aircraft.json cockpit.eye x 4.17): head on the rest
    for x in (5.55, 6.35, 7.15, 7.95):
        for y in (-0.42, 0.42):
            cabin_seat(md, x, y)
    return [L.make_object("seats", md, [m["seat"], m["seat_insert"], m["metal"]], 40.0)]
