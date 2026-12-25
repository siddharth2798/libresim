# Our FDM and controls compared with FlightGear / JSBSim

Our flight model runs the JSBSim c172p aerodynamics (`tools/06_jsbsim_to_json.py`) in our own 6-DOF integrator, with our own engine (IO-360, 180 hp), propeller tuning, gear and FCS. This page compares it with:
- **JSBSim c172p**: the standalone model in `data/raw/jsbsim/src`.
- **FlightGear's c172p**: the c172p-team aircraft, sparse-cloned to `data/raw/fg/c172p-team`.

The comparison runs are from November 2026. On 2026-12-21 and 12-24 the C172's drag, propeller thrust and rigging tabs were retuned to the C172S handbook (USAGE "Tuning"), so the takeoff, climb, glide and hands-off numbers below are older than the current model. The runs have not been repeated.

Reproduce it with:
```bash
tools/.venv/bin/python tools/18_compare_fdm.py   # plots + metrics.md in /tmp/fdm_compare
```
- `game/tests/fdm_compare.gd` flies 11 scripted manoeuvres in our FDM.
- The script then flies the same manoeuvres in JSBSim, using the same pilot laws mirrored line for line, the same load (pilot 180 lb in the left seat, 100 lb fuel per tank) and the same aileron/rudder rigging.
- JSBSim's stock engine is a 160 hp IO-320. By default the reference uses JSBSim's `engIO360C` to match our power (`--engine io320` switches back).

## Controls

| | Ours | FlightGear (generic keyboard.xml / controls.nas, c172p) |
|---|---|---|
| Keyboard yoke and rudder | Rate-based at 1.6/s, ×2 when reversing. **Spring** (default): re-centres at 2.5/s on release. **Sticky** (option): stays put, and crossing centre stops there | Each key repeat steps 0.05 and the control stays. KP5 centres. With OS key repeat this works out at about 1.5/s after a delay |
| Joystick | Per-axis deadzone, expo, invert, half/trigger ranges (`core/input_bindings.gd`) | Per-device XML with dead-band/factor; no filtering unless the XML adds it |
| Mouse yoke | Y toggles. Absolute: mouse position × 1.3 = yoke | Relative motion × 4 per screen (`mice.xml`) |
| Input filtering | A first-order low-pass at 120 Hz on pitch/roll/yaw from any device. Off / light 0.05 s (default) / strong 0.12 s | None in the input layer |
| Surface actuators | Rate limits from c172p's FCS: elevator 0.30 s, aileron 0.15 s and rudder 0.15 s for full −1..1 travel | c172p-team `<kinematic>` filters with the same times. Stock JSBSim c172p has none |
| Auto-coordination | Option (off by default): rudder += 0.5 × aileron | Option (off by default), factor 0.5 |
| Pitch trim | Keys/buttons slew at 0.15/s; trim axis supported | Slews at TRIM_RATE 0.045/s × speed |
| Aileron/rudder trim | Fixed rigging tabs: aileron 0.0283, rudder 0.0768 with our slipstream term (0.033 / 0.004 without it, the values used against JSBSim below; no cockpit control) | c172p sets aileron-trim 0.022 and rudder-trim 0.02 (it uses a different aero model) |
| Brakes | Keys are on/off (B both, `,` `.` per side), with a parking brake; joystick brake axes | `applyBrakes` ramps to full in 0.5 s |
| Flaps | Detents 0/10/20/30, electric travel 2 s / 1 s / 1 s, needs the bus | Same `<kinematic>` traverse |

## Physics: identical manoeuvres

Conditions: default solo load, ISA, no wind (except the crosswind case), same rigging in both. "diff" is ours versus JSBSim.

