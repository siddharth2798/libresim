# Findings, C172, second pass

Continues FINDINGS.md (C172-1 to C172-19 are there and not repeated). December 2026, commit 6626616. The list was written before any fix; what
happened to each point is under "Status".
**Every sim value below was read in the code or data, not measured**: no Godot run was made. "Derived" means computed by hand or by a small
script from `config.json`. Severity: **P** a pilot or student notices, **m** minor, **c** cosmetic or tiny. Paths are under `game/`.
Book keys: [IM] 172S NAV III, [R-IM] 172R steam gauges, [3A12] FAA data sheet, [DWG] and the rest in c172_exterior.md and SOURCES_c172_2.md.

## Status (25 December 2026)

Tests: `game/tests/test_c172_audit2.gd`, and `test_ga_exterior_detail.gd` for the model. 26, 29 and 38 (26 December): `test_c172_stance.gd` and `test_c172_panel.gd`.

| Id | Now |
|---|---|
| 20 | Fixed: `systems/annunciators.gd`, strip on the panel and in the 2D overlay |
| 21 | Fixed: two pumps, each with its own failure; one is enough for the gyros |
| 22, 23 | Fixed: start order, run-up, short and soft field, descent, balked landing, nine emergency lists. Priming and flooding are not modelled |
| 24 | Fixed: pitot heat no longer clears the static port |
| 25 | Fixed: track 2.553 m, in the flight model and the picture |
| 26 | Fixed with 38: at rest at 2,550 lb the tip clearance is 0.287 m (book 0.286), the axis 1.238 m (1.251), 3.3° nose-up. The gear legs are 0.10 m (nose) and 0.09 m (mains) longer on the same springs |
| 27 | Fixed: a flat battery locks the alternator out; 16 circuit breakers on the panel cut their circuits, trip on an overload, and the alternator field's opens above 31.5 V (`breakers.json`, `test_c172_breakers.gd`). The ratings are published: the 172S wiring diagram manual (24-61-01 and 24-62; NAV/COM 8 A, flap 10 A, the rest 5 A) and, for the shared landing and taxi breaker, the 172 service manual (20-47, 20-48; 15 A, 20 A on later aircraft). The trip times lie in the published band of an aircraft thermal breaker of another make (`test_c172_breaker_ratings.gd`); Cessna's own part has no published curve. Estimates: which radio has which RADIO number (the drawing leaves RADIO 1–5 blank), the DME on the ADF's breaker, the cooling time |
| 28 | Measured, not changed. One turn: at 8.2 s, 183 m lost; rotation stops 0.15 turn after the recovery inputs, 221 m lost in all, 105 KCAS. Two turns: 0.73 turn to stop, 305 m, 111 KCAS. Held in, the speed passes 107 KCAS by 12 s, the spiral the book describes |
| 29 | Fixed: engine dials two by two left of the airspeed indicator, clock above, tachometer below the vertical speed indicator, compass on the glareshield. Every round face was also 2.8 cm above its hole in the panel; they are centred now |
| 30 | Fixed: flap motor 8 A, pitot heat 4.5 A (estimates below their breakers) |
| 31 | Fixed: tab 22° up, 19° down |
| 32 | Fixed with the model: mains 0.213 m, nose 0.179 m |
| 33 | Fixed with the model: tail light at the top of the rudder |
| 34 | Fixed: the alternator starts at 450 rpm and gives full output from 1,300 rpm |
| 35 | Fixed: 193 °C in cruise, 222 °C in a climb, 107 °C at idle |
| 36 | Fixed: a caution after 30 s of cranking |
| 37 | Fixed: strut measured from the model |
| 38 | Fixed: see below |

**C172-38 The model is drawn about 5° nose-up (m).** Measured on `exterior.glb`. Against the flight model's level line, the wing chord
stands at 9.2 to 9.6° (real incidence about 1.5 to 2°) and the tailplane at +2.7° (about −3.4° derived from [DWG]). Outside and inside
models share the error, which comes from the FlightGear original. Effects: the propeller tip is too low (C172-26), and the fin top is at
about 2.1 m against 2.36 to 2.6 m. The span over the wingtip lights is 11.31 m against 11.00. The gear also stands about 11 cm forward and the tail end is about 14 cm long. The fix is to turn
both models and move the eye point, cameras, gauges, lights, hull points and sounds with them.

