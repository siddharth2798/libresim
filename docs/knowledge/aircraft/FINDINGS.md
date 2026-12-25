# Aircraft audit — sim against the knowledge base (C172S, C208B EX, A320)

Written Dec 2026. Nothing in game/ was changed; fixes wait for review. Every C172 number marked **measured** comes from
the probe `game/tests/debug_kb_c172.gd` (+ `_land.gd`, `_cruise.gd`, `.tscn`; not in the suite), which flies the bare FDM
at 2,550 lb, zero wind, as `tests/test_fdm_cards.gd` does. Run:
`~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/debug_kb_c172.tscn -- --only=<cases>`.
C208 and A320 entries come from the two sub-agents (read from code and config, plus `--suite=test_c208` 96/96 passing; no
A320 runs). Book values and their documents: c172_*.md, c208_*.md, a320_*.md, SOURCES.md.

Severity: **P** pilot-noticeable · **m** minor · **c** cosmetic. KIAS/KCAS conversions use the POH calibration tables.

## Ranked summary

| # | Aircraft | Finding | Sev |
|---|---|---|---|
| C172-1 | C172 | Best-climb speeds ~20 kt too fast: sim Vy ≈ 92 KCAS (890 fpm), Vx ≈ 83; book Vy 73, Vx 62 KCAS. At 62 KCAS the sim climbs 400 fpm | P |
| C172-2 | C172 | Short-field climb-out at 56 KIAS flaps 10 is weak: 36 fpm at 8,000 ft 20 °C, never clears 50 ft (book 3,880 ft total) | P |
| C172-3 | C172 | Airspeed indicator reads 3–4.5 kt below the book KIAS near the stall (AoA factor on top of the calibration table) | P |
| C172-4 | C172 | Full throttle level at SL: 134 KTAS at 2,818 RPM (over the red line); book max speed 126 KTAS | P |
| C172-5 | C172 | Tightest ground turn 11.5–19.4 m to the wingtip; book 8.37 m (27 ft 5½ in). Nose wheel will not castor past 10–12° | P |
| A320-1 | A320 | Flaps and slats share one hydraulic logic (G or B); real slats G+B, flaps G+Y, half speed on one system | P |
| A320-2 | A320 | No RAT / emergency generator | P |
| A320-3 | A320 | Main gear track 8.65 m; real 7.59 m | P |
| C208-1 | C208 | Flap detents 0/10/20/30 with 175 KIAS on 10°; EX: 0 / 15° (150 KIAS) / 30° (125 KIAS) | P |
| C208-2 | C208 | Ground turn radius about 40 % wide (castor 30°, real 51.5°) | P |
| C208-3 | C208 | G1000 alert list wrong in several places (ITT warning that does not exist, missing alerts, wrong levels/text) | P |
| C208-4 | C208 | EX take-off roll 1,179 ft vs 1,399 ft (−15.7 %) at SL 8,807 lb ISA | P |
| C172-6 | C172 | Cruise fuel flow at the book's recommended lean +4 % (77 %) to +18 % (48–57 % power) | P |
| C172-7 | C172 | Empty weight 1,500 lb at 41.0 in; book standard 1,663 lb (sample 1,642 lb at 38.1 in) | P |
| C172-8 | C172 | Battery 35 Ah; book (NAV III) 12.75 Ah → ~3× battery-only endurance | P |
| A320-4…15, C208-5…15, C172-9…19 | | see the sections below | m / c |

## C172S

**Fixed 2026-12-21** (drag polar and propeller thrust curve, `tools/06_jsbsim_to_json.py` SPECS c172 `drag_retune` and
`ct_factor_vs_j`; ASI tables in `aircraft.json` and `systems/pitot_static.gd`). Measured after, SL ISA 2,550 lb:

| Finding | Before | After | Book |
|---|---|---|---|
| C172-1 climb at 62 / 74 / 86 KCAS | 6.4 % / 8.8 % gradient; Vy ≈ 92 | 615 fpm 9.6 % / 712 fpm 9.3 % / 669 fpm 7.5 % | Vx 62, Vy 73 KCAS, 730 fpm |
| C172-2 flaps-10 climb at 60.6 KCAS, SL / 8,000 ft 20 °C | 341 / 36 fpm, never clears 50 ft | 614 / 210 fpm, 50 ft at 4,422 ft (SL 1,734 ft, book 1,630) | 3,880 ft total |
| C172-3 ASI at the clean / flaps-30 stall, cruise | 43.5 / 37.3, 2–2.7 kt low | 48 / 40, +3 kt (book table per flap setting) | 48 / 40, +3 |
| C172-4 full throttle level, SL | 134.1 KTAS, 2,818 RPM | 126.4 KTAS, 2,771 RPM | 126 KTAS, red line 2,700 (RPM kept, see below) |
| C172-4 power at 8,000 ft, 2,700 RPM, full throttle; climb 72 KIAS at 0 °C / 20 °C | 71 %; 393 / 309 fpm | 76 %; 428 / 320 fpm (probe), 391 card | 77 %; 405 / 345 fpm |
| C172-9 ground roll, lift-off 57.6 KCAS | 1,054 ft | 1,001 ft (static thrust kept, see C172-5) | 960 ft |
| C172-10 glide, magnetos off, 68 KCAS | 8.1 | 9.6 (propeller still stops) | 9.1 windmilling |

