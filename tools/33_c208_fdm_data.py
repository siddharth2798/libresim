#!/usr/bin/env python3
"""Flight-model data of the Cessna 208B Grand Caravan EX (aircraft id c208), derived here, not converted from any model.

1. game/aircraft/c208/aero.json: the C172 coefficient set (tools/c208_base_aero.json, JSBSim form, nondimensional)
   carried over to the Caravan geometry (metrics in config.json) with these changes, each documented in the file's _doc:
   higher aspect ratio (9.71 vs 7.37: induced part of CDwbh x 7.37 / 9.71, lift slope x 1.067), wing incidence (CL0),
   a clean CLmax tuned to the 78 KIAS stall, the cargo pod (CDpod), Fowler flaps (CLDf / CDDf / Cmdf, tuned to the
   61 KCAS full-flap stall) and the larger tail volume (pitch damping, elevator power).
2. game/aircraft/c208/config.json engines[0].propeller C_THRUST / C_POWER: thrust and power coefficients of a governed,
   reversible 4-blade propeller vs advance ratio J = V / (n D) (rows) and blade angle at 0.75 R in degrees (cols),
   from a blade-element / momentum (BEMT) strip model of a generic 4-blade aluminium propeller of the McCauley size
   (2.59 m = 102 in, McCauley 4HFR34C778 per EASA TCDS; ~0.19 m chord, 40 deg linear twist). Per radial station:
     inflow angle phi = atan((V + v) / (Omega r)), section angle of attack = beta(r) - phi,
     thin cambered section: cl = cl0 + a alpha up to stall, blended to a flat plate (2 sin a cos a) beyond, cd = cd0 + k cl^2
     (+ 1.2 sin^2 a past stall); momentum dT = 4 pi r rho F |V + v| v dr (Prandtl tip loss F), solved by bisection
     against the blade force; windmilling / reverse: the momentum term is held at the turbulent-wake bound (v >= -V / 2).
   Swirl and compressibility are left out; game/fdm/propeller_governed.gd applies a tip-Mach factor (CT_MACH / CP_MACH).

Run: tools/.venv/bin/python tools/33_c208_fdm_data.py   (pure Python, a few seconds; rewrites both files)
"""
import copy
import json
import math
from pathlib import Path

import c208_handling  # roll control and the slipstream on the tail (tools/c208_handling.py)

ROOT = Path(__file__).resolve().parent.parent
# The C172 set as it was when the Caravan was fitted to its own handbook. The C172's live file has since been refitted to the
# C172's handbook (drag, climb), which must not move the Caravan.
C172_AERO = ROOT / "tools" / "c208_base_aero.json"
AERO = ROOT / "game" / "aircraft" / "c208" / "aero.json"
CONFIG = ROOT / "game" / "aircraft" / "c208" / "config.json"

