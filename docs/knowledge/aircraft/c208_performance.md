# Cessna 208B Grand Caravan EX: speeds and performance

Source keys: see the end of `c208_weights.md`. No Grand Caravan EX POH could be read (public copies are Scribd uploads
that do not load, or too large to fetch). So the EX has: TCDS limits (primary), the Textron card (manufacturer, secondary),
magazine reports (secondary). The 675 shp 208B POH tables are quoted second-hand from `docs/C208-DATA.md` (POH675) and are
for a different engine: never treat them as EX numbers.

## Airspeed limits (KIAS unless stated)

| Item | EX | 675 shp 208B | Source |
|---|---|---|---|
| VMO | 175 KIAS | 175 | TCDS-A 2.2 / 2.1 |
| VA | 148 KIAS at 8,807 lb; 137 at 7,500; 125 at 6,250; 112 at 5,000 (SD-EX) | 148 at 8,750; 137 at 7,500; 125 at 6,250; 112 at 5,000 | TCDS-A; POH675 Fig 2-1 via C208DATA |
| VFE | UP to TO/APR: 150; TO/APR to LAND: 125 | UP-10 deg: 175; 10-20 deg: 150; 20-30 deg: 125 | TCDS-A 2.2 / 2.1 |
| VFE per magazine | 148 KCAS for 0-15 deg, 125 KCAS for 15-30 deg | - | AOPA15 (secondary; disagrees with the TCDS's 150 by 2 kt and in CAS/IAS) |
| Max operating altitude | 25,000 ft; 20,000 ft in icing or with any ice on the airplane | same | TCDS-A |
| Turbulent-air penetration | 148 KIAS at 8,807 lb | - | EX checklist excerpt (unverified upload) |
| Model 208 (short) VA | 150 / 133 / 114 KCAS at 8,000 / 6,300 / 4,600 lb | - | SD208 (other model) |

Note the EX TCDS VFE allows only 150 KIAS with the first flap detent, where the 675 shp 208B allowed 175 with 10 deg.

## Stall speeds

| Configuration | Value | Source |
|---|---|---|
| EX, published (configuration not stated) | 61 KCAS | CARD (web page), TNT spec box "61 kt" |
| EX, flown (about 8,000 lb, indicated) | clean: warning 75, break 70 kt; full flaps: warning 65, break 55 kt | TNT (secondary) |
| EX, magazine spec box | VS1 78, VS0 60 KIAS | AOPA15 (they match the 675 POH's KCAS row; probably KCAS) |
| 675 shp 208B, 8,750 lb, idle, aft CG (KIAS / KCAS) | UP 63 / 78; 10 deg 58 / 69; 20 deg 53 / 63; FULL 48 / 60 | POH675 Fig 5-6 via C208DATA |
| 675 shp 208B, forward CG | UP 78, FULL 61 KCAS | POH675 Fig 5-6 via C208DATA |
| 675 shp, 60 deg bank | 110 KCAS flaps UP, 98 KCAS flaps 10 | accident report quoting the POH, via C208DATA (secondary) |
| Model 208 (short) at 8,000 lb | 75 KCAS flaps up, 61 KCAS flaps down | SD208 (other model) |
| In a turn | wings-level x 1 / √cos(bank) (30 / 45 / 60 deg: x 1.075 / 1.189 / 1.414) | standard relation; how Cessna builds the bank columns |
| Stall warning margin | 5 to 10 kt above the stall in every configuration | POH p. 7-95 (675 shp; corrected Dec 2026) |
| Airspeed calibration | flaps 20, 70 KIAS = 74 KCAS; flaps UP, 80 KIAS = 85 KCAS; within 1 kt above 100 KIAS | POH675 Fig 5-1 via C208DATA |

## Operating speeds

| Speed | EX | 675 shp 208B | Source |
|---|---|---|---|
| Rotate | 70 KIAS (AOPA15 text); 74 kt flown (TNT) | 70 | AOPA15, TNT; POH675 p. 4-3 via C208DATA |
| Vx | 72 KCAS (AOPA15 spec box); short-field 86 kt (TNT; an EX checklist upload also lists short-field take-off 86 KIAS) | 72 | secondary; POH675 |
| Vy | 104 KCAS (AOPA15); 108 kt flown (TNT) | 104 (87 at 20,000 ft) | secondary; POH675 |
| Flaps up after take-off | 95 kt (TNT); the EX checklist upload: normal climb with TO/APP flaps 90-100 KIAS | 20 to 10 at 85, up at 95 | secondary; POH p. 4-25 |
| En-route climb | 110 KIAS (AOPA15) | - | secondary |
| Best glide | 95 KIAS (AOPA15: ratio 14:1) | 95 KIAS at 8,750 lb, 87 at 7,500 (chart: about 13.0:1 with pod, see Glide) | AOPA15; POH Fig 3-1 |
| Approach | approach flaps, about 1,100 ft-lb, 120 kt (AOPA15); pattern about 400 ft-lb, final 85 kt (TNT); final 75-80 kt (AOPA15); short-field approach 80 kt (TNT) | 75-85 flaps FULL, short final 78 | secondary; POH675 |
| Balked landing | 80 KIAS, take-off power, flaps TO/APP | - | EX checklist upload (unverified) |
| Max demonstrated crosswind | EX: not found | 20 kt | POH675 p. 4-4 via C208DATA |

## Take-off, landing, climb, cruise

EX (CARD 2021 NXi, with cargo pod, sea level, MTOW 8,807 lb, ISA, zero wind, level hard dry runway; flap setting and
technique not stated):

| Item | With pod | Without pod | Source |
|---|---|---|---|
| Take-off ground roll | 1,399 ft | - | CARD |
| Take-off over 50 ft | 2,160 ft | - | CARD, AOPA15, TNT |
| Landing over 50 ft / ground roll | 1,871 / 1,039 ft at 8,500 lb, no reverse (SD-EX, TNT); 1,836 / 1,004 ft (CARD, AOPA15) | - | SD-EX is the better source (Dec 2026) |
| Rate of climb, SL | 1,275 fpm | 1,330 fpm | CARD (TNT demo: 1,500 fpm at a lighter weight) |
| Max cruise, 10,000 ft | 185 KTAS | 195 KTAS | CARD, AOPA15 |
| Max range (LRC, 45 min VFR reserve) | 912 nm | 964 nm | CARD |
| Certified ceiling | 25,000 ft | | CARD, TCDS-A |
| Service ceiling at MTOW | not found | | - |

675 shp 208B (POH675 via C208DATA; pod, 1,900 rpm, 1,865 ft-lb unless stated):

| Item | Value |
|---|---|
| Short-field take-off, flaps 20, 8,750 lb (lift-off 70, 83 KIAS at 50 ft) | SL 15 °C 1,405 ft roll / 2,500 ft over 50 ft; 4,000 ft 7 °C 1,730 / 3,050 ft |
| Same, 7,300 lb (61 / 73 KIAS) | SL 880 / 1,540 ft; 4,000 ft 1,080 / 1,855 ft |
| Climb, flaps UP, 104 KIAS | 8,750 lb SL 925 fpm, 8,000 ft ISA 785 fpm; 7,300 lb SL 1,240 fpm |
| Cruise 8,750 lb | 2,000 ft 10 °C 1,865 ft-lb 433 pph 168 KTAS; 10,000 ft 0 °C 1,580 ft-lb 364 pph 170 KTAS; 18,000 ft -30 °C 1,361 ft-lb 311 pph 167 KTAS |
| Short-field landing, flaps FULL, 8,500 lb, 78 KIAS at 50 ft | SL 15 °C 915 ft roll / 1,740 ft; 4,000 ft 20 °C 1,075 / 1,970 ft |

Model 208 (SD208, other model): take-off SL 8,000 lb 1,160 / 2,055 ft; landing 7,800 lb 715 / 1,625 ft; climb 1,234 fpm.

## Glide

**Corrected December 2026.** The chart was read again, enlarged (POH Fig 3-1, p. 3-32; feathered, flaps up, no wind). From
20,000 ft: 42.1 to 43.5 nm with the cargo pod, **about 13.0:1**; about 45.5 nm without it, **about 13.7:1**. Reading error
±0.5 nm. The earlier 37.5 nm and 11.4:1 (docs/C208-DATA.md) was a misreading. AOPA15's 14:1 fits the aircraft without the pod.
Best glide KIAS with / without pod: 95 / 97 at 8,750 lb, 87 / 90 at 7,500, 79 / 82 at 6,250, 71 / 74 at 5,000.

## Not found

EX POH stall table by flap and bank, EX take-off and landing tables by altitude and temperature, EX climb and cruise
tables, EX crosswind limit, EX V-speeds as AFM values (only magazine and checklist copies), flap extension time.
