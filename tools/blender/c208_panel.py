"""c208 cockpit: instrument panel (light grey, shaped to the cabin under the wraparound glareshield, knee cut-outs, a
centre stack down to the pedestal), standby instruments at the far left, the vertical audio key strip between the two
displays, the co-pilot side's annunciators and clock, labels and placards. Glareshield, centre post and compass:
c208_glare.py; the pilot's side-wall breaker group: c208_sidewall.py (objects of their own); G1000 bezels: c208_bezel.py;
moving controls: c208_controls.py, c208_yoke.py, c208_afcs.py and the overhead switch console c208_overhead.py.

panel(mats) -> objects. Screens are separate meshes: screen_pfd_l, screen_mfd (and face_sby_* for the standby dials);
screen_spec(name) is their aircraft.json cockpit.screens entry.
"""
import math

import numpy as np

import c208_glare as G
import c208_lib as L
import c208_sidewall as SW
import c208_text as T
from c208_fuselage import tube
from c208_lib import lathe

PX0, PZ0, PZ1, LEAN = 3.56, 1.50, 2.06, 0.055  # panel face: x at the bottom, z range, lean forward at the top
NRM = np.array((PZ1 - PZ0, 0.0, LEAN)) / math.hypot(PZ1 - PZ0, LEAN)   # face normal (toward the pilot)
UP = np.array((-LEAN, 0.0, PZ1 - PZ0)) / math.hypot(PZ1 - PZ0, LEAN)  # up along the face
SCREEN_W, SCREEN_H = 0.208, 0.156
SCREENS = {"pfd_l": (-0.215, 1.94), "mfd": (0.215, 1.94)}               # PFD left of centre, MFD right of it
SBY_Y, SBY_R = -0.425, 0.032                                              # standby column, 3 in class dial face radius
SBY = {"sby_asi": (SBY_Y, 2.017), "sby_ai": (SBY_Y, 1.94), "sby_alt": (SBY_Y, 1.863)}  # the stack spans the PFD bezel
AUDIO = (0.0, 1.94)                                                       # the audio panel's key strip (radios spot)
GLARE_Z = 2.105    # glareshield lip centreline: 5 cm over the display bezels (the CESSNA plate and annunciators
                   # between), 8 cm under the windshield's lower edge (2.19)
HEAT = (-0.165, 1.455)                                                    # CABIN HEAT knob, the first of four in a row
KNOB = [(0.011, 0.0), (0.011, 0.006), (0.009, 0.009), (0.001, 0.01)]       # their black heads: radius, height
HALF_W = 0.775    # panel half width at its face (the cabin's inner skin is about 0.79 there)


def face(y, z, out=0.0):
    """Point on the panel face at (y, z), pushed `out` metres toward the pilot."""
    return np.array((PX0 - LEAN * (z - PZ0) / (PZ1 - PZ0), y, z)) + NRM * out


def box(md, c, size, mat, ex=(1, 0, 0), ey=(0, 1, 0), ez=(0, 0, 1)):
    c, ex, ey, ez = (np.asarray(v, float) for v in (c, ex, ey, ez))
    h = np.asarray(size, float) / 2
    p = {(i, j, k): md.vert(c + i * h[0] * ex + j * h[1] * ey + k * h[2] * ez) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
    for q in ([(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], [(-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1)],
              [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)], [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)],
              [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)], [(1, -1, -1), (1, -1, 1), (-1, -1, 1), (-1, -1, -1)]):
        md.face([p[k] for k in q], None, mat)


def on_face(md, y, z, w, h, d, mat, out=0.0):
    """A box lying on the panel face: w wide (y), h tall (along the face), d deep (toward the pilot)."""
    box(md, face(y, z, out + d / 2), (w, h, d), mat, ex=(0, 1, 0), ey=UP, ez=NRM)


def on_face_round(md, y, z, w, h, d, r, mat, out=0.0):
    """on_face with rounded edges (r)."""
    T.roundbox(md, face(y, z, out + d / 2), (w, h, d), r, mat, ex=(0, 1, 0), ey=UP, ez=NRM)


def sphere(md, c, r, mat, n=10):
    lathe(md, c, (0, 0, 1), [(max(r * math.sin(a), 0.001), -r * math.cos(a)) for a in np.linspace(0, math.pi, 7)], n, mat)


