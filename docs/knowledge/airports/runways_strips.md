# Runways and strips: reference code, widths, strips, RESA, slopes, declared distances

Scope: runway geometry for building airports in libresim: reference code, runway and shoulder widths, strips, RESA, clearway, stopway, turn pads, slopes, designators, thresholds and declared distances.
Not covered: markings (markings.md), lights, signs, obstacle surfaces (obstacle_surfaces.md), taxiways (taxiways_aprons.md).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14, Volume I, *Aerodrome Design and Operations*, 9th edition, July 2022, consolidated with Amendment 18 (adopted 28 Mar 2025; parts applicable 27 Nov 2025, 26 Nov 2026 and 21 Nov 2030) and Corrigenda 1–3. Swiss FOCA (BAZL) mirror: https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[CAR-D25]** DGCA India, *Draft amendment to CAR Section 4 Series B Part I, Aerodrome Design and Operations*, October 2025. It transposes Amendment 18 and shows that the CAR keeps the Annex 14 paragraph numbers. Retrieved from a secondary host: https://avantiscdnprodstorage.blob.core.windows.net/legalupdatedocs/47640/DGCA-issued-a-Draft-amendment-in-CAR-Section-4-Series-B-Part-I-Aerodrome-Design---Operations-October062025.pdf. **The full current CAR (Issue II, 2015, revised since) was not retrieved.** A "CAR §x" reference means "the same number as A14, confirmed only where the draft shows it".
- **[9157-1]** ICAO Doc 9157, *Aerodrome Design Manual*, Part 1, *Runways*, 4th ed. 2020. https://www.bazl.admin.ch/dam/en/sd-web/6fUporPnIYiN/icao_doc_9157_aerodromedesignmanual-part1.pdf
- **[9157-2/2005]** ICAO Doc 9157 Part 2, *Taxiways, Aprons and Holding Bays*, 4th ed. 2005 (superseded). SKYbrary copy: https://skybrary.aero/sites/default/files/bookshelf/3090.pdf. It is used only for the pre-2018 reference code and the aircraft table in its Appendix 3.
- Text extraction: `pdftotext -layout`. Where a table cell was ambiguous it was re-read in context.

## 1. Aerodrome reference code

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Code number 1 | ARFL < 800 m | aeroplane reference field length (MTOM, sea level, ISA, still air, zero slope) | A14 Table 1-1; ARFL def. §1.1 |
| Code number 2 | 800 m ≤ ARFL < 1200 m | | A14 Table 1-1 |
| Code number 3 | 1200 m ≤ ARFL < 1800 m | | A14 Table 1-1 |
| Code number 4 | ARFL ≥ 1800 m | | A14 Table 1-1 |
| Code letter A / B / C | span < 15 m / 15–<24 m / 24–<36 m | **current (since Amdt 14, 2018): wingspan only** | A14 Table 1-1, §1.6.4 |
| Code letter D / E / F | 36–<52 m / 52–<65 m / 65–<80 m | wingspan only | A14 Table 1-1 |
| Pre-2018 second element (OMGWS) | A < 4.5 m; B 4.5–<6 m; C 6–<9 m; D 9–<14 m; E 9–<14 m; F 14–<16 m | **old rule**: letter = the more demanding of span or OMGWS | 9157-2/2005 Table 1-2, §1.2.6 (reproduces the Annex 14 table of that time) |
| Why it changed | Amdt 14 split span (separations, obstacles, strips) from OMGWS (runway and taxiway widths). OMGWS is now named directly in the width rules | — | 9157-1 Foreword; §1.3.5–1.3.6; A14 Amdt 14 record (9 Mar 2018) |
| Aeroplane Design Group (ADG), new third classification | I: Vat < 91 kt and span < 24 m; IIA: < 91 kt, 24–<36 m; IIB: 91–<121 kt, < 36 m; IIC: 121–<166 kt, < 36 m; III: < 166 kt, 36–<52 m; IV: 52–<65 m; V: 65–<80 m (Vat < 166 kt for III–V) | used only by the new Chapter 4 obstacle surfaces, applicable from 21 Nov 2030. Vat = 1.3 Vso or 1.23 Vs1g at max landing mass | A14 §1.8, Table 1-2 (Amdt 18) |

### Codes of the sim's aircraft

