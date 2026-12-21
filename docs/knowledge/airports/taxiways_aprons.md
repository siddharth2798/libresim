# Taxiways, holding positions, aprons and jet blast

Scope: taxiway widths, clearances, shoulders and strips; the Table 3-1 separations; rapid exit taxiways; runway-holding positions; apron and stand clearances; jet blast and blast fences.
Not covered: taxiway markings (markings.md), lights, signs, runway geometry (runways_strips.md).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14 Vol I, 9th ed. July 2022, consolidated with Amendment 18 and Corrigenda 1–3. https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[CAR-D25]** DGCA India, draft amendment to CAR Sec 4 Ser B Pt I, Oct 2025, from a secondary host: https://avantiscdnprodstorage.blob.core.windows.net/legalupdatedocs/47640/DGCA-issued-a-Draft-amendment-in-CAR-Section-4-Series-B-Part-I-Aerodrome-Design---Operations-October062025.pdf. It reproduces Tables 3-1 and 3-2 and §3.11.4, 3.12.9 and 3.13 with the same numbers as A14, marking old values as deleted. The full current CAR was **not retrieved**.
- **[9157-2]** ICAO Doc 9157 Part 2, *Taxiways, Aprons and Holding Bays*, 5th ed. 2020, Amdt 1 (18 Jun 2021). https://www.bazl.admin.ch/dam/en/sd-web/h7SYVJZ5kRTq/9157_p2_cons_en.pdf
- **[9157-2/2005]** The same Part, 4th ed. 2005 (superseded): https://skybrary.aero/sites/default/files/bookshelf/3090.pdf. It is used only for the pre-2018 values.

## 1. Taxiway width, clearance, shoulders (current A14)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Wheel-to-edge clearance (cockpit over centreline marking) | 1.5 m | OMGWS < 4.5 m | A14 §3.9.3 |
| | 2.25 m | OMGWS 4.5–<6 m | A14 §3.9.3 |
| | 3 m on straights; on curves 3 m if wheelbase < 18 m, 4 m if ≥ 18 m | OMGWS 6–<9 m | A14 §3.9.3 |
| | 4 m | OMGWS 9–<15 m | A14 §3.9.3 |
| Width of a straight taxiway | 7.5 / 10.5 / 15 / 23 m | OMGWS < 4.5 / 4.5–<6 / 6–<9 / 9–<15 m | A14 §3.9.4 |
| Curves | radii matched to aircraft; fillets at junctions so the clearances above still hold | | A14 §3.9.5–3.9.6 |
| Overall width taxiway + shoulders (straights) | 44 / 38 / 34 / 25 m | code letter F / E / D / C | A14 §3.10.1 |
| Longitudinal slope | ≤ 1.5 % (C–F); ≤ 3 % (A–B) | | A14 §3.9.8 |
| Slope change | ≤ 1 % per 30 m, R ≥ 3000 m (C–F); ≤ 1 % per 25 m, R ≥ 2500 m (A–B) | | A14 §3.9.9 |
| Sight distance | from 3 m eye height, 300 m (C–F); 2 m, 200 m (B); 1.5 m, 150 m (A) | | A14 §3.9.10 |
| Transverse slope | ≤ 1.5 % (C–F); ≤ 2 % (A–B) | | A14 §3.9.11 |
| Taxiway bridge width | ≥ the width of the graded taxiway strip | | A14 §3.9.19 |

## 2. Taxiway strip

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Strip required | every taxiway except an aircraft stand taxilane | | A14 §3.11.1 |
| Strip half-width | = Table 3-1 column 11 (taxiway centreline to object): A 15.5, B 20, C 26, D 37, E 43.5, F 51 m | | A14 §3.11.2, Table 3-1 |
| Graded portion half-width | 10.25 m | OMGWS < 4.5 m | A14 §3.11.4 |
| | 11 m | 4.5–<6 m | A14 §3.11.4 |
| | 12.5 m | 6–<9 m | A14 §3.11.4 |
| | 17 m (D), 19 m (E), 22 m (F) | 9–<15 m | A14 §3.11.4. **Code D was 18.5 m before Amdt 18** (CAR-D25 §3.11.4 shows "18.50" replaced by "17") |
| Graded strip transverse slope | upward ≤ 2.5 % (C–F) / ≤ 3 % (A–B), measured from the taxiway's own slope; downward ≤ 5 % from horizontal | | A14 §3.11.5 |
| Beyond the graded portion | ≤ 5 % up or down, away from the taxiway | | A14 §3.11.6 |

