# Cessna 208B audit, second pass: findings C208-16 to C208-34

Continues FINDINGS.md (C208-1 to C208-15). Book values and page numbers: `c208_exterior.md`, `c208_handling.md`,
`c208_abnormal.md`; source keys: `SOURCES_c208_2.md`. Paths are under `game/`.

**How far to trust this.** The sim was only **read**. Nothing was run, no test was executed, nothing was measured here.
"Calculated" means the formulas in the code were worked out by hand outside Godot. The one measured sim value (glide 11.6)
is the suite's own number, quoted from docs/C208-DATA.md. Most book values come from the 675 shp 208B manual; where the EX
could differ, the entry says so.

Severity: P = the pilot gets a wrong result or a false warning; m = moderate; c = cosmetic or completeness.

## Status (25 December 2026)

Tests: `game/tests/test_c208_audit2.gd`, `test_c208_controls.gd` (23, 25, 27, 30), `test_c208_cards_air.gd` (glide) and `test_ga_exterior_detail.gd` (model). The "Sim" column of the
list below is the state **before** the fixes.

| Id | Now |
|---|---|
| 16 | Fixed: 13.1. Clean induced drag × 0.80 below the stall |
| 17 | Fixed: the alarm follows the book's rule |
| 18 | Fixed: 92 °C at full power on a 40 °C day, 79 °C in cruise |
| 19, 20, 28 | Fixed with the model: one exhaust on the right, wheelbase 4.06 m, two lamps per switch |
| 21 | Improved: 19 ft-lb at the 400 ft-lb check (book about 25) |
| 22 | Fixed: the reservoir holds 9.5 kg and burns at the engine's own flow: 183 s at high power, about 9.7 min at LOW IDLE (book 3 and 9 min; it was 16.7 min before C208-30). RSVR FUEL LOW added |
| 23 | Fixed: rudder trim (35 % of the travel) and aileron trim (20 %), both still estimates: the TCDS (A37CE) gives the aileron tab's ±15° and its servo action (50 % of the aileron travel), and the handbook (7-9) says rudder trim works through the nose-wheel bungee, but neither says how much roll or yaw the trims hold. Keys or an axis; no wheels in the 3D cockpit |
| 24 | Fixed: restarts without the starter from 100 KIAS |
| 25 | Weak battery cranks slower and starts hotter; a caution after 30 s of cranking. The starter drops out at 46 % Ng with the switch still on; the generator waits for the switch |
| 26 | Fixed: 38 Ah |
| 27 | Fixed, with a knob that slides 35 mm out of the panel (the travel is an estimate): CABIN HEAT takes 65 ft-lb standing and 80 in climb and cruise below the torque limit, nothing at it, +7 lb/h book (+5 sim) at the same torque; left on for a start the ITT peaks at 1,114 °C (789 °C without). The ITT figures are estimates |
| 29 | Fixed: 1 V lower, takes over only when the generator cannot carry the bus; STBY PWR ON and INOP |
| 30 | Fixed as an estimate: 130 lb/h at LOW IDLE, 140 at HIGH IDLE, 96 to 136 during a start. No published PT6A-140 or -114A idle flow was found (second search 2026-12-26: list in SOURCES_c208_2.md). The nearest is 114 lb/h (0.0144 kg/s at 7 % power) for the smaller 680 shp PT6A-27, from an operator's copy of an engine data sheet. The start range and the 9 min reservoir agree on 130. Climb and cruise flows did not move |
| 31 | Fixed: engages from 80 to 175 KIAS, drops out in a stall |
| 32, 33, 34 | Fixed: tab ±15°, normal checks added, nine emergency lists with the icing speeds |

Model points kept on purpose: the roof is 9 cm and the belly 17 cm lower than in the drawings, and the windscreen is steeper, so that the
existing cockpit still fits.

