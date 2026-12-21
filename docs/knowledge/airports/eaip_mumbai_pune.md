# Mumbai and Pune region: eAIP aerodrome data

Source for every row: AAI eAIP India, AIRAC 29-10-2026, page `IN-AD 2.1<ICAO>-en-GB.html` under
https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (sections named per row). Cells are copied as
published (table cells joined by ` | `); long remarks are cut at `[...]`. Elevations in FT, bearings TRUE.
AD 2.10 is summarised as counts only (the full lists are long). Comparisons with the sim: FINDINGS.md.

## VABB

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VABB-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 190530N 0725158E 328.97 DEG/368.7 M from intersection of RWYs.
- 3 | Aerodrome elevation and reference temperature | 40 FT / 34.6 DEG C
- 4 | Magnetic variation, date of information and annual change | 0.75 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
14 | 134.52 DEG | 2871 x 45 M | 862/F/A/W/T Asphalt | THR: 190545.63N 0725135.71E RWY END: 190449.70N 0725236.42E
32 | 314.52 DEG | 2871 x 45 M | 862/F/A/W/T Asphalt | THR: 190454.19N 0725231.56E RWY END: 190554.67N 0725125.89E
09 | 89.52 DEG | 862/F/A/W/T Asphalt | THR: 190518.44N 0725057.28E RWY END: 190519.89N 0725241.51E
27 | 269.52 DEG | 862/F/A/W/T Asphalt | THR: 190519.79N 0725233.88E RWY END: 190518.37N 0725052.48E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 39.7FT TDZ: 39.3FT | 0.18% | NIL | NIL | 2991 x 280 M
THR: 25.2FT TDZ: 24.5FT | 0.18% | NIL | NIL | 2991 x 280 M
THR: 16.4FT TDZ: 16.0FT | 0.15% | NIL | NIL | NIL
THR: 23.4FT TDZ: 22.6FT | 0.15% | NIL | NIL | NIL
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
90M x 90M | Not Defined | 1. PCR 2037/R/D/W/T (Rigid Pavement) 2. Portion of RWY 14 between TWY W7 up to TWY N-N1 Junction used as taxiway. Dual lighting system provided between TWY W6 & TWY N/N1 intersections. 3. Shoulder width of RWY 14/32 is 15m. 4. PCR of Shoulder: 1181/F/C/W/T 5. RWY PCR 862/F/A/W/T, ASPHALT
150M x 100M | Not Defined | 1.PCR 2037/R/D/W/T Concrete Beginning 2. Shoulder width of RWY 14/32 is 15 M. 3. PCR of Shoulder: 1181/F/C/W/T 4. RWY PCR 862/F/A/W/T, ASPHALT
240M x 120M | Not Defined | 1. Shoulder width of RWY 09/27 is 7.5m. 2. PCR of Shoulder: 699/F/B/W/T 3. Dimension of Strip : 3308 X 280M 4. RWY PCR 862/F/A/W/T, ASPHALT 5. PCR 699/F/B/W/T SHOULDER 6. Dimensions of RWY 3188x60 M
240M x 120M | Not Defined | 1. Shoulder width of RWY 09/27 is 7.5m. 2. PCR 2037/R/D/W/T (CONCRETE BEGINNING) 3. PCR of Shoulder: 699/F/B/W/T. 4. Dimension of Strip: 3568 X 280M 5. RWY PCR 862/F/A/W/T, ASPHALT 6. PCR 699/F/B/W/T SHOULDER 7. PCR 2037/R/D/W/T CONCRETE BEGINNING 8. Dimension of RWY 3448x60 M
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
14 | 2871 | 2871 | 2871 | 2471 | E9 - 2774 M (TORA, TODA, ASDA), W7 - 2409 M (TORA, TODA, ASDA), W6 - 2311 M (TORA, TODA, ASDA), W4 - 1794 M (TORA, TODA, ASDA)
32 | 2871 | 2871 | 2871 | 2673 | W1 - 2823 M (TORA, TODA, ASDA), F5 - 1869 M (TORA, TODA, ASDA), F4 - 1824 M (TORA, TODA, ASDA), RWY Intersection - 1559 M (TORA, TODA, ASDA)
09 | 3188 | 3188 | 3188 | 3048 | N11 - 3048 M (TORA, TODA, ASDA), N10 - 2849 M (TORA, TODA, ASDA), F1 - 2021 M (TORA, TODA, ASDA), N6 - 1882 M (TORA, TODA, ASDA), Q - 1320 M (TORA, TODA, ASDA)
27 | 3448 | 3448 | 3448 | 2965 | N1R - 3383 M (TORA,TODA,ASDA) N3 - 3188 M (TORA,TODA,ASDA), N4 - 2814 M (TORA,TODA,ASDA), E1- 2394 M (TORA,TODA,ASDA), E - 2349 M (TORA,TODA,ASDA), Q - 1878 M (TORA,TODA,ASDA),
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
14 | CAT I 740 M LIH | Green WBAR lights on each side of RWY. | PAPI LEFT/3.00 DEG MEHT (64.17FT)
32 | SALS 420 M LIH | Green WBAR lights on each side of RWY. | PAPI LEFT/3.26 DEG MEHT (66.71FT)
09 | CAT I 540 M LIH | Green N/A | PAPI RIGHT/3.00 DEG MEHT (73.93FT)
27 | CAT II 900 M LIH | Green WBAR lights on each side of RWY. | PAPI LEFT/3.00 DEG MEHT (73.93FT) | 900 M
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2871 M 15 M LIH | 2871 M 60 M LIH | Red | 1. RWY CL Lights Variable White, Last 300M Red, BTN last 300M to last 900M alternate Red 2. RWY Edge Lights Variable White, 400M pre THR Red, Last 600m Yellow in approach direction. 3. PAPI RWY 14 at a distance of 410 m from THR of RWY 14. 4. Barrette with cross bar at 300M, 1st 450M inset. Rest elevated.
2871 M 15 M LIH | 2871 M 60 M LIH | Red | 1. RWY CL Lights Variable white, Last 300M Red, BTN last 300M to last 900M alternate Red 2. RWY Edge Lights Variable white, 198M pre THR Red, Last 600m Yellow in approach direction. 3. PAPI RWY 32 at a distance of 387 m from THR of RWY 32. 4. 1st 240M inset.
3188 M 30 M LIH | 3188 M 60 M LIH | Red | 1. RWY CL Lights Variable white, Last 300M Red, BTN last 300M to last 900M alternate Red 2. RWY Edge Lights Variable white, 140M pre THR Red, Last 600m Yellow in approach direction. 3. PAPI RWY 09 location 475 m from THR of RWY 09 on right. 4. Barrett/ Truncated Cross Bar at 300 M, 1st 150M. Inset. Rest elevated LIH, INTST LVL.
3448 M 30 M | 3448 M 60 M LIH | Red | 1. RWY CL Lights Variable white, Last 300M Red, BTN last 300M to last 900M alternate Red 2. RWY Edge Lights Variable white, 483M Pre THR Red, Last 600M Yellow in approach direction. 3. PAPI RWY 27 at a distance of 408 m from THR of RWY 27. 4. Barrett with cross bar at 150M and 300M. 1st 480M inset. Rest Elevated LIH. 5. LIH sequenced FLG LGT supplementing ALS
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Above New ATC Tower Building, Flashes alternating with white flashes - Frequency 20 per minute, H24
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Not available
- Anemometer | Anemometers is part of Integrated Airport instrument system only.

