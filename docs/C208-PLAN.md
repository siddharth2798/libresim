# Cessna 208B Grand Caravan EX — plan and shared contract

Status: built; the Caravan ships. Current behaviour: USAGE "Cessna 208B Grand Caravan EX", numbers in [C208-DATA.md](C208-DATA.md), autopilot in [C208-AUTOPILOT.md](C208-AUTOPILOT.md).

Aircraft id `c208`, folder `game/aircraft/c208/`. Read through `AircraftDef` like every aircraft (docs/USAGE.md "Adding an aircraft"). Everything here is original work: the 3D model and cockpit are built by scripts in `tools/blender/c208_*.py` (no third-party model), sounds are synthesised by a script in `tools/`, numbers come from public manufacturer data (below) and are marked approximate where the POH was not available.

## Reference numbers (first plan; superseded by `docs/C208-DATA.md`, which has the TCDS / POH values and sources: e.g. Ng limit 103.7 %, propeller 2.59 m, empty 5,310 lb)

| Item | Value | Source |
|---|---|---|
| Engine | Pratt & Whitney Canada PT6A-140, 867 shp at 1,900 prop rpm (free turbine) | Textron product card / AOPA |
| Propeller | McCauley 4-blade aluminium, constant speed, full feathering, reversible; diameter about 2.54 m (100 in, approx.) | Textron |
| Max take-off weight | 3,995 kg (8,807 lb); max landing 3,856 kg (8,500 lb) | Textron |
| Empty weight | about 2,450 kg (5,400 lb, approx., cargo-pod EX) | approx. |
| Wingspan / length / height | 15.88 m (52 ft 1 in) / 12.67 m (41 ft 7 in) / 4.71 m (15 ft 5.5 in) | Textron |
| Wing area | 25.96 m² (279.4 ft²), MAC about 1.70 m | public data |
| Max cruise | 185 KTAS; max range 912 nm | Textron |
| Stall | 61 KCAS (full flaps, MTOW) ; flaps up about 78 KIAS (approx.) | Textron / approx. |
| Vmo | 175 KIAS; Vfe 10° 175, 20° 150, 30° (FULL) 125 KIAS (approx.) | Textron / approx. |
| Vr / Vx / Vy | 70 / 85 / 104 KIAS (approx.) | approx. |
| Fuel | 2 wing tanks, 335.6 US gal total, 332 usable, Jet-A 6.7 lb/gal (3.04 kg/gal) | public data |
| Limits (approx.) | Torque 2,397 ft-lb (3,250 N·m) take-off; ITT 850 °C max take-off, 1,090 °C start (2 s); Ng 101.6 %; prop 1,900 rpm (1,600-1,900 governed) | approx. |
| Flaps | Fowler, electric. Built as the EX's three detents: UP / TO/APR 15° / LAND 30° (VFE 150 / 125 KIAS) | EX TCDS |
| Ceiling | 25,000 ft | Textron |
| Avionics | Garmin G1000 NXi: two PFDs + MFD, GFC 700 autopilot (the sim has one PFD and the MFD) | Textron |

## Property contract (all SI; convert only at the gauges, `core/units.gd`)

Pilot levers (written by input, cockpit levers, lessons; read by the FDM):
- `controls/throttle` 0..1 = power lever IDLE..MAX (forward range).
- `controls/reverse_1` 0..1 = power lever behind IDLE: 0 = idle, 0..0.5 beta (ground fine pitch), 1 = full reverse. (Same name the A320 uses.)
- `controls/prop_lever` 0..1: 0 = FEATHER, 0.1 = MIN 1,600 rpm, 1 = MAX 1,900 rpm (linear 0.1..1).
- `controls/condition` 0 = CUTOFF, 1 = LOW IDLE (~52 % Ng), 2 = HIGH IDLE (~65 % Ng). Int-valued step lever.
- `controls/starter` bool (starter switch START held / latched; the c208 starter switch is OFF / START / MOTOR: `controls/starter_motor` bool = MOTOR, cranks without ignition).
- `controls/ignition` bool (NORM = false: igniters on only with START; ON = continuous).
- `controls/fuel/firewall_shutoff` bool (true = closed), `controls/fuel/left_tank`, `controls/fuel/right_tank` bools (tank selectors ON).
- `controls/inertial_separator` bool (BYPASS = true).
- Existing ones unchanged: flaps (three detents), pitch_trim, rudder trim if present, brakes, parking brake, electrical masters (`controls/electrical/master_bat`, generator `controls/electrical/master_alt` = GENERATOR, `controls/electrical/avionics`), lights.

Engine outputs (FDM publishes; per engine `engines/1/...`, engine 1 also `engine/...` as today):
- `engines/1/rpm` = PROPELLER rpm (the tachometer), `engines/1/ng_pct` gas generator speed % , `engines/1/itt_k`, `engines/1/torque_nm` (prop shaft), `engines/1/fuel_flow_kgs`, `engines/1/oil_press_pa`, `engines/1/oil_temp_k`, `engines/1/running`, `engines/1/beta` (0..1 blade in beta/reverse), `engines/1/feathered` bool, `engines/1/igniters` bool.
- `engine/egt_k` mirrors ITT for generic code.

## Work split (agents own disjoint files)

1. **Flight model and systems** — `game/fdm/engine_turboprop.gd`, `game/fdm/propeller_governed.gd` (new), small hooks in `power_unit.gd` / `fdm_node.gd` (publish the outputs above), `game/aircraft/c208/config.json`, `aero.json`, `aero_extra.json` (if needed), aircraft.json sections `specs`, `limits`, `damage`, `systems`, `payload`, `cg_envelope`, `start`, `controls`, `failures`, `icing`, `atc`, `radio_type`; input: key bindings for prop lever, condition lever, reverse; electrical starter-generator keyed to Ng; tests `game/tests/test_c208_*.gd` against the numbers above.
2. **3D model and cockpit** — `tools/blender/c208_*.py`, `game/aircraft/c208/models/*`, `game/aircraft/c208/livery/*`, `preview.jpg`, aircraft.json sections `model`, `cockpit`, `lights`, `cameras`, `exhausts`, `ground`, `pushback`, `ramp`, `registration`, `livery`, `hull.json`.
3. **Glass panel and sounds** — G1000 NXi-style PFD / MFD with engine indication (EIS) in `game/ui/gauges/g1000_*.gd` (new files), `game/aircraft/c208/panel.json`, `game/aircraft/c208/sounds/*` made by `tools/32_c208_sounds.py`, aircraft.json section `audio`.

Integration (main session): `checklists.json`, docs/USAGE.md, the handbook `docs/site/index.html`, `tests/run_tests.gd` registration, full suite.
