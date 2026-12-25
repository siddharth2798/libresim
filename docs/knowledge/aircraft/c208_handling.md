# Cessna 208B Grand Caravan EX: handling and normal operation

Source keys: SOURCES_c208_2.md. **POH figures are for the 675 shp 208B G1000** (flaps 0/10/20/30, 8,750 lb). The EX has
the same airframe, 867 shp and flaps 0/15/30. EX figures are marked EX. Speeds are KIAS unless stated.
Confidence: H published for the EX; M published for the 675 shp aircraft, expected to hold; L inferred.

## 1. Speeds

| Item | Value | Source | Conf |
|---|---|---|---|
| VMO | 175 (EX) | EASA 2.2, SD-EX | H |
| VA at 8,807 / 7,500 / 6,250 / 5,000 lb | 148 / 137 / 125 / 112 (EX) | SD-EX, EASA | H |
| VFE to 15° / to 30° | 150 / 125 (EX) | EASA, SD-EX | H |
| Rotate, normal | 70 to 75 | POH 4-25 | M |
| Initial climb | 85 to 95 | POH 4-25 | M |
| Flap retraction | first step at 85, up at 95 | POH 4-25 | M |
| Short field: rotate / to clear obstacles | 70 / 83 | POH 4-26 | M |
| Best angle, flaps 20 | 70 (the 83 leaves a margin) | POH 4 amplified | M |
| Best angle, flaps up | 86 | POH 4 amplified | M |
| Best rate, flaps up | 104 to 10,000 ft, 87 at 20,000 ft | POH 4-27 | M |
| Best rate, take-off flap, sea level / 10,000 ft | 92 / 85 | POH Fig 5-12 | M |
| Cruise climb | 110 to 120 | POH 4-26 | M |
| Landing, full flap | 75 to 85 | POH 4-29 | M |
| Short-field landing | 78 | POH 4-30 | M |
| Landing, flaps up | add 15; distance +40 % | POH 5-60 | M |
| Balked landing | 80 minimum, take-off flap | POH 4-30 | M |
| Take-off with Type II, III or IV fluid | flaps up, rotate 83, climb 104 | POH 4-26 | M |
| Demonstrated crosswind | 20 kt, not a limit | POH 5-16 | M |
| Upper cargo or passenger door open | 100 maximum | POH 3 | M |

An **EX lift-off speed was not found**. The magazine value is 70 (c208_performance.md).

## 2. Stall

8,750 lb, power idle, condition HIGH IDLE (POH Fig 5-6, chart table, M). KIAS / KCAS:

| Flaps | 0° bank | 30° | 45° | 60° | Forward CG, 0° bank |
|---|---|---|---|---|---|
| Up | 63 / 78 | 68 / 84 | 75 / 93 | 89 / 110 | 63 / 78 |
| 10° | 58 / 69 | 62 / 74 | 69 / 82 | 82 / 98 | 60 / 70 |
| 20° | 53 / 63 | 57 / 68 | 63 / 75 | 75 / 89 | 54 / 64 |
| Full | 48 / 60 | 52 / 64 | 57 / 71 | 68 / 85 | 50 / 61 |

- Height lost in recovery: up to 300 ft wings level, more from a turn (POH 5-15).
- Horn: vane in the left wing leading edge, sounds 5 to 10 kt above the stall in every configuration. It is off while the
  elevator rests on its forward stop (POH 7-95).
- The autopilot drops out by itself in a stall, using the same vane (POH 3-77).
- Airspeed error: 80 KIAS is 85 KCAS flaps up; 70 KIAS is 74 KCAS at 20°; under 1 kt above 100 KIAS (POH 5-9).
- Ice can raise the stall speed by about 20 KIAS (AD07).
- Bank limit 60°. Spins and aerobatics are prohibited (POH 2).

## 3. Power and propeller levers

**Condition lever.** CUTOFF, LOW IDLE, HIGH IDLE (POH 7-45).

- LOW IDLE: 52 % Ng (675 shp); EX 55 % minimum (EASA, H). HIGH IDLE: about 65 % Ng. The EX's HIGH IDLE was not found.
- HIGH IDLE is set last before the take-off run and stays until clear of the runway. It shortens spool-up on a go-around.
- Do not pull it back past LOW IDLE and then return below 53 % Ng: the ITT runs over limit (POH 4-31).

