"""Handling terms of the Cessna 208B Grand Caravan EX aero.json, applied by tools/33_c208_fdm_data.py:
roll control (ClDa, Cnda: ailerons plus slot-lip spoilers) and the slipstream on the tail's download (Cmslip).
Checked by game/tests/test_c208_handling.gd; numbers, before and after: docs/C208-DATA.md "Handling".
"""
import math

# Roll control (ClDa, Cnda as tables on the left aileron's angle, rad). The Caravan's long Fowler flaps leave short
# "feeler" ailerons; most of the roll comes from slot-lip spoilers on the up-aileron wing that start once that aileron
# passes 5 deg up (AvWeb, Used Aircraft Guide: Cessna Caravan), and pilots find "almost no adverse yaw" (AvWeb) but the
# ailerons "somewhat ponderous" (AOPA Pilot, Mar 2009) and "take some muscle" (AOPA Pilot, Dec 2015).
# The C172's constant ClDa x the left aileron's angle (TCDS travel up 25 / down 16 deg) rolled the Caravan left 1.56 x
# faster than right, at pb/2V 0.17 left / 0.11 right (the C172's figure). Now the same both ways and linear in the
# wheel. The full-wheel roll moment (old: 0.064 right, 0.100 left) is bounded below by the full-flap wings-level stall,
# where the stall pilot must hold the bank within 10 deg at the break (9.8 before; FAR 23.201 asks 15 or less;
# tests/test_c208_stalls.gd): 0.041-0.048 (pb/2V 0.07-0.09, near the FlightGear Cessna-208B model's 0.077) rolled 16-20
# deg and put the 45 deg full-flap stall 6.5-7 % late, 0.055 rolled 12.0 deg, 0.06 10.7, 0.07 8.7.
# 0.07 flies pb/2V 0.125 in cruise (the C172 0.11); AOPA's
# "ponderous" is about the force, which the sim does not model. FAR 23.157 (a 60 deg reversal in 7.2 s at take-off,
# 5.3 s on the approach at 8,807 lb) is met with room both ways.
# Not modelled: the spoilers' start at 5 deg of up aileron (a fifth of the wheel). A soft centre (spoilers 30 %, from a
# fifth of the wheel) left a third of the old roll gain for small inputs; no pilot report mentions one.
ROLL_CL_MAX = 0.07
ROLL_AILERON_SHARE = 0.7  # of the roll moment from the ailerons, the rest from the spoilers (sets the yaw; estimate)
AIL_UP_DEG, AIL_DOWN_DEG = 25.0, 16.0  # TCDS IM.A.226 (EX)
AILERON_CN_PER_CL = -0.0053 / 0.229  # plain ailerons: the C172's adverse yaw per unit roll moment
# A raised spoiler's drag yaws toward the turn (proverse; estimate: its drag over its lost lift, 0.1-0.2). 0.20 upset the
# full-flap 45 deg turn near the stall (the bank left 20 deg before the break, tests/test_c208_stalls.gd); 0.10 left 55
# deg of sideslip per pb/2V in cruise (the C172's 80; tests/test_c208_handling.gd asks under 50).
SPOILER_CN_PER_CL = 0.15

# Cmslip: the slipstream's extra dynamic pressure (qbar-induced - qbar) on the horizontal tail's download (the stabiliser
# and the flaps' downwash; the C172 tables scale only the elevator, Cmde, with the slipstream). With the Caravan's
# elevator trimmed trailing edge down (Cmo +0.1, aft CG) power pitched the nose DOWN: holding the speed took 0.05 more
# back stick at full power at 110 KCAS clean, 0.135 at 90 KCAS with flaps 20, 0.31 at 85 KCAS with full flaps. The
# engine is canted down "to minimize the effects of power changes" (AvWeb), so the aim is a small change either way.
# Per flap setting (0 / 10 / 20 / 30 deg), x Sw x cbar x (qbar-induced - qbar); estimate. Bounded from above by the
# take-off: on the ground roll the slipstream's extra dynamic pressure is about 1,500 Pa at any speed, and 0.11 or more
# at flaps 20 lifted the nose before the rotation speed (EX lift-off 67-70 KCAS, ground roll 1,050-1,100 ft against the
# card's 1,399 and the POH's 70 KIAS rotation). None with full flap: the term moves the trim the POH's power-off
# forward-CG full-flap stall rows start from, and 0.07 put the 8,750 lb row 3 kt out of tolerance. Checked by
# tests/test_c208_handling.gd, test_c208_cards_field.gd and test_c208_cards_air.gd.
CM_SLIP = [0.07, 0.07, 0.07, 0.0]


