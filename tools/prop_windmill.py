#!/usr/bin/env python3
"""High-advance-ratio side of a fixed-pitch propeller's C_THRUST(J) and C_POWER(J): the windmilling branch.

Why: JSBSim's prop_75in2f tables (the C172's) run to J = 2.4 and 5.0 but their upper half is a mirror of the lower half about
J = 1.2: C_POWER(1.3) = C_POWER(1.1), C_POWER(2.4) = C_POWER(0.0) ... A propeller that needs the same positive power at J = 2.4
as at J = 0 can never be driven by the airstream, so a dead engine's propeller slows to a stop at every airspeed. A real
fixed-pitch propeller windmills: past the zero-thrust advance ratio the blades meet the air at a negative angle of attack, the
lift tilts forward of the rotation plane and drives the shaft, which is what turns a failed engine over in a glide and
overspeeds an idling one in a dive.

What replaces it (rows above J = 1.1; the table's own numbers up to J = 1.1 stay):
  Thrust: one blade station at 0.75 R. tan(phi) = V / (omega 0.75 R) = J / (0.75 pi), alpha = beta - phi,
    cl = a (alpha - alpha0) up to the stall, blended to a flat plate (2 sin cos) beyond, cd = cd0 + kd cl^2,
    Ct = k (cl cos(phi) - cd sin(phi)) / cos(phi)^2, with k, beta, alpha0 fitted to the table's thrust for J 0.4 to 1.1
    (induced velocity left out, it is small near zero thrust and changes sign; the fit absorbs it).
  Power: the energy balance of the blade element, shaft power = thrust x airspeed + losses, i.e. Cp = Ct J + L. The loss
    L (profile drag, induced and swirl) is never negative and, like the drag polar, grows with the square of the lift:
    L = a + b Ct^2, fitted to the table's own Cp - Ct J for J 0.5 to 1.1. A windmilling propeller (Ct < 0) then gives
    Cp = L - |Ct| J: it turns the shaft by at most the work of its drag, and the zero-torque advance ratio J0 lies just above
    the zero-thrust one (the lift only has to tilt enough to beat the profile drag).
The table's J = 1.2 row (Ct -0.006, Cp 0.0155) is the centre of the mirror, a smooth minimum rather than data, and is replaced too.

Run: tools/.venv/bin/python tools/prop_windmill.py   (rewrites the tables in game/aircraft/c172/config.json, a few ms)
tools/06_jsbsim_to_json.py calls extend() for the C172 so a regenerated config keeps the branch.
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
J_DATA_MAX = 1.1  # the table's own numbers are kept up to here
SLOPE = 5.7  # section lift slope per rad
CD0 = 0.02
KD = 0.02
STALL = math.radians(14.0)


def _cl_cd(alpha, a0):
    d = alpha - a0
    if abs(d) <= STALL:
        cl = SLOPE * d
    else:
        edge = SLOPE * STALL * (1.0 if d > 0.0 else -1.0)
        blend = min((abs(d) - STALL) / math.radians(10.0), 1.0)
        cl = (1.0 - blend) * edge + blend * 2.0 * math.sin(d) * math.cos(d)
    cd = CD0 + KD * cl * cl + (1.2 * math.sin(d) ** 2 if abs(d) > STALL else 0.0)
    return cl, cd


def thrust_coefficient(j, p):
    k, beta, a0 = p
    phi = math.atan(j / (0.75 * math.pi))
    cl, cd = _cl_cd(math.radians(beta) - phi, math.radians(a0))
    return k * (cl * math.cos(phi) - cd * math.sin(phi)) / math.cos(phi) ** 2


def fit_thrust(ct_by_j):
    from scipy.optimize import least_squares
    pts = [(j, c) for j, c in ct_by_j.items() if 0.4 - 1e-9 <= j <= J_DATA_MAX + 1e-9]
    sol = least_squares(lambda p: [(thrust_coefficient(j, p) - c) / 0.07 for j, c in pts],
                        [0.05, 27.0, -1.0], bounds=([0.001, 15.0, -6.0], [0.5, 45.0, 4.0]))
    rms = math.sqrt(sum(r * r for r in sol.fun) / len(sol.fun)) * 0.07
    return list(sol.x), rms


def fit_loss(ct_by_j, cp_by_j):
    """L = Cp - Ct J = a + b Ct^2, least squares over J 0.5 to 1.1; returns (a, b)."""
    xs, ys = [], []
    for j in sorted(ct_by_j):
        if 0.5 - 1e-9 <= j <= J_DATA_MAX + 1e-9 and j in cp_by_j:
            xs.append(ct_by_j[j] ** 2)
            ys.append(cp_by_j[j] - ct_by_j[j] * j)
    n = len(xs)
    mx, my = sum(xs) / n, sum(ys) / n
    b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
    return my - b * mx, b


def extend(prop):
    """prop: the propeller dict (C_THRUST, C_POWER as {rows, data}). Replaces every row above J = 1.1; returns the fit."""
    ct_by_j = {j: r[0] for j, r in zip(prop["C_THRUST"]["rows"], prop["C_THRUST"]["data"])}
    cp_by_j = {j: r[0] for j, r in zip(prop["C_POWER"]["rows"], prop["C_POWER"]["data"])}
    p, rms = fit_thrust(ct_by_j)
    a, b = fit_loss(ct_by_j, cp_by_j)
    offset = ct_by_j[J_DATA_MAX] - thrust_coefficient(J_DATA_MAX, p)  # continuous with the table at the join, fading with J
    rows = [j for j in sorted(cp_by_j) if j <= J_DATA_MAX + 1e-9]
    ct = [ct_by_j[j] for j in rows]
    cp = [cp_by_j[j] for j in rows]
    t1 = ct_by_j[J_DATA_MAX]
    loss_offset = (cp_by_j[J_DATA_MAX] - t1 * J_DATA_MAX) - (a + b * t1 * t1)  # the same for the loss
    for j in [round(1.2 + 0.1 * i, 1) for i in range(13)] + [3.0, 4.0, 5.0]:
        fade = math.exp(-(j - J_DATA_MAX) / 0.4)
        t = thrust_coefficient(j, p) + offset * fade
        rows.append(j)
        ct.append(round(t, 4))
        cp.append(round(t * j + a + b * t * t + loss_offset * fade, 4))
    for name, vals in (("C_THRUST", ct), ("C_POWER", cp)):
        prop[name]["rows"] = list(rows)
        prop[name]["data"] = [[v] for v in vals]
    return {"params": p, "rms": rms, "loss": (a, b), "ct": ct, "cp": cp, "rows": rows}


def zero_crossing(rows, values):
    for i in range(1, len(rows)):
        if values[i - 1] > 0.0 >= values[i]:
            f = values[i - 1] / (values[i - 1] - values[i])
            return rows[i - 1] + f * (rows[i] - rows[i - 1])
    return None


if __name__ == "__main__":
    path = ROOT / "game" / "aircraft" / "c172" / "config.json"
    cfg = json.loads(path.read_text())
    info = extend(cfg["propeller"])
    print("thrust fit k %.4f beta %.2f alpha0 %.2f (rms %.4f); loss L = %.4f + %.2f Ct^2" % (*info["params"], info["rms"], *info["loss"]))
    for j, t, w in zip(info["rows"], info["ct"], info["cp"]):
        print("  J %.1f  Ct %+.4f  Cp %+.4f  L %.4f" % (j, t, w, w - t * j))
    print("zero thrust at J = %.3f, zero torque at J0 = %.3f" % (zero_crossing(info["rows"], info["ct"]), zero_crossing(info["rows"], info["cp"])))
    path.write_text(json.dumps(cfg, indent=1))