**Propeller lever.** MAX 1,900, MIN 1,600 rpm, then a gate to FEATHER (POH 7-43).

- Springs and counterweights drive the blades to feather; oil pressure drives them fine.
- Set 1,900 rpm before every instrument approach (POH 4-29). Full rated power needs at least 1,800 rpm.
- Overspeed governor test: 1,750 ± 60 rpm, first flight of the day (POH 4-23).

**Power lever aft of IDLE.** (POH 7-43, 4-41 to 4-52)

- From IDLE back to a leaf spring is beta: only the blade angle changes. At the spring the thrust is about zero at low idle.
- Past the spring Ng rises and the propeller pushes back.
- Taxi in beta to spare the brakes. Do not go past the spring for that.
- Never aft of IDLE in flight. Never aft of IDLE with the engine stopped or the propeller feathered.
- On landing, reverse shortens the ground roll by about 10 % (POH 4-30). Come out of it by about 25 kt.
- Parked with a right crosswind: no more than 30 s in beta (heats the pod).
- EX reverse limits: 1 minute, 2,500 ft-lb, 1,825 rpm, 850 °C (EASA, H).

**EX limits** are in c208_engine.md (EASA). 675 shp: take-off ITT 805 °C, limited to 5 minutes above 765 °C.

## 4. Inertial separator and cabin heat

BYPASS in visible moisture at 5 °C or below, and in dust. Turn, pull, lock. After ice, leave it in BYPASS until the engine
is off and the duct has been looked at (POH 4-40).

| Effect (675 shp, only when below the torque limit) | Separator BYPASS | Bleed air heat ON | Source |
|---|---|---|---|
| Static check at 400 ft-lb | about 25 ft-lb drop | – | POH 4 amplified |
| Take-off torque | −15 ft-lb | −65 ft-lb | POH 5-17 |
| Climb torque | −100 ft-lb | −80 ft-lb | POH 5-18 |
| Cruise torque | −100 ft-lb | −80 ft-lb | POH 5-35 |
| Fuel flow at the same torque | +15 lb/h | +7 lb/h | POH 5-35 |
| Climb rate, take-off flap / flaps up | −20 / −30 fpm | −45 / −65 fpm | POH 5-27, 5-29 |
| Take-off distance | +3 % | ground roll +5 %, total +10 % | POH 5-19 |
| Range and endurance | −2 % | −3 % | POH 5-57, 5-58 |

100 ft-lb is 5.4 % of the 675 shp torque limit. No EX figures were found.

Bleed air heat: OFF for start (ON gives a hot start). The mixing-air knob takes extra warm air on the ground below 92 % Ng;
push it in for take-off (POH 7).

## 5. Fuel handling

- Fly with both selectors ON. Balance by turning OFF the selector of the **emptier** tank. Limit 200 lb (POH 2, 4-28).
- FUEL BOOST: ON for start, NORM afterwards. In NORM the pump arms itself below 4.75 psi (POH 3-42).
- Full-rudder sideslip: 3 minutes at most, less with little fuel (POH 2).
- EX usable fuel 335.3 US gal, 2,246 lb (EASA, SD-EX, H).

## 6. Crosswind, short field, taxi

- Crosswind take-off: least flap the runway allows, 10° to 20°; lift off about 7 kt faster with 10° (POH 4).
- Crosswind landing: flap 10° to 30°; wing low, crab or both (POH 4).
- Short-field take-off: hold the brakes, set full power, release, rotate at 70, hold 83.
- Short-field landing: 78, power to IDLE after the last obstacle, mains first, beta, full brakes with the wheel hard back,
  flaps up.
- Distances: 10 % less for each 11 kt of headwind; 10 % more for each 2 kt of tailwind up to 10 kt; dry grass adds 15 % of
  the ground roll for take-off, 40 % for landing (POH 5-19, 5-60).
- EX, 8,807 lb, sea level: 1,399 ft roll, 2,160 ft over 50 ft. Landing at 8,500 lb: 1,039 ft and 1,871 ft, no reverse
  (SD-EX, H).
- Nose wheel: about 15° through the pedals, 51.5° with brake.
- Trim wheels for elevator, aileron and rudder. Rudder trim works through the nose-wheel steering bungee (POH 7-9).

## 7. Climb and cruise

