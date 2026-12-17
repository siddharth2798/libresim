"""c208 cockpit: instrument panel (shaped to the cabin, knee cut-outs, a centre stack down to the pedestal), padded
glareshield, standby instruments, audio panel, switch and circuit-breaker panels, labels and placards. The G1000
bezels are in c208_bezel.py, the moving controls in c208_controls.py and c208_yoke.py.

panel(mats) -> objects. Screens are separate meshes: screen_pfd_l, screen_mfd, screen_pfd_r (and face_sby_* for the
standby dials); screen_spec(name) is their aircraft.json cockpit.screens entry.
"""
import math

import numpy as np

import c208_lib as L
import c208_text as T
from c208_fuselage import tube
from c208_gear import lathe

PX0, PZ0, PZ1, LEAN = 3.56, 1.50, 2.06, 0.055  # panel face: x at the bottom, z range, lean forward at the top
NRM = np.array((PZ1 - PZ0, 0.0, LEAN)) / math.hypot(PZ1 - PZ0, LEAN)   # face normal (toward the pilot)
UP = np.array((-LEAN, 0.0, PZ1 - PZ0)) / math.hypot(PZ1 - PZ0, LEAN)  # up along the face
SCREEN_W, SCREEN_H = 0.208, 0.156
SCREENS = {"pfd_l": (-0.43, 1.86), "mfd": (0.0, 1.86), "pfd_r": (0.43, 1.86)}
SBY = {"sby_asi": (-0.215, 1.95), "sby_ai": (-0.215, 1.86), "sby_alt": (-0.215, 1.77)}
GLARE_Z = 2.075
SWITCH_Z = 1.62   # lower-left switch row centre
HALF_W = 0.775    # panel half width at its face (the cabin's inner skin is about 0.79 there)
TOP_Z = 2.065
LIP_R = 0.021     # glareshield pad radius
CB_Y0, CB_DY, CB_ROWS = 0.235, 0.0275, (1.636, 1.601, 1.566)
CB_NAMES = [["BUS 1", "BUS 2", "STBY", "AVN 1", "AVN 2", "PFD 1", "PFD 2", "MFD", "AHRS 1", "AHRS 2", "ADC 1", "ADC 2", "XPDR"],
            ["COM 1", "COM 2", "NAV 1", "NAV 2", "GPS 1", "GPS 2", "AUDIO", "AP", "AP TRIM", "PITCH", "ROLL", "YAW", "STALL"],
            ["FLAP", "START", "IGN", "FUEL", "BOOST", "PITOT", "STROBE", "BCN", "LAND", "TAXI", "NAV LT", "PANEL", "CABIN"]]
SWITCH_LABELS = ["START", "IGN", "BATT", "GEN", "AVN", "STBY ALT", "BCN", "LAND", "TAXI", "NAV", "STROBE", "PITOT"]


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


def slab(md, mat, mat_edge, depth=0.04, bevel=0.006):
    """The panel: front face, a bevelled rim and the back, over columns y with z from bottom_z(y) to TOP_Z."""
    ys = np.linspace(-HALF_W, HALF_W, 63)
    nz = 12
    front = [[face(y, z, 0.0) for z in np.linspace(bottom_z(y) + bevel, TOP_Z, nz)] for y in ys]
    front[0] = [p + np.array((0, bevel, 0)) for p in front[0]]
    front[-1] = [p - np.array((0, bevel, 0)) for p in front[-1]]
    md.grid(front, None, mat)                                               # normal = y x up = toward the pilot
    back = [[face(y, z, -depth) for z in np.linspace(bottom_z(y), TOP_Z, nz)] for y in ys]
    md.grid(back, None, mat_edge, flip=True)
    rim_f = [col[0] for col in front]                                       # bottom rim, then the two ends
    rim_b = [face(y, bottom_z(y), -bevel) for y in ys]
    md.grid([rim_f, rim_b], None, mat_edge)
    md.grid([[face(y, bottom_z(y), -bevel) for y in ys], [face(y, bottom_z(y), -depth) for y in ys]], None, mat_edge)
    for col, s in ((0, -1), (-1, 1)):
        y = ys[col]
        zs = np.linspace(bottom_z(y), TOP_Z, nz)
        edge = [[front[col][j], face(y + s * bevel, z, -bevel), face(y + s * bevel, z, -depth)] for j, z in enumerate(zs)]
        md.grid(edge, None, mat_edge, flip=(s > 0))