**How it was fixed.** `aircraft.json` `model.pitch_deg` −5.2 turns both glbs, with `origin_m` fitted together with it to the stations of
[DWG]: the hub, both axles, cowl, belly, wing leading edge and tail agree within about 3 cm; the wing's trailing edge and the tail tie-down
are 0.2 to 0.28 m off and were left. Data in the glb's own frame (eye, gauge places, levers, exhausts) turns with it; lights, hull points and the propeller hub are
structural and were moved. The propeller and spinner were turned back onto the thrust line. The wing outboard of the struts was squeezed to a half span
of 5.499 m (`tools/blender/c172_hires/span.py`). Now: span 10.998 m, fin top 2.49 m above the reference line. The drawing's own wing
stood 3.7 to 4.4° nose-up (chord line, trailing edge to the farthest point) out to the tip, with no washout. `tools/blender/c172_hires/incidence.py`
turns each section about its leading edge: 1.5° nose-up out to BL 103, then 3°37′ less, −2.1°, at BL 208, with the flaps, ailerons and their
hinge lines, strut heads, lights, fuel caps, vents, pitot tube and aerials. The trailing edge rises 8.3 cm at the root and 12.7 cm at the tip.
The washout is Cessna's own (Structural Repair Manual SESR04 for 1996 on, 57-22-00 p. 601); that it lies outboard of the strut is from the older service
manuals (18-8). The 1.5° at the root is from a secondary paper, with no primary source found. The cabin top follows it above the doors, and the lift fades out down the rear window. Measured on the rebuilt model: 1.3 to 1.7° inboard,
about −1.9° at y 5.2 m; span, height, stance and propeller clearance are unchanged. The crash outline's roof line was up to 0.27 m above the skin and
was measured again.

## Ranked

| Id | What | Sev |
|---|---|---|
| C172-20 | No annunciator panel: low fuel, oil pressure and vacuum lamps are missing | P |
| C172-21 | One vacuum pump; the aircraft has two | P |
| C172-22 | Start checklist puts the mixture rich before cranking; no priming, hot or flooded start | P |
| C172-23 | No emergency checklists, and gaps in the normal ones | P |
| C172-24 | Pitot heat also clears ice from the static port | m |
| C172-25 | Main wheel track 14 % too narrow | m |
| C172-26 | Two propeller heights, neither the book's; clearance 0.14–0.15 m or 0.40 m against 0.286 | m |
| C172-27 | No breakers, no overvoltage trip, no lock-out of the alternator by a flat battery | m |
| C172-28 | Spin: never compared with the book | m |
| C172-29 | Tachometer and engine gauges are on the wrong side of the panel | m |
| C172-30 | Electrical loads above their breakers: flap motor 15 A on 10 A, pitot heat 10 A on 5 A | m |
| C172-31 | Trim tab moves +28/−13°; the 172S has 22° up, 19° down | c |
| C172-32 | One wheel radius for all three wheels | c |
| C172-33 | White tail light at the bottom of the rudder | c |
| C172-34 | VOLTS lit at every idle | c |
| C172-35 | Cylinder heads about 60 °C too cool in cruise | c |
| C172-36 | Starter can crank for ever | c |
| C172-37 | Wing strut in the hull outline leans the wrong way | c |

## Details

**C172-20 Annunciators (P).** Read: only VOLTS exists, a steady word drawn over the switch row (`ui/gauges/switch_row.gd:79-80`);
`aircraft/c172/panel.json` has no annunciator item. Book [R-IM] Sec 7: a strip above the altimeter with L / R LOW FUEL (below about 5 gal for
60 s), OIL PRESS (below 20 psi), L / R VAC (below 3.0 inHg), VOLTS (below 24.5 V); each flashes 10 s, then stays on; a TST switch lights all.
Size: four of five warnings absent. Test: left tank at 4 gal for 61 s, then a left low-fuel property is true; at 59 s it is false. Engine
stopped with the master on: oil-pressure lamp true.

**C172-21 Vacuum (P, failure training).** Read: one pump, one failure, suction to 0 (`systems/vacuum.gd:31-35`,
`systems/failure_catalog.gd:28`). Book [R-IM] Sec 6 item 37-01-S and Sec 7: two engine-driven pumps with check valves; one failing leaves suction
normal and lights its lamp. Size: a single failure takes both gyros instead of none. Test: fail the left pump at 2,400 RPM, suction stays at
or above 4.5; fail both, it falls below 3.0.

