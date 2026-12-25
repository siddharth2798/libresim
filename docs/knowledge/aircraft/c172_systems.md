# Cessna 172S — systems, ground handling, procedures

Source: **[IM]** 172S NAV III Information Manual 172SIMAUS-03 (Sections 2, 3, 4, 6 equipment list, 7, 8). The NAV III
electrical system (two buses, standby battery, G1000) differs from the steam-gauge 172S the sim models; NAV III-only
facts are marked.
Corrected in the second pass (Dec 2026): steam-panel facts now come from **[R-IM]**, the 172R steam-gauge manual (same cockpit
family; SOURCES_c172_2.md). More on the panel, lamps and avionics: c172_handling.md. Checklists: c172_procedures.md.

## Electrical ([IM] Sec 7 Electrical System; Sec 6 equipment list)

| Item | Value | Source |
|---|---|---|
| System | 28 V DC, belt-driven 60 A alternator, 24 V main battery | [IM] Sec 7 |
| Alternator part | ALTERNATOR, 28 VOLT, 60 AMP (24-01-R) | [IM] Sec 6 list |
| Main battery (NAV III) | BATTERY, 24 VOLT, 12.75 AMP HOUR (24-02-R) | [IM] Sec 6 list |
| Standby battery (NAV III only) | powers the Essential bus; normal discharge < 4 A; at 20 V it has little capacity left | [IM] Sec 7 |
| Normal bus voltage | "about 28 volts" with the alternator on line | [IM] Sec 7 Voltmeter |
| LOW VOLTS | main bus below 24.5 V; values 24.5–28 can occur at low RPM with a high load (taxi) | [IM] Sec 7 Low Voltage Annunciation |
| Over-voltage | the Alternator Control Unit opens the ALT FIELD breaker; the battery then carries the load | [IM] Sec 7 |
| Ammeter sign | positive = battery charging, negative (amber) = discharging | [IM] Sec 7 Ammeter |
| Alternator check | at 1,800 RPM with all needed equipment ON: ammeter zero or positive, volts 27–29, no annunciations; reduce the load before idling so the battery does not discharge at idle | [IM] Sec 4 Alternator Check |

Steam panel ([R-IM] Sec 6, 7): the same 28 V, 60 A, 12.75 Ah set, no standby battery. A split primary bus plus an essential bus
(master, annunciators, interior lights) and two avionics buses behind one avionics master. The overvoltage trip is near 31.5 V and opens
the ALT FLD breaker; reset it once. Flying with the alternator half off for long can drain the battery until its contactor opens; the
alternator then **cannot be restarted**. Pitot heat is on a 5 A switch-breaker (10 A in NAV III), flaps on 10 A.
Amps for each consumer: not published.

Endurance on battery alone: not published. Derived: 12.75 Ah at about 10 A load ≈ 1.2 h to empty from full (a lead-acid
battery gives less at high current; treat as an upper bound).

## Vacuum ([IM] Sec 2, 7)

The steam panel has **two** engine-driven pumps with check valves on one manifold ([R-IM] Sec 7; the first pass said one). If one
fails the suction stays normal and its lamp lights (L VAC or VAC R, below 3.0 inHg). Suction green arc 4.5–5.5 inHg. (NAV III has a standby attitude indicator on vacuum; the
steam-gauge 172S has attitude and heading indicators on vacuum, turn coordinator electric.) RPM at which full suction is
reached: not found.

## Pitot-static ([IM] Sec 7 Pitot-Static System; Sec 3; Sec 5 Fig 5-1)

Heated pitot tube (PITOT HEAT switch). The single static port, low on the left forward fuselage, is **not** heated [R-IM]; ALT STATIC AIR valve next to the throttle takes static from the cabin.
With it ON the airspeed changes by up to 11 kt and the altimeter by less than 50 ft (windows closed); the alternate-static
calibration table is in c172_performance.md. Position error (normal static) is the Fig 5-1 table.

## Stall warning ([IM] Sec 4 Stalls, Sec 7 Stall Warning System)

Pneumatic: an inlet in the left wing leading edge, an air-operated horn near the upper left corner of the windshield; it
sounds "between 5 and 10 knots above the stall in all configurations" (Sec 4; Sec 7 says "in all flight conditions"). No
electrical power needed; pre-flight check by suction at the opening.

## Fuel system ([IM] Sec 7 Fuel System)

Gravity feed from the two wing tanks to a three-position selector (BOTH / RIGHT / LEFT), then a reservoir tank, the
electric auxiliary pump, the shutoff valve, the strainer, the engine-driven pump, the fuel/air control unit and a
distribution valve (flow divider) to continuous-flow injectors. Selector BOTH for take-off and landing; with one tank dry
do not slip or skid for more than 30 s. Auxiliary pump: priming, vapour
suppression in hot weather, and backup if the engine-driven pump fails (a sudden fuel-flow drop and power loss: turn the
pump ON, [IM] Sec 3 Engine-Driven Fuel Pump Failure). Unusable 1.5 gal per tank. Fuel quantity gauge reads to about
24 gal per tank only (NAV III; the sensor stops there).

