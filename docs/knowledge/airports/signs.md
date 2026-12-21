# Aerodrome signs: types, colours, sizes, placement, lighting

Scope: signs on the movement area (mandatory instruction signs, information signs, runway distance remaining signs, VOR checkpoint, stand and road-holding signs), with sizes, offsets, luminance, character metrics and layout rules, for building airports in libresim.
Not covered here: painted signs on the pavement (markings.md §8) and lights (lighting.md).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14, Volume I, *Aerodrome Design and Operations*, 9th edition, July 2022 (applicable 3 Nov 2022), consolidated with Amendment 18. Mirror at the Swiss FOCA (BAZL): https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source. §5.4, Tables 5-5 and 5-6, Figs 5-30 to 5-32, Appendix 4 (sign design), Table A4-1.
- **[CAR]** DGCA India, CAR Section 4 Series B Part I. **Not retrieved**; numbering assumed to equal A14, unverified.
- FAA AC 150/5340-18 (US sign standard): **not read**. No FAA sign values are included.

## 1. General rules

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Frangible; low enough to clear propellers and engine pods | — | all signs | A14 §5.4.1.3 |
| Shape | rectangle, long side horizontal | mandatory and information signs | A14 §5.4.1.4 |
| Red | used only on mandatory instruction signs | movement area | A14 §5.4.1.5 |
| Lit from inside or outside (Appendix 4) | required | RVR <800 m; at night on instrument runways; at night on non-instrument code 3/4 | A14 §5.4.1.7 |
| Retroreflective and/or lit | required | at night on non-instrument code 1/2 | A14 §5.4.1.8 |
| Variable message sign | blank when not in use; must not show unsafe information on failure; changes message in ≤5 s | — | A14 §5.4.1.9–11 |

## 2. Sign sizes and offsets (A14 Table 5-5)

Distances run from the pavement edge to the near side of the sign.

| Code number | Legend height | Face height (min) | Installed height (max) | From taxiway edge | From runway edge | Source ref |
|---|---|---|---|---|---|---|
| 1 or 2 | 200 mm | 300 mm | 700 mm | 5–11 m | 3–10 m | A14 Table 5-5 |
| 1 or 2 | 300 mm | 450 mm | 900 mm | 5–11 m | 3–10 m | A14 Table 5-5 |
| 3 or 4 | 300 mm | 450 mm | 900 mm | 11–21 m | 8–15 m | A14 Table 5-5 |
| 3 or 4 | 400 mm | 600 mm | 1 100 mm | 11–21 m | 8–15 m | A14 Table 5-5 |

### 2.1 Minimum character heights (A14 App 4 §1)

| Code number | Mandatory instruction sign | Runway exit and runway vacated signs | Other information signs | Source ref |
|---|---|---|---|---|
| 1 or 2 | 300 mm | 300 mm | 200 mm | A14 App 4 §1 |
| 3 or 4 | 400 mm | 400 mm | 300 mm | A14 App 4 §1 |

A taxiway location sign next to a runway designation sign uses the mandatory-sign character size (App 4 §1 Note).

### 2.2 Strokes, faces, borders (A14 App 4)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Arrow stroke | 32 / 48 / 64 mm | legend 200 / 300 / 400 mm | A14 App 4 §2 |
| Single-letter stroke | 32 / 48 / 64 mm | legend 200 / 300 / 400 mm | A14 App 4 §3 |
| Face height (min) | 300 / 450 / 600 mm | legend 200 / 300 / 400 mm | A14 App 4 §10 |
| Face width | from Fig A4-4 (not extracted) | — | A14 App 4 §11 |
| Face width, mandatory sign on one side only | ≥1.94 m (code 3/4); ≥1.46 m (code 1/2) | — | A14 App 4 §11 |
| Black delineator between direction signs | about 0.7 × stroke width | — | A14 App 4 §13 a) |
| Yellow border on a stand-alone location sign | about 0.5 × stroke width | — | A14 App 4 §13 b) |
| Black outline on mandatory sign text | 10 mm (code 1/2); 20 mm (code 3/4) | where extra conspicuity is needed | A14 §5.4.2.13 |
| Character shapes | Fig A4-2 | — | A14 App 4 §9 |

### 2.3 Character widths and spacing (A14 Table A4-1)