| Manoeuvre | Metric | Ours | JSBSim | diff |
|---|---|---:|---:|---:|
| Cruise trim, 1500 ft, 100 KIAS | pitch / pitch-trim / RPM / hp | 0.40° / −0.19 / 2159 / 81 | 0.38° / −0.19 / 2186 / 85 | +3 % / 0 / −1 % / −5 % |
| Hands off from that trim | bank at 10 s / 60 s | 1.4° / 5.3° | 1.2° / 4.1° | small (both near neutral) |
| Takeoff, flaps 0 | liftoff distance / KCAS | 747 ft / 57.4 | 882 ft / 57.3 | **−15 %** / 0 |
| | distance to 50 ft | 1628 ft | 1887 ft | −14 % |
| Climb at 74 KIAS, full power | rate of climb | 1160 fpm | 991 fpm | **+17 %** |
| Aileron step, 0.5 | peak roll rate / time to 30° | 31.2°/s / 1.14 s | 31.3°/s / 1.14 s | 0 / 0 |
| Elevator doublet | peak q / phugoid period / damping ratio | 12.7°/s / 25.3 s / 0.13 | 12.8°/s / 25.3 s / 0.11 | −1 % / 0 / +13 % |
| Rudder doublet | dutch roll period / damping ratio / peak β | 2.72 s / 0.19 / 12.7° | 2.73 s / 0.19 / 12.9° | 0 / +3 % / −1 % |
| Stall, idle, clean | min KCAS / max α / height lost | 47.8 / 17.5° / 460 ft | 47.6 / 17.8° / 444 ft | 0 / −2 % / +4 % |
| Stall, idle, flaps 30 | min KCAS / max α | 43.7 / 15.0° | 43.5 / 15.5° | 0 / −3 % |
| Glide at 68 KIAS | sink / glide ratio | 840 fpm / 8.4 | 827 fpm / 8.5 | +2 % / −2 % |
| Landing, 50 ft at 61 KIAS, flaps 30 | air distance / touchdown KCAS / ground roll | 921 ft / 51.4 / 436 ft | 932 ft / 50.8 / 476 ft | −1 % / +1 % / −8 % |
| Crosswind takeoff, 10 kt from the right | liftoff distance / max lateral deviation | 748 ft / 4 ft | 887 ft / 30 ft | −16 % / −86 % |

The aerodynamics match within a few percent: roll, pitch, dutch roll, phugoid, stall, glide and flare. The differences that remain come from three places:
- **Takeoff and climb:**
  - Our propeller deliberately gets 17 % more thrust at low advance ratio (`propeller.ct_factor_vs_j`). JSBSim's 75in2f prop is only ~59 % efficient at Vy, and its overpowered engine hides that.
  - With the boost we match the C172S POH test cards (ground roll and climb within 10 %; `tests/test_fdm_cards.gd`). JSBSim with a true 180 hp engine climbs and accelerates more slowly than the POH.
  - We kept ours.
- **Crosswind ground roll:** JSBSim's BOGEY tyre model lets the aircraft weathervane more on the nose wheel (the heading drifts 4° into wind before rotation), while our gear holds the heading with the same steering input. A real C172 sits between the two.
- **Cruise throttle:** for the same power our throttle is 0.55 where JSBSim's is 0.75, because the two engine models map throttle to manifold pressure differently.

## Hands-off flight and trim rigging

Hands off in the pure FDM (1500 ft, 100 KIAS), ours matches JSBSim and FlightGear. The slow left roll is physical:
- The 180 lb pilot sits 14 in left of centre: CG 3.4 cm left, about 285 N·m of lift moment.
- Propeller torque adds about 265 N·m in cruise and 470 N·m at climb power.
- Clβ/Clp/Clr are identical in both models.

Stock JSBSim c172p with no rigging spirals into a dive (−48° bank at 60 s). Ours and JSBSim with the same rigging both drift gently (about −8° to −9° at 60 s).

The airborne start trims for the real conditions:
- `FDM.set_airborne` and `Trim` treat airspeed as relative to the air mass (they add `wind_ned`).
- `FDM.trim_level_cas()` trims at a calibrated airspeed.
- `FdmNode.place_airborne(…, wind_ned)` uses the current weather (QNH, temperature) and the wind at the start height (`flight.gd` passes `$Weather.wind_at`).

Fixed rigging tabs (aileron **0.033**, rudder **0.004**) are solved for zero roll and yaw acceleration at about 100 KIAS level with the solo pilot, the middle of 90–110 KIAS cruise. The rigging needed is 0.038 / 0.006 at 90 KIAS, 0.033 / 0.004 at 100, 0.029 / 0.002 at 110 and 0.081 / 0.029 at Vy with full power, so in a climb you still hold right aileron and rudder, as in the real aircraft. In game, hands off at 90 KIAS with default weather and turbulence: about −2.3° at 15 s and −6° at 60 s, pitch and speed steady. The attitude indicator shows about 60 % of the real bank in that drift (gyro erection model).

Hands-off versus speed (3000 ft, ISA+15, calm, solo; bank / heading change after 60 s):