Climb, pod, separator NORMAL, 20 °C, 1,900 rpm (POH Fig 5-12, 5-14; 675 shp, M), fpm:

| | Sea level | 4,000 ft | 8,000 ft | 12,000 ft |
|---|---|---|---|---|
| 8,750 lb, flaps 20 | 815 | 765 | 620 | 380 |
| 8,750 lb, flaps up | 920 | 785 | 515 | 275 |
| 7,300 lb, flaps up | 1,235 | 1,090 | 790 | 520 |

At 8,750 lb and 40 °C the table gives 705 fpm at sea level, flaps up. Flight is allowed up to ISA +35 °C (50 °C at sea level)
and ground running to 53 °C below 5,000 ft (POH sec. 2, Fig 5-5).

- EX maximum cruise 195 KTAS at 10,000 ft and 186 at 20,000 ft, ±3 % (SD-EX, pod not stated); 185 with the pod (PHOTO).
- Reduce maximum Ng by 2.2 % for each 10 °C below −30 °C (POH 2-8).
- Oil temperature: 74 to 80 °C is best for the oil; at least 55 °C for the fuel heater at take-off power; 10 °C minimum
  for take-off (675 shp, POH 2-8, 2-9).

## 8. G1000 and GFC 700

| Rule | Value | Source |
|---|---|---|
| Engage | 80 KIAS minimum | POH 2, 675 shp |
| Maximum | 175 KIAS; electric trim also 175 | POH 2 |
| Off for | take-off and landing | POH 2 |
| Off below | 200 ft above ground on approach, 800 ft otherwise | POH 2, 4-29 |
| Go-around | fly by hand until the climb is established | POH 2 |
| Lost with | an AHRS failure, or a failed audio panel | POH 2, 3 |
| Overspeed | horn and MAXSPD above 175, earlier if accelerating fast | POH 4-28 |
| Air data disagree | 200 ft; 7 kt in flight, 10 kt on the runway | POH 3 |

## 9. Checklists in order (675 shp, POH 4-17 to 4-32)

Own wording. Items the sim has no switch for are included, so the gaps show.

1. **Before start.** Doors latched, belts, parking brake, control lock out. Switches off, ignition NORM, both selectors on,
   bleed heat off, mixing air pushed in. Emergency lever NORMAL, power IDLE, propeller MAX, condition CUTOFF, shutoff pushed
   in. Battery on, flaps up, test the fire and fuel-selector warnings.
2. **Start on battery.** Beacon, avionics 1, check the engine page, 24 V or more. Boost ON; boost caution on, pressure
   caution off, fuel flow zero. Starter START; igniters on, oil pressure up, Ng steady at 12 % or more. Condition LOW IDLE;
   90 to 140 lb/h, watch ITT, 52 % Ng or more. Starter OFF. Generator loads up. Boost NORM. Avionics 2. Nav lights.
3. **Taxi.** Brakes, beta, flight instruments.
4. **Before take-off.** Parking brake, controls, altimeters, standby instruments, boost NORM, both selectors on, fuel, trims.
   400 ft-lb: volts, separator check, engine page. Overspeed governor. Standby power. Electric trim. Ice protection below
   5 °C. Separator as needed. Transponder, strobes, messages, flaps, mixing air in, window shut. Brakes off, HIGH IDLE last.
5. **Take-off.** Flaps, torque inside the ITT and Ng limits, messages, rotate, flaps up in steps.
6. **Climb and cruise.** Ice protection, separator, speed, rpm, power, fuel balance.
7. **Descent.** Ice protection, separator, altimeters, nav source, 1,900 rpm before an approach.
8. **Before landing.** Belts, both selectors, HIGH IDLE, propeller MAX, autopilot and yaw damper off, flaps.
9. **Landing.** Full flap, 75 to 85, mains first, beta, brakes.
10. **After landing.** Flaps up, heats off, standby alternator off, strobes off, LOW IDLE once clear of the runway.
11. **Shutdown.** Parking brake, bleed heat off, IDLE, ITT steady at its lowest for one minute, FEATHER, CUTOFF, lights,
    boost off, avionics off, battery off, lock, one fuel selector off.

## 10. Not found

EX lift-off speed and EX speed tables; EX separator and heater penalties; EX HIGH IDLE; flap travel time; stick forces;
GFC 700 servo limits.