Widths for a 400 mm character. For 300 mm multiply by 0.75; for 200 mm by 0.5 (the table's own values match within 1 mm).

| Character | Width at 400 mm |
|---|---|
| A | 340 |
| B C D G H N P R S U X Z, and 2 3 5 6 7 8 9 | 274 |
| E F L T | 248 |
| I | 64 |
| J | 254 |
| K | 280 |
| M | 314 |
| O Q, and 0 | 286 |
| V | 304 |
| W | 356 |
| Y | 342 |
| 1 | 98 |
| 4 | 298 |

Spacing code (Table A4-1 a, b). Columns are the following character: col 1 = B D E F H I K L M N P R U; col 2 = C G O Q S X Z; col 3 = A J T V W Y.

| Preceding letter | Codes for col 1 / col 2 / col 3 |
|---|---|
| B D G O P Q R S | 1 / 2 / 2 |
| H I J M N U | 1 / 1 / 2 |
| C E F K X Z | 2 / 2 / 3 |
| A L T V W Y | 2 / 2 / 4 |

For numerals, the following-character columns are col 1 = 1, 5; col 2 = 2, 3, 6, 8, 9, 0; col 3 = 4, 7.

| Preceding numeral | Codes for col 1 / col 2 / col 3 |
|---|---|
| 1 | 1 / 1 / 2 |
| 2 3 5 6 8 9 0 | 1 / 2 / 2 |
| 4 7 | 2 / 2 / 4 |

| Spacing code | 200 mm | 300 mm | 400 mm | Source ref |
|---|---|---|---|---|
| 1 | 48 mm | 71 mm | 96 mm | A14 Table A4-1 c) |
| 2 | 38 mm | 57 mm | 76 mm | A14 Table A4-1 c) |
| 3 | 25 mm | 38 mm | 50 mm | A14 Table A4-1 c) |
| 4 | 13 mm | 19 mm | 26 mm | A14 Table A4-1 c) |

Other spacing rules (Table A4-1 instructions):
- Between a letter and a numeral, use code 1.
- Next to a hyphen, dot or slash, use code 1.
- Between words, leave 0.5–0.75 × the character height.
- A single character with an arrow ("A →") may be as close as 0.25 × the height.
- On the intersection take-off sign, the "m" is 0.75 × the height of the "0" before it, at code 1.

## 3. Luminance (A14 App 4 §4–8)

| Item | Red | Yellow | White | Condition | Source ref |
|---|---|---|---|---|---|
| Average sign luminance, min | 30 cd/m² | 150 cd/m² | 300 cd/m² | RVR <800 m | A14 App 4 §4 a) |
| Average sign luminance, min | 10 cd/m² | 50 cd/m² | 100 cd/m² | night use per §5.4.1.7 b), c) and §5.4.1.8 | A14 App 4 §4 b) |
| Red:white ratio | 1:5 to 1:10 | | | mandatory signs | A14 App 4 §5 |
| Adjacent grid points | ≤1.5:1 (≤1.25:1 where the grid is 7.5 cm) | | | — | A14 App 4 §8 |
| Maximum:minimum over the face | ≤5:1 | | | — | A14 App 4 §8 |
| Measuring grid | 15 cm grid, starting 7.5 cm from the top-left corner | | | — | A14 Fig A4-1 |
| Below 400 m RVR | some loss of sign performance expected | | | note | A14 App 4 §4 Note |

## 4. Mandatory instruction signs (A14 §5.4.2)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Types | runway designation; CAT I, II, III, joint II/III and joint I/II/III holding position; runway-holding position; road-holding position; NO ENTRY | — | A14 §5.4.2.2 |
| Colour | white text on red | — | A14 §5.4.2.12 |
| Pattern A holding line | has a runway designation sign beside it | taxiway/runway and runway/runway intersections | A14 §5.4.2.3 |
| Pattern B holding line | has a CAT I/II/III holding position sign beside it | — | A14 §5.4.2.4 |
| Location sign with a runway designation sign | recommended; placed outboard (farther from the taxiway) | — | A14 §5.4.2.6, 5.4.3.21 |
| Runway designation sign placement | on each side of the holding line, facing the approaching traffic | — | A14 §5.4.2.8 |
| CAT holding sign placement | on each side of the pattern B line, facing the critical area | — | A14 §5.4.2.9 |
| NO ENTRY placement | at the start of the closed area, on each side of the taxiway | — | A14 §5.4.2.10 |
| Runway designation inscription | both designators of the intersecting runway, each on the side it lies (e.g. "09-27"); near a runway end it may show that end only | — | A14 §5.4.2.14, Fig 5-30 |
| CAT sign inscription | runway designator followed by CAT I, CAT II, CAT III, CAT II/III or CAT I/II/III | — | A14 §5.4.2.15 |
| Sign positions on a precision runway | Fig 5-32: X = holding distance from Table 3-2; Y = edge of the ILS/MLS critical or sensitive area | — | A14 Fig 5-32 |
| Distance of the holding point from the runway | in the runways and taxiways file (A14 Table 3-2) | — | out of scope |