| Rigging | 90 KIAS | 100 KIAS | 110 KIAS |
|---|---|---|---|
| Ours, 0.035 / 0.005 | −5.6° / −39° | +5.8° / +35° | +15.5° / +85° |
| JSBSim c172p, 0.035 / 0.005 | −6.8° / −47° | +4.3° / +27° | +12.7° / +74° |
| JSBSim c172p, stock (no rigging) | −55° | −51° | −50° |
| Ours, **0.033 / 0.004** (chosen) | −9.6° / −67° | +1.0° / +6° | +9.8° / +55° |
| JSBSim c172p, **0.033 / 0.004** (ISA) | −10.7° / −76° | 0.0° / 0° | not run |

- A fixed tab balances the rolling moment at one speed only: its moment grows with dynamic pressure, while pilot weight and engine torque stay roughly constant.
- JSBSim's spiral mode is nearly neutral at these angles of attack (Clr rises steeply with α), so a small leftover moment becomes a steady bank. Our model reproduces that.
- The chosen rigging is neutral at 100 KIAS and keeps 90–110 KIAS within about ±10°. A hands-off heading change of about −70° at 90 KIAS is expected (JSBSim with the same rigging at 95 KCAS: −4.7° / −32°).
- Pinned by `tests/test_fdm_handsoff.gd` (pure FDM, 100 KIAS: bank ≤ 5°, heading ≤ 25°; 90 KIAS: bank −6° to −15°, heading −40° to −105°) and by the e2e jobs `handsoff_calm` / `handsoff_fair` (90 KIAS, heading limit 105°) and `handsoff_100kt` (heading limit 25°).

### Since the slipstream term (2026-11-29)

`aircraft/c172/aero_extra.json` adds the spiral slipstream on the fin, which JSBSim's c172p does not have, so the tabs were re-solved (`game/tests/debug_rigging.tscn`) to 0.0277 / 0.0701: about 1.2° of rudder, what a real C172's bent tab gives. (The December retune solved them again: **0.0283 / 0.0768** now. The numbers in this section are with the November tabs.) The comparison above (and `tools/18_compare_fdm.py`) is ours without the term against JSBSim with 0.033 / 0.004: run it with `--rig=0.033,0.004` and the `slipstream` section removed. With the term and the new tabs (pure FDM, 3000 ft, calm, solo, 60 s hands off, no wings-level pull): 100 KCAS +0.3° / +1° (was +1.0° / +6°), 90 KCAS −11.1° / −83° (JSBSim −10.7° / −76°). Climb at Vy with no rudder 645 fpm (663 without the term; POH card 730 at gross).

## Beyond JSBSim's tables: post-stall and spins

JSBSim's c172p tables end just past the stall (lift at 0.36 rad) and clamp, so neither it nor our FDM could spin: full aft stick held 17° alpha in a slow roll. `fdm/aero_extra.gd` adds, only past 15° alpha: Viterna-Corrigan lift and drag to 90°, a two-panel asymmetric stall (local alpha of each half-wing from the roll rate; lift short of the attached line, drag rising), roll-due-to-yaw-rate faded out, fuselage yaw damping, and a flatter post-stall pitching moment. Pro-spin controls at idle now give about −80°/s yaw at 25° alpha after 10 s, and the standard recovery stops it within about a second (`tests/test_aero_extra.gd`). Below 15° nothing changes: every row of the table above, and the stall speeds (53.9 / 47.9 KCAS against the POH's 53 / 48), are as before. These terms are estimates from the published trends (light-aircraft spin-tunnel data), not a fit to a C172 spin test.

## Beyond JSBSim's tables: the windmilling propeller

JSBSim's `prop_75in2f` tables run to J = 2.4 (and 5.0) but their upper half is a mirror of the lower half about J = 1.2: `C_POWER(2.4) = C_POWER(0)`, and `C_POWER` stays positive everywhere. A propeller that always takes power can never be driven by the airstream, so in our FDM (as in JSBSim's table) a dead engine's propeller slowed to a stop at every airspeed and an idling engine's never overspeeded in a dive.