AD 2.10 (aerodrome obstacles): 1101 listed; by type {'BUILDING': 596, 'TREE': 384, 'OTHER': 74, 'POLE': 17, 'FENCE': 13, 'ANTENNA': 8, 'NATURAL HIGHPOINT': 4, 'BRIDGE': 3}; highest 269 FT AMSL (tree).

## VAJJ

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VAJJ-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 190551N 0725002E MAG. BRG. 185.18DEG /88 M from intersection of RWY 08/26 and 16/34
- 3 | Aerodrome elevation and reference temperature | 17 FT / 33.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 0.75 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
08 | 79.83 DEG | 1132 x 30 M | 17/F/D/Y/T Asphalt | THR: 190550.87N 0724944.02E RWY END: 190556.79N 0725018.77E
26 | 259.83 DEG | 1132 x 30 M | 17/F/D/Y/T Asphalt | THR: 190553.99N 0725002.38E RWY END: 190550.29N 0724940.65E
16 | 157.29 DEG | 725 x 20 M | 8/F/D/Y/T Asphalt | THR: 190600.11N 0724959.75E RWY END: 190538.36N 0725009.33E
34 | 337.29 DEG | 725 x 20 M | 8/F/D/Y/T Asphalt | THR: 190538.36N 0725009.33E RWY END: 190600.11N 0724959.75E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 15.0FT TDZ: 15.0FT | NIL | NIL | 1252 x 80 M
THR: 11.0FT TDZ: 12.0FT | NIL | NIL | 1252 x 80 M
THR: 10.0FT TDZ: 10.0FT | NIL | NIL | 785 x 60 M
THR: 10.0FT TDZ: 11.0FT | NIL | NIL | 785 x 60 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
NOT AVBL | i. Turn Pad and Blast Pad Beginning of RWY not AVBL ii. Elevations in EGM08
NOT AVBL | i. Turn Pad and Blast Pad Beginning of RWY not AVBL ii. Elevations in EGM08
NOT AVBL | i. Turn Pad and Blast Pad Beginning of RWY not AVBL ii. Elevations in EGM08
NOT AVBL | i. Turn Pad and Blast Pad Beginning of RWY not AVBL ii. Elevations in EGM08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
08 | 1132 | 1132 | 1132 | 1032 | THR Displaced by 100M
26 | 1132 | 1132 | 1132 | 645 | THR Displaced by 487M
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
08 | NIL
26 | NIL
16 | NIL
34 | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
NIL
NIL
NIL
NIL
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Not Available
- IBN | Not Available
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Not Available
- Anemometer | Not Available
- 5 | Remarks | Signal Area: AVBL (Not Lighted)