**C172-22 Starting (P).** Read: `aircraft/c172/checklists.json:17` checks the mixture at 0.9–1.0 before START, and `ui/engine_hint.gd:17`
says the same. The engine fires 1 s after there is spark, fuel and mixture (`fdm/engine_piston.gd:95-97`), whatever its temperature. Book [IM]
Sec 4, [R-IM] 4-7: mixture at cut-off, prime with the auxiliary pump for 3–5 s if cold, START, then rich as it fires. The model has no
auxiliary pump (the checklist file says so), so priming, flooding, vapour and the backup for a failed engine-driven pump cannot be taught.
Small step: change the order, which the engine code already accepts (read). Test: the item order in the list is cut-off, START, rich.

**C172-23 Checklists (P).** Read: `aircraft/c172/checklists.json` has ten normal lists and no emergency list. Against c172_procedures.md:

| Missing or different | Book |
|---|---|
| Engine failure, fires, electrical, vacuum, icing, static blocked, spin | [IM] and [R-IM] Section 3 |
| Descent; short-field and soft-field take-off; short-field and balked landing | [IM] 4-19 to 4-23 |
| Seat backs, passenger briefing, avionics breakers, annunciators, throttle friction lock | [R-IM] 4-7 on |
| Trim is set before the run-up (line 39) | after it, [R-IM] item 22 |
| Flaps up "above 500 ft AGL" (line 56) | once clear of obstacles and at 60 KIAS, [IM] 4-30; no height is given |
| Before Landing has the landing light only (line 72) | landing and taxi lights, [IM] 4-22 |

Test: the C172 list names include an engine failure list, and line 72's item checks both lights.

**C172-24 Static port heat (m).** Read: `systems/icing.gd:137-139` clears `pitot` and `static_ice` together when pitot heat is on, for every
aircraft. Book [R-IM] Sec 7: the heating element is in the pitot tube only; a blocked static port needs the alternate source. Size: the
static-blocked exercise solves itself. Test: C172, both iced, pitot heat on for 60 s in clear cold air: `pitot` 0, `static_ice` not 0. Keep it as
aircraft data, since other types heat the static ports.

**C172-25 Main wheel track (m).** Read: mains at y ±1.0922 m (`aircraft/c172/config.json:110, 126`), track 2.184 m. Book: 2.553 m [DWG], 8 ft 4½ in.
Size −14 %. Derived: side load to tip, CG 1.35 m up, 0.81 g against 0.95. Nose wheel to main distance is right (1.651 m). The visual wheels
stand at about ±1.11 m (`aircraft/c172/hull.json`), so the 3D model and the gear must move together. Test: track 2.55 ± 0.03 m. Check the
ground-turn test of C172-5 again after the change.

**C172-26 Propeller height (m).** Read: thrust line and hub in `config.json:278-282` at z 0.676 m; the strike check uses its own hub at z 0.926
(`aircraft.json:202`, `fdm/damage.gd:200`). Derived, at rest on the springs, 760 to 1,157 kg: hub axis 1.09–1.11 m and tip clearance
**0.14–0.15 m** for the thrust line; about 1.35 m and **0.40 m** for the strike check. Book [IM] Fig 1-1: clearance 11¼ in (0.286 m), axis
49.25 in (1.251 m). The soft nose spring (26,269 N/m, `config.json:98`) sinks 0.09–0.10 m. Size: strikes come 0.11 m too late. Test: at rest at
2,550 lb the clearance seen by the strike check is 0.286 ± 0.03 m.

**C172-27 Breakers and lock-out (m, failure training).** Read: no breaker anywhere in `systems/`. The alternator needs only BAT and ALT on
(`systems/electrical.gd:86, 105`), so a battery run flat with ALT off recovers at once when ALT goes back on (lines 114-116). Book [R-IM] Sec 7
and 3-22: the overvoltage trip (about 31.5 V) opens ALT FLD, one reset is allowed; a flat battery drops its contactor and the alternator
cannot be restarted. Test: ALT off until charge is 0, ALT on, bus stays below 20 V.