# --- aerodynamics -------------------------------------------------------------------------------------------------
AR_C172 = 10.91184 ** 2 / 16.16512896
AR_C208 = 15.88 ** 2 / 25.96
K_INDUCED = AR_C172 / AR_C208  # induced drag ~ 1 / AR
K_SLOPE = (AR_C208 / (2.0 + math.sqrt(AR_C208 ** 2 + 4.0))) / (AR_C172 / (2.0 + math.sqrt(AR_C172 ** 2 + 4.0)))
# Clean wing only: the glide with the propeller feathered (POH Fig 3-1: 42.1 to 43.5 nm from 20,000 ft with the pod, 13.0 : 1
# at 95 KIAS; 37.5 nm = 11.4 : 1 was a misreading) needs CD 0.079 at CL 1.02, a span efficiency near 0.75; the C172 table gave
# 0.62. The flapped columns stay: they carry the POH take-off and landing distances.
K_CLEAN = 0.80
K_CLEAN_FADE = (0.15, 0.24)  # rad: up to the glide; toward the stall the wing's drag rises back to the full value (deceleration,
#   stall warning margin and spin entry: tests/test_c208_stalls.gd)
CL0_C172 = 0.25
CL0 = 0.30  # wing incidence about 2.6 deg (C172 1.5 deg)
CLMAX_K = 0.985  # the clean stall: ~78 KIAS at 3,995 kg
CD0 = 0.0240  # airframe, fixed gear with fairings, struts: the 208B POH cruise tables at their torque (Fig 5-19)
CD_POD = 0.0070  # cargo pod (EX standard)
FLAP_DEG = [0.0, 10.0, 20.0, 30.0]
CL_FLAP = [0.0, 0.36, 0.68, 0.98]  # Fowler: lift increment at a given alpha (approach, flare)
# A flapped wing stalls at a lower alpha, so its CLmax gain is less than its lift gain at low alpha (Raymer 12.6:
# Fowler / slotted flaps dCLmax about 0.8-0.9 of the section dCl). The increment fades between FLAP_FADE_ALPHA[0]
# and [1] (rad) to CL_FLAP x FLAP_STALL_K: nothing changes below 12 deg (the approach, the flare, the light-weight
# stall the elevator holds at about 11 deg). 10 and 20 deg already match POH Fig 5-6 (69 / 63 KCAS); FULL needed less
# CLmax: 0.98 everywhere flew 57.6 / 58.0 KCAS at the aft / forward CG against the POH's 60 / 61 (forward CG -4.9 %).
FLAP_FADE_ALPHA = [0.21, 0.28]
FLAP_STALL_K = [1.0, 1.0, 1.0, 0.65]
# Stall warning (fdm/stall_warning, Aero.stall_warning_alpha): the alpha per flap setting at which CL is the stall CL /
# (1 + about 5 kt / Vs)^2, so the horn comes 5-10 kt above the stall (FAR 23.207(c): at least 5 kt) once the dynamic
# entry is added; the leading-edge vane sees the flapped wing's earlier stall, so the angle falls with flap. Flaps 10:
# 0.19 (0.20 gave 4.8 kt once Cmdf made flaps 10 pitch-neutral; tests/test_c208_stalls.gd).
STALL_WARN_ALPHA = [0.215, 0.188, 0.15, 0.10]
# 20 deg: the POH take-off distances to 50 ft; 30 deg: the POH short-field landing air distance (50 ft to touchdown
# needs (D - T) / W about 0.17 on average, an L/D near 6 with full flaps)
CD_FLAP = [0.0, 0.010, 0.030, 0.14]
# Cmdf: the Fowler flaps' nose-down moment (aft centre of pressure; the tail's download from the flaps' downwash is in
# the same term). Pilots find "virtually no pitch change" with flap (AvWeb, Used Aircraft Guide: Cessna Caravan); the
# C172-like [0, -0.075, -0.125, -0.165] left the extra lift to pitch the nose up: at 100 KCAS the elevator moved 1.7 /
# 4.1 / 5.9 deg nose-down for 10 / 20 / 30 deg, and flaps 10 hands-off ballooned 8 deg of pitch and 214 ft. Full flap
# keeps the old -0.165: the POH's forward-CG full-flap stall rows (Fig 5-6; 6,250 lb 51 KCAS, 8,750 lb 61 KCAS) are
# elevator-limited, and -0.17 to -0.34 there moved them 3 to 4 kt out of tolerance (the full-flap trim change with flap
# is not in a pilot report). Checked by tests/test_c208_handling.gd (trim change with flap), test_c208_cards_air.gd and
# test_c208_stalls.gd.
CM_FLAP = [0.0, -0.12, -0.24, -0.165]
# Roll control (ClDa, Cnda) and the slipstream on the tail's download (Cmslip): tools/c208_handling.py.
# Pitch damping and elevator power scale with the horizontal tail volume Sh lh / (S c): Caravan 6.5 m2 (70 sq ft,
# FGAddon Cessna-208B) x 6.59 m / (25.96 x 1.687) = 0.98, C172 about 3.2 m2 x 4.79 / (16.17 x 1.49) = 0.64.
K_TAIL = 1.5
# Fin volume Sv lv / (S b): Caravan 3.71 m2 x 6.34 m / (25.96 x 15.88) = 0.057 (FGAddon Cessna-208B geometry), C172
# 1.67 x 4.6 / (16.17 x 10.91) = 0.0435: the directional derivatives scale by the ratio.
K_FIN = 1.31


def smoothstep(a: float, b: float, x: float) -> float:
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def find(axis: list, name: str) -> dict:
    return next(t for t in axis if t["name"] == name)


