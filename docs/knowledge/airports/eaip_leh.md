# Leh (Ladakh): eAIP aerodrome data

Source for every row: AAI eAIP India, AIRAC 29-10-2026, page `IN-AD 2.1<ICAO>-en-GB.html` under
https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/ (sections named per row). Cells are copied as
published (table cells joined by ` | `); long remarks are cut at `[...]`. Elevations in FT, bearings TRUE.
AD 2.10 is summarised as counts only (the full lists are long). Comparisons with the sim: FINDINGS.md.

## VILH

Page: https://aim-india.aai.aero.in/eAIP_Archive/29-10-2026/eAIP/IN-AD%202.1VILH-en-GB.html

AD 2.2 (geographical and administrative data):
- 1 | Aerodrome reference point coordinates and its site | 340807N 0773243E 060 DEG/1.17 KM (From Tower) 1.4 KM FROM DB 07, SOUTH OF RUNWAY NEAR MIDDLE MARKER
- 3 | Aerodrome elevation and reference temperature | 10839 FT / DEG C
- 4 | Magnetic variation, date of information and annual change | 2.00 DEG E/ NIL

AD 2.12 (runway physical characteristics):

```
Designations | TRUE Bearings | Dimensions of RWY (M) | Strength of pavement (PCN) and associated data) and surface of runway and associated stopways | Geographical coordinates for threshold and runway end
07 | 69.00 DEG | 2774 x 45 M | 97/F/C/X/T Asphalt | THR: 340753.62N 0773150.99E RWY END:
25 | 249.00 DEG | 2774 x 45 M | 97/F/C/X/T Asphalt | THR: 340823.00N 0773333.00E RWY END:
THR elevation and highest elevation of TDZ of precision APP RWY | Slope of runway and associated stopway | Dimensions of stopway (M) | Dimensions of clearway (M) | Dimensions of strips (M)
THR: 10571.0FT TDZ: | 0.92% | NIL | NIL | 3537 x 150 M
THR: 10839.0FT TDZ: | 367 x 45 M | 367 x 45 | 3537 x 150 M
Dimensions of runway end safety areas | Location and description of arresting system (if any) | Existence of an obstacle-free zone | Remarks.
NIL | NIL | NIL | 1. True Bearing is provided up to nearest degree 2. Resolution of THR and RWY END Coordinates is up to Second Seconds 3. Elevation of THR and TDZ is up to nearest feet
NIL | NIL | NIL | 1. True Bearing is provided up to nearest degree 2. Resolution of THR and RWY END Coordinates is up to Second Seconds 3. Elevation of THR and TDZ is up to nearest feet
```

AD 2.13 (declared distances):

```
RWY Designator | Take-off run available TORA (M) | Take-off distance available TODA (M) | Accelerate distance available ASDA (M) | Landing distance available LDA (M) | Remarks (including runway entry or start point where alternative reduced declared distances have been declared)
07 | NIL | NIL | NIL | 2774 | 1. Take-off not permitted due to natural obstruction on take-off path. 2. RWY 07 is available only for landing. 3. TORA, TODA, ASDA not usable.
25 | 2774 | 3141 | 3141 | NIL | 1. RWY 25 is available only for departure. only for departure. 2. PRE THRESHOLD AREA FOR RWY 25 IS AVAILABLE FOR DEPARTURE. 3. LDA NOT APPLICABLE 2 4 . Due to temperature/ DECLARED DISTANCES FROM altitude/Aircraft performance, aircraft can request to line up at pre threshold area after clearance from TWY ‘A’ INCLUDING PRE THRESHOLD AREA (+396 M): TORA: 3170 M TODA:
```

AD 2.14 (approach and runway lighting):

```
Runway Designator | Type, length and intensity of approach lighting system | Runway threshold lights, colour and wing bars | Type of visual slope indicator system | Length of runway touchdown zone lights
07 | NIL | MAFLS LIGHTS AVAILABLE AS THRESHOLD NIL LIGHTS | PAPI BOTH RIGHT /3.00 DEG | NIL
25 | NIL | NIL | NIL | NIL
Length, spacing, colour and intensity of runway centre line lights | Length, spacing, colour and intensity of runway edge lights | Colour of runway end lights and wing bars | Length and colour of stopway lights | Remarks
NIL | 2134 M NIL 60 M | NIL | NIL | NIL 1.MAFLS AVAILABLE TILL INITIAL 7000 FT FOR RUNWAY 07. 2.VARIABLE INTENSITY WHITE LIGHTS.
NIL | NIL | NIL | NIL | NIL
```

AD 2.15 (other lighting, secondary power):
- 1 | Location, characteristics and hours of operation of aerodrome beacon/identification beacon (if any) | ABN | On top of ATC tower 24 FPM White and Green Flashes As ATS Hrs
- IBN | Not Available
- 2 | Location and lighting (if any) of anemometer/landing direction indicator; | LDI | Near ATC Tower. No LGT Lighted
- Anemometer | NIL
- 5 | Remarks | Nil

AD 2.10 (aerodrome obstacles): 1 listed; by type {'NATURAL HIGHPOINT': 1}; highest 10788 FT AMSL (natural highpoint).

