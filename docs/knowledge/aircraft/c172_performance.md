# Cessna 172S — speeds, stalls, take-off, climb, cruise, landing

Source for everything here: **[IM]** 172S NAV III Information Manual 172SIMAUS-03 (POH 172SPHAUS-04 text), Sections 1–5.
Figure numbers are the manual's. Conditions are the book's: 2,550 lb, standard atmosphere unless stated, zero wind,
paved level dry runway.

## Specification summary ([IM] Sec 1)

Max speed at sea level 126 KTAS. Cruise 75 % at 8,000 ft 124 KTAS (speed fairings included, they add about 2 kt).
Range 518 nm / 4.26 h at 75 % 8,000 ft; 638 nm / 6.72 h at 45 % 10,000 ft.
Rate of climb at SL 730 fpm. Service ceiling 14,000 ft. Take-off ground roll 960 ft, over 50 ft 1,630 ft. Landing ground roll
575 ft, over 50 ft 1,335 ft. Stall 53 KCAS flaps up power off, 48 KCAS flaps down.

## Airspeed limits ([IM] Sec 2 Airspeed Limitations and Airspeed Indicator Markings)

| Speed | KIAS | KCAS |
|---|---|---|
| VNE | 163 | 160 |
| VNO | 129 | 126 |
| VA at 2,550 / 2,200 / 1,900 lb | 105 / 98 / 90 | |
| VFE flaps 10° | 110 | |
| VFE flaps 10°–FULL | 85 | |

ASI markings: white arc 40–85, green 48–129, yellow 129–163, red line 163 (NAV III also has a red low-speed band 20–40).

## Operating speeds ([IM] Sec 4 Speeds for Normal Operation, Sec 3)

Normal take-off: lift nose wheel at 55 KIAS; normal climb 75–85 KIAS. Short-field: lift-off 51 KIAS, 56 KIAS at 50 ft
(flaps 10°). Vy 74 KIAS at SL, 72 at 10,000 ft. Vx 62 KIAS at SL, 67 at 10,000 ft. Approach flaps up 65–75, flaps FULL
60–70, short field 61 KIAS. Balked landing 60 KIAS, flaps 20°. Engine failure after take-off 70 KIAS flaps up, 65 flaps
10°–FULL. Best glide 68 KIAS. Precautionary landing 65. Max demonstrated crosswind 15 kt (not a limitation).
Load factors: normal +3.8 / −1.52 g flaps up, +3.0 g flaps down; utility +4.4 / −1.76 g. Flaps for take-off 0–10°.

## Airspeed calibration, normal static ([IM] Fig 5-1 sheet 1; KIAS → KCAS)

| Flaps | 40 | 50 | 60 | 70 | 80 | 85 | 90 | 100 | 110 | 120 | 130 | 140 | 150 | 160 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| UP | – | 56 | 62 | 70 | 78 | – | 87 | 97 | 107 | 117 | 127 | 137 | 147 | 157 |
| 10° | 51 | 57 | 63 | 71 | 80 | – | 89 | 99 | 109 | – | – | – | – | – |
| FULL | 50 | 56 | 63 | 72 | 81 | 86 | – | – | – | – | – | – | – | – |

So KIAS − KCAS (flaps up) = −6 at 56 KCAS, −2 at 62, 0 at 70, +2 at 78, +3 from 87 to 157 KCAS.

Alternate static source ([IM] Fig 5-1 sheet 2, windows closed, heater and vents on max): flaps up 50→56, 60→62, 70→68,
80→76, 90→85, 100→95, 110→105, 120→115, 130→125, 140→134, 150→144, 160→154; flaps 10° 40→51 … 110→105; FULL 40→49 …
85→83. Max airspeed variation from the normal source 11 kt, altimeter < 50 ft ([IM] Sec 3 Static Source Blocked).

## Stall speeds, 2,550 lb, power idle ([IM] Fig 5-3; KIAS / KCAS)

| Flaps, CG | 0° bank | 30° | 45° | 60° |
|---|---|---|---|---|
| UP, aft CG | 48 / 53 | 52 / 57 | 57 / 63 | 68 / 75 |
| 10°, aft CG | 42 / 50 | 45 / 54 | 50 / 59 | 59 / 71 |
| FULL, aft CG | 40 / 48 | 43 / 52 | 48 / 57 | 57 / 68 |
| UP, fwd CG | 48 / 53 | 52 / 57 | 57 / 63 | 68 / 75 |
| 10°, fwd CG | 43 / 51 | 46 / 55 | 51 / 61 | 61 / 72 |
| FULL, fwd CG | 40 / 48 | 43 / 52 | 48 / 57 | 57 / 68 |

Notes: altitude loss in a conventional recovery up to 230 ft. Stall warning horn sounds 5–10 kt above the stall in all
configurations ([IM] Sec 7 Stall Warning). Bank factor check (derived): 53 × √(1/cos 30°) = 57.0, × √(1/cos 45°) = 63.0,
× √(1/cos 60°) = 75.0 — the table is the 1/√cos φ law exactly.

## Short-field take-off ([IM] Fig 5-5): flaps 10°, full throttle before brake release, paved level dry, zero wind

Ground roll / total over 50 ft (ft) at 0 / 10 / 20 / 30 / 40 °C.

| 2,550 lb (lift-off 51, 56 KIAS at 50 ft) | 0 °C | 10 °C | 20 °C | 30 °C | 40 °C |
|---|---|---|---|---|---|
| SL | 860 / 1465 | 925 / 1575 | 995 / 1690 | 1070 / 1810 | 1150 / 1945 |
| 2,000 ft | 1025 / 1755 | 1110 / 1890 | 1195 / 2035 | 1285 / 2190 | 1380 / 2355 |
| 4,000 ft | 1235 / 2120 | 1335 / 2295 | 1440 / 2480 | 1550 / 2685 | 1660 / 2880 |
| 8,000 ft | 1820 / 3265 | 1970 / 3575 | 2120 / 3880 | 2280 / 4225 | 2450 / 4615 |