| Id | What | Sim | Book | Sev |
|---|---|---|---|---|
| C208-16 | Glide ratio, feathered, with pod | 11.6 | 13.0 (12.8 to 13.2) | P |
| C208-17 | FUEL SELECT OFF with one selector off | always red | only if the other tank is low, or on the starter | P |
| C208-18 | Oil temperature on a hot day | about 106 °C in a climb at 40 °C | 74 to 80 °C recommended, 99 °C limit | P |
| C208-19 | Exhaust stacks | two, left and right | one, right | P |
| C208-20 | Wheelbase | 3.65 m | 4.06 m | P |
| C208-21 | Inertial separator loss | 2 to 4 ft-lb at part power | 25 ft-lb at 400 ft-lb; 100 in climb and cruise | m |
| C208-22 | Reservoir after loss of feed | 120 s at any power | about 3 min maximum continuous, 9 min idle | m |
| C208-23 | Rudder and aileron trim | none | both fitted | m |
| C208-24 | Air start without the starter | impossible below about 35 % Ng | allowed from 100 KIAS (140 feathered) | m |
| C208-25 | Weak battery and starter limits | no effect, no limits | under 24 V risks a hot start; 30 s on, 60 s off | m |
| C208-26 | Battery capacity | 42 Ah | 38 Ah | m |
| C208-27 | Cabin bleed heat | not modelled | −65 ft-lb take-off, −80 climb and cruise; hot start if left on | m |
| C208-28 | Landing and taxi lamps | landing left, taxi right | one of each in **each** wing | m |
| C208-29 | Standby alternator | adds to the generator at 28.5 V; no message | about 1 V lower, takes over alone; STBY PWR ON | m |
| C208-30 | Fuel flow at LOW IDLE | about 77 lb/h | 90 to 140 lb/h just after light-off | c |
| C208-31 | Autopilot engage speed | any | 80 to 175 KIAS; off in a stall | c |
| C208-32 | Elevator trim tab picture | +15 / −25° | ±15° | c |
| C208-33 | Checklists | several real checks missing | see below | c |
| C208-34 | Icing speeds | none given | 120 / 105 / 95 KIAS (flaps 0 / 10 / 20) | c |

## Priority

**C208-16 Glide 10 % too steep.** `tests/test_c208_cards_air.gd:81-98` aims at 11.4 ± 10 %; docs/C208-DATA.md:91 and :123
hold the same target. That target is a misreading of POH Fig 3-1: at 20,000 ft the pod band is at 42.1 to 43.5 NM, not
37.5 (chart, enlarged, ±0.5 NM). So the sim matches a wrong number. The EX has the same airframe; its feathered 4-blade
propeller may differ a little.
Test that fails now: glide ratio 13.0 ± 5 % at 95 KIAS, 8,750 lb, feathered.
Look first at feathered-propeller drag: cruise and climb already match, so do not cut airframe drag to fix this.

**C208-17 False red warning.** `ui/gauges/g1000_alerts.gd:29-30` raises FUEL SELECT OFF, with the repeating chime, when either
selector is off. Balancing fuel is done by switching one tank off (POH 4-28), so the normal procedure sets off the alarm.
Rule (POH 3-43, 7-20): both off; or one off and the other tank at or below about 25 gal; or either off with the starter on.
Test that fails now: left off, right on with 60 gal, starter off: no alert. Keep the test for both off
(`tests/test_c208_panel.gd:142`).

**C208-18 Oil runs hot.** `fdm/engine_turboprop.gd:257-258`: target = outside air + 45 + 30 × load, with no thermostat or
cooler limit. Calculated: full-power climb at 1,200 fpm peaks at 97 °C from a 30 °C field, 102 °C from 35 °C and 106 °C
from 40 °C, with about 3 minutes above the 104 °C red line; low-level cruise on the 40 °C day settles near 105 °C. The
book allows flight up to ISA +35 °C, 50 °C at sea level (POH sec. 2, Fig 5-5), and recommends 74 to 80 °C (POH 2-9). Indian summer fields reach these
temperatures, so players will see a false red gauge.
Test that fails now: 5 min at climb power, 40 °C day: oil temperature at or below 99 °C.

**C208-19 One exhaust, not two.** `aircraft/c208/aircraft.json:290-295` lists stacks at y −0.67 and +0.67, and the model has
both. The real aircraft has one, on its right, low behind the oil cooler (POH 7-54, brochure photos).
Test that fails now: one entry, y > 0.

**C208-20 Wheelbase 0.41 m short.** `aircraft/c208/config.json:76` puts the nose wheel at x 1.35 with the mains at 5.0:
3.65 m. Published: 13 ft 4 in = 4.06 m (SD-EX, POH 1-3), so the nose wheel belongs at x 0.94. Also change
`aircraft/c208/hull.json:24-26` and `ground.nose_gear_m` (2.95) in `aircraft.json:298`. Nose-wheel load, ground attitude and
turning radius all move. Calculated radius: about 10.8 m now, 11.2 m after; `tests/test_c208_ground_turn.gd` allows 11.3.
Test that fails now: wheelbase 4.06 ± 0.05 m.

## Moderate

**C208-21 Separator costs too little.** `config.json:277` `bypass_power` 0.97. The fuel control in
`engine_turboprop.gd:174-175` raises Ng to make up the loss, so at part power almost nothing is lost. Calculated drop: 4 ft-lb
at 400 ft-lb static, 60 to 66 ft-lb near full power at 10,000 ft. Book, 675 shp: about 25 ft-lb at the 400 ft-lb check;
100 ft-lb in climb and cruise when not torque limited; +15 lb/h at the same torque. No EX figure exists. The pilot's
separator check before take-off shows nothing in the sim.
Test that fails now: at 400 ft-lb static, BYPASS drops torque by 15 to 40 ft-lb.

