# Cessna 208B Grand Caravan EX: systems

Source keys: see the end of `c208_weights.md`. SD208 is the Model 208 (675 shp) specification; it is used where no 208B /
EX description was found, and marked so.

## Fuel system

| Item | Value | Source |
|---|---|---|
| Tanks | two integral wing tanks, each with its own fuel tank selector (shutoff) switch/valve | TCDS-A (tanks); CRG CAS "FUEL SELECT OFF" |
| Capacity | EX 339.1 gal total, 335.3 usable (see c208_weights.md) | TCDS-A |
| Quantity indication | per tank in lb on the EIS (FUEL QTY L / R) and a totalizer on the System page | CRG p. 5-6 |
| Quantity probes | 4 probes (Model 208 specification) | SD208 |
| FUEL LOW caution | at about 25 gal (170 lb) or less in a tank: L FUEL LOW, R FUEL LOW, L-R FUEL LOW (both) | SD208 ("about 25 gal per tank"); EX POH excerpt (unverified) "25 gal (170 lb)"; CRG p. 58 for the messages |
| Reservoir | a fuel reservoir below the cabin floor feeds the engine; RSVR FUEL LOW warning at about half-full reservoir | CRG p. 57 (message); EX POH excerpt (unverified) for the level |
| Reservoir endurance | full reservoir about 3 min at max power or about 9 min at idle; about 90 s at max power after RSVR FUEL LOW | EX POH excerpts (unverified copies; treat as approximate) |
| Boost pump | electric auxiliary boost pump; FUEL BOOST ON caution; FUEL PRESS LOW caution | CRG p. 58 (messages only) |
| Firewall shutoff | fuel shutoff valve on the firewall (sim: controls/fuel/firewall_shutoff) | POH not read; arrangement not found in a primary source |
| Fuel | Jet-A family; card density 6.7 lb/gal | CARD |

## Electrical system