The figure also has 1,000, 3,000, 5,000, 6,000 and 7,000 ft rows (not copied here).
2,400 lb (lift-off 48, 54 at 50 ft): SL 745/1275, 800/1370, 860/1470, 925/1570, 995/1685; 8,000 ft 20 °C 1815/3240.
2,200 lb (lift-off 44, 50): SL 610/1055, 655/1130, 705/1205, 760/1290, 815/1380.
Notes ([IM] Fig 5-5): decrease distances 10 % for each 9 kt headwind; for tailwind up to 10 kt add 10 % for each 2 kt;
dry grass add 15 % of the ground roll; above 3,000 ft lean for maximum RPM in a static run-up. SL 15 °C interpolates to
960 / 1,632 ft (the Section 1 figures 960 / 1,630).

## Maximum rate of climb ([IM] Fig 5-6): 2,550 lb, flaps up, full throttle, lean above 3,000 ft for max RPM (fpm)

| Press. alt (KIAS) | −20 °C | 0 °C | 20 °C | 40 °C |
|---|---|---|---|---|
| SL (74) | 855 | 785 | 710 | 645 |
| 2,000 (73) | 760 | 695 | 625 | 560 |
| 4,000 (73) | 685 | 620 | 555 | 495 |
| 6,000 (73) | 575 | 515 | 450 | 390 |
| 8,000 (72) | 465 | 405 | 345 | 285 |
| 10,000 (72) | 360 | 300 | 240 | 180 |
| 12,000 (72) | 255 | 195 | 135 | – |

ISA values from Fig 5-7: 730 fpm at SL, 655 at 2,000, 600 at 4,000, 505 at 6,000, 410 at 8,000, 315 at 10,000, 220 at
12,000. Time, fuel, distance from SL (ISA): to 8,000 ft 14 min, 3.0 gal, 19 nm; to 12,000 ft 28 min, 5.0 gal, 38 nm. Add
1.4 gal for start, taxi, take-off; +10 % time, fuel, distance per 10 °C above standard.

## Cruise ([IM] Fig 5-8): 2,550 lb, recommended lean (50 °F ROP), standard temperature (% MCP / KTAS / GPH)

| Alt | RPM | Std temp |
|---|---|---|
| 2,000 ft | 2550 / 2500 / 2400 / 2300 / 2200 / 2100 | 77/118/10.5, 73/115/9.9, 64/110/9.0, 57/104/8.1, 50/97/7.3, 44/90/6.6 |
| 4,000 ft | 2600 / 2400 | 77/120/10.4, 61/109/8.5 |
| 6,000 ft | 2650 / 2400 | 77/122/10.4, 57/108/8.2 |
| 8,000 ft | 2700 / 2650 / 2600 / 2500 / 2400 / 2300 / 2200 | 77/124/10.4, 72/122/9.9, 68/119/9.4, 61/112/8.6, 54/106/7.8, 48/99/7.1, 43/92/6.5 |
| 10,000 ft | 2700 / 2400 | 72/123/9.8, 51/104/7.5 |
| 12,000 ft | 2650 / 2300 | 64/119/8.9, 44/95/6.6 |

Sample (Sec 5 text): 8,000 ft ISA+20 °C, 2,600 RPM → 64 %, 117 KTAS, 8.9 GPH. Fig 4-3 (cruise performance table,
Sec 4): 75 % SL 114 KTAS, 4,000 ft 119, 8,000 ft 124; 65 % 108/112/117; 55 % 101/104/107.

## Short-field landing ([IM] Fig 5-11): 2,550 lb, flaps FULL, power off, max braking, 61 KIAS at 50 ft (ground roll / total ft)

| Alt | 0 °C | 10 °C | 20 °C | 30 °C | 40 °C |
|---|---|---|---|---|---|
| SL | 545 / 1290 | 565 / 1320 | 585 / 1350 | 605 / 1380 | 625 / 1415 |
| 2,000 ft | 585 / 1355 | 610 / 1385 | 630 / 1420 | 650 / 1455 | 670 / 1490 |
| 7,000 ft | 705 / 1545 | 730 / 1585 | 760 / 1625 | 785 / 1665 | 810 / 1705 |
| 8,000 ft | 735 / 1585 | 760 / 1630 | 790 / 1670 | 815 / 1715 | 840 / 1755 |

Notes: wind corrections as for take-off; dry grass +45 % of ground roll; a landing with flaps up needs +9 KIAS approach and
+35 % distance. Technique ([IM] Sec 4 Short Field Landing): 61 KIAS full flaps, power to idle after the obstacle, mains first,
lower the nose, retract the flaps, yoke full aft, maximum braking without skidding.

## Glide ([IM] Fig 3-1)

68 KIAS, propeller windmilling, flaps up, zero wind: the chart line reaches 12,000 ft at about 18 nm → about 1.5 nm per
1,000 ft, glide ratio ≈ 9.1 (read off the chart; not printed as a number).

## Sim results (measured with `game/tests/debug_kb_c172.gd`; compared in FINDINGS.md)

Stall KCAS within 1 kt clean/flaps 10/flaps 30; take-off ground roll +10–12 %; climb at Vy within 4 %; best climb speed
and best angle speed ~20 kt above book; level full-throttle SL 134 KTAS at 2,818 RPM; cruise KTAS within 2 kt, fuel flow
+4 to +18 %; glide ratio 8.1; landing ground roll 588 ft (book 575).