## Flaps ([IM] Sec 7 Wing Flap System, Sec 4 Wing Flap Settings)

Single-slot, electric, lever with mechanical stops at 10°, 20° and 30° (FULL = 30°), 10 A FLAP breaker. Take-off 0–10°;
10° reduces the ground roll and the total distance over an obstacle "by approximately 10 percent"; keep 10° until obstacles
are cleared and 60 KIAS is reached. Extension time: not found in the POH.

## Landing gear, brakes, steering, tyres ([IM] Sec 7 Landing Gear, Ground Control; Sec 8 servicing; Sec 6 list)

| Item | Value |
|---|---|
| Main gear | tubular spring-steel struts |
| Nose gear | air/oil shock strut, nose strut about 2 in extended in normal ground attitude |
| Brakes | hydraulic single-disc brake on the inboard side of each main wheel (toe brakes); parking brake |
| Main tyres | 6.00×6, 6-ply, 42 psi |
| Nose tyre | 5.00×5, 6-ply, 45 psi |
| Steering | rudder pedals through a spring-loaded steering bungee: about 10° each side; "by applying either left or right brake, the degree of turn may be increased up to 30° each side of center" |
| Towing | never turn the nose wheel more than 30° either side |
| Minimum turning radius | "using differential braking and nose wheel steering during taxi, is approximately 27 feet" (Sec 7); 27 ft 5½ in pivot to outboard wingtip (Fig 1-1) |

## Ignition, engine controls

Magnetos switch OFF / R / L / BOTH / START (spring back to BOTH). Fuel injected, so no carburettor heat; alternate
induction air door opens automatically (about 10 % power loss at full throttle). Magneto check at 1,800 RPM, ≤ 150 RPM drop, ≤ 50 RPM difference ([IM] Sec 4).

## Icing ([IM] Sec 2 Kinds of Operation Limits, Sec 3 Inadvertent Icing Encounter)

Flight into known icing prohibited. Inadvertent icing: pitot heat on, turn back or change altitude, maximum defroster
heat, watch for induction filter icing (RPM loss), plan a landing at the nearest airport; with 0.25 in or more on the
leading edges expect much more power required, higher approach and stall speeds and a longer landing roll; leave the
flaps retracted with severe ice on the tail (flap extension could cost elevator effectiveness); forward slip on approach
for visibility.

## Selected procedures ([IM] Sec 3, 4)

- Engine failure on the take-off roll: stop on the runway. After take-off: land ahead, small turns only; 70 KIAS flaps up /
  65 flaps down.
- Engine failure in flight: best glide 68 KIAS; restart ends with magnetos BOTH (START if the propeller has stopped,
  "possible at low speeds"); a windmilling engine restarts within a few seconds.
- Balked landing: full throttle, retract flaps to 20°, 60 KIAS, flaps 10° until obstacles are cleared, then up after a
  safe altitude and 65 KIAS.
- Short-field take-off: flaps 10°, full throttle with brakes, lift off at 51 KIAS, 56 KIAS until obstacles cleared.
- Short-field landing: 61 KIAS full flaps, idle at touchdown, mains first, heavy braking, flaps up, yoke full aft.
- Crosswind: minimum flap for the field, wing-low method gives the best control; 15 kt demonstrated.
- Steep slips with flaps > 20° may give slight elevator oscillation (Sec 4 Landing).

## Sim implementation (read)

- `game/systems/electrical.gd` DEFAULTS and `aircraft.json` systems.electrical: battery_ah 12.75, alt_max_a 60 (both correct),
  alternator ramps in from 700 to 1,300 RPM, bus 28.5 V regulated (book "about 28"), low_volts 24.5 (correct).
- `game/systems/vacuum.gd`: suction = min(RPM/1200, 1) × 5.0 inHg (inside the green arc); one pump only
  (FINDINGS_c172_2.md C172-21).
- `game/systems/pitot_static.gd`: position error from aircraft.json `pos_err_kcas / pos_err_dkt` and
  `pos_err_flaps` (10° and 30°); alternate static = 5 % of the impact pressure below ambient.
- `game/fdm/aero.gd` stall_warning_alpha: the C172 aero.json has no `stall_warning` table, so the warning is at
  0.85 × alpha_max (0.28 rad).
- `game/fdm/gear_ground.gd`: castoring nose wheel (config castor_deg 30, breakout 0.3 × load), max_steer 10°, BRAKE_MU 0.45,
  rain divides braking friction by up to 1.8, no hydroplaning speed.
- `config.json` flaps 0/10/20/30 with 2 / 1 / 1 s between detents (book time not found).