**C208-22 Reservoir is a flat timer.** `aircraft.json:55` `line_s` 120, counted down in `systems/fuel.gd:81` at any power.
Book from full: about 3 min at maximum continuous, 9 min at idle (POH 3-34, 675 shp). About 21 lb of fuel gives both; at the
EX's take-off flow that is about 2.4 min. No RSVR FUEL LOW either (already open in FINDINGS.md).
Test that fails now: both selectors off at LOW IDLE: still running after 5 min.

**C208-23 No rudder or aileron trim.** `aircraft.json:161` says `controls/rudder_trim` moves nothing, and nothing in `fdm/`
or `systems/` reads it. The aircraft has both (SD-EX 9.1, POH 7-9), so a climb now needs held right rudder.
Test that fails now: full rudder trim changes sideslip in steady flight.

**C208-24 No air start without the starter.** `engine_turboprop.gd:235-236`: airflow turns the gas generator to at most 8 % at
100 m/s, so 4 to 6 % at 100 to 140 KIAS, under `ng_light` 8 % (`config.json:253`). Below `ng_self` 35 % it would hang anyway
(line 226). Calculated: after a flame-out from cruise there are about 8 s to relight, then the starter is the only way.
Book: 100 KIAS or more, 140 if feathered, below 20,000 ft, Ng not zero (POH 3-11, 3-12).
Test that fails now: Ng run down, 120 KIAS, 8,000 ft, ignition ON, LOW IDLE: reaches 52 % Ng.

**C208-25 Starter too forgiving.** `config.json:252` `ng_starter` 24 % whatever the voltage; the only check is 15 V
(`aircraft.json:54`). Book: 24 V before a start, 30 s on and 60 s off, and a cut-out at 46 % Ng (POH 2-7, 4-18, 7).
Test that fails now: battery at 30 % charge gives a lower cranking Ng and a higher peak ITT than a full one.

**C208-26 Battery 42 Ah.** `aircraft.json:54`. FINDINGS.md kept this because the 38 Ah figure was for the short 208. The EX's own
specification now says 24 V, 38 Ah (SD-EX 9.3), so the reason to keep it is gone. Size −10 %.
Test that fails now: `battery_ah` equals 38.

**C208-27 No cabin heat.** No bleed heat in the engine or systems code. Book, 675 shp: −65 ft-lb at take-off, −80 in climb and
cruise, −65 fpm; leaving it on for a start overheats the engine. Useful in Ladakh, not elsewhere.

**C208-28 Lamps.** `aircraft.json:284-287`: one landing lamp left, one taxi lamp right. Real: a landing and a taxi light in each
wing window, taxi inboard, |y| 4.75 to 5.13 m (SD-EX, POH 7-79). Four lamps cost more: keep the second pair unlit glass on
the low presets.
Test that fails now: two lamps per switch, mirrored in y.

**C208-29 Standby alternator.** `systems/electrical.gd:108-109` adds its 75 A to the generator's and line 115 holds 28.5 V either
way. Real: it waits about 1 V lower and carries the bus only when the generator is off, with STBY PWR ON (white) above 10 A.
`g1000_alerts.gd` never raises that message, though the state exists; and STBY PWR INOP (line 36) needs a failure, while the
real one also shows with the switch OFF.
Test that fails now: generator tripped, standby on: bus 27 to 28 V and STBY PWR ON.

## Small

- **C208-30** Idle flow calculated from `engine_turboprop.gd:214`: LOW IDLE 77 lb/h, HIGH IDLE 107. The book range is for the first
  moments after light-off on the 675 shp engine, so this is weak evidence. Do not tune to it alone.
- **C208-31** `systems/gfc700_modes.gd:82-84` checks power, AHRS, bank and pitch but no speed. Book: engage from 80 KIAS, maximum 175,
  and a drop-out in a stall (POH 2, 3-77). Test: no engagement at 70 KIAS.
- **C208-32** `aircraft.json:141-142`: the type certificate gives ±15° for the elevator tabs (EASA 2.2).
- **C208-33** `aircraft/c208/checklists.json` lacks: separator check at 400 ft-lb, overspeed governor test (1,750 ± 60 rpm), standby
  power test, heat ON below 5 °C (it says "if icing is possible"), 1,900 rpm before an approach, standby alternator off after
  landing, and any emergency list. It also starts with avionics off, while the book needs avionics 1 on to see the engine page.
- **C208-34** No minimum speed in ice appears anywhere. AD 2007-10-15 numbers are for the boot-type kit; the EX with TKS may differ.

## Checked and right (read only)

Stall speed rise in ice (about 20 KIAS in both); VMO, VA and VFE; position error table; oil pressure and VOLTAGE LOW limits; feather
below 15 psi; propeller range; reverse limit 1,825 rpm; climb 85 to 95 KIAS; ITT and Ng gates in the start; FUEL LOW at 25 gal.

## Docs to correct when these are fixed

Done: docs/C208-DATA.md now carries the 13.0 glide target.