| Aircraft | Span | Code letter | ARFL / code number | OMGWS | Source ref |
|---|---|---|---|---|---|
| Cessna 172S | 11.0 m | A | 381 m → **1A** | 2.7 m | 9157-2/2005 App 3 table |
| Cessna 208B | 15.9 m (from the brief) | B (15–<24 m) | **not found** (C208 is not in the App 3 table) | not found | A14 Table 1-1 for the letter |
| Airbus A320-200 | 33.9 m (no sharklets) / 35.8 m (from the brief) | C (both < 36 m) | 2480 m → **4C** | 8.7 m | 9157-2/2005 App 3 table |
| A320 ADG | — | IIC if Vat 121–<166 kt; Vat **not found** in sources read. Doc 9157 Pt 2 2020 §1.3.10 puts the A320 in threshold-speed group C (121–140 kt) | — | — | A14 Table 1-2; 9157-2 (2020) §1.3.9–1.3.10 |

## 2. Runway

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Usability factor | ≥ 95 % | number and orientation of runways | A14 §3.1.1 |
| Max crosswind component | 37 km/h (20 kt); 24 km/h (13 kt) with poor braking | ARFL ≥ 1500 m | A14 §3.1.3 a) |
| | 24 km/h (13 kt) | ARFL 1200–<1500 m | A14 §3.1.3 b) |
| | 19 km/h (10 kt) | ARFL < 1200 m | A14 §3.1.3 c) |
| Width, OMGWS < 4.5 m | 18 / 23 / 30 m | code 1 / 2 / 3 | A14 §3.1.10 (Rec.) table |
| Width, OMGWS 4.5–<6 m | 18 / 23 / 30 m | code 1 / 2 / 3 | A14 §3.1.10 |
| Width, OMGWS 6–<9 m | 23 / 30 / 30 / 45 m | code 1 / 2 / 3 / 4 | A14 §3.1.10 |
| Width, OMGWS 9–<15 m | 45 m | code 3 or 4 | A14 §3.1.10 |
| Width, precision runway | ≥ 30 m | code 1 or 2 | A14 §3.1.10 Note |
| Old width for OMGWS 9–<15 m (code F) | 60 m, reduced to 45 m by Amdt 14 (2018) | pre-2018 | 9157-1 Foreword |
| Parallel non-instrument runways, min centreline spacing | 210 / 150 / 120 m | higher code 3–4 / 2 / 1 | A14 §3.1.11 |
| Parallel instrument runways | 1035 m independent approaches; 915 m dependent approaches; 760 m independent departures; 760 m segregated operations | | A14 §3.1.12 |
| Segregated, staggered thresholds | −30 m per 150 m of stagger toward arrivals (min 300 m); +30 m per 150 m away | | A14 §3.1.12 d) |
| Displaced threshold for an unserviceable area | ≥ 60 m of cleared, graded area between that area and the displaced threshold | | A14 §3.1.6 |
| Surface texture depth | ≥ 1.0 mm average, new surface | | A14 §3.1.26 |

## 3. Runway slopes

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Overall longitudinal (max − min elevation ÷ length) | ≤ 1 % / ≤ 2 % | code 3–4 / code 1–2 | A14 §3.1.13 |
| Any portion, longitudinal | ≤ 1.25 % (≤ 0.8 % in first and last quarter) | code 4 | A14 §3.1.14 |
| | ≤ 1.5 % (≤ 0.8 % in first and last quarter on CAT II/III runways) | code 3 | A14 §3.1.14 |
| | ≤ 2 % | code 1–2 | A14 §3.1.14 |
| Change between consecutive slopes | ≤ 1.5 % / ≤ 2 % | code 3–4 / 1–2 | A14 §3.1.15 |
| Rate of change (vertical curve) | 0.1 %/30 m (R ≥ 30 000 m) | code 4 | A14 §3.1.16 |
| | 0.2 %/30 m (R ≥ 15 000 m) | code 3 | A14 §3.1.16 |
| | 0.4 %/30 m (R ≥ 7500 m) | code 1–2 | A14 §3.1.16 |
| Sight distance | an eye 3 m / 2 m / 1.5 m above the runway sees any point at the same height within half the runway length | code C–F / B / A | A14 §3.1.17 |
| Distance between slope changes | ≥ (|x−y| + |y−z|) × 30 000 / 15 000 / 5000 m, and ≥ 45 m | code 4 / 3 / 1–2 | A14 §3.1.18; worked example A14 Att A §4.1 (15 000 × 0.025 = 375 m) |
| Transverse slope (camber) | 1.5 % (C–F), 2 % (A–B); between 1 % and those values except at intersections | | A14 §3.1.19 |
| Shoulder transverse slope | ≤ 2.5 % | | A14 §3.2.3 |
| Stopway slopes | as the runway, but no 0.8 % quarter limit; ≤ 0.3 %/30 m (R ≥ 10 000 m) at the runway–stopway junction | code 3–4 | A14 §3.7.2 |

