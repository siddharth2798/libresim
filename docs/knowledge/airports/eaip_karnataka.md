# Karnataka (Belagavi, Shivamogga, Hubballi-region): eAIP aerodrome data

Source for every row: AAI eAIP India, AIRAC 29-10-2026, page `IN-AD 2.1<ICAO>-en-GB.html` under
https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (sections named per row). Cells are copied as
published (table cells joined by ` | `); long remarks are cut at `[...]`. Elevations in FT, bearings TRUE.
AD 2.10 is summarised as counts only (the full lists are long). Comparisons with the sim: FINDINGS.md.

## VOBM

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOBM-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 155130N 0743704E 255.68 DEG/ 992 M from physical extremity of RWY 26
- 3 | Aerodrome elevation and reference temperature | 2489 FT / 36.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.41 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
08 | 79.27 DEG | 2300 x 45 M | 52/F/B/W/T Asphalt | THR: 155124.83N 0743619.90E RWY END: 155138.77N 0743735.85E
26 | 259.27 DEG | 2300 x 45 M | 52/F/B/W/T Asphalt | THR: 155138.77N 0743735.85E RWY END: 155124.83N 0743619.90E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 2467.0FT TDZ: 2483.0FT | -0.20% | 2420 x 300 M
THR: 2452.0FT TDZ: 2487.0FT | 0.20% | 2420 x 300 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
90M x 90M | Gravity Model: EGM-08
90M x 90M | Gravity Model: EGM-08
```

AD 2.13 (declared distances):

```
RWY Designation | TORA (M) | TODA (M) | ASDA (M) | LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared) Remarks
08 | 2300 | 2300 | 2300 | 2300 | Slope 1:50
26 | 2300 | 2300 | 2300 | 2300 | Slope 1:50
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
08 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG | NIL
26 | 180 M ABRIDGED APPROACH LIGHTING SYSTEM LIH | Green | PAPI LEFT/3.00 DEG | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2300 M 60 M White LIH | Red | NIL
2300 M 60 M White LIH | Red | CAT1 Abridged 180 M
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | On Tower Building, FLG W&G EV 2SEC As ATS HR
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | AVBL and lighted in signal area
- Anemometer | NIL
- 5 | Remarks | NIL

AD 2.10 (aerodrome obstacles): 42 listed; by type {'TREE': 15, 'POLE': 13, 'OTHER': 7, 'NAVAID': 3, 'FENCE': 2, 'ANTENNA': 1, 'BUILDING': 1}; highest 2998 FT AMSL (other).

## VOSR

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOSR-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 160012N 0733158E
- 3 | Aerodrome elevation and reference temperature | 226 FT / 37.0 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.50 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement ( PCN PCR ) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
09 | 85.40 DEG | 2500 x 45 M | 60 876 /F/A/W/T Asphalt | THR: 160005.92N 0733104.61E RWY END: 160012.43N 0733228.43E
27 | 265.40 DEG | 2500 x 45 M | 60 876 /F/A/W/T Asphalt | THR: 160012.43N 0733228.43E RWY END: 160005.92N 0733104.61E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 180.9FT TDZ: 184.5FT | NIL | NILNIL | 2620 x 280 M
THR: 226.0FT TDZ: 222.9FT | NIL | NILNIL | 2620 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | N/A | NIL | 1. Long slope0.55% Transverse slope- 1.5% 2. Vertical Datum: EGM 08
240M x 90M | N/A | NIL | 1. Long slope0.55% Transverse slope- 1.5% 2. Vertical Datum: EGM 08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
09 | SALS 420 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (52.06FT)
27 | CAT I 900 M LIH | Green | PAPI LEFT/3.00 DEG MEHT (52.06FT)
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
2500 M 60 M White LIH | Red | 1. Colour of runway edge lights at the last 600 M is yellow.
2500 M 60 M White LIH | Red | 1. Colour of runway edge lights at the last 600 M is yellow.
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | ABN : Available On the top of ATC Tower Flashing White. 24 Flashes per Minute (12RPM). IBN : NIL
- IBN
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | In front of ATC Tower 518 M from ARP
- Anemometer | South of RWY abeam PAPI aiming point
- 5 | Remarks | NIL

AD 2.10 (aerodrome obstacles): 161 listed; by type {'NATURAL HIGHPOINT': 52, 'OTHER': 49, 'POLE': 37, 'BUILDING': 8, 'SIGN': 7, 'ANTENNA': 5, 'ELECTRICAL SYSTEM': 2, 'WALL': 1}; highest 2898 FT AMSL (natural highpoint).

## VOSH

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VOSH-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 135135N 0753704E
- 3 | Aerodrome elevation and reference temperature | 2069 FT / 36.4 DEG C
- 4 | Magnetic variation, date of information and annual change | 1.75 DEG W (2010) /0.0333 DEG E

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
RWY 08 | 77.11 DEG | 3050 x 45 M | 66/F/C/W/T Asphalt | THR: 135118.58N 0753621.85E RWY END: 135140.74N 0753800.89E
RWY 26 | 257.11 DEG | 3050 x 45 M | 66/F/C/W/T Asphalt | THR: 135140.74N 0753800.89E RWY END: 135118.58N 0753621.85E
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 2009.0FT TDZ: 2069.0FT | 0.59% | NIL | NIL | 3170 x 280 M
THR: 2069.0FT TDZ: 2069.0FT | 0.59% | NIL | NIL | 3170 x 280 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
240M x 90M | NIL | AVBL | Vertical Datum: EGM-08
240M x 90M | NIL | AVBL | Vertical Datum: EGM-08
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
RWY 08 | 3050 | 3050 | 3050 | 3050
RWY 26 | 3050 | 3050 | 3050 | 3050
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
RWY 08 | NIL | NIL | NIL | NIL
RWY 26 | NIL | NIL | NIL | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
NIL | NIL | NIL | NIL | NIL
NIL | NIL | NIL | NIL | NIL
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | Provided on top of ATC
- IBN | NIL
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Available
- Anemometer | Available
- 5 | Remarks | Nil

AD 2.10 (aerodrome obstacles): 9 listed; by type {'OTHER': 7, 'BUILDING': 1, 'TOWER': 1}; highest 2275 FT AMSL (other).