def table_of(f: dict) -> dict:
    return next(a["table"] for a in f["f"]["args"] if isinstance(a, dict) and "table" in a)


def set_const(f: dict, old: float, new: float) -> None:
    args = f["f"]["args"]
    i = next(k for k, a in enumerate(args) if isinstance(a, (int, float)) and abs(a - old) < 1e-9)
    args[i] = new


def aero() -> dict:
    a = json.loads(C172_AERO.read_text())
    out = copy.deepcopy(a)
    ax = out["axes"]
    drag, lift, pitch = ax["DRAG"], ax["LIFT"], ax["PITCH"]
    set_const(find(drag, "aero/coefficient/CDo"), 0.027, CD0)
    pod = copy.deepcopy(find(drag, "aero/coefficient/CDo"))
    pod["name"] = "aero/coefficient/CDpod"
    set_const(pod, CD0, CD_POD)
    drag.insert(1, pod)
    cddf = find(drag, "aero/coefficient/CDDf")
    t = table_of(cddf)
    t["data"] = [[v] for v in CD_FLAP]
    # the Fowler flap's increment is mostly profile drag: ground effect (kCDge) only reduces the induced part (CDwbh)
    cddf["f"]["args"] = [a for a in cddf["f"]["args"] if a != {"p": "aero/function/kCDge"}]
    t = table_of(find(drag, "aero/coefficient/CDwbh"))
    t["data"] = [[round(v * K_INDUCED * (K_CLEAN + (1.0 - K_CLEAN) * smoothstep(*K_CLEAN_FADE, al) if i == 0 else 1.0), 5)
                  for i, v in enumerate(row)] for al, row in zip(t["rows"], t["data"])]
    t = table_of(find(lift, "aero/coefficient/CLwbh"))
    t["data"] = [[round((CL0 + (v - CL0_C172) * K_SLOPE) * (1.0 + (CLMAX_K - 1.0) * smoothstep(0.10, 0.26, al)), 4)
                  for v in row] for al, row in zip(t["rows"], t["data"])]
    t = table_of(find(lift, "aero/coefficient/CLDf"))  # alpha x flap: the increment fades near the stall
    t["row"], t["col"] = "aero/alpha-rad", "fcs/flap-pos-deg"
    t["rows"], t["cols"] = FLAP_FADE_ALPHA, FLAP_DEG
    t["data"] = [CL_FLAP, [round(v * k, 4) for v, k in zip(CL_FLAP, FLAP_STALL_K)]]
    t = table_of(find(pitch, "aero/coefficient/Cmdf"))
    t["data"] = [[v] for v in CM_FLAP]
    for name, old in [("aero/coefficient/Cmq", -12.4), ("aero/coefficient/Cmadot", -7.27), ("aero/coefficient/Cmde", -1.122)]:
        set_const(find(pitch, name), old, round(old * K_TAIL, 4))
    yaw = ax["YAW"]
    for name, old in [("aero/coefficient/Cnr", -0.0937), ("aero/coefficient/Cndr", -0.043)]:
        set_const(find(yaw, name), old, round(old * K_FIN, 4))
    t = table_of(find(yaw, "aero/coefficient/Cnb"))
    t["data"] = [[round(v * K_FIN, 4) for v in row] for row in t["data"]]
    handling_doc = c208_handling.apply(ax, find, FLAP_DEG)
    doc = {
        "aircraft": "Cessna 208B Grand Caravan EX (libresim c208). JSBSim-form coefficients (psf, ft, rad; forces lbf, moments lbf ft); "
                    "metrics (wing area, span, chord) come from config.json.",
        "origin": "Derived by tools/33_c208_fdm_data.py from the C172 set (aircraft/c172/aero.json): nondimensional coefficients carried "
                  "over to the Caravan geometry, then these changes. Not converted from any Caravan model.",
        "CDo": f"{CD0} airframe, struts, faired fixed gear (C172 0.027), set by the 208B POH cruise tables flown at their "
               "torque (Fig 5-19: 168 KTAS at 2,000 ft / 1,865 ft-lb, 170 at 10,000 ft / 1,580, 167 at 18,000 ft / 1,361).",
        "CDpod": f"{CD_POD} cargo pod (standard on the EX; FGAddon Cessna-208B uses +0.005, the POH's pod / no-pod cruise "
                 "difference, about 9 KTAS at 10,000 ft, suggests about 0.007).",
        "CDwbh": f"C172 table x {K_INDUCED:.3f} (= AR 7.37 / 9.71: induced drag); flaps up also x {K_CLEAN} below the stall: the feathered glide, "
                 "13.0 : 1 at 95 KIAS (POH Fig 3-1).",
        "CLwbh": f"CL0 {CL0} (incidence), slope x {K_SLOPE:.3f} (aspect ratio), top x {CLMAX_K}: POH Fig 5-6 clean stall "
                 "78 KCAS at 8,750 lb.",
        "flaps": f"Fowler flaps UP / 10 / 20 / 30: CLDf {CL_FLAP} up to alpha {FLAP_FADE_ALPHA[0]} rad, x {FLAP_STALL_K} "
                 f"from {FLAP_FADE_ALPHA[1]} rad (a flapped wing stalls at a lower alpha: POH Fig 5-6 stalls 78 / 69 / 63 / 60 "
                 "KCAS aft CG, FULL 61 forward CG), "
                 f"CDDf {CD_FLAP} (20 deg: POH take-off distance to 50 ft; 30 deg: POH short-field landing air distance, "
                 f"an L/D near 6 with full flaps; not reduced by ground effect, it is profile drag), Cmdf {CM_FLAP} "
                 "(\"virtually no pitch change\" with flap, AvWeb; full flap bounded by the forward-CG stall).",
        "tail": f"Cmq, Cmadot, Cmde x {K_TAIL} (horizontal tail volume 0.98 vs the C172's 0.64; the elevator still stalls "
                f"the wing with full flaps at the forward CG limit, as the POH's forward-CG stall row needs). Cnb, Cnr, Cndr "
                f"x {K_FIN} (fin volume 0.057 vs 0.0435). Other roll and yaw derivatives: the C172's (nondimensional).",
        **handling_doc,
        "targets": "docs/C208-DATA.md (sources, every number); checked by tests/test_c208_performance.gd, "
                   "test_c208_cards_air.gd, test_c208_cards_field.gd, test_c208_handling.gd.",
    }
    doc["stall_warning"] = (f"alpha (rad) per flap {FLAP_DEG}: {STALL_WARN_ALPHA}: the horn 5-10 kt above the stall in every "
                            "configuration (FAR 23.207(c)); tests/test_c208_stalls.gd.")
    out["stall_warning"] = {"flap_deg": FLAP_DEG, "alpha_rad": STALL_WARN_ALPHA}
    return {"_doc": doc, **out}