## 3. Table 3-1, minimum separations (m), current A14 (incl. Amdt 18)

Columns: centreline of taxiway to centreline of **instrument** runway, code 1/2/3/4 | to **non-instrument** runway, code 1/2/3/4 | taxiway to taxiway (col 10) | taxiway (not stand taxilane) to object (col 11) | stand taxilane to stand taxilane (col 12) | stand taxilane to object (col 13).

| Letter | Instr 1 | Instr 2 | Instr 3 | Instr 4 | NI 1 | NI 2 | NI 3 | NI 4 | Twy–twy | Twy–object | Lane–lane | Lane–object |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A | 77.5 | 77.5 | – | – | 37.5 | 47.5 | – | – | 23 | 15.5 | 19.5 | 12 |
| B | 82 | 82 | 152 | – | 42 | 52 | 67 | – | 32 | 20 | 28.5 | 16.5 |
| C | 88 | 88 | 158 | 158 | 48 | 58 | 73 | 93 | 44 | 26 | 40.5 | 22.5 |
| D | – | – | 166 | 166 | – | – | 81 | 101 | 63 | 37 | 59.5 | 33.5 |
| E | – | – | 172.5 | 172.5 | – | – | 87.5 | 107.5 | 76 | 43.5 | 72.5 | 40 |
| F | – | – | 180 | 180 | – | – | 95 | 115 | 91 | 51 | 87.5 | 47.5 |

Source: A14 Table 3-1 (§3.9.7); CAR-D25 Table 3-1. Lower separations are allowed at an existing aerodrome if an aeronautical study shows no adverse effect (A14 §3.9.7). Column 10 does not guarantee a normal turn between parallel taxiways (Note 3). Column 13 may need increasing for jet blast (Note 4).

**Changed values** (the draft shows each old value deleted and the new one inserted):

| Item | Old | New | Source ref |
|---|---|---|---|
| Non-instrument code 3, letters B / C / D / E / F | 87 / 93 / 101 / 107.5 / 115 m | 67 / 73 / 81 / 87.5 / 95 m (Amdt 18, applicable 27 Nov 2025) | CAR-D25 Table 3-1; A14 Table 3-1 |

**Pre-2018 values** (letter set by span or OMGWS), for older airport layouts:

| Item | A | B | C | D | E | F | Source ref |
|---|---|---|---|---|---|---|---|
| Taxiway width | 7.5 | 10.5 | 18 (wheelbase ≥ 18 m) / 15 | 23 (OMGWS ≥ 9 m) / 18 | 23 | 25 | 9157-2/2005 Table 1-1 |
| Taxiway + shoulders | – | – | 25 | 38 | 44 | 60 | same |
| Strip width (total) | 32.5 | 43 | 52 | 81 | 95 | 115 | same |
| Graded strip width (total) | 22 | 25 | 25 | 38 | 44 | 60 | same |
| Wheel-to-edge clearance | 1.5 | 2.25 | 4.5 (wheelbase ≥ 18 m) / 3 | 4.5 | 4.5 | 4.5 | same |
| Instrument runway code 1 / 2 | 82.5 / 82.5 | 87 / 87 | – | – | – | – | same |
| Instrument runway code 3 / 4 | – | – | 168 / – | 176 / 176 | – / 182.5 | – / 190 | same |
| Non-instrument code 1 / 2 | 37.5 / 47.5 | 42 / 52 | – | – | – | – | same |
| Non-instrument code 3 / 4 | – | – | 93 / – | 101 / 101 | – / 107.5 | – / 115 | same |
| Taxiway–taxiway | 23.75 | 33.5 | 44 | 66.5 | 80 | 97.5 | same |
| Taxiway–object | 16.25 | 21.5 | 26 | 40.5 | 47.5 | 57.5 | same |
| Stand taxilane–object | 12 | 16.5 | 24.5 | 36 | 42.5 | 50.5 | same |

