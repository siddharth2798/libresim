# Goa and Mangaluru: eAIP aerodrome data

Source for every row: AAI eAIP India, AIRAC 29-10-2026, page `IN-AD 2.1<ICAO>-en-GB.html` under
https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (sections named per row). Cells are copied as
published (table cells joined by ` | `); long remarks are cut at `[...]`. Elevations in FT, bearings TRUE.
AD 2.10 is summarised as counts only (the full lists are long). Comparisons with the sim: FINDINGS.md.

## VOGO

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOGO-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 152251N 0734937E M.Brg 073.66 DEG/1121M from physical extremity of RWY 08
- 3 | Aerodrome elevation and reference temperature | 188 FT / 33.2 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.50 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
08 | 78.71 DEG | 3426 x 45 M | 95/F/C/X/T Asphalt | THR: 152241.09N 0734906.51E RWY END: 152301.96N 0735054.24E
26 | 258.71 DEG | 3426 x 45 M | 95/F/C/X/T Asphalt | THR: 152301.96N 0735054.24E RWY END: 152240.13N 0734901.57E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 119.0FT TDZ: 131.0FT | 90 x 45 M | 150 x 150 | 3746 x 280 M
THR: 188.0FT TDZ: 187.0FT | 110 x 45 M | 170 x 150 | 3746 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
NIL | N/A | 1. PCN : TURN PAD i. 08 END 99/R/C/X/T ii. 26 END 99/R/C/X/T 2. Vertical Reference System: EGM-08
NIL | N/A | 1. PCN : TURN PAD i. 08 END 99/R/C/X/T ii. 26 END 99/R/C/X/T 2. Vertical Reference System: EGM-08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
08 | 3426 | 3576 | 3516 | 3276 | Runway 08 threshold displaced by 150m.
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
08 | CAT II 330 M LIH | Green 5 on either side | PAPI BOTH/3.00 DEG | 900 M
26 | CAT I 300 M LIH | Green 10 on either side | PAPI BOTH/3.10 DEG | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
3426 M 15 M LIH White | 3426 M 60 M White LIH | Red | NIL | 1. RWY centreline lights - White from the threshold to point 900m from runway end. Alternate red and white from 900m to 300m from the runway end. Red from 300 m to the runway end. 2. RWY edge lights - Red for 150m from beginning of RWY till displaced threshold. White till 600m from RWY end. Yellow in last 600m. 3. Wing Bar Colour: Green
3426 M 15 M LIH White | 3426 M 60 M White LIH | Red | NIL | 1. RWY centreline lights - White from the threshold to point 900 m from runway end. Alternate red and white from 900 m to 300 m from the runway end. Red from 300 m to the runway end. 2. RWY edge lights - White till 600 m from RWY end. Yellow in last 600 m. 3. Wing Bar Colour: Green
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Top of control tower - Green and white flashing lights. 32 FPM/16 RPM.
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Landing ‘T’ is available for both RWY 08 and RWY 26. Positioned at 340 M south of RWY edge in front of ATC.
- Anemometer | Located within the Met Park near ATC building.WDI (03) provided at the beginning & end of runway and in front of ATC building south side of runway. All WDIs are illuminated.
- 5 | Remarks | NIL

AD 2.10 (aerodrome obstacles): 265 listed; by type {'OTHER': 96, 'SIGN': 43, 'POLE': 38, 'TREE': 35, 'ANTENNA': 34, 'BUILDING': 12, 'STACK': 4, 'NAVAID': 2}; highest 1038 FT AMSL (other).