# --- propeller ----------------------------------------------------------------------------------------------------
B = 4  # blades
D = 1.0  # tables are dimensionless: D = 1, n = 1, rho = 1
R = D / 2.0
HUB_X = 0.18  # r / R where the blade starts (spinner)
STATIONS = 40
TWIST_DEG = 40.0  # beta(x) = beta75 + TWIST * (0.75 - x)
CHORD_75 = 0.0734  # chord / D at 0.75 R (0.19 m on the 2.59 m, 102 in McCauley 4HFR34C778)
CL0_SEC = 0.35
CL_A = 5.8  # per rad
CL_MAX = 1.25
CL_MIN = -0.85
CD0_SEC = 0.009
CD_K = 0.012
J_ROWS = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.8, 2.0, 2.2,
          2.5, 3.0, 3.5, 4.0, 5.0]
BETA_COLS = [-20.0, -15.0, -10.0, -5.0, 0.0, 5.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0, 40.0, 45.0, 50.0, 55.0,
             60.0, 70.0, 80.0, 90.0]


def chord(x: float) -> float:
    """Chord / D: slightly wider mid-blade, tapering to the tip."""
    return CHORD_75 * (0.85 + 0.45 * x - 0.55 * x * x) / (0.85 + 0.45 * 0.75 - 0.55 * 0.5625)