## 4. Rapid exit taxiways (RET)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Turn-off radius | ≥ 550 m / ≥ 275 m | code 3–4 / code 1–2 | A14 §3.9.15 |
| Design exit speed, wet runway | 93 km/h / 65 km/h | code 3–4 / code 1–2 | A14 §3.9.15 |
| Inside fillet radius | enough for a widened throat to help recognition of the entrance | | A14 §3.9.16 |
| Straight after the curve | enough for a full stop clear of any intersecting taxiway | | A14 §3.9.17 |
| Angle with the runway | 25°–45°, preferably 30° | | A14 §3.9.18 |
| Straight after a 30° curve | 35 m / 75 m | code 1–2 / code 3–4 | 9157-2 §1.3.19 |
| Typical geometry | R 275 m central curve, inside fillet R 253 m, 45° (code 1–2); R 550 m, 30° (code 3–4) | | 9157-2 Figs 1-10, 1-11 |
| Threshold-speed groups | A < 91 kt; B 91–120 kt; C 121–140 kt; D 141–165 kt | Vth = 1.3 Vso | 9157-2 §1.3.9 |
| Three Segment Method, S1 (flare) | 450 m (groups C, D) / 250 m (A, B), plus slope and tailwind corrections | | 9157-2 §1.3.12 |
| S2 (transition to braking) | 10 × Vav (m, Vav in m/s), or ≈ 5 × (Vth − 10) with Vth in kt | Vtd = Vth − 5 kt | 9157-2 §1.3.12 |
| S3 (braking) | (Vba² − Vex²) / 2a, Vba = Vth − 15 kt, a = 1.5 m/s² | Vex 30 kt (code 3–4) / 15 kt (code 1–2) | 9157-2 §1.3.12 |
| Further exits | about every 450 m, up to 600 m before the runway end | | 9157-2 §1.3.13 |
| Small-aircraft exit | 450–600 m from the threshold | | 9157-2 §1.3.14 |
| Speed vs radius (design / operational, kt) | 40 m: 14/13; 60 m: 17/16; 120 m: 24/22; 160 m: 28/24; 240 m: 34/27; 375 m: 43/30; 550 m: 52/33 | lateral 0.133 g | 9157-2 Table 1-8 |
| Exit use, distance from threshold for 50 % / 95 % / 100 % of aircraft | A 1170/2200/2900 m; B 1370/2300/3000 m; C 1740/2670/3100 m; D 2040/2950/4000 m | by threshold-speed group | 9157-2 Table 1-9 |
| Centreline marking on a RET | starts ≥ 60 m before the point of tangency, offset 0.9 m (code 3–4); ≥ 30 m (code 1–2) | | 9157-2 §1.3.16 |

## 5. Holding bays and runway-holding positions (A14 Table 3-2), metres from the runway centreline

| Runway | Code 1 | Code 2 | Code 3 | Code 4 | Source ref |
|---|---|---|---|---|---|
| Non-instrument | 30 | 40 | 55 | 75 | A14 Table 3-2 |
| Non-precision approach | 40 | 40 | 75 | 75 | same |
| Precision CAT I | 60 (b) | 60 (b) | 90 (a,b) | 90 (a,b) | same |
| Precision CAT II/III | – | – | 90 (a,b) | 90 (a,b) | same |
| Take-off runway | 30 | 40 | 55 | 75 | same |

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Note a | −5 m per metre the holding position is lower than the threshold, without infringing the inner transitional surface | | A14 Table 3-2 note a |
| Note b | may need increasing to keep clear of the glide path and localizer (ILS critical and sensitive areas, Annex 10 Vol I Att C) | | A14 Table 3-2 note b; §3.12.6 |
| Basis of 90 m | tail 20 m high, 52.7 m nose-to-tail top, nose 10 m high, holding at ≥ 45° | code 3–4 | A14 Table 3-2 Note 1 |
| Basis of 60 m | tail 8 m, 24.6 m, nose 5.2 m | code 2 | A14 Table 3-2 Note 2 |
| High elevation, code 4 precision | +1 m per 100 m above 700 m up to 2000 m; then 13 m + 1.5 m per 100 m up to 4000 m; then 43 m + 2 m per 100 m up to 5000 m | | A14 §3.12.7 |
| Holding position above the threshold | +5 m per metre higher | code 4 precision | A14 §3.12.8 |
| What a holding aircraft must not infringe | until 20 Nov 2030: OFZ, approach, take-off climb surfaces, ILS/MLS critical and sensitive areas | | A14 §3.12.9 (first text); CAR-D25 §3.12.9 |
| | from 21 Nov 2030: inner approach, inner transitional, balked landing, approach, take-off climb surfaces, ILS/MLS areas | | A14 §3.12.9 (second text); CAR-D25 §3.12.9 |
| **Old values** | non-instrument and take-off code 3: 75 m (now 55 m, CAR-D25 shows "75" deleted); code 4 precision with letter F: 107.5 m (tail 24 m, 62.2 m, nose 10 m); CAT III increase "of the order of 50 m" | pre-2018 | 9157-2/2005 Table 2-1, §2.4.6; CAR-D25 Table 3-2 |