**C172-28 Spin (m, not measured).** Read: `tests/fdm_spin_rig.gd` holds full controls for 10 s with the ailerons neutral, then allows 8 s to recover;
`tests/test_aero_extra.gd:89-92` asks for a left spin faster than 60°/s at alpha above 0.35 rad, and 20°/s or less at the end. Book [IM] 4-39 to
4-41: recovery within ¼ turn from up to 2 turns; at least 1,000 ft for one turn with recovery; past 2–3 turns it tends to become a
spiral, most often to the right, and speed rises. The sim is required to stay in a steady 10 s spin. Test: 1-turn left spin, turns after recovery inputs
0.25 or less and height lost near 300 m; print speed and alpha at 3 turns. Measure before changing any aerodynamics.

**C172-29 Panel layout (m, for the cockpit model).** Read: `aircraft.json:96` puts the tachometer below the turn coordinator, left of the yoke, and
`:101` puts the engine gauge strip far right (y +0.33). Book [R-IM] Fig 7-2: tachometer below the vertical speed indicator, right of the yoke;
the four engine and fuel gauges in a two-by-two block left of the airspeed indicator, with the clock above. The six-pack, both course indicators, the ADF
and the radio stack agree. Test: tachometer y greater than the heading indicator's; strip y less than the airspeed indicator's.

**C172-30 Loads and breakers (m).** Read: `aircraft.json:217-218` flap motor 15 A, pitot heat 10 A. Book: flap breaker 10 A [IM], pitot heat
switch-breaker 5 A in the steam panel [R-IM] (10 A in NAV III [IM]). A steady load above its breaker would trip it. Real amps: not published. Test: each
load is at or below its breaker rating.

**C172-31 Trim tab (c).** Read: `aircraft.json:69` maps the tab to +13 / −28°. Book [3A12]: 22° up, 19° down for the 172R and 172S. 28° / 13° is
the older models' rigging. It is the drawn angle; trim force comes from the aero tables. Test: the end values of the map.

**C172-32 Wheel radius (c).** Read: `aircraft.json:82`, 0.179 m three times. Book, Goodyear: mains 0.213–0.222 m free, 0.175 m under rated load; nose
0.173–0.18 m free, 0.145 m loaded. So 0.179 suits a loaded main wheel, and a nose wheel should turn about 20 % faster on the ground. Test: nose
radius smaller than main radius.

**C172-33 Tail light (c).** Read: `aircraft.json:137`, z 0.45 m, "lower trailing edge". Book [DWG]: top of the rudder trailing edge, about
1.68 m above the propeller axis (c172_exterior.md). Belongs with the new model. Test: light z above the tailplane.

**C172-34 VOLTS at idle (c).** Read: the alternator gives nothing below 700 RPM (`systems/electrical.gd:104-105`, `aircraft.json:215`) and the engine idles at
592 (FINDINGS.md C172-17), so the lamp is on at any idle, whatever the load. Book [R-IM] 3-11: it *may* light at low RPM with a load. Output at idle: not
published. Test: idle with the avionics and lights off: lamp out.

**C172-35 Cylinder heads (c).** Read: `fdm/engine_piston.gd:126-129`. Derived for 65–75 % power at 60 m/s and 15 °C: 121–137 °C. Guide [EAA]: 182–204 °C.
Oil from the same code comes to about 86 °C, which is right. No gauge shows cylinder heads. Test: cruise at 75 %, heads 180–210 °C.

**C172-36 Starter (c).** Read: cranking costs 150 A and has no time limit (`systems/electrical.gd:100-101`). Book [IM]: 10 s on, 20 s off, three times, then 10 min
rest. Test: after 40 s of cranking without a rest a caution is shown.

**C172-37 Strut (c, model).** Read: `aircraft/c172/hull.json`, strut from x 1.7 at the foot to 1.55 at the wing. Book [DWG]: it leans **aft** going up, foot FS 27.7,
0.18 m further aft at the top. Goes with the new model. Test: top x greater than foot x.

## Checked and right

Control travels (ailerons 20/15, elevator 28/23, rudder 16 along the waterline), flap stops, wheelbase, magneto order, stall horn without power,
battery 12.75 Ah, bus lamp at 24.5 V, fuel-flow arc 0–12, tachometer arcs, landing and taxi lamps in the left wing only, run-up limits.

## Not checked, and why

Everything that needs a run: spin figures, tipping, rest attitude on real ground, propeller strike height. Flap time: the sim uses 4 s for 0–30°
(`config.json:242-259`); no published figure exists to compare.
