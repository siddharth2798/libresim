"""JSBSim aircraft (+ engine and propeller files) -> game/aircraft/<id>/{aero,config}.json

Usage: 06_jsbsim_to_json.py [aircraft id]   (default c172; ids are the keys of SPECS below).
New aircraft: add a SPECS entry (JSBSim aircraft / engine / propeller names and the tuning JSBSim
lacks), run this, then write aircraft.json in the same folder (docs/USAGE.md, "Adding an aircraft").
Several <engine> elements give the "engines": [...] form (a piston engine with its own propeller
each, positions from JSBSim); a single engine gives the older {engine, propeller} form.
Aero: every JSBSim <function> becomes an expression tree evaluated by game/fdm/aero.gd (format and
operators: tools/jsb_expr.py). Aero expressions keep JSBSim units (psf, ft, rad); aero.gd converts
the resulting lbf / lbf*ft to SI. The config is SI. Structural frame (JSBSim): x aft, y right, z up.
"a320": the FlightGear A320-family FDE (data/raw/fg/a320, fetched by tools/22_a320_fetch.sh,
GPL-2.0-only) goes through tools/jsb_a320.py (turbofans: tools/jsb_turbine.py). What is and is not
converted: tools/A320_DATA_NOTES.md.
"""
import json
import sys
import xml.etree.ElementTree as ET

import common as c
import jsb_a320
import prop_windmill
from jsb_expr import aero, expr, function, loc, table, txt  # noqa: F401 (the expression / table format lives in jsb_expr.py)

