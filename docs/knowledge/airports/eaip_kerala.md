# Kerala: eAIP aerodrome data

Source for every row: AAI eAIP India, AIRAC 29-10-2026, page `IN-AD 2.1<ICAO>-en-GB.html` under
https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (sections named per row). Cells are copied as
published (table cells joined by ` | `); long remarks are cut at `[...]`. Elevations in FT, bearings TRUE.
AD 2.10 is summarised as counts only (the full lists are long). Comparisons with the sim: FINDINGS.md.

## VOCI

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOCI-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 100913N 0762426E 48M North of Taxiway C and 590M East of TWY H
- 3 | Aerodrome elevation and reference temperature | 30 FT / 29.6 DEG C
- 4 | Magnetic variation, date of information and annual change | 2.12 DEG W (2010) /0.0583 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
09 | 87.64 DEG | 3400 x 45 M | 850/F/A/W/T Asphalt | THR: 100901.97N 0762306.00E RWY END: 100906.06N 0762457.67E
27 | 267.64 DEG | 3400 x 45 M | 850/F/A/W/T Asphalt | THR: 100906.06N 0762457.67E RWY END: 100901.97N 0762306.00E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 28.0FT TDZ: 28.0FT | 0.08% | NIL | NIL | 3520 x 300 M
THR: 30.0FT TDZ: 30.0FT | 0.07% | NIL | NIL | 3520 x 300 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | AVBL | 1. The Strength (PCR) of first 100m from beginning of RWY 09 is 950/R/A/W/T
240M x 90M | NIL | AVBL | 1. The Strength (PCR) of first 100m from beginning of RWY 09 is 950/R/A/W/T
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
09 | CAT I 900 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (66.04FT) | NIL
27 | CAT I 900 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (66.66FT) | 900 M
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
3400 M 30 M LIH White | 3400 M 60 M White LIH | Red | NIL | 1. RWY Centreline Lights from physical beginning RWY 09 up to 900M before RWY End - variable White; between 900M and 300M before RWY 09 End - alternate variable White and Red; between last 300M toRWY 09 End - Red 2. RWY Edge Lights from physical beginning RWY 09 up to 600M before RWY 09 End) - Variable White; between last 600M to RWY 09 E
3400 M 30 M LIH White | 3400 M 60 M White LIH | Red | NIL | 1. RWY Centreline Lights from physical beginning RWY 27 up to 900M before RWY End - variable White; between 900M to 300M before RWY 27 End - alternate variable White and Red; between last 300M and RWY 27 End - Red 2. RWY Edge Lights from physical beginning RWY 27 up to 600M before RWY 27 End) - Variable White; between last 600M to RWY 27
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | At Tower building H-24 RPM 15 per minute
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Located at 1950M from RWY09 THR and 100M North of RWY Centreline, lighted.
- Anemometer | 300M from THR RWY 09 & 27; 120M South of RWY Central Line
- 5 | Remarks | Runway Guard Lights Available at C1, C2, C3, C4, C5 WDI: Illuminated WDI at RWY 09 &27. Non- illuminated WDI at Fire Station Approach Road.

AD 2.10 (aerodrome obstacles): 1 listed; by type {'BUILDING': 1}; highest 235 FT AMSL (building).