def section(alpha: float) -> tuple:
    """cl, cd of a thin cambered section at angle of attack alpha (rad), any alpha."""
    a = math.atan2(math.sin(alpha), math.cos(alpha))
    lin = CL0_SEC + CL_A * a
    plate = 2.0 * math.sin(a) * math.cos(a)
    if CL_MIN <= lin <= CL_MAX and abs(a) < math.radians(25.0):
        return lin, CD0_SEC + CD_K * lin * lin
    stall = CL_MAX if lin > CL_MAX else CL_MIN
    a_st = (stall - CL0_SEC) / CL_A
    w = min(abs(a - a_st) / math.radians(10.0), 1.0)
    return (1.0 - w) * stall + w * plate, CD0_SEC + CD_K * stall * stall + 1.2 * math.sin(a) ** 2 * w


def element(x: float, beta75: float, J: float) -> tuple:
    """dT/dr and dQ/dr at r = x R for blade angle beta75 (deg) and advance ratio J (n = D = rho = 1)."""
    r = x * R
    V = J
    wr = 2.0 * math.pi * r
    beta = math.radians(beta75 + TWIST_DEG * (0.75 - x))
    c = chord(x) * D

    def blade(v: float) -> tuple:
        phi = math.atan2(V + v, wr)
        cl, cd = section(beta - phi)
        q = 0.5 * ((V + v) ** 2 + wr * wr) * B * c
        return q * (cl * math.cos(phi) - cd * math.sin(phi)), q * (cl * math.sin(phi) + cd * math.cos(phi)) * r, phi

    def tip_loss(phi: float) -> float:
        s = abs(math.sin(phi))
        if s < 1e-4:
            return 1.0
        return max(2.0 / math.pi * math.acos(min(math.exp(-B / 2.0 * (1.0 - x) / (x * s)), 1.0)), 0.05)

    def resid(v: float) -> float:
        dt, _, phi = blade(v)
        return 4.0 * math.pi * r * tip_loss(phi) * abs(V + v) * v - dt

    lo, hi = (-0.5 * V if V > 1e-6 else -3.0), 3.0
    if resid(lo) > 0.0:
        v = lo  # turbulent-wake bound
    else:
        for _ in range(60):
            mid = 0.5 * (lo + hi)
            lo, hi = (lo, mid) if resid(mid) > 0.0 else (mid, hi)
        v = 0.5 * (lo + hi)
    dt, dq, _ = blade(v)
    return dt, dq


def coefficients(beta75: float, J: float) -> tuple:
    """(CT, CP): CT = T / (rho n^2 D^4), CP = P / (rho n^3 D^5)."""
    dx = (1.0 - HUB_X) / STATIONS
    t = q = 0.0
    for i in range(STATIONS):
        dt, dq = element(HUB_X + (i + 0.5) * dx, beta75, J)
        t += dt * dx * R
        q += dq * dx * R
    return t, 2.0 * math.pi * q


def prop_tables() -> tuple:
    ct = [[round(coefficients(b, j)[0], 4) for b in BETA_COLS] for j in J_ROWS]
    cp = [[round(coefficients(b, j)[1], 4) for b in BETA_COLS] for j in J_ROWS]
    return ({"row": "J", "col": "blade_deg", "rows": J_ROWS, "cols": BETA_COLS, "data": ct},
            {"row": "J", "col": "blade_deg", "rows": J_ROWS, "cols": BETA_COLS, "data": cp})


# --- output -------------------------------------------------------------------------------------------------------
def dumps(o, ind: int = 0) -> str:
    """JSON, one space per level, lists of plain values on one line (tables stay readable)."""
    pad = " " * ind
    if isinstance(o, dict):
        if not o:
            return "{}"
        return "{\n" + ",\n".join(f"{pad} {json.dumps(k)}: {dumps(v, ind + 1)}" for k, v in o.items()) + "\n" + pad + "}"
    if isinstance(o, list):
        if all(not isinstance(v, (dict, list)) for v in o):
            return "[" + ", ".join(json.dumps(v) for v in o) + "]"
        return "[\n" + ",\n".join(f"{pad} {dumps(v, ind + 1)}" for v in o) + "\n" + pad + "]"
    return json.dumps(o, ensure_ascii=False)


def main() -> None:
    AERO.write_text(dumps(aero()) + "\n")
    cfg = json.loads(CONFIG.read_text())
    prop = cfg["engines"][0]["propeller"]
    prop["C_THRUST"], prop["C_POWER"] = prop_tables()
    CONFIG.write_text(dumps(cfg) + "\n")
    print(f"wrote {AERO.relative_to(ROOT)} and the propeller tables in {CONFIG.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