SRC = c.RAW / "jsbsim" / "src"
IN, FT, LB, SLUGFT2 = 0.0254, 0.3048, 0.45359237, 1.35581795
LBF_FT, LBF_FT_S = 14.5939029, 14.5939029  # lbf/ft -> N/m ; lbf*s/ft -> N*s/m
# What JSBSim does not carry, per aircraft id (= folder game/aircraft/<id>/).
SPECS = {
    "c172": {
        "jsbsim_aircraft": "c172p", "engine": "engIO360C", "prop": "prop_75in2f", "dst": "c172",
        "name": "Cessna 172S (JSBSim c172p airframe, IO-360 180 hp)",
        # JSBSim's c172p wheels are ~2x critically damped: a 300 fpm touchdown spikes to ~4 g and
        # trips the gear-overload check. The real legs are lightly damped: wheels are scaled to
        # ~0.4 of critical (gear_damping); gear_ground.gd also ramps damping in over 3 cm.
        "gear_damping": 0.2,
        # extra keys merged into a contact by name: the nose wheel castors (swings to its track, up to
        # castor_deg) once its side force at the pedal angle passes castor_breakout x its load (gear_ground.gd)
        # Main gear track: upstream has the c172p's 2.18 m; the 172S has 2.553 m (docs/knowledge/aircraft/c172_exterior.md).
        # Leg lengths: upstream (z -0.4953 nose, -0.3937 mains) leaves the propeller 0.17 m off the ground at 2,550 lb;
        # these stand it as Fig 1-1 of the manual does (axis 1.251 m, tip 0.286 m, 3.4 deg nose-up) on the same springs.
        "gear_extra": {
            "NOSE": {"pos_m": [-0.17272, 0.0, -0.6], "castor_deg": 30.0, "castor_breakout": 0.3},
            "LEFT_MAIN": {"pos_m": [1.47828, -1.2765, -0.487]},
            "RIGHT_MAIN": {"pos_m": [1.47828, 1.2765, -0.487]},
        },
        # prop_75in2f mirrors its tables about J = 1.2 (Cp stays positive, the propeller can never windmill):
        # tools/prop_windmill.py replaces the rows above J = 1.1 with a windmilling branch
        "windmill_branch": True,
        "unusable_fuel_kg": 1.5 * 2.72,
        # c172p's own weighs 1,500 lb with its CG at 41 in and has 185 lb tanks; the C172S: 1,663 lb at 38.1 in, 28 gal a
        # side (docs/knowledge/aircraft/FINDINGS.md; tests/test_weight_balance.gd)
        "empty_kg": 754.33, "empty_cg_x_m": 0.96774, "tank_capacity_kg": 76.2,
        # rigging = fixed ground-adjustable trim tabs (normalised, + = right roll / right pedal) so
        # 100 KIAS level (mid 90-110 KIAS cruise) is hands-off neutral with the default solo pilot
        # (180 lb left seat + engine torque + the spiral slipstream on the fin, game/aircraft/c172/aero_extra.json).
        # Solved for a neutral 60 s hands-off at 100 KCAS by game/tests/debug_rigging.tscn; see docs/FDM-VS-FLIGHTGEAR.md.
        # (Without the slipstream term it was 0.033 / 0.004: JSBSim has no such term, so compare hands-off with
        # tools/18_compare_fdm.py --rig=0.033,0.004 against our FDM with aero_extra.json "slipstream" removed.)
        # Solved again 2026-12-21 after the drag and thrust retune below (was 0.0277 / 0.0701).
        "aileron_rigging": 0.0283, "rudder_rigging": 0.0768,
        # weak wings-level pull, aileron per rad of bank (flight_controls.gd; the real c172p holds bank by itself)
        "roll_stability": 1.0,
        # actuator rate limits: full -1..1 travel time, FlightGear c172p FCS <kinematic>
        "full_travel_s": {"pitch": 0.3, "roll": 0.15, "yaw": 0.15},
        # rpm of a trimmed airborne start / of a running engine at a ground start
        "cruise_rpm": 2300.0, "start_rpm": 800.0,
        # Tuning: JSBSim's 75in2f is only ~59 % efficient at Vy (J~0.5), hidden by its over-powered
        # c172p engine (218 hp), and its thrust barely falls with speed (zero thrust near J 1.2, a P/D ~1.1 propeller;
        # the C172S's 76 x 60 in has P/D 0.8). The factor raises thrust towards J 0.42 (climb at Vx) and lowers it from
        # J 0.48, so efficiency rises smoothly from 0.58 (56 KCAS) through 0.69 (Vy) to a peak of ~0.81 (110 KCAS)
        # instead of 0.89. Static thrust (J 0) stays at 1.17: 1.30 there widens the braked pivot turn past 10 m while the
        # nose wheel castors too little (FINDINGS.md C172-5). With drag_retune below it gives the book's Vx 62 / Vy 74
        # KIAS, 730 fpm, 126 KTAS and a 1,000 ft ground roll (book 960; FINDINGS.md C172-1, -4, -9; tests/test_fdm_cards.gd).
        "cp_factor": 1.0,
        # J 0.52 and 0.55 were 1.07 / 1.04: with the engine's power at altitude fixed (C172-4) that climbed 483 fpm at
        # 8,000 ft (J ~0.51 there, book 405); 1.0 from J 0.52 gives the book at altitude. J 0.48 was 1.15: Vy at sea level
        # (J 0.47) climbed 802 fpm; 1.09 gives 742 (book 730).
        "ct_factor_vs_j": {"rows": [0.0, 0.42, 0.48, 0.52, 0.55, 0.7, 0.85],
                           "data": [[1.17], [1.30], [1.09], [1.0], [1.0], [1.0], [0.93]]},
        # c172p's drag polar is about CD = 0.027 + 0.082 CL^2 (Oswald e ~0.52 on AR 7.45): far too much induced drag
        # at low speed and too little parasite drag at high speed. CDo becomes 0.031 and every value of the
        # alpha-drag table CDwbh is scaled by 0.70 (e ~0.73): glide 9.6 (book 9.1, propeller windmilling).
        "drag_retune": {"cdo": 0.031, "cdwbh_scale": 0.70},
        "vspeeds_kias": {"vs0": 40, "vs1": 48, "vr": 55, "vx": 62, "vy": 74, "vg": 68,
                         "vfe10": 110, "vfe_full": 85, "vno": 129, "vne": 163, "va": 105},
    },
    "a320": {   # FlightGear A320-family, A320-200 with CFM56-5B4 (GPL-2.0-only; see third_party/a320-family/SOURCE.md)
        "src": "fg/a320", "fde": "FDE/A320-200-CFM.xml", "set": "A320-200-CFM-set.xml",
        "fadec": "a320-cfm56-5b4-engine-fadec.xml", "dst": "a320",
        "name": "A320-family twin-jet airliner (FlightGear A320-family JSBSim FDE, CFM56-5B4)",
        # Upstream wheels are used as published (nose wheel and spring rates) except the main legs' damper: upstream's
        # linear c = 242 kN s/m (0.76 of critical) makes a 300 fpm touchdown peak at 2.1 g and 540 fpm at 3.2 g, while an
        # oil-orifice strut absorbs a touchdown with n - 1 growing as the sink speed squared (the project's anchor is about
        # 2.6 g at 600 fpm). The mains get a small linear term plus an orifice term c2 v|v| (gear_ground.gd normal_force):
        # 1.56 g at 274 fpm and 2.63 g at 539 fpm (game/tests/test_fdm_a320_touchdown.gd). Spring rates unchanged.
        "gear_damping": 1.0,
        # Tyre friction: upstream has 0.4 static / 0.6 dynamic on the mains (gear_ground.gd runs the side-force coefficient
        # from the static value at no slip to the dynamic one at 2 m/s slip, so the tyre would get stronger as it slides)
        # and 1.4 / 0.6 on the nose wheel (no rubber on concrete grips like that). All three wheels take the dry-runway
        # tyre values the C172 uses: 0.8 peak, 0.5 sliding (rolling 0.02 stays).
        # Main gear track: upstream puts the legs at y +-4.32562 (an 8.65 m track); the A320's is 7.59 m (Airbus, A320
        # Aircraft Characteristics for Airport Planning, 2-3 "Ground clearances"/"General dimensions"), and the model's
        # wheels sit at y +-3.86 (tools/blender/a320_hinges.py wheel_main_*). The contacts go to +-3.795.
        "gear_extra": {
            "NOSE_LG": {"static_friction": 0.8, "dynamic_friction": 0.5},
            "LEFT_MLG": {"damping_n_s_per_m": 10000.0, "damping_quad_n_s2_per_m2": 60000.0,
                         "static_friction": 0.8, "dynamic_friction": 0.5, "pos_m": [-1.1393, -3.795, -4.35908]},
            "RIGHT_MLG": {"damping_n_s_per_m": 10000.0, "damping_quad_n_s2_per_m2": 60000.0,
                          "static_friction": 0.8, "dynamic_friction": 0.5, "pos_m": [-1.1393, 3.795, -4.35908]},
            "ENG_1": {"pos_m": [-5.35132, -5.755, -3.2689]},
            "ENG_2": {"pos_m": [-5.35132, 5.755, -3.2689]},
        },
        # Deviation (docs/A320-STATUS.md): upstream puts the thrusters at y +-2.8775, z -1.048 m; the
        # model's fans (models/exterior_pivots.json fan_L / fan_R) are at y +-5.755 (EASA: 11.51 m between the axes),
        # z -2.26. Thrust acts there; the nacelle contacts ENG_1 / ENG_2 move with it.
        "thrust_pos_m": [[-5.34904, -5.755, -2.26943], [-5.34904, 5.755, -2.26943]],
        # Not in the upstream FDM (its reverser pushes as hard at a standstill as at 100 kt: full reverse drove the aircraft
        # backwards past 100 kt), merged into every engine: the share of the reverse thrust that still pushes on the ground
        # over forward ground speed (m/s; fdm/powerplant.gd reverse_share): full from 60 kt, falling as the reversed flow
        # is re-ingested below it, 0.12 at a standstill (no powerback at normal weights), none rolling back. Estimate.
        "engine_extra": {"reverse_speed_table": {"rows": [-1.0, 0.0, 10.3, 20.6, 30.9], "cols": None,
                                                 "data": [[0.0], [0.12], [0.45], [0.8], [1.0]]}},
        # ... with that arm JSBSim's rudder (Cndr 0.042 / rad) cannot hold an engine failure at V2, so the
        # three rudder terms (fin force: CYdr, Cldr, Cndr) are scaled x3: V2 needs ~70 % pedal (V2 ~ 1.2 VMCA).
        "rudder_k": 3.0,
        # Deviation (docs/A320-STATUS.md "stall (CLmax)"): the upstream lift tables stall 10-12 % early (1 g speed at
        # alpha-max 173.7 kt clean / 119.7 kt FULL at 64 t, FMGC table 155.4 / 109.2). tools/jsb_clmax.py adds a lift
        # term that moves the peak of CL(alpha) `shift_deg` higher in alpha and raises its height
        # (`clmax_k` x the old CLmax of that detent; detents are slat / flap in deg). Below
        # alpha_on_deg (the approach alphas) nothing changes. FBW alpha limits for it: fdm/fbw_params.gd alpha_deg.
        "clmax": {
            "alpha_on_deg": 8.0,
            "detents": {
                "0": {"slat": 0.0, "flap": 0.0, "shift_deg": 2.0, "clmax_k": 1.12},
                "1": {"slat": 18.0, "flap": 0.0, "shift_deg": 3.5, "clmax_k": 1.365},
                "1+F": {"slat": 18.0, "flap": 10.0, "shift_deg": 3.5, "clmax_k": 1.42},
                "2": {"slat": 22.0, "flap": 15.0, "shift_deg": 3.5, "clmax_k": 1.425},
                "3": {"slat": 22.0, "flap": 20.0, "shift_deg": 3.5, "clmax_k": 1.42},
                "FULL": {"slat": 27.0, "flap": 35.0, "shift_deg": 3.5, "clmax_k": 1.263},
            },
        },
        # Not in the upstream FDM (its speedbrake panels reach the 50 deg ground spoiler angle at full lever), merged into
        # controls.spoilers: the FCOM speedbrake inhibition (fdm/flight_controls_airliner.gd speedbrake_inhibit_cause) and the
        # speedbrake panel angles at full lever (panels 2, 3, 4: 20, 40, 40 deg), no more than 12.5 / 25 / 25 deg with the
        # autopilot engaged. UNVERIFIED against the FCOM: pilots' figures (PPRuNe tech log threads 244887 and 345542).
        "spoilers_extra": {
            "inhibit": {"flap_lever_min": 5, "thrust_lever_above": 0.8, "reset_lever_below": 0.1, "alpha_prot": True,
                        "note": "FCOM F/CTL speedbrake inhibition: CONF FULL (flap detent 5), a thrust lever above MCT (detent 0.778), alpha protection or alpha floor. The panels retract and stay in until the condition has gone and the lever is back at RET. Ground and roll spoilers are not affected."},
            "speedbrake_max_deg": [20.0, 40.0, 40.0],
            "speedbrake_ap_max_deg": [12.5, 25.0, 25.0],
            "speedbrake_note": "speedbrake panels 2, 3, 4 at full lever, and with the autopilot engaged (about half). UNVERIFIED against the FCOM: pilots' figures (PPRuNe tech log threads 244887, 345542). Ground spoilers: max_deg on all 5 panels.",
        },
        "derived_from": {
            "upstream": "https://github.com/legoboyvdlp/A320-family", "commit": "fec1ecba767c8fffd145337b27012e89c01e3ade",
            "files": ["FDE/A320-200-CFM.xml", "FDE/Config/*.xml", "Engines/cfm56-5b4_*.xml", "Engines/APS3200.xml",
                      "Systems/a320-fcs.xml", "Systems/a320-spoilers.xml", "Systems/a320-cfm56-5b4-engine-fadec.xml",
                      "A320-200-CFM-set.xml (options/maxflap)"],
            "copyright": "Copyright (c) 2025 Josh Davidson, Jonathan Redpath, merspieler, Matthew Maring, Thorsten Herrmann, Semir Gebran",
            "license": "GPL-2.0-only",
            "modified": "2026-10-28 by libresim (tools/06_jsbsim_to_json.py a320): units converted to SI, XML -> JSON, see third_party/a320-family/SOURCE.md"},
    },
}


