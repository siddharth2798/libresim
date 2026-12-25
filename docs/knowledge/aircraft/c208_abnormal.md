# Cessna 208B Grand Caravan EX: abnormal and emergency operation

Source keys: SOURCES_c208_2.md. Everything here is from the **675 shp 208B G1000 POH** unless marked EX, so confidence is M:
same airframe and systems, different engine and flap detents (use 15° for "10° to 20°" on an EX). Own wording, not a
checklist to fly by.

## 1. Fuel system: how it fails

Path (POH 3-42, 7-58 to 7-65): wing tank → overhead selector valve → gravity → reservoir under the cabin floor → ejector pump
(about 10 psi) with an electric boost pump beside it → firewall shutoff → engine.

| Event | Threshold | What the aircraft does | What the pilot does |
|---|---|---|---|
| FUEL PRESS LOW, amber | below 4.75 psi | with FUEL BOOST at NORM the pump starts and FUEL BOOST ON (amber) shows | selectors both on, boost ON, ignition ON; land soon |
| RSVR FUEL LOW, red | reservoir about half | – | selectors both on, ignition ON, boost ON |
| FUEL LOW L, R or L-R, amber | 25 US gal (170 lb) or less | – | balance; no long uncoordinated flight |
| FUEL SELECT OFF, red, with horns | see below | one or two horns | both selectors on |

FUEL SELECT OFF shows only when (POH 3-43, 7-20):

- both selectors are off, or
- one is off **and the tank in use is low**, or
- either is off while the starter is on, or
- its circuit breaker is out.

One selector off with plenty of fuel in the other tank is normal balancing and gives **no** warning.

Reservoir endurance, both selectors off:

| From | Maximum continuous | Idle | Source |
|---|---|---|---|
| Full | about 3 min | about 9 min | POH 3-34 |
| After RSVR FUEL LOW | about 1½ min | – | POH 3-42 |
| After RSVR FUEL LOW | about 3 min | about 9 min | POH 7 (CAS list, fuel section) |

The manual contradicts itself. 3-34 and 3-42 agree with each other (half full, half the time), so use those.
About 21 lb full fits both 3-34 figures (3 min at about 430 lb/h, 9 min at 140 lb/h): L, derived. At the EX's take-off flow
of about 530 lb/h that lasts about 2.4 minutes.

## 2. Electrical

- VOLTAGE LOW, red: below 24.5 V. VOLTAGE HIGH, red: above 32.0 V; the generator trips at about 32.5 V.
- GENERATOR OFF, amber: generator not on the bus. Try RESET once.
- The standby alternator (75 A) regulates about 1 V lower, so it takes the load only when the generator drops off.
- STBY PWR ON, white: it carries more than 10 A. STBY PWR INOP, amber: it gives no power, **also when its switch is OFF**.
- GENERATOR AMPS, amber: below −10 A or above 200 A. ALTNR AMPS, amber: below −10 A or above 75 A.
- On the battery alone, cut the load below 45 A.
- The generator control unit cuts the starter out at 46 % Ng; the generator takes over once the starter switch is OFF
  (POH 7-81 area).
- EX battery: 24 V, 38 Ah, sealed lead-acid (SD-EX 9.3, H).

## 3. Starting faults

| Fault | Sign | Action |
|---|---|---|
| Hot start | ITT racing to 1,090 °C | condition CUTOFF, then dry motoring |
| No light | no ITT rise within 10 s | condition CUTOFF, then dry motoring |
| Slow or hung start | Ng below 52 % and not rising | stop the start; check volts and external power |
| Starter drives nothing | Ng past 20 % very fast on the starter alone | stop: gear train has let go |
| Sudden surge | very fast acceleration through 35 % Ng | expect a hot start |

Causes of a hot start: fuel in below 10 % Ng, battery under 24 V, emergency lever out of NORMAL, bleed heat on, external
power dropping off.

Limits: 1,090 °C for 2 s (EX the same, EASA). Starter on battery: 30 s on, 60 s off, twice, then 30 min off after the third.
On external power: 20 s on, 120 s off, twice, then 60 min off after the third. External power is advised below −18 °C.

Dry motoring: condition CUTOFF, ignition NORM, fuel shutoff in, boost ON (OFF for a fire), starter to MOTOR inside the
limits above. MOTOR is spring-loaded and will not work with ignition ON.

## 4. Fuel control failure: emergency power lever

- If the pneumatic side of the fuel control fails, the engine sinks to about 48 % Ng, ITT 500 to 600 °C, and ignores the
  power lever (POH 3-41).
- Power lever to IDLE. Move the emergency power lever slowly forward past its gate. Expect a dead band, then a fast response.
- Keep 65 % Ng or more in flight. There is no automatic protection of ITT, Ng or torque.
- EMERG PWR LVR, red: lever out of NORMAL before or during the start only.
- It bypasses the control, so it is not a spare throttle: never use it with the power lever away from IDLE.

## 5. Engine failure and glide

| Weight lb | Best glide with pod | Without pod |
|---|---|---|
| 8,750 | 95 | 97 |
| 7,500 | 87 | 90 |
| 6,250 | 79 | 82 |
| 5,000 | 71 | 74 |