## 4. Shoulders and turn pads

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Shoulders required | code letter D, E, F | | A14 §3.2.1 |
| Overall width (runway + shoulders) | ≥ 60 m | OMGWS 9–<15 m, code D or E; code F with 2 or 3 engines | A14 §3.2.2 |
| | ≥ 75 m | code F with 4 or more engines | A14 §3.2.2 |
| Shoulder strength | supports an aircraft running off; to 30 m from the centreline | | A14 §3.2.4 |
| Code F paved shoulders | paved to the overall 60 m width | | A14 §3.2.6 |
| Turn pad required | where no taxiway serves the runway end | code D–F (Std); A–C recommended | A14 §3.3.1–3.3.2 |
| Turn-pad intersection angle | ≤ 30° | | A14 §3.3.4 |
| Nose-wheel steering angle on the pad | ≤ 45° | | A14 §3.3.5 |
| Wheel-to-edge clearance on the pad | 1.5 m / 2.25 m / 3 m (wheelbase < 18 m) or 4 m (wheelbase ≥ 18 m) / 4 m | OMGWS < 4.5 / 4.5–<6 / 6–<9 / 9–<15 m | A14 §3.3.6 |
| Example turn-pad designs | for code letters B to F | | 9157-1 App 4, Figs A4-3 to A4-7 |

## 5. Runway strip

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Strip contains | runway and any stopway | | A14 §1.1 "Runway strip" |
| Length beyond threshold/end (or stopway end) | ≥ 60 m | code 2, 3, 4; code 1 instrument | A14 §3.4.2 |
| | ≥ 30 m | code 1 non-instrument | A14 §3.4.2 |
| Half-width, precision approach | ≥ 140 m / ≥ 70 m | code 3–4 / 1–2 (Std, "wherever practicable") | A14 §3.4.3 |
| Half-width, non-precision approach | ≥ 140 m / ≥ 70 m | code 3–4 / 1–2 (Rec.) | A14 §3.4.4 |
| Half-width, non-instrument | 75 / 55 / 40 / 30 m | code 4 / 3 / 2 / 1 | A14 §3.4.5 (Amdt 18). **Before Amdt 18 it was 75 m for code 3 or 4** (CAR-D25 §3.4.18 shows the "3 or 4" being replaced; A14 Amdt 18 record: "runway strip width for code number 3 non-instrument runway") |
| Graded portion half-width, instrument runway | ≥ 75 m / ≥ 40 m | code 3–4 / 1–2 | A14 §3.4.8 |
| Graded portion half-width, non-instrument | 75 / 55 / 40 / 30 m | code 4 / 3 / 2 / 1 (code 3 was 75 m before Amdt 18) | A14 §3.4.9; CAR-D25 §3.4.18 |
| Wider graded portion (guidance) | 105 m from the centreline, tapering to 75 m over the 150 m at each strip end | precision runway, code 3–4 | A14 Att A §8.3, Fig A-4; 9157-1 §5.3, Fig 5-6 |
| Graded strip flush with runway, shoulder, stopway | yes | | A14 §3.4.10 |
| Blast protection before the runway start | ≥ 30 m paved or stabilised | code 3–4 | A14 §3.4.11 |
| Graded strip longitudinal slope | ≤ 1.5 % / 1.75 % / 2 % | code 4 / 3 / 1–2 | A14 §3.4.13 |
| Graded strip transverse slope | ≤ 2.5 % / ≤ 3 % | code 3–4 / 1–2; the first 3 m from the runway edge slopes down outward, up to 5 % | A14 §3.4.15 |
| Ungraded strip transverse | upward ≤ 5 % | | A14 §3.4.16 |
| Buried objects, chamfers | objects in the graded strip buried ≥ 0.3 m; vertical faces chamfered from ≥ 0.3 m below the surface | | A14 Att A §8.2 |
| Objects allowed on the precision-runway strip inside the inner transitional lower edges | only frangible visual aids or safety items that must be there; no mobile objects during runway use | | A14 §3.4.7; see airport_objects.md |

## 6. RESA, clearway, stopway, radio altimeter area