def config(root, spec):
    m, mb = root.find("metrics"), root.find("mass_balance")
    locs = {l.get("name"): loc(l) for l in m.findall("location")}
    gear = []
    for ct in root.find("ground_reactions").findall("contact"):
        gear.append({
            "name": ct.get("name"), "type": ct.get("type"), "pos_m": loc(ct.find("location")),
            "static_friction": txt(ct, "static_friction"), "dynamic_friction": txt(ct, "dynamic_friction"),
            "rolling_friction": txt(ct, "rolling_friction", 0.0),
            "spring_n_per_m": txt(ct, "spring_coeff") * LBF_FT,
            # wheels scaled by spec["gear_damping"] (see SPECS)
            "damping_n_s_per_m": txt(ct, "damping_coeff") * LBF_FT_S * (spec["gear_damping"] if ct.get("type") == "BOGEY" else 1.0),
            "max_steer_deg": txt(ct, "max_steer", 0.0), "brake_group": txt(ct, "brake_group", "NONE", str),
            **spec.get("gear_extra", {}).get(ct.get("name"), {}),
        })
    tanks = [{"pos_m": loc(t.find("location")), "capacity_kg": txt(t, "capacity") * LB,
              "contents_kg": txt(t, "contents") * LB} for t in root.find("propulsion").findall("tank")]
    for t in tanks:
        t["capacity_kg"] = spec.get("tank_capacity_kg", t["capacity_kg"])
    flaps = [{"deg": txt(s, "position"), "time_s": txt(s, "time")}
             for s in root.iter("setting")]
    surf = {}
    for comp in root.find("flight_control").iter("aerosurface_scale"):
        out = comp.findtext("output").strip()
        if out.endswith("-rad"):
            r = comp.find("range")
            surf[out.split("/")[1].replace("-pos-rad", "")] = {"min_deg": txt(r, "min"), "max_deg": txt(r, "max")}
    engines = engine_blocks(root, spec)
    cg = loc(mb.find("location"))
    cfg = {
        "name": spec["name"],
        "metrics": {"wing_area_m2": txt(m, "wingarea") * FT * FT, "wingspan_m": txt(m, "wingspan") * FT,
                    "chord_m": txt(m, "chord") * FT, "htail_area_m2": txt(m, "htailarea") * FT * FT,
                    "htail_arm_m": txt(m, "htailarm") * FT,
                    "aero_ref_pt_m": locs["AERORP"], "eyepoint_m": locs["EYEPOINT"], "vrp_m": locs["VRP"]},
        "mass": {"empty_kg": spec.get("empty_kg", txt(mb, "emptywt") * LB),
                 "empty_cg_m": [spec.get("empty_cg_x_m", cg[0]), *cg[1:]],
                 "inertia_kgm2": {k: txt(mb, k) * SLUGFT2 for k in ("ixx", "iyy", "izz", "ixz")},
                 "point_masses": [{"name": p.get("name"), "kg": txt(p, "weight") * LB,
                                   "pos_m": loc(p.find("location"))} for p in mb.findall("pointmass")]},
        "gear": gear,
        "tanks": tanks, "unusable_fuel_kg": spec["unusable_fuel_kg"],
        "controls": {"surfaces": surf, "flaps": flaps, "aileron_rigging": spec["aileron_rigging"],
                     "rudder_rigging": spec["rudder_rigging"], "roll_stability": spec["roll_stability"],
                     "full_travel_s": spec["full_travel_s"]},
    }
    if len(engines) == 1:
        cfg["engine"], cfg["propeller"] = engines[0]["engine"], engines[0]["propeller"]
    else:
        cfg["engines"] = [{**e["engine"], "propeller": e["propeller"]} for e in engines]
    cfg["vspeeds_kias"] = spec["vspeeds_kias"]
    return cfg