Tests: `tests/test_fdm_cards.gd` (`test_fdm_climb_vx_vy_speeds`, `test_fdm_max_speed`, the takeoff card now lifts off at the
book speed), `tests/test_asi_calibration.gd`. Probe: `tests/debug_c172_polar.tscn`.

**Fixed 2026-12-21, second pass:**

| Finding | Before | After | Book |
|---|---|---|---|
| C172-10 glide, magnetos off, 68 KCAS | 9.6, propeller stopped | 9.1, windmilling 638 RPM (stops below about 62 KCAS) | 9.1 windmilling |
| C172-12 alternate static at 100 KCAS | ASI +10–15 kt, altimeter +94 ft | ASI 105 (book 105), altimeter +22 ft | ≤ 11 kt, < 50 ft |
| C172-13 VNE / VFE checked against | KCAS | KIAS (book tables per flap setting): 161 KCAS = 164 KIAS is over VNE | KIAS |
| A320-3 main gear track | 8.65 m | 7.59 m | 7.59 m |
| C208-2 nose wheel castor; geometric wingtip turn radius | 30°; 14.3 m | 51.5°; 10.9 m | 51.5°; 10.3 m |
| C172-8 battery, alternator failed, about 9 A | 35 Ah, about 3.9 h | 12.75 Ah, 85 min to a dead bus | 24 V 12.75 Ah |
| C172-6 fuel flow, 50 °F rich of peak: 8,000 ft 2,500 / 2,300 RPM; 2,000 ft 2,550 / 2,300 | 9.3 / 8.4; 10.9 / 9.4 gph | 8.4 / 7.3; 10.0 / 8.1 gph | 8.6 / 7.1; 10.5 / 8.1 gph |

- C172-10: engine friction (`fdm/engine_piston.gd` `friction_shape`) falls with crank speed as SI-engine friction mean
  effective pressure does (Heywood: fmep = 0.97 + 0.15 N + 0.05 N² bar), 1.0 at 2,700 RPM and 0.63 at 700. Full power is
  unchanged (calibrated at max RPM). The closed-throttle airflow went from 0.36 to 0.33 of ambient to keep idle at 571 RPM
  (was 577; book about 600). Test: `test_fdm_cards.gd` `test_fdm_glide` (windmilling), `test_engine_start`.
- C172-6: the EGT falls 400 K per unit of equivalence ratio rich of peak, not scaled with power (`engine_piston.gd`
  `_update_temps`; was 140 K scaled with power), so 50 °F rich of peak is φ 1.10 (was 1.21–1.28) and 0.50 lb/hp/h at
  half power (book 0.49). Test: `test_fdm_cards.gd` `test_engine_lean_50f_rich_of_peak`.
- C208-2: `game/aircraft/c208/config.json` NOSE `castor_deg` 30 → 51.5 (SD208). Test: `test_c208_ground_turn.gd` checks
  the geometry (turn centre wheelbase / tan(castor) off the centreline). The flown braked pivot is not tested: it
  sticks below about 300 ft-lb and slides above (at 350 ft-lb a 14.4 m circle at 34°/s, the nose wheel reaching 36°;
  at 500 it runs away), the same tyre stick-slip that leaves C172-5 open.
- C208-3: `ui/gauges/g1000_alerts.gd` raises the CRG's texts and levels: FUEL SELECT OFF a warning, STARTER ON a
  caution, CHIP DETECT, L / R / L-R FUEL LOW, GENERATOR OFF from the starter-generator's state (a failure as well as
  the switch), STBY PWR INOP; the red ITT now raises ETM EXCEED (caution) instead of an "ITT" warning that the guide does
  not have; FUEL SHUTOFF and INERT SEP BYPASS are gone. Not done: the messages with no model behind them (RSVR FUEL
  LOW, FUEL PRESS LOW, FUEL BOOST ON, VOLTAGE HIGH, EMERG PWR LVR, ENGINE FIRE, DOOR UNLATCHED, P/S HEAT, AMPS) and the
  CAS chime (the Caravan has none yet; warnings should repeat until acknowledged). Test: `test_c208_panel.gd`
  `test_c208_eis_ranges_and_alerts`.
- C208-5 (part): the EX's numbers in the checklists, the start lesson and the handbook: max climb ITT 825 °C (was 765,
  the -114A's), starter off at 52 % Ng (was 46), low idle about 55 % (was 52, the 675 shp 208B's; the sim idles at 56 %).
  The lesson's steps now finish at Ng ≥ 52 % and 52–58 %. Not changed: reverse Np 1,834 rpm is the topping governor's
  0.5 % droop over its 1,825 setting; the oil temperature band, the 42 Ah battery (spec 38, low confidence), the climb
  speeds (source unverified), VNV, the emergency power lever and the fuel reservoir model.