## VOCL

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOCL-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 110816N 0755702E MAG BRG 096.46 DEG/859M from physical extremity of RWY 10
- 3 | Aerodrome elevation and reference temperature | 343 FT / 31.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 2.11 DEG W (2010) /0.033 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
10 | 100.90 DEG | 2860 x 45 M | 72/F/A/W/T Asphalt | THR: 110818.40N 0755633.84E RWY END: 110800.80N 0755806.41E
28 | 280.90 DEG | 2860 x 45 M | 72/F/A/W/T Asphalt | THR: 110800.80N 0755806.41E RWY END: 110818.40N 0755633.84E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 315.0FT TDZ: 339.0FT | 0.30% | NIL | NIL | 2980 x 150 M
THR: 326.0FT TDZ: 328.0FT | -0.30% | NIL | NIL | 2980 x 150 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | NIL | Vertical Datum: EGM 08 Initial 150M of RESA for RWY10/28 is paved surface.
240M x 90M | NIL | NIL | Vertical Datum: EGM 08 Initial 150M of RESA for RWY10/28 is paved surface.
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
10 | 2700 | 2700 | 2700 | 2700 | Portion of RWY length beyond 2700 M available for Taxing and 180DEG at existing turn pad.
28 | 2700 | 2700 | 2700 | 2700 | Portion of RWY length beyond 2700 M available for Taxing and 180DEG at existing turn pad.
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
10 | SALS 150 M Abridged LIH | Green | PAPI LEFT/3.00 DEG MEHT (65.06FT) | 900 M
28 | SALS 150 M Abridge LIH | Green | PAPI LEFT/3.20 DEG MEHT (70.47FT) | 900 M
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2700 M 30 M LIH | 2700 M 60 M White LIH | Red | NIL | 1. RWY CL LGT WITH VRB WHITE, LAST 300M RED, BTN LAST 300M TO LAST 900M ALTN RED
2700 M 30 M LIH | 2700 M 60 M White LIH | Red | NIL | 1. RWY CL LGT WITH VRB WHITE, LAST 300M RED, BTN LAST 300M TO LAST 900M ALTN RED
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | At Tower Building, FLG W&G26 flashes/min, AS ATS
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | LDI: (Outlined by white lights):225M NW of ARP Abeam (left side) RWY THR 10 & 28, & 2130M from RWY 28 THR.
- Anemometer | 2320M from THR RWY 28 on northern side of RWY
- 5 | Remarks | RWY 28 Lead-in-lighting system: 4 Light units, each consisting of a group of 3 sequential flashing white lights in a linear configuration installed on the FINAL APP. TRACK, of RWY 28, at a distance of 6193M, 4721M, 3121M, and 1826Mrespectively from THR RWY 28. Light unit situated at 31 [...]

AD 2.10 (aerodrome obstacles): 102 listed; by type {'OTHER': 70, 'TREE': 20, 'ANTENNA': 6, 'FENCE': 2, 'SIGN': 2, 'TANK': 1, 'BUILDING': 1}; highest 1576 FT AMSL (other).

## VOKN

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOKN-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 115457N 0753245E 257.78 DEG /1611 M from beginning of RWY 07. ARP Elevation: 332.20 FT
- 3 | Aerodrome elevation and reference temperature | 344 FT / 35.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 2.00 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCR) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
07 | 69.05 DEG | 3050 x 45 M | Asphalt | THR: 115445.63N 0753152.53E RWY END: 115520.94N 0753326.77E
25 | 249.05 DEG | 3050 x 45 M | Asphalt | THR: 115520.94N 0753326.77E RWY END: 115445.63N 0753152.53E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 344.1FT TDZ: 343.6FT | NIL | 3170 x 280 M
THR: 316.9FT TDZ: 334.4FT | NIL | 3170 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | AVBL | 1. PCR & SFC RWY 07: 0-193M: 1175/R/A/W/T, Concrete 193M-2857M: 1021/F/A/W/T, Asphalt 2857M-3050M: 1175/R/A/W/T, Concrete 2. Geoid Model: EGM-08
240M x 90M | AVBL | 1. PCR & SFC RWY 07: 0-193M: 1175/R/A/W/T, Concrete 193M-2857M: 1021/F/A/W/T, Asphalt 2857M-3050M: 1175/R/A/W/T, Concrete 2. Geoid Model: EGM-08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
07 | SALS 300 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (20.34M)
25 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (20.34M)
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
3050 M 30 M LIH | 3050 M 60 M LIH | Red | Turn Pad Edge Lights- Blue available.
3050 M 30 M LIH | 3050 M 60 M LIH | Red | Turn Pad Edge Lights- Blue available.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | - Top of the Control Tower - Green and White Flashing Lights, 20 - 30 flashes per minute During Watch Hours
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Illuminated landing ‘T’ provided between RWY and TWY B, at west of TWY A4
- Anemometer | Located at MET park of RWY 07 and RWY 25
- 5 | Remarks | NIL

AD 2.10 (aerodrome obstacles): 26 listed; by type {'OTHER': 14, 'ANTENNA': 3, 'TOWER': 3, 'TREE': 3, 'NATURAL HIGHPOINT': 2, 'BUILDING': 1}; highest 1707 FT AMSL (antenna).