| Item | Value | Condition | Source ref |
|---|---|---|---|
| RESA required | code 3–4; code 1–2 instrument (Std); code 1–2 non-instrument (Rec.) | at each end of the strip | A14 §3.5.1–3.5.2 |
| RESA minimum length | 90 m from the strip end | may be reduced with an arresting system (EMAS) | A14 §3.5.3 |
| RESA recommended length | 240 m | code 3–4 | A14 §3.5.4 |
| | 120 m | code 1–2 instrument | A14 §3.5.4 |
| | 30 m | code 1–2 non-instrument | A14 §3.5.4 |
| RESA width | ≥ 2 × runway width (Std); = graded strip width where practicable (Rec.) | | A14 §3.5.5–3.5.6 |
| RESA slopes | downward longitudinal ≤ 5 %; transverse ≤ 5 % up or down; must not penetrate approach or take-off climb surfaces | | A14 §3.5.9–3.5.11 |
| RESA layout, code 3–4 | 60 m strip end + 90 m minimum / 240 m recommended RESA | | A14 Att A Fig A-5; §9.1 (extend to the localizer, the first upstanding obstacle) |
| Clearway start and length | at the end of TORA; ≤ ½ TORA | | A14 §3.6.1–3.6.2 |
| Clearway half-width | ≥ 75 m (instrument); ≥ half the strip width (non-instrument) | | A14 §3.6.3 (width revised by Amdt 15) |
| Clearway near the centreline | slopes conform to the runway within 22.5 m or half the runway width, whichever is greater | upward or small mean slope | A14 §3.6.5 |
| Clearway ground | must not project above a plane rising at 1.25 % | | A14 §3.6.4 |
| Stopway width | = runway width | | A14 §3.7.1 |
| Stopway friction | ≥ the runway's (paved stopway) | | A14 §3.7.4 |
| Radio altimeter operating area | ≥ 300 m before the threshold, ±60 m of the extended centreline (±30 m with a study); slope changes ≤ 2 %/30 m | precision runways | A14 §3.8 |

## 7. Runway designator numbers

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Number | two digits: the whole number nearest one-tenth of the **magnetic** azimuth of the centreline seen from the approach direction; leading zero for a single digit (e.g. 07) | | A14 §5.2.2.4 |
| 2 parallels | L R | | A14 §5.2.2.4 b) |
| 3 parallels | L C R | | A14 §5.2.2.4 c) |
| 4 parallels | L R L R | one adjacent pair numbered to the nearest tenth, the other to the next nearest | A14 §5.2.2.4 d), §5.2.2.5 |
| 5 parallels | L C R L R or L R L C R | | A14 §5.2.2.4 e) |
| 6 parallels | L C R L C R | | A14 §5.2.2.4 f) |
| Shapes and sizes of the numbers | see markings.md | | A14 §5.2.2, Fig 5-2 |

## 8. Thresholds and declared distances

| Item | Definition or value | Condition | Source ref |
|---|---|---|---|
| Threshold | start of the part of the runway usable for landing | | A14 §1.1 |
| Displaced threshold | a threshold not at the extremity of the runway | | A14 §1.1 |
| TORA | runway length declared available for the ground run of take-off | | A14 §1.1 |
| TODA | TORA + clearway | | A14 §1.1 |
| ASDA | TORA + stopway | | A14 §1.1 |
| LDA | runway length declared available for the landing ground run | | A14 §1.1 |
| No stopway, no clearway, threshold at the extremity | TORA = TODA = ASDA = LDA = runway length | | A14 Att A §3.2, Fig A-1 (A) |
| Clearway / stopway | clearway length added to TODA; stopway length added to ASDA | | A14 Att A §3.3–3.4 |
| Displaced threshold | reduces LDA by the displacement, for approaches to that threshold only; the reciprocal direction is unaffected | | A14 Att A §3.5; 9157-1 §3.4.6 |
| "NU" | runway direction not usable for take-off or landing | | A14 Att A §3.7 |
| Rounding | to the nearest metre or foot | runways for international commercial air transport | A14 §2.8 |
| Siting a threshold over obstacles | count mobile objects within 1200 m of the threshold and ≥ 150 m wide; obstacle-free slope from a displaced threshold ≤ 3.3 % (code 4), ≤ 5 % (code 3) | | A14 Att A §10 |
| Runway end | the end of TORA in that direction (A14 has no separate definition; the take-off climb surface starts at the runway end or clearway end) | interpretation; **no definition found** | A14 Table 4-2 (old), Table 4-15 (new) |
| Declared distances at Indian airports | in each eAIP AD 2.13 (not in this file) | | — |

## Disagreements and changes noticed

- Code letter: pre-2018 = span **or** OMGWS (the more demanding); now span only (Amdt 14, 2018). 9157-2/2005 vs A14.
- Non-instrument code 3 strip half-width and graded width: 75 m before Amendment 18, 55 m after (applicable 27 Nov 2025). CAR follows once the Oct 2025 draft is adopted.
- Code F runway width: 60 m before Amendment 14, 45 m now (shoulders make up 60 m or 75 m overall).
- FAA AC 150/5300-13B (US standard) values were **not checked**.