| Item | Value | Source |
|---|---|---|
| Type | 28 V DC | SD208 |
| Starter-generator | 200 A standard, 300 A optional (the TNT demo EX had the 300 A unit) | SD208, TNT |
| Standby alternator | belt-driven, 75 A | SD208 |
| Battery | 24 V, 38 Ah sealed lead-acid (Model 208, 2016); EX: lead-acid, capacity not stated | SD208; TNT |
| Buses | two general buses, two avionics buses, battery bus | SD208 |
| Generator on line | automatically when the starter switch is turned off after the start | TNT |
| Indications | BAT AMPS, BUS VOLTS on the EIS; GEN AMPS, ALT AMPS on the System page | CRG p. 5-6 |
| Voltage thresholds (VOLTAGE LOW / HIGH) | not found | - |
| Battery capacity of an EX | not found (SD208's 38 Ah is the Model 208) | - |

## Crew alerting (CAS) of the G1000 Caravan (CRG p. 57-58; * = optional equipment)

- WARNING (red, repeating chime until acknowledged): OIL PRESS LOW, VOLTAGE LOW, VOLTAGE HIGH, ENGINE FIRE, RSVR FUEL LOW,
  BATTERY OVHT*, EMERG PWR LVR, A-ICE PRESS LOW*, FUEL SELECT OFF, GENERATOR OVHT*, BETA*.
- CAUTION (amber, single chime): FUEL BOOST ON, STBY PWR INOP, ALTNR OVHT*, FUEL PRESS LOW, STARTER ON, GENERATOR AMPS,
  CHIP DETECT, BATTERY HOT*, DOOR UNLATCHED, GENERATOR OFF, A-ICE PRESS HI*, PROP DE-ICE*, L / R / L-R P/S HEAT,
  STALL HEAT, ALTNR AMPS, ETM EXCEED, A-ICE FLUID LO*, L FUEL LOW, R FUEL LOW, L-R FUEL LOW.
- ADVISORY (white): SPD NOT AVAIL, IGNITION ON, A-ICE NORM*, A-ICE HIGH*, ETM CAPTURE, ETM EXCEED, PREV EXCEED, STBY PWR ON.
- There is no ITT CAS message in this list; ITT exceedances show on the EIS gauge colours (and the engine trend monitor,
  ETM EXCEED).
- Trigger thresholds (oil pressure, voltage, reservoir level) are not in the CRG; FUEL LOW is about 25 gal (above). This is
  the 2008 G1000 guide (software 0767.00); the EX's G1000 NXi CAS list: not found.

## Pitot-static, vacuum, attitude

- Comparator alerts (CRG): ALT difference ≥ 200 ft; IAS > 10 kt (≥ 35 kt) or > 7 kt (≥ 80 kt); HDG > 6 deg; PIT > 5 deg;
  ROL > 6 deg.
- Pitot heat caution messages L / R / L-R P/S HEAT and STALL HEAT [CRG].
- Vacuum: a bleed-air ejector supplies suction for the standby attitude indicator (Model 208) [SD208].
- Alternate static source: present in the sim; a primary description: not found.

## Ice protection

- The EX can be certified for flight into known icing (FIKI) with the TKS fluid system: maximum altitude 20,000 ft in
  icing, MTOW 8,750 lb and ramp 8,785 lb with the TKS fairing, elevator up travel 22 deg [TCDS-A 2.2; AFM 208BPHDUS-01
  covers TKS]. TKS tank 20 gal [TNT].
- Engine: inertial separator (normal / bypass); a power check at about 400 ft-lb before take-off [TNT].
- Without TKS: no airframe ice protection; flight in known icing then not approved (AFM limitation not read; not found).

## Autopilot (Garmin GFC 700)

- Modes (CRG p. 13-15): lateral ROL (default), HDG, GPS, VOR, LOC, BC, VAPP, TO / GA; vertical PIT (default), ALT, VS,
  FLC, VPTH, ALTV, ALTS, GS, GP, TO / GA. ALTS arms automatically in PIT, VS, FLC, TO and GA. ALTV arms under VPTH.
- The GFC 700 limits the turn rate to 3 deg/s (standard rate) [CRG p. 15]. BANK key: low-bank limit (no annunciation;
  the allowed bank shows in green on the roll scale) [CRG p. 15].
- FD activation by key (CRG p. 13): AP / FD / CWS / ALT / VS / VNV / NAV / BC / APR / HDG keys select the modes in the
  table there (e.g. ALT key: ROL + ALT).
- AFCS alerts (CRG): RUD / AIL / ELE mistrim, PTRM (pitch trim failure), YAW (yaw damper failure; AP inoperative).
- ROL engagement band (wings level below about 6 deg, hold 6-22 deg, limit 22 deg), PIT limits, VS and FLC ranges,
  GA pitch: not found in the CRG pages read (Garmin's generic GFC 700 values; not verified for the Caravan).
- E-AFCS on the 2021 NXi: optional electronic stability and protection (ESP), underspeed protection, emergency
  descent [CARD].

## Ground handling, wheels, brakes

| Item | Value | Source |
|---|---|---|
| Nose-wheel steering | about 15 deg each side through the rudder pedals; up to 51.5 deg (castering) with differential braking | SD208 (Model 208) |
| Minimum turning radius | 33 ft 8 in, pivot to the outboard wingtip strobe (Model 208) | SD208 |
| EX turning | "can turn in under 33 ft" | TNT (secondary) |
| Brakes | each main wheel: hydraulic, four-piston | SD208 |
| Tyres | nose 22 x 8.00-8 6-ply, mains 8.50 x 10 8-ply, tube type (Model 208) | SD208 |
| EX tyres | 8.50 x 10 standard, 29 x 11-10 optional | TNT |
| Tyre pressures | not found | - |
| Wheel track / wheelbase | 11 ft 8 in / 11 ft 7.5 in (Model 208); 208B wheelbase not found | SD208 |

## Flaps

Single-slotted semi-Fowler flaps, driven by an electric screwjack with a primary and a standby motor (Model 208) [SD208].
EX detents: 0 / 15 (TO/APR) / 30 (LAND) [TCDS-A 2.2] (TNT says 20 and 30; see c208_weights.md). Travel time: not found.
Roll control by ailerons plus slot-lip spoilers [SD208; TCDS-A spoiler travel].