def glareshield(md, mat):
    """Padded hood: top from the windshield base to a round pad over the screens, the pad's underside back to the panel."""
    import c208_shape as S
    ys = np.linspace(-1.0, 1.0, 41)

    def half_w(x, z):
        t = S.theta_for_z(np.array(x), np.array(z))
        return float(S.fuse_point(np.array(x), t, 1.0, 0.05)[1])

    def lip_x(u):
        return PX0 + 0.025 - 0.028 * u ** 4

    top = []                                                                   # rows from the windshield base aft to the pad
    for k, f in enumerate(np.linspace(0.0, 1.0, 8)):
        row = []
        for u in ys:
            xl = lip_x(u)
            x = 3.04 + (xl - 3.04) * f
            z = GLARE_Z + 0.004 - 0.03 * (1.0 - f) + 0.006 * (1.0 - u * u) * f
            row.append((x, u * half_w(x, z), z))
        top.append(row)
    md.grid(top, None, mat)
    pad =[[(lip_x(u) + LIP_R * math.sin(a) - 0.004, u * half_w(lip_x(u), GLARE_Z) * 0.999,
             GLARE_Z - LIP_R + LIP_R * math.cos(a) + 0.006 * (1.0 - u * u)) for a in np.linspace(0.0, math.pi, 9)] for u in ys]
    md.grid(pad, None, mat, flip=True)
    under = []
    for u in ys:                                                               # underside of the pad back to the panel
        p0 = pad[list(ys).index(u)][-1]
        under.append([p0, (PX0 - LEAN * (TOP_Z - PZ0) / (PZ1 - PZ0) - 0.01, p0[1], p0[2] + 0.002)])
    md.grid(under, None, mat, flip=True)


def compass(md, mat_case, mat_face, mat_lbl):
    """Wet compass on the glareshield's centre, in front of the windshield post."""
    c = np.array((3.20, 0.0, GLARE_Z - 0.015))
    box(md, c + (0.03, 0, 0.012), (0.012, 0.02, 0.024), mat_case)
    T.roundbox(md, c + (0.0, 0, 0.045), (0.06, 0.07, 0.055), 0.012, mat_case)
    lathe(md, c + (0.031, 0, 0.045), (1, 0, 0), [(0.022, 0.0), (0.022, 0.002), (0.001, 0.002)], 16, mat_face)
    md.merge(T.labels([("N  3  6  E", c + (0.034, 0, 0.046), 0.006)], mat_lbl, (0, 1.0, 0), (0, 0, 1.0), (1.0, 0, 0)))


def standby(md, mat_bz, mat_key):
    for k, (y, z) in SBY.items():
        lathe(md, face(y, z, 0.0), NRM, [(0.045, 0.0), (0.045, 0.011), (0.040, 0.014), (0.037, 0.012), (0.001, 0.012)], 24,
              mat_bz)
        for a in (0.25, 0.75, 1.25, 1.75):                                     # mounting screws
            s = face(y + 0.039 * math.cos(a * math.pi), z + 0.039 * math.sin(a * math.pi), 0.011)
            lathe(md, s, NRM, [(0.0022, 0.0), (0.0018, 0.0015), (0.001, 0.0016)], 6, mat_key)
    lathe(md, face(-0.215 + 0.035, 1.735, 0.0), NRM, [(0.007, 0.0), (0.007, 0.011), (0.001, 0.011)], 10, mat_key)  # kollsman


def audio_panel(md, BZ, KY, LB):
    """Audio panel under the MFD: two rows of keys, a volume knob and the marker lamps."""
    on_face_round(md, 0.0, 1.665, 0.30, 0.11, 0.022, 0.004, BZ)
    names = [["COM1", "COM2", "COM3", "PA", "SPKR", "MKR"], ["NAV1", "NAV2", "DME", "ADF", "AUX", "MAN SQ"]]
    lbl = []
    for r, zr in enumerate((1.69, 1.655)):
        for i, n in enumerate(names[r]):
            y = -0.105 + i * 0.034
            on_face_round(md, y, zr, 0.026, 0.014, 0.008, 0.002, KY, 0.022)
            lbl.append((n, (y, zr + 0.0125), 0.0042, 0.0225))
    lathe(md, face(0.125, 1.62, 0.022), NRM, [(0.012, 0.0), (0.012, 0.012), (0.009, 0.015), (0.001, 0.015)], 16, KY)
    lbl += [("VOL", (0.099, 1.62), 0.0042, 0.0225), ("AUDIO", (-0.11, 1.622), 0.005, 0.0225)]
    for i in range(3):
        on_face(md, -0.03 + i * 0.03, 1.622, 0.02, 0.008, 0.004, KY, 0.022)
    lbl += [(t, (-0.03 + i * 0.03, 1.6325), 0.0038, 0.0225) for i, t in enumerate(("O", "M", "I"))]
    return lbl


