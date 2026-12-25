# Cessna 208B Grand Caravan EX: engine and propeller

Source keys: see the end of `c208_weights.md`. "not found" = no source found in this research.
**Corrected December 2026** where SD-EX or POH (675 shp manual, read directly) is the better source; keys in `SOURCES_c208_2.md`.
Lever use, separator and heater losses: `c208_handling.md`. Starting faults and air starts: `c208_abnormal.md`.

## Engine identity

| Item | EX | 675 shp 208B | Source |
|---|---|---|---|
| Engine | P&WC PT6A-140, free turbine, reverse flow | PT6A-114A | TCDS-A 2.2 / 2.1 |
| Rating | 867 shp (647 kW) at 1,900 rpm propeller | 675 shp (503 kW) | TCDS-A, TCDS-E |
| Dry weight | 189 kg | not recorded | TCDS-E |
| Length / diameter | 1,629 mm / 727 mm | not recorded | TCDS-E |
| Fuel control | hydromechanical | - | TCDS-E |
| TBO | 4,000 h (2021 aircraft; AOPA15 gave 3,600 h in 2015) | - | SD-EX |
| Thermodynamic rating | about 1,075 shp: seen only in a search excerpt of a P&WC press release (unconfirmed) | - | C208DATA |

## Operating limits, airframe TCDS (the cockpit limits)

EX, PT6A-140 [TCDS-A 2.2]:

| Power setting | shp | Ng % | Torque ft-lb | Prop rpm | ITT °C |
|---|---|---|---|---|---|
| Take-off and max continuous | 867 | 103.7 | 2,397 | 1,900 | 820 |
| Max climb | 867 | 103.7 | 2,397 | 1,900 | 825 |
| Max cruise | 867 | 103.7 | 2,397 | 1,900 | 805 |
| Idle | - | 55 (minimum) | - | - | 700 |
| Starting | - | - | - | - | 1,090 (2 s) |
| Max reverse (1 min) | 867 | 103.7 | 2,500 | 1,825 | 850 |
| Transient (2 s) | - | 105.4 | 2,600 | 2,090 | 905 |

Footnote: when maximum torque is used, the rpm is set so as not to exceed the power limit [TCDS-A].

675 shp 208B, PT6A-114A [TCDS-A 2.1]: take-off / max continuous 675 shp, Ng 101.6 %, 1,865 ft-lb, 1,900 rpm, ITT 805 °C;
max climb 1,865 ft-lb (1,970 per its footnote 2), ITT 765; max cruise ITT 740; idle Ng 52 % minimum, ITT 685; starting
ITT 1,090 (2 s); max reverse 1,865 ft-lb, 1,825 rpm, ITT 805; transient Ng 102.6 %, 2,200 ft-lb, 2,090 rpm, ITT 850.

## Engine-level limits (engine TCDS; wider than or equal to the airframe limits)

PT6A-140 [TCDS-E]:
- 647 kW at 1,900 rpm for take-off (5 min) and max continuous; reverse 647 kW at 1,825 rpm.
- ITT: max continuous 825 °C, take-off (5 min) 850 °C, starting (ground and air) 1,090 °C.
- Flat rating: max air inlet temperature 39 °C for take-off, 27 °C for max continuous.
- Ng: 100 % = 37,468 rpm; max 38,850 rpm (103.7 %); transient 40,000 rpm (106.8 %) for 20 s.
- Np: 1,900 rpm (100 %) = power turbine 32,661 rpm; transient 2,090 rpm (110 %) for 20 s.
- Torque: max steady 3,390 N·m (2,500 ft-lb), transient 3,559 N·m (2,625 ft-lb).
- Oil pressure: 85-120 psi at Ng 27,000 rpm (72 %) and above; 40 psi minimum below.
- Oil temperature: -40 °C minimum, 99 °C max continuous, 104 °C for 10 min.
- Bleed: max 5.25 %; starting 0.68 kg/min.

PT6A-114A [TCDS-E]: 503 kW, Ng max 38,100 rpm, ITT 805 / 805 / 1,090, oil 85-105 psi, max inlet 46.1 °C, torque 2,685 N·m.

Disagreements:
- Transient Ng: airframe 105.4 % for 2 s [TCDS-A] against engine 106.8 % for 20 s [TCDS-E]. The airframe limit governs
  the cockpit.
- Torque red line: TCDS-A 2,397 ft-lb; TNT writes "redline power is 2,347 ft/lbs" (secondary, probably a typo).
- Take-off prop rpm: TCDS-A 1,900; TNT mentions "the 2,000 rpm takeoff setting" (secondary; contradicts the TCDS).

## Instrument markings (G1000 EIS)