def engine_blocks(root, spec):
    """One {engine, propeller} pair per <engine> of the JSBSim aircraft (all of the spec's engine / prop files)."""
    eng = ET.parse(SRC / "engine" / (spec["engine"] + ".xml")).getroot()
    prop = ET.parse(SRC / "engine" / (spec["prop"] + ".xml")).getroot()
    out = []
    for e in root.find("propulsion").findall("engine"):
        thr = e.find("thruster")
        out.append({
            "engine": {"type": "piston", "maxhp": txt(eng, "maxhp"), "displacement_in3": txt(eng, "displacement"),
                       "idle_rpm": txt(eng, "idlerpm"), "max_rpm": txt(eng, "maxrpm"),
                       "min_map_inhg": txt(eng, "minmp"), "max_map_inhg": txt(eng, "maxmp"),
                       "spark_fail_drop": txt(eng, "sparkfaildrop"),
                       "pos_m": loc(thr.find("location")), "p_factor": txt(thr, "p_factor", 0.0),
                       "sense": txt(thr, "sense", 1.0),
                       "cruise_rpm": spec["cruise_rpm"], "start_rpm": spec["start_rpm"]},
            "propeller": {"diameter_m": txt(prop, "diameter") * IN, "ixx_kgm2": txt(prop, "ixx") * SLUGFT2,
                          "blades": txt(prop, "numblades"), "pitch_deg": txt(prop, "minpitch"),
                          "cp_factor": spec["cp_factor"],
                          "ct_factor_vs_j": {"row": None, "col": None, "cols": None, **spec["ct_factor_vs_j"]},
                          **{t.get("name"): table(t) for t in prop.findall("table")}},
        })
        if spec.get("windmill_branch"):
            prop_windmill.extend(out[-1]["propeller"])
    return out


