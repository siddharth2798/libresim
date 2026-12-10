# Cessna 208B Grand Caravan EX — GFC 700-style autopilot and flight director

Aircraft `c208`, enabled by aircraft.json `"autopilot": {"type": "gfc700"}` (systems/aircraft_systems.gd adds the node). Code:
`game/systems/gfc700.gd` (node: inputs, keys, publish), `gfc700_modes.gd` (mode logic), `gfc700_capture.gd` (automatic
transitions: ALTS, course and glide slope capture, reversions), `gfc700_lateral.gd`,
`gfc700_vertical.gd` (guidance laws), `gfc700_servos.gd` (servos and autotrim), `gfc700_inputs.gd` (sensors, selections, CDI
source), `gfc700_tone.gd` (disconnect tone). Displays: `ui/gauges/g1000_afcs.gd` (AFCS status box and references on the PFD),
`g1000_afcs_keys.gd` (2D AFCS key strip). Tests: `tests/test_c208_autopilot.gd`, `test_c208_autopilot_nav.gd`, rig
`tests/c208_ap_rig.gd`. This is a simulation for a game: original code, generic look, no Garmin artwork; it follows the
published behaviour below where it is known and says where it is simplified.

## How the real GFC 700 behaves (sources)

1. Garmin, *G1000 Cockpit Reference Guide for the Cessna Caravan*, 190-00748-00 Rev. C, "Automatic Flight Control System"
   (pp. 13-16, 60): https://static.garmin.com/pumac/G1000:CessnaCaravan_CockpitReferenceGuide.pdf
   - The first press of FD, AP or CWS activates the flight director in Roll Hold (ROL) and Pitch Hold (PIT); ALT, VS, VNV give
     ROL with their vertical mode; HDG, NAV, APR, BC give their lateral mode with PIT. NAV / APR need a valid VOR / LOC signal or
     an active GPS course; BC needs a localizer; VNV needs a VNV flight plan.
   - Vertical modes: PIT, ALTS (selected altitude capture), ALT nnnnn FT, VS nnnn FPM, FLC nnn KT, VPTH / ALTV (VNV), GP (WAAS
     glidepath), GS (ILS glideslope), TO / GA (GA switch: autopilot disengaged, constant pitch, wings level). "ALTS is armed
     automatically when PIT, VS, FLC, TO, or GA is active".
   - Lateral modes: ROL, low bank (BANK key; no annunciation, the bank range shows on the roll scale), HDG, NAV (GPS / VOR /
     LOC), BC, APR (GPS / VAPP / LOC, glideslope armed automatically), TO / GA.
   - Roll hold: below 6 deg of bank it rolls wings level, 6 to 22 deg it holds the bank, beyond 22 deg it limits to 22.
     "The GFC 700 limits turn rate to 3 degrees per second (standard rate turn)."
   - If sensor data a flight director mode needs becomes invalid, the FD reverts to the default mode of that axis; if the
     attitude becomes invalid the autopilot disengages.
   - AFCS alerts: aileron / elevator / rudder mistrim (a servo holding a sustained force), pitch trim failure, YD failure ("AP
     also inoperative"), preflight test.
2. Civil Air Patrol, *G1000 VFR Transition Course, Module 2*:
   https://txwg.cap.gov/media/cms/G1000_VFR_Course_Part_2_A4EC98AD11749.pdf
   - Status box: lateral modes left, AP / FD status centre, vertical right; armed modes white, engaged modes green.
   - NOSE UP / DN changes VS in 100 ft/min steps and FLC in 1 kt steps; FLC holds airspeed while the pilot sets the power.
   - The red AP DISC switch on the yoke: the AP annunciation flashes in a yellow box with a warning tone.
   - Changing the CDI source while tracking in NAV: the annunciation flashes, then goes back to armed (white).
   - CWS: the servos let go and the FD syncs to the present attitude; "CWS" (white) replaces the green "AP" while held.
3. Garmin G1000 pilot's guides of other GFC 700 installations (e.g. the G36 / Nav III tables): pitch reference -15 to +20 deg in
   0.5 deg steps, VS reference -3,000 to +1,500 ft/min in 100 ft/min steps, FLC reference 80 to 190 kt in 1 kt steps; ALTS
   flashes green for up to 10 s on capture. Ranges differ per installation; the Caravan's were not available to us.

## What the sim does

| Item | Sim | Real (source) |
|---|---|---|
| AP key | engages AP + YD (FD on, ROL / PIT if it was off); again: disengage (YD stays) | 1 |
| AP DISC (yoke) | AP and YD off; a second press silences a red alert | 1, 2 |
| FD key | FD on (ROL / PIT) / off (not while the AP is on) | 1 |
| YD key | yaw damper on / off (off also disengages the AP) | 1 (YD failure makes AP inoperative) |
| Engage interlocks | avionics power, AHRS valid (failures/ahrs), no failures/ap, bank within 45 deg, pitch -20..+25 deg | approx. |
| Disconnects | normal (AP key, AP DISC, GA, manual electric trim; a force on the yoke does NOT disconnect): AP flashes amber 5 s + tone once; abnormal (power, AHRS, AP failure): AP flashes red + tone until AP DISC | 2; durations approx. |
| ROL | wings level < 6 deg, hold 6-22, limit 22 | 1 |
| HDG | heading bug (controls/g1000/hdg_bug_deg) | 1 |
| NAV | the CDI source: GPS leg (cross-track from avionics/gps), VOR radial (OBS = CRS), LOC; armed white, captured green with a lead from the turn radius and intercept angle | 1, 2 |
| APR | LOC + GS armed (ILS), VAPP (VOR), GPS (lateral only: no WAAS glidepath in the sim) | 1 |
| BC | localizer back course | 1 |
| Bank limit | standard rate (3 deg/s) and at most 25 deg; BANK key halves it | 1 (25 deg approx.) |
| PIT | -15..+20 deg, NOSE UP / DN 0.5 deg | 3 |
| VS | -3,000..+1,500 ft/min, 100 ft/min steps | 2, 3 |
| FLC | 70..175 KIAS (approx. for the Caravan: Vmo 175), 1 kt steps; never climbs away from a selected altitude below / descends from one above; power is the pilot's (no autothrottle) | 2, 3 |
| ALTS / ALT | ALTS armed white whenever the selection is 50 ft or more away in PIT / VS / FLC / GA; captured (green, flashing 10 s) with an exponential approach from the vertical speed at capture; ALT within 20 ft. Moving the selection more than 50 ft while capturing reverts to PIT | 1, 3 |
| GS | captured from LOC when the path comes within a lead of the aircraft (from below, or up to 40 m above) | 1 |
| GA / TO | AP off, 7.5 deg nose up, wings level, ALTS armed | 1 (pitch approx.) |
| LVL | wings level and VS 0 with AP + YD (the NXi blue LVL key) | NXi only; approx. |
| CWS | held: servos released, pilot flies; let go: references sync (pitch, VS, ALT, IAS, bank) | 2 |
| VNV | the key does nothing (the sim has no VNV profile for the Caravan) | 1 |
| Mistrim | elevator servo off neutral > 0.18 for 2 s (e.g. the pilot pushing or pulling): amber arrow + ELE in the AFCS box | 1 (thresholds approx.) |

**Servos and trim.** The pitch, roll and yaw servos move the pilot's own controls (`controls/pitch`, `roll`, `yaw`: the yoke
and pedals move in the cockpit) and the trim servo moves `controls/pitch_trim` at up to 0.045 / s to offload the elevator
servo, so an out-of-trim engagement, a power change or a speed change is flown first by the elevator and then trimmed off.
The servos are torque limited (0.6 of full travel). What an input device writes into those controls is the pilot's input and
adds to the servo command. As on the real GFC 700 a force on the yoke does not disconnect: the torque-limited servo slips and
the pilot overpowers it, while the autotrim keeps offloading the elevator servo and so runs AGAINST the pilot (the aircraft
gets out of trim; ELE mistrim shows in amber while the force lasts). Let go, the servo flies back to the AP target and the trim
runs back (test: a 0.4 pull for 8 s: +25 ft, mistrim DN, trim -0.268 -> -0.616; 60 s after release back on the altitude, trim
-0.278, no mistrim). Any trim input by the pilot (trim keys, trim wheel, joystick) while the AP flies disconnects it, like the
manual electric trim switch.

**Order.** The node runs at 120 Hz (its servos move what the flight model reads) before the FDM node
(`process_physics_priority = -1`), so the FDM sees pilot + servo on every tick.

**Not modelled / simplified:** VNV / VPTH / ALTV and the WAAS glidepath; ESP and underspeed / overspeed protection; the
preflight test; the servo clutch forces and the aural "trim in motion" clicks; rudder and aileron mistrim; a VOR station
passage (the course line is flown through the station); the FD in a dual-cue mode; the Caravan's real AFCS bezel keys in the
3D cockpit (the cockpit model has no separate key meshes: use the keys, the joystick or the 2D AFCS strip).