A fixed-pitch propeller windmills because past the zero-thrust advance ratio its blades meet the air at a negative angle of attack: the lift tilts forward of the rotation plane and drives the shaft, and the zero-torque advance ratio J0 lies only just above the zero-thrust one (the lift has to beat the profile drag, little more). `tools/prop_windmill.py` rebuilds the rows above J = 1.1 (the table's own numbers up to there stay): thrust from a one-station blade-element model at 0.75 R fitted to the table's thrust for J 0.4 to 1.1, power from the energy balance Cp = Ct·J + L, with the loss L = 0.0021 + 3.15 Ct² (never negative, fitted to the table's own Cp − Ct·J). Result: zero thrust at J = 1.21, zero torque at J0 = 1.23; windmilling power never exceeds the work of the drag. The generator `tools/06_jsbsim_to_json.py` applies it (`windmill_branch`); `config.json` was changed to match by running `tools/prop_windmill.py` on it, since the JSBSim files in `data/` are not readable from the agent sessions.

`fdm/propeller.gd`: beyond the last table row both coefficients grow as J², so a stopped or very slow propeller keeps the finite drag and torque a blade in an airstream has (forces go with V², not n²); and a propeller below 5 rpm only starts turning when the net torque beats the engine's breakaway torque (0.9 of the starter's 120 N·m, `EnginePiston.BREAKAWAY_FRAC`), so a parked aircraft in wind does not creep or flicker. Measured with the real engine model (dead engine, closed throttle, 2,000 ft, 2,400 lb):

| KIAS | 65 | 75 | 85 | 100 | 120 | 140 |
|---|---|---|---|---|---|---|
| Windmilling rpm | stops | 700 | 900 | 1,170 | 1,490 | 1,780 |
| Propeller drag (N) | 49 | 153 | 170 | 189 | 210 | 229 |

The table is from before 2026-12-21. Since then the engine's friction falls with RPM (docs/USAGE.md "Tuning"): the propeller keeps windmilling in the book's 68 KCAS glide (about 640 rpm, glide 9.1, the book's) and stops below about 62 KCAS; `tests/test_prop_windmill.gd` measures 740, 1,094 and 1,677 rpm at 78, 100 and 140 kt. Idle stays about 570 rpm.

An open throttle pumps less, so it windmills faster (1,020 rpm at 85 KIAS). A stopped propeller restarts between 80 and 90 KIAS (the airstream's torque on the stopped blades passes the breakaway torque); the engine's own windmill restart then needs fuel and a magneto. Idle power in a 20° dive from 100 KIAS: 1,580 rpm after 4 s, 2,300 at 145 KIAS, 2,650 at 167 KIAS, so the 2,700 rpm limit is reached at about 170 KIAS: watch the tachometer in a steep descent. Glide ratio at 85 KIAS, flaps up: 8.7 with the engine dead and the propeller windmilling, 9.5 with the engine at idle. Cruise and climb (J < 1.1) are unchanged. These numbers come from a model fitted to the table's own data, not from a C172 windmilling flight test: the speed at which the propeller stops depends on the engine's friction and pumping torque (about 75 N·m closed throttle, 48 N·m open).

## Smoothness

- **Render interpolation:** `AircraftModel._process` and every camera use `FdmNode.render_transform()` (64-bit); the camera runs after the model (`process_priority` 10). `game/tests/debug_handsoff.tscn` logs the per-frame step of aircraft and camera against simulated time: the aircraft is uniform to 1.5 % (turbulence included).
- **Chase camera:** smoothing is `1 − exp(−4·dt)`, so it does not depend on frame rate. Per-frame step spread is 1.5 %.
- **Inputs:** a low-pass in `FdmNode._read_controls` and actuator rate limits in `FlightControls`, as in FlightGear's c172p FCS, keep keyboard ramps, joystick noise and mouse jitter off the 120 Hz FDM.
- **Keyboard:** in spring mode you pulse the keys to hold a partial deflection. Sticky mode keeps the deflection where you leave it, like FlightGear. Spring is the default because it is intuitive for new players.

## Files

- `tools/18_compare_fdm.py`: the JSBSim side, runner and options.
- `tools/fdm_compare_metrics.py`: metrics and plots.
- `game/tests/fdm_compare.gd`: our side.
- `game/tests/debug_handsoff.gd`: hands-off and stutter probe: `godot --headless --path game res://tests/debug_handsoff.tscn -- --airport=VAPO --air=1500`.

## Ground effect

- **Height reference.** Ground effect depends on the height of the wing over its span (McCormick: the quarter chord; JSBSim's `h_b-mac` is the aero reference point), not on the CG's. The FDM used the CG's height (`agl`). `FDM.h_ref` is now the aero reference point's height above the terrain (CG height minus the down component of its body offset, so the attitude counts), and `aero.gd` feeds that to the `kCLge` / `kCDge` tables. On the gear the reference point is 0.55 m above the CG on the C172 (1.88 m against 1.33 m), 1.17 m above it on the C208 (2.89 m against 1.72 m) and 0.21 m below it on the A320 (3.07 m against 3.29 m). On a C172 at rest h/b goes from 0.12 to 0.17, so `kCLge` is 1.08 where it was 1.11; the flare floats less. The A320's scripted landing is unchanged to within noise (371 fpm, 1.86 g peak, 1,075 m roll).
- **Table.** JSBSim's c172p `kCLge` (C172 and, derived from it, C208) rose from 1.046 at h/b = 0.3 to 1.055 at 0.4 before falling to 1.019 at 0.5: lift's ground effect only fades with height. It now has the A320's JSBSim value, 1.028, there (`fix_ground_effect` in tools/06). `kCDge` was already monotonic. Test: `tests/test_ground_effect.gd`.

## Landing gear

- JSBSim's c172p wheels are about twice critically damped (main 23 350 N·s/m), so the damper force jumps to c·v at first contact. Used as is, a 290 fpm touchdown spiked to 3.8–5.5 g and over about 500 fpm tripped the 3×-weight gear overload and collapsed the gear.
- So wheel damping is 0.2× JSBSim, about 0.4 of critical (`GEAR_DAMPING` in tools/06). Damping builds up over the first 3 cm of compression (`gear_ground.gd` `DAMP_RAMP`). While a wheel extends, the oleo returns only a fraction of the spring (`OLEO_GIVE`): the oil has already taken the stroke, so the aircraft sits down instead of being thrown back up with the wing still lifting. A slow extension, such as the takeoff rotation, keeps the spring. A contact must be clear of the ground for 0.5 s before it counts as a new touchdown or strike (`damage.gd` `REARM_S`).
- Drop tests at an 8° flare attitude, peak g with the wing still lifting (main leg force / weight):

| Touchdown | Peak g (leg force / weight) |
|---|---|
| 150 fpm | 1.2 g (0.5) |
| 290 fpm | 2.4 g (0.75) |
| 600 fpm | 4.5 g (1.7, no damage) |
| 900 fpm | 6.6 g, hard landing |

- The tail skid touches at about 10° of nose-up pitch with the gear intact (3.3 m aft of and 0.6 m above the main wheels). The nose wheel touches first below about 3.5° of pitch.

## Climb

- Default solo load (1880 lb), ISA+15, sea level, full throttle: 834 / 953 / 1102 / 1188 / 1139 fpm at 62 / 68 / 74 / 84 / 94 KIAS.
- The POH gives 710 fpm at 2550 lb and 20 °C. Scaled to 1880 lb with the C172 drag polar (CD0 0.031, k 0.058) we expect about 1100–1150 fpm. Ours is within 6 %.
- At gross weight the test card gave 663 fpm in November against the POH's 730 (−9 %), so the propeller boost stayed. Since the December retune it gives 742.

## Thrust points against the models

Where `config.json` applies each engine's thrust compared with the engine on the 3D model (structural metres, x aft, y right, z up):

| Aircraft | JSBSim thruster | Model | Now in config.json |
|---|---|---|---|
| A320 | [-5.349, +-2.8775, -1.048] | fan centres [-6.668, +-5.755, -2.269] (`exterior_pivots.json` fan_L / fan_R) | [-5.349, +-5.755, -2.269]: **deliberate deviation** |
| C172 | [-0.958, 0, 0.676] (the same point as JSBSim's NOSE_SKID contact) | propeller hub [-0.879, 0.001, 0.926] (`prop` pivot + VRP, = `damage.prop_hubs_m`) | unchanged |

- **A320:** the thrust now acts on the engines' centrelines. This doubles the engine-out yaw moment, and JSBSim's rudder could not hold it, so its three rudder terms are x3 as well. Numbers, reasons and effects: `docs/A320-STATUS.md` (FDM, "Deliberate deviation") and `tests/test_a320_engine_out.gd`. The JSBSim oracle runs keep the upstream data.
- **C172:** laterally on the centreline. The thrust point is 0.25 m below and 0.08 m ahead of the hub. The JSBSim value stays (it is the validated oracle). Moving it to the hub costs 10 fpm of climb (653 -> 643) and fails the static-RPM card: at full power on the brakes the higher thrust line moves weight onto the nose wheel and the main-wheel brakes slide 2.1 m. Moving it needs the brake / gear friction retuned first.