def roll_tables() -> tuple:
    """ClDa and Cnda (coefficient, not per rad) against the left aileron's angle (rad): wheel share w -1..1 sets it to
    w x 25 deg up (left wheel) or w x 16 deg down (right wheel); the roll moment is ROLL_CL_MAX x w, its yaw the
    ailerons' and the spoilers' shares'. The roll and yaw are odd in w (same both ways)."""
    yaw_per_cl = ROLL_AILERON_SHARE * AILERON_CN_PER_CL + (1.0 - ROLL_AILERON_SHARE) * SPOILER_CN_PER_CL
    rows, cl, cn = [], [], []
    for w in [-1.0, 0.0, 1.0]:
        rows.append(round(math.radians(w * (AIL_UP_DEG if w < 0.0 else AIL_DOWN_DEG)), 4))
        cl.append([round(ROLL_CL_MAX * w, 5)])
        cn.append([round(yaw_per_cl * ROLL_CL_MAX * w, 6)])
    tab = {"row": "fcs/left-aileron-pos-rad", "col": None, "cols": None, "rows": rows}
    return {**tab, "data": cl}, {**tab, "data": cn}


def _set_table(f: dict, old: float, table: dict) -> None:
    """Replace the constant `old` of a product, and the factor of the table's row property, by the table."""
    args = f["f"]["args"]
    i = next(k for k, a in enumerate(args) if isinstance(a, (int, float)) and abs(a - old) < 1e-9)
    args[i] = {"table": table}
    args.remove({"p": table["row"]})


def apply(ax: dict, find, flap_deg: list) -> dict:
    """Puts the roll tables and Cmslip into the aero axes `ax`; returns the _doc entries."""
    cl_da, cn_da = roll_tables()
    _set_table(find(ax["ROLL"], "aero/coefficient/ClDa"), 0.229, cl_da)
    _set_table(find(ax["YAW"], "aero/coefficient/Cnda"), -0.0053, cn_da)
    ax["PITCH"].append({"name": "aero/coefficient/Cmslip",
                        "desc": "Pitch_moment_of_the_slipstream_on_the_tail_download (c208; tools/c208_handling.py)",
                        "f": {"op": "product", "args": [
                            {"op": "difference", "args": [{"p": "aero/function/qbar-induced-psf"}, {"p": "aero/qbar-psf"}]},
                            {"p": "metrics/Sw-sqft"}, {"p": "metrics/cbarw-ft"},
                            {"table": {"row": "fcs/flap-pos-deg", "col": None, "cols": None, "rows": flap_deg,
                                       "data": [[v] for v in CM_SLIP]}}]}})
    return {
        "roll": f"ClDa, Cnda: tables on the left aileron's angle (rad), the same roll both ways (TCDS travel up "
                f"{AIL_UP_DEG:.0f} / down {AIL_DOWN_DEG:.0f} deg; a constant ClDa rolled left 1.56 x faster), linear "
                f"in the wheel: full-wheel roll moment {ROLL_CL_MAX} (pb/2V {ROLL_CL_MAX / 0.484:.3f} against Clp "
                f"-0.484; the C172's 0.11), {ROLL_AILERON_SHARE:.0%} from the feeler ailerons and the rest from the "
                f"slot-lip spoilers; yaw: the ailerons' adverse {AILERON_CN_PER_CL:.4f} and the spoilers' proverse "
                f"{SPOILER_CN_PER_CL} per unit roll moment, so a roll needs little rudder (AvWeb; AOPA Pilot). Sources "
                "and estimates: tools/c208_handling.py.",
        "Cmslip": f"The slipstream on the tail's download, {CM_SLIP} per flap x Sw x cbar x (qbar-induced - qbar): power "
                  "changes the pitch trim little (the tables scaled only the elevator, so power pitched the nose down); "
                  "bounded by the take-off rotation and, with full flap, by the POH's forward-CG stall rows. Sources "
                  "and estimates: tools/c208_handling.py.",
    }