Glide distance from 20,000 ft, propeller feathered, flaps up, no wind (POH Fig 3-1, chart, my reading ±0.5 NM):

- with the pod: 42.1 to 43.5 NM (a grey band), so **about 13.0 : 1**;
- without the pod: about 45.5 NM, so **about 13.7 : 1**.

This replaces the 37.5 NM and 11.4 : 1 in c208_performance.md and docs/C208-DATA.md. That reading does not match the chart.
The magazine figure of 14 : 1 now fits the aircraft without the pod.

- On the take-off roll: beta, brakes, flaps up.
- Just after take-off: 85 KIAS, feather, flaps, cut off, land ahead.
- In flight: 95 KIAS, IDLE, FEATHER, CUTOFF, flaps up. Then find the cause.
- Forced landing: 100 with flaps up, 80 with full flap; doors unlatched; touch down tail low.
- Precautionary landing with power: 90 with the first flap step, 80 with full flap.
- Ditching: 300 fpm down at 80, no flare.

**Air start**

| | With starter (preferred) | Without starter |
|---|---|---|
| Height | 20,000 ft maximum; cooler below 14,000 ft | 20,000 ft, or 15,000 ft feathered |
| Speed | any normal speed | 100 KIAS or more; 140 if feathered |
| Gas generator | 12 % Ng or more on the starter | must be turning, any steady value above zero |
| Ignition | automatic with START | switch ON |
| Then | LOW IDLE, 90 to 140 lb/h, 52 % Ng, starter OFF | LOW IDLE, same checks |

Give up after 10 s without a light. If Ng is still above 50 % after a flame-out: IDLE and ignition ON may catch it.

## 6. Oil, propeller, chips

- Oil pressure below 40 psi: land as soon as possible at low power. Low power buys time.
- Below 15 psi: feather. Without oil the blades drift to feather anyway and the engine seizes later (POH 3-32, 3-40).
- 675 shp gauge: pressure green 85 to 105 psi, amber 40 to 85; temperature green 10 to 99 °C, amber to 104, 104 °C for no
  more than 10 min. EX pressure 85 to 120 psi (c208_engine.md).

## 7. Fire, smoke, doors

- Engine fire in flight: IDLE, FEATHER, CUTOFF, fuel shutoff out, cabin heat firewall valve shut, 80 to 85 KIAS with flaps.
- Fire during a start: CUTOFF, boost OFF, keep motoring inside the limits, then shutoff out.
- Upper cargo or passenger door open: slow to 100 or less; full flap reduces the flow into the door. Crew or pod door: 125.

## 8. Flight controls and descent

- No elevator control: flaps 20, 85 KIAS, 500 fpm down on trim and power; reduce power gently to land.
- Flap motor failure: standby motor switch overhead. It has no limit switches, so stop it by eye.
- Uneven flaps: select up, stay at 100 or less, approach at 90 or more.
- Emergency descent: rough air, VA for the weight; smooth air, first flap step and 175 (**675 shp only**; the EX flap limit
  is 150). IDLE and propeller MAX.
- Spin: IDLE, ailerons neutral, full opposite rudder, then wheel briskly forward.
- Spiral or AHRS failure in cloud: level the wings, 115 KIAS, trim.

## 9. Icing

Known-ice flight needs the kit. **An aircraft without boots or TKS must leave icing.** Numbers for the boot-type kit (AD07, H
for that kit) and the POH:

| Item | Value | Source |
|---|---|---|
| Minimum speed in ice, flaps up | 120 KIAS; 110 while climbing out of it | AD07 |
| Minimum, flaps 10 / 20 | 105 / 95 KIAS | AD07 |
| Below 110 KIAS | flaps must be out | AD07 |
| Autopilot | disconnect at the first sign of ice | AD07 |
| Leave icing when | speed drops 20 kt at constant power, or 400 ft-lb more is needed, or 120 cannot be held, or ¼ in is on the strut | AD07 |
| Stall speed | up to 20 KIAS higher | AD07 |
| Maximum in ice | 160 KIAS | POH |
| Ceiling in ice | 20,000 ft (EX) | EASA |
| Approach with ¼ in of ice | 120 flaps up, 110 flaps 10; no more than 20° of flap | POH |
| Landing distance with ice | about 2.1 to 2.2 times | POH |

The minimum speeds of the TKS-equipped EX were not found.

- Below 5 °C: pitot-static, stall and propeller heat on. Separator BYPASS in moisture. Ignition ON for the first 5 minutes.
- Propeller 1,900 rpm; cycle 1,600 to 1,900 to shed ice.
- No take-off with any frost or ice. Touch the wing within 5 minutes of take-off.

## 10. Other messages

- STALL HEAT, amber: vane heater failed. Do not trust the horn; the autopilot may not drop out in a stall.
- P/S HEAT L, R or L-R, amber: tube heater off or failed.
- DOOR UNLATCHED, amber: upper cargo or upper passenger door only. CHIP DETECT, amber: metal in the gearbox.
- The full list is in c208_systems.md.

## 11. Not found

EX Section 3; EX emergency-lever idle speed; EX reservoir volume; EX overspeed governor setting in flight (675 shp ground
test 1,750 rpm); TKS minimum speeds and fluid endurance.