## VOGA

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOGA-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 154433N 0735201E North of TWY A, East of RET A4 abeam TWY W
- 3 | Aerodrome elevation and reference temperature | 564 FT / 34.6 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.50 DEG W (2010) /0.033 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
10 | 94.68 DEG | 3500 x 45 M | THR: 154444.51N 0735040.26E RWY END: 154435.19N 0735237.47E
28 | 274.68 DEG | 3500 x 45 M | THR: 154435.19N 0735237.47E RWY END: 154444.51N 0735040.26E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 503.8FT TDZ: 524.6FT | 0.52% | NIL | NIL | 3620 x 280 M
THR: 563.9FT TDZ: 563.9FT | -0.52% | NIL | NIL | 3620 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | AVBL | Vertical Reference System: EGM-08 PCR RWY 10: 1021/F/A/W/T
240M x 90M | NIL | AVBL | Vertical Reference System: EGM-08 PCR RWY 28: 1021/F/A/W/T
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
10 | 3500 | 3500 | 3500 | 3500 | NIL
28 | 3500 | 3500 | 3500 | 3500 | NIL
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
10 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (66.73FT) | NIL
28 | CAT I 900 M LIH | Green | PAPI RIGHT/3.00 DEG MEHT (66.73FT) | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
3500 M 30 M LIH | 3500 M 60 M White | Red | 1. RWY centreline lights White from the threshold to the point 900 m from the runway end, alternate red and white from 900m to 300 m from the runway end and red from 300 m to the runway end. 2. The colour of runway edge lights in last 600m is yellow
3500 M 30 M LIH | 3500 M 60 M White | Red | 1. RWY centreline lights White from the threshold to the point 900 m from the runway end, alternate red and white from 900 m to 300 m from the runway end and red from 300 m to the runway end. 2. The colour of runway edge lights in last 600m is yellow 3. Sequence flashing lights supplementing ALS available.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Top of the control tower - Green and white flashing lights. 24 FPM/12 RPM.
- IBN | Not Available
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Landing T provided between RWY and TWY A in between TWY A3 and TWY A4 and illuminated.
- Anemometer | Anemometer Located within the Met park at both ends of RWY and near ATC building. WDI provided at beginning and end of Runway on the north sides. All Wind Direction Indicator are illuminated.
- 5 | Remarks | NIL

AD 2.10 (aerodrome obstacles): 16 listed; by type {'TREE': 8, 'NAVAID': 3, 'ANTENNA': 3, 'OTHER': 1, 'BUILDING': 1}; highest 1518 FT AMSL (tree).

## VOML

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOML-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 125743N 0745323E MAG. BRG. 289.3DEG /697 M from physical extremity of RWY 24.
- 3 | Aerodrome elevation and reference temperature | 318 FT / 34.8 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.86 DEG W (2010) /0.033 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
06 | 58.39 DEG | 2330 x 45 M | 833/F/B/W/T Asphalt | THR: 125656.80N 0745239.42E RWY END: 125736.55N 0745345.27E
24 | 238.39 DEG | 2330 x 45 M | 833/F/B/W/T Asphalt | THR: 125736.55N 0745345.27E RWY END: 125656.80N 0745239.42E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 309.0FT TDZ: 309.0FT | 0.00% | NIL | NIL | 2450 x 150 M
THR: 310.0FT TDZ: 312.0FT | 0.00% | NIL | NIL | 2450 x 150 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | i. Runway Longitudinal Slope 0-583M: 0.407% 560M-1175M: 0.383% 1175M - 2330M; 0.024% ii. Vertical Datum: EGM 08
240M x 90M | NIL | i. Runway Longitudinal Slope 0-1165M: 0.005% 1165M-1747M: 0.432% 1747M - 2330M: 0.407% ii. Vertical Datum: EGM 08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
24 | 2330 | 2330 | 2330 | 2330 | NIL
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
06 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (50.44FT) | NIL
24 | SALS CAT I 420 914 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (49.96FT) | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2330 M 30 M LIH White | 2330 M 60 M White LIH | Red | i. RWY Edge Lights from threshold to the point 600M from RWY END - Variable White; Last 600M - Yellow. ii. RWY Centreline Light White, Last 300M Red, Between last 300 M to Last 900 M alternate Red and White iii. Wing Bars - Not Available.
2330 M 30 M LIH White | 2330 M 60 M White LIH | Red | i. RWY Edge Lights from threshold to the point 600M from RWY END - Variable White; Last 600M - Yellow. ii. RWY Centerline Light White, Last 300M Red, between last 300 M to Last 900 M alternate Red and White iii. RWY Turn pad edge lights and flashing Runway Threshold Identification Lights (RTIL) are provided iv. Wing Bars - Not Available.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | TOP OF CTL TWR WITH GREEN AND WHITE FLASHES. TOTAL 28 FLASHES PER MIN.
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | in front of ATC TWR Lighted
- Anemometer | Located at MET park near TDZ RWY 24
- 5 | Remarks | DG power Supply for other circuits with Switch over of 15 sec

AD 2.10 (aerodrome obstacles): 239 listed; by type {'TREE': 115, 'OTHER': 39, 'SIGN': 34, 'BUILDING': 14, 'POLE': 12, 'FENCE': 12, 'ANTENNA': 5, 'NAVAID': 3}; highest 991 FT AMSL (stack).