def lower_panels(md, BZ, KY, LB, CB, MT):
    on_face_round(md, -0.42, SWITCH_Z, 0.47, 0.085, 0.012, 0.004, BZ)          # switch panel (lower left)
    lbl = [(t, (-0.62 + i * 0.036, SWITCH_Z + 0.03), 0.0042, 0.0125) for i, t in enumerate(SWITCH_LABELS)]
    lbl += [("ON", (-0.199, SWITCH_Z + 0.012), 0.0036, 0.0125), ("OFF", (-0.199, SWITCH_Z - 0.012), 0.0036, 0.0125)]
    lbl += [("MOTOR", (-0.62, SWITCH_Z - 0.033), 0.0036, 0.0125)]
    on_face_round(md, 0.405, 1.61, 0.375, 0.115, 0.012, 0.004, BZ)           # circuit breakers (lower right)
    for r, z in enumerate(CB_ROWS):
        for i, name in enumerate(CB_NAMES[r]):
            y = CB_Y0 + i * CB_DY
            c = face(y, z - 0.004, 0.012)
            lathe(md, c, NRM, [(0.0058, 0.0), (0.0058, 0.002), (0.0042, 0.003), (0.0042, 0.009), (0.0036, 0.0105),
                               (0.001, 0.0105)], 8, CB)
            lathe(md, c + NRM * 0.0065, NRM, [(0.0044, 0.0), (0.0044, 0.0018), (0.001, 0.0018)], 8, MT)  # white collar
            lbl.append((name, (y, z + 0.0115), 0.0033, 0.0125))
    lbl.append(("CIRCUIT BREAKERS  ·  PULL OFF", (0.405, 1.6595), 0.0042, 0.0125))
    return lbl


def lower_centre(md, BZ, KY, CB, MT):
    """Between the knees, above the pedestal: cabin heat and defrost push-pull knobs, the standby battery switch under
    its guard, the ELT switch and the hour meter (static)."""
    lbl = []
    for i, t in enumerate(("CABIN HEAT", "MIXING AIR", "DEFROST", "FWD CABIN")):
        y = -0.165 + i * 0.062
        c = face(y, 1.455, 0.0)
        lathe(md, c, NRM, [(0.007, 0.0), (0.007, 0.008), (0.004, 0.01), (0.004, 0.018)], 10, MT)
        lathe(md, c + NRM * 0.018, NRM, [(0.011, 0.0), (0.011, 0.006), (0.009, 0.009), (0.001, 0.01)], 14, CB)
        lbl.append((t, (y, 1.476), 0.0042, 0.0004))
    lbl.append(("PULL ON", (-0.072, 1.433), 0.0038, 0.0004))
    on_face_round(md, -0.11, 1.535, 0.09, 0.05, 0.01, 0.003, BZ)                   # STBY BATT / ELT plate
    for y, t in ((-0.135, "STBY BATT"), (-0.085, "ELT")):
        c = face(y, 1.53, 0.01)
        lathe(md, c, NRM, [(0.0058, 0.0), (0.0058, 0.003), (0.001, 0.004)], 6, MT)
        tube(md, [c, c + NRM * 0.02 + UP * 0.004], 0.0025, MT, n=6)
        lbl.append((t, (y, 1.552), 0.0036, 0.0104))
    box(md, face(-0.135, 1.53, 0.02), (0.016, 0.024, 0.032), CB, ex=(0, 1, 0), ey=UP, ez=NRM)  # red-striped guard
    on_face_round(md, 0.065, 1.535, 0.05, 0.022, 0.008, 0.002, BZ)                 # hour meter
    on_face(md, 0.065, 1.535, 0.036, 0.011, 0.001, KY, 0.008)
    lbl += [("0 1 2 3 4 . 7", (0.065, 1.535), 0.0055, 0.0092), ("HOURS", (0.065, 1.552), 0.0036, 0.0004)]
    return lbl


def placards(BZ):
    return [("MAX OPERATING SPEED 175 KIAS", (0.0, 1.735), 0.0058, 0.0004),
            ("MANEUVERING SPEED 148 KIAS", (0.0, 1.725), 0.0045, 0.0004),
            ("FLIGHT IN KNOWN ICING PROHIBITED", (-0.61, 1.692), 0.0045, 0.0004),
            ("STANDBY", (-0.215, 1.71), 0.005, 0.0004),
            ("PARK BRAKE", (-0.62, 1.493), 0.0042, 0.0004), ("PULL ON", (-0.62, 1.483), 0.0036, 0.0004),
            ("INERT SEP", (-0.715, 1.565), 0.0042, 0.0004), ("PULL BYPASS", (-0.715, 1.555), 0.0036, 0.0004)]


def panel(m):
    md = L.MeshData()
    PN, GL, BZ, KY, LB, CB, MT, ED = range(8)
    slab(md, PN, ED)
    glareshield(md, GL)
    compass(md, BZ, LB, BZ)
    standby(md, BZ, KY)
    lbl = audio_panel(md, BZ, KY, LB) + lower_panels(md, BZ, KY, LB, CB, MT) + lower_centre(md, BZ, KY, CB, MT) + placards(BZ)
    md.merge(T.panel_labels(lbl, LB))
    mats = [m["panel"], m["glare"], m["bezel"], m["key"], m["label"], m["black"], m["knob_white"], m["panel_edge"]]
    obs = [L.make_object("panel", md, mats, 40.0)]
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
        c = face(y, z, 0.013)
        ids = [md.vert(c + 0.037 * (math.cos(t) * np.array((0, 1, 0)) + math.sin(t) * UP)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]]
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