def fix_ground_effect(a):
    """JSBSim's c172p kCLge has 1.055 at h/b = 0.4, between 1.046 (0.3) and 1.019 (0.5): ground effect on lift fades with
    height, it does not come back. The A320's JSBSim table (same curve at every other row) has 1.028 there."""
    for f in a["functions"]:
        if f.get("name") == "aero/function/kCLge":
            t = f["f"]["table"]
            i = t["rows"].index(0.4)
            if t["data"][i][0] > t["data"][i - 1][0]:
                t["data"][i] = [1.028]


def retune_drag(a, spec):
    """The spec's drag_retune: CDo replaced, the alpha-drag table CDwbh scaled (see SPECS["c172"])."""
    r = spec.get("drag_retune")
    if not r:
        return
    for term in a["axes"]["DRAG"]:
        if term["name"] == "aero/coefficient/CDo":
            term["f"]["args"][2] = r["cdo"]
        if term["name"] == "aero/coefficient/CDwbh":
            t = term["f"]["args"][3]["table"]
            t["data"] = [[round(v * r["cdwbh_scale"], 4) for v in row] for row in t["data"]]


def main():
    aid = sys.argv[1] if len(sys.argv) > 1 else "c172"
    if aid not in SPECS:
        sys.exit(f"unknown aircraft '{aid}', known: {', '.join(SPECS)}")
    spec = SPECS[aid]
    dst = c.ROOT / "game" / "aircraft" / spec["dst"]
    if "fde" in spec:  # file-split FlightGear FDE (a320)
        a, cfg = jsb_a320.build(spec, c.RAW / spec["src"])
        dst.mkdir(parents=True, exist_ok=True)
        (dst / "aero.json").write_text(json.dumps(a, indent=1))
        (dst / "config.json").write_text(json.dumps(cfg, indent=1))
        print(aid, "aero functions:", len(a["functions"]), {k: len(v) for k, v in a["axes"].items()},
              "| engines", len(cfg["engines"]), "gear", len(cfg["gear"]), "tanks", len(cfg["tanks"]),
              "| unconverted", len(cfg["unconverted"]))
        return
    root = ET.parse(SRC / "aircraft" / spec["jsbsim_aircraft"] / (spec["jsbsim_aircraft"] + ".xml")).getroot()
    dst.mkdir(parents=True, exist_ok=True)
    a = aero(root)
    fix_ground_effect(a)
    retune_drag(a, spec)
    (dst / "aero.json").write_text(json.dumps(a, indent=1))
    (dst / "config.json").write_text(json.dumps(config(root, spec), indent=1))
    print(aid, "aero functions:", len(a["functions"]), {k: len(v) for k, v in a["axes"].items()})


if __name__ == "__main__":
    main()