def _blend(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return a + (b - a) * (0.5 - 0.5 * math.cos(math.pi * t))


def bottom_z(y):
    """Lower edge of the panel: down to the pedestal in the middle, knee cut-outs in front of each seat, lower again
    at the sides (where the parking brake and inertial separator handles hang)."""
    a = abs(y)
    if a < 0.30:
        return _blend(1.40, 1.50, (a - 0.21) / 0.09)
    return _blend(1.50, 1.44, (a - 0.56) / 0.06)


def top_z(y):
    """Upper edge of the panel: under the glareshield roll, which wraps down at both ends."""
    return G.rim_z(y)


def slab(md, mat, mat_edge, depth=0.04, bevel=0.006):
    """The panel: front face, a bevelled rim and the back, over columns y with z from bottom_z(y) to top_z(y)."""
    ys = np.linspace(-HALF_W, HALF_W, 63)
    nz = 12
    front = [[face(y, z, 0.0) for z in np.linspace(bottom_z(y) + bevel, top_z(y), nz)] for y in ys]
    front[0] = [p + np.array((0, bevel, 0)) for p in front[0]]
    front[-1] = [p - np.array((0, bevel, 0)) for p in front[-1]]
    md.grid(front, None, mat)                                               # normal = y x up = toward the pilot
    back = [[face(y, z, -depth) for z in np.linspace(bottom_z(y), top_z(y), nz)] for y in ys]
    md.grid(back, None, mat_edge, flip=True)
    rim_f = [col[0] for col in front]                                       # bottom rim, then the two ends
    rim_b = [face(y, bottom_z(y), -bevel) for y in ys]
    md.grid([rim_f, rim_b], None, mat_edge)
    md.grid([[face(y, bottom_z(y), -bevel) for y in ys], [face(y, bottom_z(y), -depth) for y in ys]], None, mat_edge)
    for col, s in ((0, -1), (-1, 1)):
        y = ys[col]
        zs = np.linspace(bottom_z(y), top_z(y), nz)
        edge = [[front[col][j], face(y + s * bevel, z, -bevel), face(y + s * bevel, z, -depth)] for j, z in enumerate(zs)]
        md.grid(edge, None, mat_edge, flip=(s > 0))


def standby(md, BZ, KY):
    """Three small round standby instruments (airspeed, attitude, altimeter) left of the PFD."""
    r = SBY_R
    for k, (y, z) in SBY.items():
        lathe(md, face(y, z, 0.0), NRM, [(r + 0.006, 0.0), (r + 0.006, 0.009), (r + 0.002, 0.012), (r, 0.011), (0.001, 0.011)],
              22, BZ)
        for a in (0.25, 0.75, 1.25, 1.75):                                     # mounting screws
            s = face(y + (r + 0.002) * math.cos(a * math.pi), z + (r + 0.002) * math.sin(a * math.pi), 0.009)
            lathe(md, s, NRM, [(0.0018, 0.0), (0.0015, 0.0012), (0.001, 0.0013)], 6, KY)
    kollsman = face(SBY_Y + 0.031, SBY["sby_alt"][1] - 0.033, 0.0)
    lathe(md, kollsman, NRM, [(0.005, 0.0), (0.005, 0.009), (0.001, 0.009)], 8, KY)


def audio_panel(md, BZ, KY):
    """Audio panel between the displays: a vertical strip of keys in two columns, the volume knob at its foot."""
    y0, z0 = AUDIO
    on_face_round(md, y0, z0, 0.062, 0.215, 0.022, 0.004, BZ)
    names = ["COM1", "COM2", "COM3", "C1/2", "PA", "SPKR", "MKR", "HI", "NAV1", "NAV2", "DME", "ADF", "AUX", "MAN", "PLT",
             "CPLT"]
    lbl = [("AUDIO", (y0, z0 + 0.097), 0.0045, 0.0225)]
    for i, n in enumerate(names):
        y, z = y0 + (-0.0145 if i % 2 == 0 else 0.0145), z0 + 0.074 - (i // 2) * 0.0205
        on_face_round(md, y, z, 0.022, 0.011, 0.007, 0.002, KY, 0.022)
        lbl.append((n, (y, z + 0.0095), 0.0032, 0.0225))
    lathe(md, face(y0, z0 - 0.088, 0.022), NRM, [(0.010, 0.0), (0.010, 0.011), (0.008, 0.014), (0.001, 0.014)], 14, KY)
    lbl.append(("VOL", (y0 - 0.021, z0 - 0.088), 0.0034, 0.0225))
    return lbl


def copilot_side(md, BZ, KY, CB, MT):
    """Right of the MFD: a plain panel with a small annunciator block and a clock."""
    lbl = []
    on_face_round(md, 0.455, 2.015, 0.075, 0.05, 0.006, 0.003, BZ)
    for i, t in enumerate(("GEN OFF", "VOLTS", "FUEL SEL", "STBY ALT")):
        y, z = 0.437 + (i % 2) * 0.036, 2.027 - (i // 2) * 0.024
        on_face(md, y, z, 0.03, 0.012, 0.003, CB, 0.006)
        lbl.append((t, (y, z), 0.003, 0.0095))
    c = face(0.565, 2.015, 0.0)                                               # clock
    lathe(md, c, NRM, [(0.026, 0.0), (0.026, 0.008), (0.022, 0.01), (0.021, 0.009), (0.001, 0.009)], 20, BZ)
    for k in range(12):
        a = k * math.pi / 6
        box(md, c + NRM * 0.0095 + 0.017 * (math.cos(a) * np.array((0, 1.0, 0)) + math.sin(a) * UP), (0.002, 0.004, 0.001), MT,
            ex=(0, 1, 0), ey=UP, ez=NRM)
    tube(md, [c + NRM * 0.01, c + NRM * 0.01 + UP * 0.013], 0.0012, MT, n=4)
    tube(md, [c + NRM * 0.0105, c + NRM * 0.0105 + np.array((0, 0.009, 0)) - UP * 0.004], 0.0012, MT, n=4)
    lbl.append(("CLOCK", (0.565, 2.052), 0.0036, 0.0004))
    on_face_round(md, -0.53, 1.94, 0.05, 0.13, 0.008, 0.003, BZ)             # test buttons, pilot's far left
    for i, t in enumerate(("ANN", "STALL", "FIRE", "LAMP")):
        z = 1.985 - i * 0.03
        lathe(md, face(-0.53, z, 0.008), NRM, [(0.0065, 0.0), (0.0065, 0.004), (0.001, 0.005)], 10, KY)
        lbl.append((t, (-0.53, z + 0.012), 0.0034, 0.0084))
    lbl.append(("TEST", (-0.53, 2.015), 0.0038, 0.0084))
    return lbl


def top_strip(md, BZ, KY, RD):
    """Under the glareshield: the CESSNA name plate over the PFD and the annunciator strip over the audio panel."""
    on_face_round(md, -0.29, 2.063, 0.07, 0.018, 0.004, 0.002, BZ)
    on_face_round(md, 0.06, 2.063, 0.15, 0.02, 0.006, 0.003, BZ)
    lbl = [("CESSNA", (-0.29, 2.063), 0.0085, 0.0044)]
    for i, t in enumerate(("WARN", "CAUT", "FIRE", "STBY", "XFR", "AP")):
        y = 0.0 + i * 0.024
        on_face(md, y, 2.063, 0.018, 0.011, 0.003, RD if i < 3 else KY, 0.006)
        lbl.append((t, (y, 2.063), 0.0028, 0.0095))
    return lbl


def lower_centre(md, BZ, KY, CB, MT, RD):
    """Between the knees, above the pedestal: cabin heat and defrost push-pull knobs, the standby battery switch under
    its guard, the ELT switch and the hour meter (static). CABIN HEAT has only its bushing here: the knob moves
    (c208_controls.heat_knob)."""
    lbl = []
    for i, t in enumerate(("CABIN HEAT", "MIXING AIR", "DEFROST", "FWD CABIN")):
        y = HEAT[0] + i * 0.062
        c = face(y, HEAT[1], 0.0)
        lathe(md, c, NRM, [(0.007, 0.0), (0.007, 0.008), (0.004, 0.01), (0.004, 0.018) if i else (0.001, 0.0101)], 10, MT)
        if i:
            lathe(md, c + NRM * 0.018, NRM, KNOB, 14, CB)
        lbl.append((t, (y, 1.476), 0.0042, 0.0004))
    lbl.append(("PULL ON", (-0.072, 1.433), 0.0038, 0.0004))
    on_face_round(md, -0.11, 1.555, 0.09, 0.05, 0.01, 0.003, BZ)                   # STBY BATT / ELT plate
    for y, t in ((-0.135, "STBY BATT"), (-0.085, "ELT")):
        c = face(y, 1.55, 0.01)
        lathe(md, c, NRM, [(0.0058, 0.0), (0.0058, 0.003), (0.001, 0.004)], 6, MT)
        tube(md, [c, c + NRM * 0.02 + UP * 0.004], 0.0025, MT, n=6)
        lbl.append((t, (y, 1.572), 0.0036, 0.0104))
    box(md, face(-0.135, 1.55, 0.02), (0.016, 0.024, 0.032), RD, ex=(0, 1, 0), ey=UP, ez=NRM)  # red guard
    on_face_round(md, 0.065, 1.555, 0.05, 0.022, 0.008, 0.002, BZ)                 # hour meter
    on_face(md, 0.065, 1.555, 0.036, 0.011, 0.001, KY, 0.008)
    lbl += [("0 1 2 3 4 . 7", (0.065, 1.555), 0.0055, 0.0092), ("HOURS", (0.065, 1.572), 0.0036, 0.0004)]
    return lbl


def lower_left(md, BZ, MT):
    """Under the standby column, left of the pilot's yoke: a small plate of static toggle switches (as the real
    panel's lower-left switch group; no system behind them)."""
    on_face_round(md, -0.535, 1.775, 0.135, 0.05, 0.008, 0.003, BZ)
    lbl = []
    for i, t in enumerate(("STBY PWR", "EMER BUS", "ALT STATIC", "FUEL TEST")):
        y = -0.585 + i * 0.033
        c = face(y, 1.768, 0.008)
        lathe(md, c, NRM, [(0.0045, 0.0), (0.0045, 0.003), (0.001, 0.004)], 6, MT)
        tube(md, [c, c + NRM * 0.016 + UP * 0.004], 0.0021, MT, n=6)
        lbl.append((t, (y, 1.788), 0.0027, 0.0084))
    return lbl


def placards():
    return [("MAX OPERATING SPEED 175 KIAS", (0.285, 1.817), 0.0052, 0.0004),
            ("MANEUVERING SPEED 148 KIAS", (0.285, 1.807), 0.0042, 0.0004),
            ("FLIGHT IN KNOWN ICING PROHIBITED", (-0.61, 1.70), 0.0045, 0.0004),
            ("STBY", (SBY_Y - 0.012, SBY["sby_alt"][1] - 0.048), 0.0045, 0.0004),
            ("PARK BRAKE", (-0.62, 1.493), 0.0042, 0.0004), ("PULL ON", (-0.62, 1.483), 0.0036, 0.0004),
            ("INERT SEP", (-0.715, 1.565), 0.0042, 0.0004), ("PULL BYPASS", (-0.715, 1.555), 0.0036, 0.0004)]


def panel(m):
    md = L.MeshData()
    PN, GL, BZ, KY, LB, CB, MT, ED, RD = range(9)
    slab(md, PN, ED)
    standby(md, BZ, KY)
    lbl = audio_panel(md, BZ, KY) + copilot_side(md, BZ, KY, CB, MT) + top_strip(md, BZ, KY, RD)
    lbl += lower_centre(md, BZ, KY, CB, MT, RD) + lower_left(md, BZ, MT) + placards()
    md.merge(T.panel_labels([t for t in lbl if t[3] > 0.0005], LB))          # white on the dark plates
    md.merge(T.panel_labels([t for t in lbl if t[3] <= 0.0005], CB))         # black on the grey panel
    mats = [m["panel"], m["glare"], m["bezel"], m["key"], m["label"], m["black"], m["knob_white"], m["panel_edge"],
            m["knob_red"]]
    obs = [L.make_object("panel", md, mats, 40.0)]
    # Glareshield, post and compass, and the side-wall breakers, are objects of their own: "panel" (cockpit.panel_mesh)
    # is the face the game lifts the standby gauge quads clear of (aircraft/common/cockpit.gd), and the glareshield
    # roll or the side wall standing 10-17 cm aft of it pushed them towards the eye, where they drew below their dials.
    for name, build in (("glareshield", lambda d: G.build(d, GL, BZ, LB, CB)),
                        ("side_breakers", lambda d: SW.build(d, BZ, KY, LB, CB, MT))):
        md = L.MeshData()
        build(md)
        obs.append(L.make_object(name, md, mats, 40.0))
    for k, (y, z) in SCREENS.items():                                         # the glass displays (drawn by the game)
        md = L.MeshData()
        c = face(y, z, 0.0285)
        ex, ey = np.array((0, 1.0, 0)), UP
        q = [c - ex * SCREEN_W / 2 - ey * SCREEN_H / 2, c + ex * SCREEN_W / 2 - ey * SCREEN_H / 2,
             c + ex * SCREEN_W / 2 + ey * SCREEN_H / 2, c - ex * SCREEN_W / 2 + ey * SCREEN_H / 2]
        md.face([md.vert(p) for p in q], [(0, 0), (1, 0), (1, 1), (0, 1)], 0)
        obs.append(L.make_object("screen_" + k, md, [m["screen"]], None))
    for k, (y, z) in SBY.items():
        md = L.MeshData()
        c = face(y, z, 0.0115)
        ids = [md.vert(c + SBY_R * (math.cos(t) * np.array((0, 1, 0)) + math.sin(t) * UP)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]]
        cc = md.vert(c)
        for i in range(len(ids)):
            md.face([ids[i], ids[(i + 1) % len(ids)], cc], None, 0)
        obs.append(L.make_object("face_" + k, md, [m["screen"]], None))
    return obs


def screen_spec(k):
    y, z = SCREENS[k]
    c = face(y, z, 0.0285)
    return {"centre": [round(float(v), 4) for v in c], "width": SCREEN_W, "height": SCREEN_H, "u_dir": [0.0, 1.0, 0.0],
            "v_dir": [round(float(v), 4) for v in UP], "normal": [round(float(v), 4) for v in NRM]}