AD 2.10 (aerodrome obstacles): 269 listed; by type {'BUILDING': 160, 'TREE': 52, 'POLE': 31, 'OTHER': 13, 'FENCE': 10, 'STACK': 1, 'GATE': 1, 'ANTENNA': 1}; highest 207 FT AMSL (building).

## VANM

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VANM-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 185940N 0730413E 322 DEG /1165 M from THR RWY 26.
- 3 | Aerodrome elevation and reference temperature | 33 FT / 37.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 0.75 DEG W (2010) /0.033 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
08 | 82.37 DEG | 3700 x 45 M | 706/F/A/W/T | THR: 185856.66N 0730252.56E RWY END: 185912.63N 0730457.92E
26 | 262.37 DEG | 3700 x 45 M | 706/F/A/W/T | THR: 185910.04N 0730437.60E RWY END: 185856.66N 0730252.56E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 31.5FT TDZ: 33.1FT | -0.01% | 3820 x 280 M
THR: 29.9FT TDZ: 29.9FT | 0.01% | 3820 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 150M | NIL | AVBL | PCR 706/F/A/W/T
240M x 150M | NIL | AVBL | PCR 706/F/A/W/T
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
26 | 3700 | 3700 | 3700 | 3100 | THR displaced by 600M
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
08 | CAT II 900 M LIH | Green WBAR lights provided | PAPI LEFT/3.00 DEG MEHT (60.76FT) | 900 M
26 | CAT II 900 M LIH | Green WBAR lights provided | PAPI LEFT/3.00 DEG MEHT (60.76M) | 900 M
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
3700 M 30 M LIH White | 3700 M 60 M White LIH | Red | 1. Runway centreline lights White from threshold to the point 900m before the runway end; alternate red and white from 900m to 300m from the runway end, and red from 300m to the runway end. 2. Runway edge lights White from physical beginning up to 600m before runway end; Yellow between 600 m and runway end
3700 M 30 M LIH White | 3700 M 60 M White LIH | Red | 1. Runway centreline lights White from threshold to the point 900m before the runway end; alternate red and white from 900m to 300m from the runway end, and red from 300m to the runway end. 2. Runway edge lights Red from physical beginning up to threshold, White from threshold up to 600m before runway end; Yellow between 600 m and runway end.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Available Installed on top of ATC Tower. Green and White flashes H24
- IBN | Not AVBL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Available. North of RWY 08/26, btw TWY S6 & S8
- Anemometer | Anemometer Two Anemometers North of RWY 08/26, btw TWY S10 & S11 North of RWY 08/26, btw TWY S4 & S6
- 5 | Remarks | Nil

AD 2.10 (aerodrome obstacles): 328 listed; by type {'BUILDING': 176, 'OTHER': 130, 'NAVAID': 6, 'ANTENNA': 5, 'TREE': 4, 'POLE': 4, 'CRANE': 3}; highest 1546 FT AMSL (other).