## 5. Information signs (A14 §5.4.3)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Types | direction, location, destination, runway exit, runway vacated, intersection take-off | — | A14 §5.4.3.2 |
| Colour | black on yellow | all except location signs | A14 §5.4.3.25 |
| Location sign colour | yellow on black; with a yellow border when it stands alone | — | A14 §5.4.3.26 |
| Side | on the left of the taxiway where practicable, at the Table 5-5 distances | except runway exit signs and some "T" cases | A14 §5.4.3.14 |
| At a taxiway intersection | before the intersection, in line with the intermediate holding marking; or ≥60 m (code 3/4) / ≥40 m (code 1/2) from the crossing taxiway's centreline | — | A14 §5.4.3.15 |
| Runway exit sign | on the same side as the exit; in line with a point ≥60 m (code 3/4) / ≥30 m (code 1/2) before the tangency point | — | A14 §5.4.3.16–17 |
| Runway exit sign inscription | exit taxiway designator plus an arrow | — | A14 §5.4.3.27 |
| Runway vacated sign | on at least one side; at least as far from the runway centreline as the ILS critical/sensitive area edge or the inner transitional surface, whichever is farther | — | A14 §5.4.3.18 |
| Runway vacated sign inscription | a picture of the pattern A holding marking | — | A14 §5.4.3.28 |
| Intersection take-off sign | left of the entry taxiway; ≥60 m (code 3/4) / ≥45 m (code 1/2) from the runway centreline; shows the remaining take-off run in metres | — | A14 §5.4.3.20, 5.4.3.29 |
| Collocation | only a location sign may stand with a mandatory sign; destination signs not normally with location or direction signs | — | A14 §5.4.3.22–23 |
| Location sign at an intermediate holding position | recommended | — | A14 §5.4.3.9 |

### 5.1 Layout of a sign array (A14 §5.4.3.34, Fig 5-31)

| Rule | Source ref |
|---|---|
| Direction signs for left turns go left of the location sign; right-turn signs go right of it. With only one crossing taxiway, the location sign may instead go on the left end. | A14 §5.4.3.34 a) |
| Arrows lean further from vertical as the turn gets sharper. | A14 §5.4.3.34 b) |
| Add a direction sign next to the location sign where the location taxiway itself turns sharply beyond the intersection. | A14 §5.4.3.34 c) |
| Separate adjacent direction signs with a vertical black line. | A14 §5.4.3.34 d), App 4 §13 a) |
| The location sign carries no arrow. | A14 Fig 5-31 |

### 5.2 Taxiway names (A14 §5.4.3.35–39)

| Rule | Source ref |
|---|---|
| Each designator is used once per aerodrome: one letter, two letters, or letter(s) followed by a number | A14 §5.4.3.35 |
| Avoid words such as "inner" and "outer" | A14 §5.4.3.36 |
| Do not use the letters I, O or X | A14 §5.4.3.37 |
| Numbers alone are reserved for runways | A14 §5.4.3.38 |
| Stand designators should differ from taxiway designators | A14 §5.4.3.39 |

## 6. Runway distance remaining signs (RDRS) (A14 §5.4.8, Table 5-6)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Spacing | about every 300 m, the full length, both sides, equidistant from the centreline | where provided | A14 §5.4.8.1 |
| Colour | white on black | — | A14 §5.4.8.3 |
| Code 1/2 | legend 640 mm; face ≥760 mm; installed ≤1 070 mm; 6–10.5 m from the runway edge | — | A14 Table 5-6 |
| Code 3/4 | legend 1 000 mm; face ≥1 200 mm; installed ≤1 520 mm; 15–22.5 m from the edge | — | A14 Table 5-6 |
| Code 3/4 | legend 1 200 mm; face ≥1 500 mm; installed ≤1 600 mm; ≥25 m from the edge | — | A14 Table 5-6 |
| Face width | Fig A4-5 (not extracted) | — | A14 App 4 §12 |
| Displaced threshold areas used for take-off or roll-out | counted as runway when placing the signs | — | A14 §5.4.8.1 Note |

## 7. Other signs

| Item | Value | Condition | Source ref |
|---|---|---|---|
| VOR checkpoint sign | black on yellow, near the checkpoint; text such as "VOR 116.3 147° 4.3NM" (frequency, bearing, DME distance) | — | A14 §5.4.4.2–4 |
| Aerodrome identification sign | the aerodrome name; characters ≥3 m high | recommended | A14 §5.4.5.3–5 |
| Stand identification sign | black on yellow | recommended | A14 §5.4.6.3 |
| Road-holding sign | at every road entrance to a runway; 1.5 m from the road edge; white on red; national language; retroreflective or lit at night | — | A14 §5.4.7.1–5 |
| Unserviceability sign | black on orange; retroreflective; placed as taxiing guidance signs (Table 5-5) | — | A14 §7.4.3.5, 7.4.3.10, 7.4.3.12 |

## 8. Gaps
- India-specific sign rules (CAR Sec 4 B Pt I): not retrieved.
- FAA sign sizes and sign array conventions (AC 150/5340-18): not read.
- Face width figures A4-4 and A4-5: not extracted (graphical).