- A320-1: slats on GREEN + BLUE and flaps on GREEN + YELLOW, half speed on one system (`airliner_hydraulics.gd`
  `slats_rate_factor`, `flaps_rate_factor`; read by `fdm_airliner_props.gd` into `flight_controls_airliner.gd`). Before:
  both moved on "GREEN or BLUE" at full speed, and the rate factor was published but unused. Tests:
  `test_airliner_systems.gd` `test_airliner_hyd_ptu_and_failures`, `test_a320_surfaces.gd`
  `test_flaps_and_slats_on_their_own_hydraulics`.
- C172-12: the cabin sits 5 % of the impact pressure below ambient (`pitot_static.gd` `ALT_STATIC_Q_FRAC`). Test:
  `test_asi_calibration.gd` `test_asi_c172_alternate_static_reads_book`.
- C172-13: `fdm/damage.gd` turns KCAS into KIAS with the same calibration as the ASI (`systems/airspeed_cal.gd`). Test:
  `test_damage_limits.gd` `test_c172_limits_are_indicated_airspeed`.
- A320-3: config.json main gear y ±3.795 (the model's wheels sit at ±3.86); also in the converter SPECS `gear_extra`.
  Test: `test_a320_integration.gd` `test_a320_main_gear_track`. Note: re-running `06_jsbsim_to_json.py a320` does not
  reproduce config.json (hand edits such as the flap `auto_retract` would be lost), so the change was made in both places.

**Investigated, not changed:**
- C172-4 RPM: full throttle level at sea level is 2,771–2,778 RPM against about 2,735 implied by the book's cruise table;
  the cruise table matches within 1–2 % at 2,000 and 8,000 ft for 2,300–2,550 RPM. At 8,000 ft full throttle the sim
  reaches 2,642 RPM where the book allows 2,700 (power 70 % against 77 %): engine power at altitude, a separate fix.
- C172-4 power at altitude: **fixed** (Dec 2026). `engine_piston.gd`'s low-MAP loss (4 inHg) was on the absolute
  manifold pressure, so it cut full-throttle power at altitude too; it now follows p_amb / MAP (residual exhaust gas),
  the same at sea level. 8,000 ft, 2,700 RPM, recommended lean: 76 % (book 77 %, was 71 %); the book's 75 % cruise at
  8,000 ft is reachable (2,700 RPM at throttle 0.99, 122 KTAS, book 124). The weak engine had hidden a propeller that
  climbed too well at J ~0.51: with book power the 8,000 ft climb was 483 fpm (book 405), so `ct_factor_vs_j` is 1.0
  from J 0.52 (was 1.07 / 1.04 at 0.52 / 0.55; converter SPECS and config.json). Now 428 / 320 fpm at 0 / 20 °C (book
  405 / 345); sea level 802 (book 730, unchanged), cruise and top speed unchanged. Tests: `test_engine_power.gd`,
  `test_fdm_cards.gd` `test_fdm_climb_8000_ft` (fails at 454 fpm with the old factor). The sea-level climb,
  still 10 % over the book then, is **fixed** too: the factor at J 0.48 went from 1.15 to 1.09, 742 fpm at 73 KCAS (book
  730), 411 at 8,000 ft (book 405), 4,000 ft over the 50 ft obstacle at 8,000 ft 20 °C (book 3,880; 3,730 before),
  cruise and top speed unchanged. `test_fdm_climb_vy` compared a window centred near 1,750 ft
  with the sea-level figure; it now takes the book's rate at that height, within 5 %, and fails on the old factor.
- C172-17 idle: checked, kept. 592 RPM at 15 °C sea level, 571 at 27 °C, against the book's "approximately 600". The
  config's `idle_rpm` 550 only sets an air start's RPM. Test: `test_engine_power.gd` `test_engine_idles_near_600_rpm`.
- C172-4 RPM, third look (Dec 2026): kept. A fixed-pitch C172S over-revs at full throttle level near sea level in the real
  aircraft too (the book's own cruise table implies about 2,735); the sim's +36 rpm is 1.3 %, and lowering it means
  re-pitching the propeller the climb and cruise cards are fitted to.
- C172-7 empty weight: **fixed** (Dec 2026). 1,663 lb (754.3 kg, standard empty) at 38.1 in (the POH sample aircraft's
  arm), in `config.json` mass and `aircraft.json` empty_kg; was 1,500 lb at 41.0 in. Pilot and full fuel now 2,179 lb at
  40.7 in. The FDM cards fly 2,550 lb as before (the harness fills to it). Test: `test_weight_balance.gd`
  `test_wb_c172_empty_weight_is_the_book`.
- C172-5 ground turn: since the castoring nose wheel (#62) the tightest turn is 9.4–9.9 m against the book's geometric
  8.37 m. The rest comes from the shared low-speed tyre friction model (`gear_ground.gd` velocity ramp): the braked wheel
  slides and the nose tyre scrubs; changing castor breakout made the aircraft run away. Left for a gear-model change.
- C208-1 flaps: **fixed** (Dec 2026). The type certificate (EASA TCDS IM.A.226 §2.2, the primary source) and AOPA Pilot
  (Dec 2015) give 0 / 15 / 30 with VFE 150 / 125; the sim now has those three detents, 9 s per step, and the lever,
  lessons, checklists, air start and Caravan challenge patches use them. The aero tables keep the 675 shp POH's four
  columns (0 / 10 / 20 / 30) and interpolate at 15; the POH card tests fly a POH-flap copy of the aircraft
  (`tests/c208_rig.gd poh_def()`). Test: `test_c208_cards_air.gd test_c208_ex_flaps`.
- C208-4 EX take-off roll: re-measured with flaps 15 (the EX setting): roll 1,177 ft vs 1,399 (−15.8 %), over 50 ft 2,127
  vs 2,160 (−1.5 %). The flap angle was not the cause. The same airframe matches the 675 shp POH roll within 3.4 % at the
  same technique (rotate 70 KIAS), and the EX card's roll is nearly the 675 shp figure with 28 % more power while its
  50 ft distance is much shorter: the card implies a later lift-off (about 79–80 KCAS) that Textron does not publish.
  Physics left as is; not tuned to the card.
- C208-3 alerts: the texts, levels and the generator, fuel and standby-power cautions were fixed in the first pass. There was
  no aural at all (not "once"): `systems/cas_aural.gd` now sounds a warning chime that repeats until acknowledged (Ctrl+M,
  the `master_warn` action, now its own control group "cas" shared with the A320) and one tone per new caution
  (test `test_c208_cas_aural`). Still not raised, for want of a model behind them: RSVR FUEL LOW, FUEL PRESS LOW, FUEL BOOST
  ON, VOLTAGE HIGH, EMERG PWR LVR, ENGINE FIRE, DOOR UNLATCHED, P/S HEAT, GENERATOR / ALTNR AMPS.
- C208-5…15: fixed: ITT 825 °C climb and the start Ng (52 / 55 %, first pass); oil temperature caution 99–104 °C, red past 104
  (`test_c208_oil_temp_bands`); full reverse held under 1,825 rpm, was 1,834 (now 1,793; `test_c208_reverse_thrust`).
  Kept: battery 42 Ah (the 38 Ah figure is low confidence), climb 85–95 KIAS (the 90–100 source is unverified).

**C172-1 Best rate and best angle of climb at the wrong speeds (P).** Measured (`--only=vsweep`, SL ISA, flaps up, full
throttle, full rich): 56 KCAS 207 fpm, 62 → 400, 68 → 569, 74 → 711, 80 → 805, 86 → 868, 92 → 890, 100 → 859, 110 → 726.
Gradient peaks at 80–86 KCAS (≈ 10 %). Book ([IM] Sec 4/5): Vy 74 KIAS = 73 KCAS, Vx 62 KIAS = 62 KCAS, 730 fpm at SL ISA.
At Vy the sim is right (711 vs 729 fpm interpolated at 15 °C; 8,000 ft ISA 400 vs 408; 8,000 ft 20 °C 331 vs 345) — which
is why `test_fdm_climb_vy` passes — but the shape is wrong: by definition the gradient at Vx must be ≥ the gradient at Vy
(9.5 %); the sim gives 6.4 % at 62 KCAS. Diagnosis (measured, `--only=gsweep`): engine-off glide ratio 5.8 at 58 KCAS,
7.2 at 64, 8.8 at 72, 8.6 at 80 — the drag rises far too steeply at high lift coefficient (minimum sink at 72 KCAS; a
C172 has it well below best glide), so the low-speed end of the polar in `game/aircraft/c172/aero.json` (JSBSim c172p
drag-vs-alpha terms) is the likely source, not the propeller. Size: max ROC +22 %, Vy +19 kt, Vx +21 kt.
Test that fails now: climb at 62 KCAS and at 74 KCAS full power SL ISA; require gradient(62) ≥ gradient(74) and
ROC(86) < ROC(74).

**C172-2 Short-field obstacle climb (P).** Measured (`--only=takeoff,climb10`): full-power climb at 60.6 KCAS (56 KIAS,
the book's obstacle speed) flaps 10 → SL 341 fpm, 8,000 ft 20 °C 36 fpm (flaps up 359 / 46). Take-off at 8,000 ft
20 °C (leaned for max RPM) never reached 50 ft in 190 s (wheels 37 ft); book total 3,880 ft ([IM] Fig 5-5). SL 15 °C total
2,084 ft vs 1,632 (+28 %; part technique: the probe holds 63 KCAS after lift-off). Same root as C172-1.
Test: take-off at 8,000 ft 20 °C, flaps 10, 56 KIAS climb-out; require 50 ft within 4,500 ft.

**C172-3 ASI low at high angle of attack (P).** Read: `game/systems/pitot_static.gd:66-70` applies the position-error
table, then multiplies IAS by cos² α. The POH table already includes high-AoA error, so this counts it twice. And the table
(`game/aircraft/c172/aircraft.json:206-207`, KCAS 50…160 → −6, −3, −1, 0, +1, +1, +1, +1) does not match the book (KIAS −
KCAS = −6 at 56 KCAS, −2 at 62, 0 at 70, +2 at 78, +3 from 87 to 157), and there is no flap-down table (book: −10 kt at
40 KIAS flaps FULL). Measured stall readings: clean 53.9 KCAS shows 43.5 (book 48 KIAS); flaps 10 50.2 → 39.3 (book 42–43);
flaps 30 47.7 → 37.3 (book 40). In cruise the sim reads 2–2.7 kt below book KIAS (e.g. 97 KCAS shows 97.9, book 100).
Pilots flying book KIAS fly faster than intended at low speed. Test: at 53 KCAS, α 16°, flaps 0 the ASI must read
48 ± 1.5; at 50 KCAS flaps 30 it must read 40 ± 1.5; at 117 KCAS 120 ± 1.

**C172-4 Too fast at full throttle, over-revs (P).** Measured (`--only=vmax`): SL ISA level, full throttle: 134.1 KTAS,
2,818 RPM, 188 hp (leaned: 133.8 / 2,820). Book: max speed at SL 126 KTAS ([IM] Sec 1); red line 2,700. Cruise KTAS at
book RPM are within 2 kt but at 2–6 points less power than the book (C172-6 table), so high-speed drag is low. +8 kt,
+118 RPM. Test: SL ISA level full throttle → KTAS ≤ 128.

**C172-5 Ground turn radius (P).** Read: `game/fdm/gear_ground.gd:160-169` castors the nose wheel only after its side force
passes castor_breakout × load (`config.json:102-103`: 30°, 0.3). Measured (`--only=turn`): full right pedal + full right
brake at 1 m/s: wingtip radius 11.5 m, nose wheel 10.0°; at 2 m/s 19.4 m, 12.4° (the braked wheel slides); pedal only
14.7 m (10°, matches the book's 10°). Book ([IM] Fig 1-1, Sec 7): about 10° with pedals, up to 30° with a brake; minimum
radius 27 ft 5½ in = 8.37 m pivot-to-outboard-tip, which is exactly the 30° geometry (c172_weights.md). Size: 1.4–2.3×.
Test: 1 m/s, full pedal + inside brake → wingtip radius ≤ 9 m and nose wheel ≥ 25°.

**C172-6 Fuel flow at recommended lean (P).** Measured (`--only=cruise`; lean to 50 °F rich of the sim's peak EGT, as
[IM] Fig 4-4): 8,000 ft 2,700 RPM 71 %/124.4 KTAS/10.8 GPH (book 77/124/10.4); 2,500 RPM 59/113.8/9.3 (61/112/8.6);
2,300 RPM 47/99.8/8.4 (48/99/7.1); 2,000 ft 2,550 RPM 73/119.6/10.9 (77/118/10.5); 2,300 RPM 55/105.0/9.4 (57/104/8.1).
KTAS right; GPH +4, +8, +18, +4, +16 %. At part power the EGT method lands almost at full rich (mixture 0.88–0.99): the EGT
slope `engine_piston.gd:104-105` (140 K per unit φ, scaled by power) is shallow, and specific consumption at part power is
high (0.57 lb/hp/h at 55 % vs book 0.47). Range planning in the sim comes out ~15 % short at economy power.
Test: 8,000 ft ISA 2,300 RPM leaned 50 °F ROP → 7.1 ± 0.5 GPH.

**C172-7 Empty weight and empty CG (P).** Read: `config.json:26` empty_kg 680.39 (1,500 lb) at x 1.0414 (41.0 in);
`aircraft.json:19` 680.4. Book: standard empty 1,663 lb; sample aircraft 1,642 lb at 38.1 in ([IM] Sec 1, 6). The default
in-game load is ~163 lb (7 % of gross) light, so everything outside the 2,550 lb tests performs better than the book; the
CG sits ~3 in further aft (pilot + full fuel: sim 42.9 in, book-like aircraft 39.5 in, derived). Test: AircraftDef C172
empty mass 754 ± 20 kg and empty CG 38 ± 1 in.

**C172-8 Battery capacity (P for failure training; medium confidence).** Read: `aircraft.json:210` battery_ah 35
(electrical.gd:22 default also 35). Book: 24 V 12.75 Ah ([IM] Sec 6 item 24-02-R, NAV III; the steam-gauge 172S battery not
verified). With ~10 A load the sim battery lasts ~3× longer after an alternator failure. Test: C172 battery_ah within
12–17.

Minor and cosmetic:
- **C172-9 Take-off ground roll +10–12 % (m).** Measured lift-off at 55.9 KCAS (book 51 KIAS ≈ 57.6 KCAS): SL 15 °C 1,054 ft
  (book 960), 2,000 ft 30 °C 1,438 (1,285), 8,000 ft 20 °C 2,379 (2,120). Static RPM 2,299 (book 2,300–2,400, at the bottom).
  `test_fdm_takeoff_roll` passes at 884 ft only because it rotates at 51 KCAS, below the book lift-off speed. Test: rotate so
  lift-off is 57 ± 1 KCAS; ground roll 960 ± 5 %.
- **C172-10 Glide (m).** Measured 68.4 KCAS, magnetos off: ratio 8.1 (book chart ≈ 9.1, −11 %) and the propeller stops
  (50 RPM). The book glide is "propeller windmilling". Same drag root as C172-1. Test: glide ratio 9.1 ± 5 % at 68 KIAS.
- **C172-11 Stall-warning margin (m).** Measured: warning 4.9 / 4.2 / 3.8 kt above the stall flaps 0 / 10 / 30; book 5–10.
  `aero.json` has no `stall_warning` table, so `aero.gd:121-124` uses 0.85 alpha_max. Test: margin ≥ 5 kt each flap.
- **C172-12 Alternate static too strong (m).** `pitot_static.gd:11` −0.1 inHg: ≈ +94 ft altimeter and +10–15 kt ASI
  (derived from the pressure); book: < 50 ft and at most 11 kt; the table differs from normal static by 0–3 kt in KCAS for the
same KIAS, i.e. the ASI reads up to ~5 kt high at 100 KCAS ([IM] Fig 5-1 sheet 2). Test: alternate
  static at 100 KCAS SL → ASI 105 ± 2, altimeter +20…50 ft.
- **C172-13 Speed limits checked against CAS (c).** `damage.gd:262, 281` compare `f.cas` with KIAS limits: VNE 163 KIAS is
  160 KCAS, so the overspeed note comes 3 kt late. Test: VNE event at 161 KCAS.
- **C172-14 Loading arms (m).** `config.json` pilot 36 in (book 37), rear seats 70 (73), tanks 56 (48); `aircraft.json`
  datum_note admits it. Fuel burn moves the CG the wrong amount. Test: point-mass arms equal the book ±1 in.
- **C172-15 Tank capacity (c).** `config.json:209, 218` 83.91 kg = 30.8 gal per tank; book 28 total / 26.5 usable.
  **Fixed 2026-12-21**: 76.2 kg (28 gal) per tank; the start screen already stopped at 28. Test: `test_weight_balance.gd`
  `test_wb_c172_tank_is_28_gal`.
- **C172-16 No hydroplaning (m).** `gear_ground.gd:61-63` divides braking by up to 1.8 in rain at any speed; book physics:
  ≈ 9 √p kt (mains 42 psi → 58 kt). Low impact for a C172 (touchdown ~50 kt).
- **C172-17 Idle 550 RPM (c).** `config.json:273`; book "approximately 600". **Checked, kept**: the engine idles at 592 RPM
  at 15 °C (the config value only sets an air start's RPM); see "Investigated, not changed".
- **C172-18 Tachometer arc (c).** `aircraft.json:188` one green arc 2,100–2,700; book (G1000) green top 2,500 / 2,600 / 2,700
  by altitude band; the steam 172S arcs (secondary source) the same split. **Fixed 2026-12-21**: green 2,100–2,500 and
  `green_steps` 2,500–2,600 and 2,600–2,700, drawn narrower (`ui/gauges/tach_gauge.gd` `green_arcs`).
- **C172-19 Fuel-flow gauge (c).** `aircraft.json:194` green 0–20 GPH; G1000 green 0–12 (steam-gauge marking not found).
  **Fixed 2026-12-21**: green 0–12 on the 0–20 scale, the book's marking (no steam-gauge source differs). Test for both:
  `test_c172_cockpit_fixes.gd` `test_c172_tach_and_fuel_flow_markings_are_the_book`.

Checked and correct (C172): wing area 174 ft²; span; MTOW 2,550 lb; CG envelope polygons; VNE/VNO/VA/VFE values and the
VFE step at 10°; vs0/vs1/vr/vx/vy/vg in config; load factors; control travel (TCDS 3A12 via secondary copies: elevator
28/23, aileron 20/15, rudder 16°); unusable fuel 1.5 gal/tank; fuel 6 lb/gal; alternator 60 A; LOW VOLTS 24.5 V; bus
≈ 28 V; vacuum 5.0 inHg in the 4.5–5.5 green; oil pressure 70–80 psi warm in the 50–90 green; magneto drop 89 RPM
(≤ 150); stall KCAS within 1 kt (clean 53.9/53, flaps 10 50.2/50–51, flaps 30 47.7/48) and in 30° bank (57.4/57, 53.2/54–55,
50.1/52); climb at Vy (above); cruise KTAS within 2 kt at five points; landing ground roll 588 ft (book 575, measured with
1 s to lower the nose then flaps up, yoke aft, full brakes; mean 0.27 g); pedal steering 10°; flap detents 10/20/30;
challenge landing numbers (`aircraft.json` 407 m = 1,335 ft, 175 m = 575 ft); demonstrated crosswind 15 kt; propeller
75 in (book 75–76); hard-landing threshold 3.0 m/s between the Part 23 limit (2.62 m/s for W/S 14.7) and the reserve test
(3.15 m/s).

## C208B Grand Caravan EX (from the C208 sub-agent; book values in c208_*.md)

- **C208-1 Flaps (P).** `game/aircraft/c208/config.json:213` detents 0/10/20/30; `aircraft.json:29`, `config.json:421` VFE
  175 on 10°. EX: 0, 15° (TO/APR, 150 KIAS), 30° (LAND, 125 KIAS) [EASA TCDS IM.A.226 §2.2]. Test: three detents and those
  limits.
- **C208-2 Ground turn (P).** `config.json:83` castor 30°, wingtip radius ≈ 14.3 m (derived from geometry); real castor
  51.5°, radius 33 ft 8 in = 10.3 m [Spec & Description Rev D]. Test: minimum radius ≤ 10.8 m.
- **C208-3 G1000 alerts (P)** `game/ui/gauges/g1000_alerts.gd` vs Garmin 190-00748-00 Rev C pp. 57–58: ITT warning does not
  exist (line 22); GENERATOR OFF only from the switch, not from `failures/alternator` (lines 26–27, aircraft.json:110);
  FUEL SELECT OFF should be a warning, STARTER ON a caution; "CHIP DETECTOR" → "CHIP DETECT"; "FUEL SHUTOFF" and "INERT SEP
  BYPASS" are not in the guide; missing RSVR FUEL LOW, L-R FUEL LOW, FUEL PRESS LOW, FUEL BOOST ON, VOLTAGE HIGH, STBY PWR,
  EMERG PWR LVR, GENERATOR/ALTNR AMPS, P/S HEAT, ENGINE FIRE, DOOR UNLATCHED; warnings chime once instead of repeating until
  acknowledged. Test: alert table equals the guide's list and levels.
- **C208-4 EX take-off roll (P).** Measured by the suite card: 1,179 ft vs 1,399 ft (−15.7 %), over 50 ft 2,130 vs 2,160
  (fine), SL 8,807 lb ISA; the sim takes off with flaps 20 where the EX uses 15. The card's conditions are published,
  contrary to C208-DATA.md:87, 200.
- **C208-5…15 (m/c):** checklists.json:65 ITT 765 °C max climb (EX 825); ITT gauge and chime at 850 (aircraft.json:37;
  EX take-off 820, climb 825, cruise 805, transient 905; sim reads 824 °C on a 39 °C day); oil temperature red at 99 °C
  (aircraft.json:41; 99 continuous, 104 for 10 min); reverse propeller 1,834 RPM (engine_turboprop.gd:208; limit 1,825);
  battery 42 Ah (aircraft.json:53; spec 38 Ah, low confidence); start checklist starter off 46 % / idle 52 %
  (checklists.json:27-28; 52 % and 55 %); climb speed 85–95 (checklists.json:59; 90–100, unverified source); no VNV/VPTH;
  no emergency power lever, boost pump or reservoir model (fuel loss = flat 120 s, aircraft.json:54); C208-DATA.md results
  stale (7,300 lb over-50 ft now 1,767 ft, +14.7 % against a 15 % tolerance); McCauley 4-blade vs Hartzell 3-blade in the
  TCDS (both real).
- Correct (C208): MTOW 3,995 kg, MLW 3,856, empty 2,409; CG envelope; stations; VMO 175, VA 148; g limits; control travel;
  Ng 103.7 %; torque 2,397; Np 1,600–1,900; oil pressure; idle 56 %; stalls within 5 %; cruise; climb; landing; glide 11.6
  vs 11.4; governor; spool-up 4.83 s.

## A320 (from the A320 sub-agent; book values in a320_*.md; read only, nothing run)

- **A320-1 Flap/slat hydraulics (P).** `airliner_hydraulics.gd:135-136` flaps_ok = G or B; `flaps_rate_factor` unused; flaps
  and slats move on one `flaps_powered` (`flight_controls_airliner.gd:197-210`). Real: slats G+B, flaps G+Y, half speed on one
  supply [NTSB AAR-10/03 §1.6.5]. Test: G+Y lost → flaps frozen, slats at half speed.
- **A320-2 No RAT / emergency generator (P).** `airliner_electrical.gd:7`, `airliner_hydraulics.gd:6`. Real: RAT deploys on
  loss of all AC above 100 kt. Test: both IDGs and APU off in flight → RAT out, blue pressure, emergency AC.
- **A320-3 Main gear track (P).** config LEFT/RIGHT_MLG y ±4.32562 → 8.65 m; Airbus AC: 7.59 m. Test: track 7.59 ± 0.05 m.
- **A320-4…15 (m/c):** bank limit with protections 40° (fbw_params.gd:24, fbw_law.gd:111; 45°+ per Airbus); clean VLS
  ~6 kt low (vs1g 155.4 at 64 t, aircraft.json:1226; NTSB implies VS1g ≈ 160); αprot/αmax clean 9.8/13.56 vs 8/11, CONF 2
  αprot 12 vs 14.5, no Mach reduction (fbw_params.gd:29-30); ground spoilers and MAX autobrake on a rejected take-off below
  72 kt (flight_controls_airliner.gd:19, gear_retractable.gd:124; real arm at 72 kt); speed S 5–8 kt high
  (autoflight_speeds.gd:58-60); V2 fixed 1.2 VS1g (+6–8 kt, autoflight_speeds.gd:39); elevator nose-down 15° vs 17°
  (config.json:1194-1197, secondary); challenge landing 1,410 m × 1.67 vs certified LFL ≈ 1,430 m (aircraft.json:55); no VLE
  M0.67 (airspeeds.gd:53); no SPEED SPEED SPEED; door sill 3.65 m vs 3.38–3.48 (aircraft.json:1264); IDG on line at 50 % N2
  vs ≈ 54 % (airliner_electrical.gd:24).
- **A320-4…15, Dec 2026 pass:**
  - **Fixed:** bank with protections 45° (`fbw_params.gd`); ground spoilers only above 72 kt, so a take-off rejected
    slower keeps them in and the autobrake does not fire (`flight_controls_airliner.gd` GROUND_SPOILER_MPS 37.04, was
    15 m/s); S = 1.22 x clean Vs1g (`autoflight_speeds.gd` s_f_kt, was clean Vls + 5, about 6 kt high); V2 = 1.16 x
    Vs1g, which gives the book's 160 kt at 82.4 t CONF 1+F (was 1.2: 166 kt); IDG on line at 54 % N2 (was 50).
    Tests: `test_a320_surfaces.gd` test_a320_published_limits, `test_autoflight.gd` test_v2_matches_the_book and the S
    band in test_managed_speed_slows_to_green_dot_in_the_approach. A320 Pune crosswind probe after the change: 935.
  - **Kept:** door sill 3.65 m. It is the model's own door (gear contact z -4.36, door sill z -0.58, less the strut
    compression); moving the jetway to the book's 3.48 m would leave it below the drawn door. A fix is the gear leg or
    the model. Clean VLS ~6 kt low and the αprot / αmax angles: the Vs1g table and the angle rows come from the CLmax
    change the A320 handling and stall tests are tuned to; a change needs the A320 work (paused, docs/A320-PLAN.md).
    Elevator nose-down 15°, no VLE Mach, no SPEED SPEED SPEED: not done in this pass.
- **A320, 2026-12-25:**
  - **A320-2 fixed:** RAT and emergency generator (`airliner_hydraulics.gd`, `airliner_electrical.gd`). Test: `test_airliner_rat.gd`.
  - **Clean VLS fixed:** clean Vs1g 160.2 kt at 64 t, so 204 kt at 68.6 t; clean CLmax and αprot (9.4°) retuned with it.
    Test: `test_fdm_a320_stall.gd`. αmax clean stays 13.56° (recorded 11°).
  - SPEED SPEED SPEED exists since the callout work (docs/A320-CALLOUTS.md).
  - **Fixed, found on the way:** the failure list sets `failures/hyd_G|B|Y`, `fbw_reversion.gd` read `hyd_g|b|y`, so a
    hydraulic failure armed in the game never changed the control law. The autopilot now disconnects, with its warning,
    when the law leaves normal. Tests: `test_fbw_a320_systems.gd`.
  - **Fixed:** `adr_1|2|3` in the failure list had no reader. Now one lost gives a caution, two alternate law without AP and
    A/THR, three also no speed and altitude. Tests: `test_air_data_failures.gd`.
  - **Fixed:** BLUE + YELLOW lost gave alternate law; it stays normal, without the autopilot.
- Correct (A320): VMO/MMO; VFE; FBW load-factor, pitch and bank limits; flap detents; managed F and green dot; thrust
  120.1 kN; N1/N2 limits; cruise fuel flow +0.5 %; autobrake rates; electrical, hydraulic and fuel basics; MTOW 73,500;
  MAC; nose steering 75°; geometry.

## Not checked, and why

- C172: stalls in 45° bank (the probe's autopilot held only 40–43°: measured 66.0 / 58.5 / 54.7 KCAS flaps 0/10/30, book
  63 / 59–61 / 57 — not comparable); forward- vs aft-CG stall split; spins; flap extension time and windmilling RPM (no book
  number); full-power fuel flow (no Lycoming curve obtained); inertias and handling qualities (no source); ground-effect
  tables; icing aerodynamics; oil/CHT temperature dynamics; steam-gauge 172S panel markings and battery (Nav I/II POH not
  obtained); electrical load amps per consumer (not published).
- C172 take-off air distance and landing air distance depend on the probe's piloting (flare sink 554 fpm, climb-out speed
  overshoot); only the ground rolls are firm numbers.
- C208 and A320: the sub-agents' numbers were taken over as reported; I did not re-run or re-read them. A320 nothing was
  measured in the sim.
- FAA PHAK / AFH were not read first-hand (faa.gov refused the fetch); the hydroplaning constant 8.6 vs 9 is unresolved.

## Files written in this pass

docs/knowledge/aircraft/: c172_weights.md, c172_engine.md, c172_performance.md, c172_systems.md, general_takeoff_landing.md,
general_aerodynamics.md, SOURCES.md, FINDINGS.md (and, by the sub-agents, c208_*.md ×5, a320_*.md ×5).
Probe (not in the suite): game/tests/debug_kb_c172.gd, debug_kb_c172_land.gd, debug_kb_c172_cruise.gd, debug_kb_c172.tscn.
