# Cessna 208B Grand Caravan EX: procedures

Source keys: see the end of `c208_weights.md`. No EX POH was readable, so this file holds only what the sources below
state. The checklists here are not complete AFM checklists; steps that no source gives are marked "not found".

**December 2026:** the 675 shp 208B G1000 manual has since been read directly. Every normal checklist in order is in
`c208_handling.md` section 9; emergencies, air starts, fuel and icing are in `c208_abnormal.md`. Where this file says "not
found" and those have an answer, use those (675 shp values, marked as such).

## Engine start (battery start)

From TNT (EX pilot report) and EX POH excerpts seen only as search snippets (unverified copies):
1. Starter switch START: Ng rises.
2. At 12 % Ng or above (minimum 12 %, Ng stabilised): fuel condition lever to LOW IDLE. Fuel flow during the start
   90-140 lb/h (POH excerpt).
3. Watch ITT: limit 1,090 °C for 2 s [TCDS-A]. If there is no ITT rise within 10 s, or ITT rapidly approaches 1,090 °C:
   condition lever CUTOFF, then clear the engine (starter motoring) (POH excerpt).
4. Starter off at 52 % Ng (TNT, EX). The generator comes on line automatically when the starter switch is turned off (TNT).
5. Ng stabilises at LOW IDLE: 55 % Ng (EX; TCDS-A minimum 55 %; POH excerpt "55% Ng"). On the 675 shp 208B: 52 %
   minimum [TCDS-A 2.1].
Starter duty cycle, battery minimum (24 V) and external power: `c208_abnormal.md` section 3 (675 shp).

## Before take-off checks (EX)

- Overspeed governor test at about 1,750 propeller rpm [TNT; POH675 1,750 ±60 rpm via C208DATA].
- Inertial separator check at about 400 ft-lb [TNT].
- Other run-up items (ignition, fuel boost, flight controls, trim): not found.

## Take-off and climb

| Step | EX source value |
|---|---|
| Flaps | 20 deg for take-off (AOPA15 text; TNT says the EX's first detent is the 20 deg "app" point); TCDS-A names the first detent TO/APR at 15 deg |
| Power | about 2,200 ft-lb set for the demo take-off (TNT); limit 2,397 ft-lb / ITT 820 °C / Ng 103.7 % (TCDS-A) |
| Rotate | 70 KIAS (AOPA15); 74 kt (TNT, flown) |
| Initial climb | 72 kt (AOPA15) |
| Flaps up | at 95 kt (TNT) |
| Climb | Vy 104 KCAS (AOPA15) / 108 kt (TNT); en-route climb 110 KIAS (AOPA15); propeller 1,800 rpm in the climb (TNT); max climb ITT 825 °C (TCDS-A) |
| Short field | Vx 86 kt (TNT) |

## Cruise

Max cruise ITT 805 °C (TCDS-A). Example settings: 4,500 ft, 1,600 rpm, 2,145 ft-lb, 420 lb/h, 170 KTAS (TNT); 10,000 ft
about 360 lb/h (TNT, economy); 10,000 ft max cruise 185 KTAS at about 65 gal/h (AOPA15). The EX cruise table: not found.

## Approach and landing

- Approach flaps (first detent) at 120 kt with about 1,100 ft-lb (AOPA15); flap limits 150 KIAS for TO/APR and 125 KIAS
  for full flap (TCDS-A).
- Pattern about 400 ft-lb, final 85 kt (TNT); final 75-80 kt (AOPA15); short-field approach 80 kt (TNT).
- 675 shp POH: approach flaps FULL 75-85 KIAS, short final 78 KIAS; Before Landing: condition lever HIGH IDLE (POH675
  p. 4-3, 4-29 via C208DATA).
- Balked landing: take-off power, flaps TO/APP, 80 KIAS (EX checklist upload, unverified).
- After touchdown: beta / reverse (power lever aft of idle); max reverse 2,500 ft-lb, 1,825 rpm, 1 min (TCDS-A). Reverse
  technique and speeds: not found.

## Shutdown

Not found for the EX (the sim's checklist has ITT stabilised for 1 minute before cutoff; no source read for it).

## Emergency procedures

Mostly not found (no EX POH Section 3 was readable). What the sources give:
- Engine failure / glide: best glide 95 KIAS [AOPA15; POH675 at 8,750 lb, 87 KIAS at 7,500 lb]; glide ratio about 13.0:1
  with the cargo pod and the propeller feathered, 13.7:1 without the pod (POH Fig 3-1, read again Dec 2026; the earlier
  11.4:1 was a misreading) or 14:1 (AOPA15). Feather the propeller
  (propeller lever to FEATHER) to cut the windmilling drag: the AFM wording was not read.
- Oil pressure loss: the blades go toward feather and the engine eventually seizes; feather below 15 psi (POH675 p. 3-32,
  3-40 via C208DATA, second-hand).
- Emergency power lever: function, use and limits in `c208_abnormal.md` section 4 (675 shp). The sim has no emergency power
  lever.
- Air start, chip detector, reservoir low, generator failure, smoke, ditching: `c208_abnormal.md` (675 shp).
- Spins: intentional spins prohibited (normal category) (POH675 via C208DATA, not re-read).