## 6. Aprons and stands

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Apron design criteria (Amdt 18) | space between stands for people and equipment; markings, signs, floodlighting; GSE staging and storage; fixed ground services; ULD storage; access routes for fuel, GSE and emergency vehicles; marked passenger routes; electric charging and autonomous vehicles; avoid rear-of-stand service roads; protection from jet blast and prop wash | | A14 §3.13.2; CAR-D25 §3.13.2 |
| Stand slope | ≤ 1 % | | A14 §3.13.6 (was §3.13.5 before Amdt 18) |
| Stand clearance to buildings, other aircraft and objects | 3 m / 3 m / 4.5 m / 7.5 m / 7.5 m / 7.5 m | code A / B / C / D / E / F | A14 §3.13.7 |
| Reduced clearance | allowed at nose-in stands (D–F): between terminal or fixed bridge and the nose; over areas with azimuth guidance from a visual docking guidance system | | A14 §3.13.7 |
| Isolated aircraft parking position | ≥ 100 m from other stands, buildings and public areas; not over gas, fuel or (if possible) cable lines | | A14 §3.14.2 |
| De-icing pad | aircraft area + ≥ 3.8 m clear paved area all round; transverse slope ≤ 1 %; stand clearances of §3.13.7 | | A14 §3.15.5, 3.15.7, 3.15.9 |
| De-icing pad beside a taxiway | Table 3-1 column 11 separation | | A14 §3.15.10 |
| Apron floodlighting | see navaids_siting.md §6 | | A14 §5.3.24 |

## 7. Jet blast and blast fences (guidance)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Comfort and equipment threshold | 56 km/h | blast above this is undesirable for people and vehicles | 9157-2 App 2 §4 |
| Building design wind | 130–200 km/h depending on locality | | 9157-2 App 2 §4 |
| Breakaway thrust | 50–60 % of maximum continuous thrust | design level for terminals, apron and taxiway shoulders, holding bays | 9157-2 App 2 §3 |
| Pressure | P = C × V² (doubling speed quadruples pressure); shaped surfaces ≈ 70 % of a flat plate | | 9157-2 App 2 §6, Fig A2-5 |
| Distance behind the tail to fall to 56 km/h, A320 | 17.5 m idle; 48 m breakaway; 380 m take-off | | 9157-2 Table A2-1 |
| Same, B737-8 | 19 / 56 / 334 m | | 9157-2 Table A2-1 |
| Same, B777-300ER | 43 / 99 / 689 m | | 9157-2 Table A2-1 |
| Same, A380 | 45 / 88 / 429 m | | 9157-2 Table A2-1 |
| A320 blast speed at 15 m behind the tail | 60 / 120 / 224* km/h (idle / breakaway / take-off; * extrapolated) | | 9157-2 Table A2-2 |
| A320 blast speed at 30 m | 45 / 79 / 215* km/h | | 9157-2 Table A2-2 |
| Lateral spread | usually within the wingtips for a good distance behind the aircraft (not long-bodied types) | | 9157-2 App 2 §7 c) |
| Where fences go | public roads behind stands; between self-manoeuvring stands; near taxiway turns of 90°–180° by hangars and terminals; roads or railways off runway ends | | 9157-2 App 2 §10–11, Figs A2-6, A2-7 |
| Fence types | concrete or metal; solid, louvred, perforated, corrugated, curved; louvres see lower loads | | 9157-2 App 2 §14, Fig A2-8 |
| Fence height | at least high enough to deflect the centre of the blast (aircraft-dependent); **no fixed figure found** | | 9157-2 App 2 §15 b) |
| Erosion | at 10.5 m behind a nozzle at max thrust, 0.6 m boulders lift; beyond ~360 m only sand and finer soil moves | | 9157-2 App 2 §16 |
| Blast pad length | ≥ 120 m (B747, A380 class); 60 m for smaller aircraft; width = runway + shoulders | | 9157-2 App 2 §17 |
| Blast protection at the runway start | ≥ 30 m | | A14 §3.4.11 (see runways_strips.md) |

## Disagreements and changes noticed

- Non-instrument code 3 runway–taxiway separations and holding distance fell with Amendment 18 (e.g. letter C 93 → 73 m; holding 75 → 55 m). Older Indian charts may show the old values.
- Pre-2018 taxiway widths were set by code letter (e.g. C 18 m or 15 m); now by OMGWS (6–<9 m → 15 m).
- Graded strip, OMGWS 9–<15 m code D: 18.5 m before Amdt 18, 17 m after.
- FAA AC 150/5300-13B (Taxiway Design Group) values were **not checked**.