## VAPO

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VAPO-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 183457N 183500N 0735513E 0735510E 300 FT North of runway intersection
- 3 | Aerodrome elevation and reference temperature | 1943 FT / 38.2 DEG C
- 4 | Magnetic variation, date of information and annual change | 0.59 DEG W (2015) /0.3333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
10 | 94.00 DEG | 2540 x 46 M | 63/R/C/X/T Concrete 67/ F/ B/ X/ T Asphalt | THR: 183459. 11N 09N 0735423. 05E 15E RWY END: 183453. 73N 72N 0735549. 59E 60E
28 | 274.00 DEG | 2540 x 46 M | 63/R/C/X/T Concrete 67/ F/ B/ X/ T Asphalt | THR: 183453. 73N 72N 0735549. 59E 60E RWY END: 183459. 11N 09N 0735423. 05E 15E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 1913.0FT TDZ: 1918.0FT | 1.00% | 267 x 46 M | 267 x 46 | 2660 x 280 M
THR: 1925.0FT TDZ: 1930.0FT | 1.00% | 250 x 46 M | 250 x 46 | 2660 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
Arresting System not available for civil flights | Obstacle free Zone available | 1. Arresting Barrier is kept on lowered position during ARR and DEP of all transport aircraft. 2. RESA is not available due to arrester barrier installed at both ends of RWY 3. First 222M and last 400M of RWY 10 surface is concrete and remaining is asphalt. 4. True Bearing is provided to nearest degree. 5. Elevation
Arresting System not available for civil flights | Obstacle free Zone available | 1. Arresting Barrier is kept on lowered position during ARR and DEP of all transport aircraft. 2. RESA not available due arrester barrier installed at both ends of RWY 3. First 400M and last 222M of RWY 28 surface is concrete and remaining is asphalt. 4. True Bearing is provided up to nearest degree 5. Elevation of T
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
10 | 2540 | 2807 | 2807 | 2540 | 1. All Heavy aircraft to line up 60M from RWY threshold to minimize damage to Arrester Net. 2. In case a civil flight is forced to use Stopway during overrun, to exercise caution for Arrester Net (lying on ground in lowered position) as an obstruction.
28 | 2540 | 2790 | 2790 | 2540 | 1. All Heavy aircraft to line up 60M from RWY threshold to minimize damage to Arrester Net. 2. In case a civil flight is forced to use Stopway during overrun, to exercise caution for Arrester Net (lying on ground in lowered position) as an obstruction.
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
10 | SALS 420 M LIH | Green | PAPI RIGHT/3.00 DEG
28 | CAT II 750 M LIH | Green Available | PAPI RIGHT/3.00 DEG | 900 M
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2540 M 15 MVariable White | 2540 M 60 M White LIH | RED RED | Red 46 M | Runway centerline lights between last 300M to 900M are alternate RED and WHITE. Last 300M are RED.
2540 M 15 MVariable White | 2540 M 60 M White LIH | RED RED | Red 46 M | Runway centerline lights between last 300M to 900M are alternate RED and WHITE. Last 300M are RED.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | On top of aerodrome control tower; FPM: 24, During Night and Low visibility conditions.
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Landing ‘T’ is placed in front of ATC near the ARP. A landing ‘T’ for night ops is placed in front of ATC building.
- Anemometer | Near both RWY THR
- 5 | Remarks | Nil

AD 2.10 (aerodrome obstacles): 14 listed; by type {'ANTENNA': 6, 'OTHER': 4, 'BUILDING': 2, 'NATURAL HIGHPOINT': 2}; highest 2513 FT AMSL (natural highpoint).

## VAKP

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VAKP-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 163959N 0741726E Mag Brg 264.64 DEG from physical extremity of RWY 25
- 3 | Aerodrome elevation and reference temperature | 2001 FT / 37.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.25 DEG W (2010) /0.033 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
07 | 69.63 DEG | 1780 x 45 M | 61/F/C/W/T Asphalt | THR: 163944.98N 0741657.21E RWY END: 164005.16N 0741753.55E
25 | 249.63 DEG | 1780 x 45 M | 61/F/C/W/T Asphalt | THR: 164005.16N 0741753.55E RWY END: 163944.98N 0741657.21E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 2001.0FT TDZ: 2001.0FT | -0.25% | NIL | NIL | 1900 x 280 M
THR: 1986.0FT TDZ: 1991.0FT | 0.25% | NIL | NIL | 1900 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | NIL | All Elevation in EGM 08
240M x 90M | NIL | NIL | All Elevation in EGM 08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
07 | 1780 | 1780 | 1780 | 1780 | NIL
25 | 1780 | 1780 | 1780 | 1780 | NIL
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
07 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (12.42M)
25 | SALS 300 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (12.41M)
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
1780 M 60 M White LIH | Red | NIL
1780 M 60 M White LIH | Red | NIL
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Flashing Green and White. 30 Flashes per Minute (15RPM).
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Landing T Provided at distance of X-410 m , Y-193 m from threshold of RWY 07 and Lighted.
- Anemometer | NIL
- 5 | Remarks | Apron and isolation bay flood light available

AD 2.10 (aerodrome obstacles): 101 listed; by type {'OTHER': 43, 'BUILDING': 29, 'POLE': 15, 'TREE': 5, 'NATURAL HIGHPOINT': 3, 'SIGN': 2, 'ANTENNA': 2, 'FENCE': 1}; highest 2797 FT AMSL (natural highpoint).