Displayed (CRG p. 5-6): TRQ (with a cruise torque bug), ITT, Ng, PROP RPM, OIL PSI, OIL °C, FUEL QTY L/R in lb, FFLOW PPH,
BAT AMPS, BUS VOLTS; System page adds the totalizer (LB REM / LB USED), GEN AMPS, ALT AMPS.
Colour bands of the EX EIS (green / yellow / red per gauge): not found. The TCDS numbers above are the limits the
markings must represent; red at the max values (2,397 ft-lb, 103.7 % Ng, 1,900 rpm) follows from TCDS-A, but where the
EX ITT red line sits (820, 825 or a transient band to 905) is not found.
675 shp bands (POH p. 2-8 on): oil pressure green 85 to 105 psi, amber 40 to 85, red below 40; oil temperature green 10 to 99 °C,
104 °C for 10 min at most, 74 to 80 °C recommended; propeller green 1,600 to 1,900 rpm, red from 1,910.

## Propeller

| Item | Value | Source |
|---|---|---|
| EX, per TCDS | Hartzell HC-B3TN-3AF / T10890CN-2, 3 blades, diameter max 106 in (min 104); at the 42 in station: low pitch 8.5 deg, feather 78.4 deg, reverse -21 deg | TCDS-A 2.2 |
| EX, per brochure | McCauley 4-blade aluminium | CARD |
| EX, per reports | Hartzell 3-blade 106 in standard; McCauley 4-blade ("Blackmac") option | TNT, AOPA15 |
| McCauley 4HFR34C778 | 4 blades, 102 in, "initially intended for the Caravan 208EX" | TCDS-P via C208DATA (not re-read) |
| 675 shp 208B | Hartzell HC-B3MN3/M10083 100 in (low +9, feather 78.4, reverse -18 deg at 42 in) or McCauley 3GFR34C703 106 in (15.6 / 88 / -14 deg at 30 in) | TCDS-A 2.1 |
| Governed range | 1,600-1,900 rpm (cruise at 1,600 rpm reported) | TNT; TCDS-A max 1,900 |
| Overspeed governor ground test | about 1,750 rpm | TNT; POH675 1,750 ±60 via C208DATA |
| Overspeed governor setting in flight | not found | - |
| Feathering, beta, reverse | full feathering, reversible; beta on the power lever below idle | TCDS-A angles; POH not read |

So the EX certificate lists the Hartzell 3-blade; the current brochure fits the McCauley 4-blade. Both are real
configurations of the type; which one a given EX has depends on the airframe (the 4-blade's approval basis was not read).

## Fuel flow and power settings (secondary unless stated)

| Condition | Value | Source |
|---|---|---|
| Max cruise 10,000 ft, 185 KTAS | about 65 US gal/h (about 435 lb/h) | AOPA15 |
| 4,500 ft, 1,600 rpm, 2,145 ft-lb | 420 lb/h, 157 KIAS / 170 KTAS | TNT |
| 10,000 ft cruise | about 360 lb/h | TNT |
| Take-off (as flown) | about 2,200 ft-lb; propeller 1,800 rpm in the climb | TNT |
| Fuel flow during the start | 90-140 lb/h | POH p. 3-11, 4-18 (675 shp); an EX excerpt agrees (unverified) |
| Low-idle fuel flow, SFC | not found | - |
| ITT at max cruise torque | about 740-750 °C | flight-sim forum report (secondary, weak) |

## Idle

- EX LOW IDLE: minimum 55 % Ng [TCDS-A]; an EX POH excerpt (unverified) says LOW IDLE gives "55% Ng".
- 675 shp LOW IDLE: 52 % Ng minimum [TCDS-A 2.1]. HIGH IDLE about 65 % Ng (POH675 p. 7-45 via C208DATA).
- EX HIGH IDLE value: not found.

## Start (see c208_procedures.md for the sequence)

- Fuel (condition lever to LOW IDLE) at 12 % Ng or above [TNT; EX POH excerpt "minimum 12 %"].
- Starter off at 52 % Ng on the EX [TNT] and on the 675 shp aircraft (POH p. 4-18). The 46 % figure is where the generator
  control unit cuts the starter out by itself (POH sec. 7).
- Abort: no ITT rise within 10 s, or ITT rapidly approaching 1,090 °C: condition lever CUTOFF, then a clearing run
  [EX POH excerpt, unverified].
- Starter duty cycle (POH sec. 2, 675 shp): on battery 30 s on / 60 s off, twice, then 30 s on / 30 min off; on external power
  20 s / 120 s, twice, then 20 s / 60 min. Battery at least 24 V before a start.
- Generator: comes on line automatically when the starter switch goes off [TNT].
