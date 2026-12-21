# Aerodrome markings: values for drawing runways, taxiways and aprons

Scope: the paint on runways, taxiways and aprons: colours, shapes, dimensions and spacing, for building airports in libresim.
Not covered: lights (lighting.md, approach_lighting_papi.md), signs (signs.md), and strip, OLS or geometry widths (other files in this folder).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14, Volume I, *Aerodrome Design and Operations*, 9th edition, July 2022 (applicable 3 Nov 2022), consolidated with Amendment 18. Mirror at the Swiss FOCA (BAZL): https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source. The references below are to this edition's paragraph, figure and table numbers. The 8th edition (2018) was not checked, so paragraph numbers may differ from that edition.
- **[CAR]** DGCA India, CAR Section 4 Series B Part I, *Aerodrome Design and Operations*. A search snippet says it is Issue II of 26 Aug 2015, Revision 7 effective 13 Sep 2022. **The CAR itself was not retrieved.** It is understood to follow Annex 14 paragraph numbering, but that is unverified. Treat every "CAR" reference below as "probably the same paragraph number; not checked".
- **[AIM]** FAA *Aeronautical Information Manual*, Chapter 2, Section 3 (markings) was **not read**. Only Chapter 2 Section 1 (lighting) was read, for lighting.md. FAA marking values are not included.
- **[IN-WP]** Secondary, and only a search snippet: an India working paper to ICAO A40 proposes a fixed threshold-stripe width and spacing of 1.6 m instead of about 1.8 m (icao.int/filebrowser/download/76275 returned 403; not read).

Note on text extraction: the A14 threshold-stripe table extracts from the PDF as "14/16/18/12/16". A rendered image of the page shows the real values are 4/6/8/12/16.

## 1. Colours and general rules

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Runway markings | white | all runways | A14 §5.2.1.4 |
| Black outline around runway markings | optional, improves conspicuity | light-coloured pavement | A14 §5.2.1.4 Note 1 |
| Solid paint vs longitudinal stripes | either is allowed; stripes reduce the slipperiness of large areas | — | A14 §5.2.1.4 Note 3 |
| Taxiway, turn-pad and stand markings | yellow | — | A14 §5.2.1.5 |
| Apron safety lines | a conspicuous colour that contrasts with the stand markings | — | A14 §5.2.1.6 |
| Night use | reflective materials recommended | — | A14 §5.2.1.7 |
| Where runways intersect | show the markings of the more important runway; the other runway's markings are interrupted (side stripe may continue) | precision > non-precision > non-instrument | A14 §5.2.1.1–5.2.1.3 |
| Taxiway markings at a runway | interrupted; runway markings take precedence | — | A14 §5.2.1.3 |
| Paint luminance factor β (minimum) | white 0.75; yellow 0.45; red 0.07; orange 0.20; green 0.10; black ≤0.03 | D65 illuminant, 45° light, viewed perpendicular | A14 App 1 §3.2 |
| Unserviceability markings | black on orange | — | A14 §7.4.1.4 |

## 2. Runway designation (A14 §5.2.2, Figs 5-2, 5-3)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Number | 2 digits: magnetic azimuth ÷ 10, rounded to the nearest whole number, with a leading zero (e.g. 09) | — | A14 §5.2.2.4 |
| Parallel runways, 2 | L, R | — | A14 §5.2.2.5 |
| Parallel runways, 3 | L, C, R | — | A14 §5.2.2.5 |
| Parallel runways, 4 | L, R, L, R (two numbers) | — | A14 §5.2.2.5 |
| Parallel runways, 5 | L, C, R, L, R or L, R, L, C, R | — | A14 §5.2.2.5 |
| Parallel runways, 6 | L, C, R, L, C, R | — | A14 §5.2.2.5 |
| Character height | 9.0 m (minimum) | all digits and letters | A14 Fig 5-3 |
| Digit width | 3.0 m; "4" is 3.9 m; "7" is 3.5 m | — | A14 Fig 5-3 |
| Stroke width | horizontal strokes 1.5 m; vertical strokes 0.8 m; "1" has a 0.3 m serif | — | A14 Fig 5-3 |
| Pair "10" | 6.0 m overall, 2.2 m from the 1 to the 0 | example | A14 Fig 5-3 |
| Pair "11" | 5.6 m overall, 3.8 m between the strokes | example | A14 Fig 5-3 |
| Letters L, R, C | 3.0 m wide; L stroke 0.8 m; R split 3.8 / 5.2 m; C split 2.1 / 4.8 / 2.1 m | — | A14 Fig 5-3 |
| Position | gap of 12 m after the threshold stripes, then the 9 m number, then 12 m to the start of the centreline | not pattern C | A14 Fig 5-2 |
| Number plus letter | number 9 m, gap 6 m, letter 9 m (the letter is nearer the threshold) | parallel runways | A14 Fig 5-2 |
| Number inside the threshold stripes (pattern C) | characters larger; 22.5 m gap in the stripes | optional | A14 §5.2.2.6, Fig 5-2 |
| α (offset in Fig 5-2) | about 1.8 m | — | A14 Fig 5-2 |
| Size | form and minimum size as Fig 5-3; larger when placed inside the threshold marking | — | A14 §5.2.2.6 |

## 3. Threshold (A14 §5.2.4)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Start of stripes | 6 m from the threshold | — | A14 §5.2.4.3 |
| Stripes: runway 18 m wide | 4 | — | A14 §5.2.4.4 |
| Stripes: runway 23 m wide | 6 | — | A14 §5.2.4.4 |
| Stripes: runway 30 m wide | 8 | — | A14 §5.2.4.4 |
| Stripes: runway 45 m wide | 12 | — | A14 §5.2.4.4 |
| Stripes: runway 60 m wide | 16 | — | A14 §5.2.4.4 |
| Pattern C instead | allowed | non-precision and non-instrument runways ≥45 m wide | A14 §5.2.4.4 |
| Lateral extent | to within 3 m of the runway edge, or 27 m from the centreline, whichever is smaller | — | A14 §5.2.4.5 |
| Stripe length | ≥30 m | — | A14 §5.2.4.5 |
| Stripe width | about 1.80 m | — | A14 §5.2.4.5 |
| Stripe spacing | about 1.80 m | — | A14 §5.2.4.5 |
| Centre gap | double spacing at the centre line | stripes continue across the runway | A14 §5.2.4.5 |
| Centre gap with the number inside | 22.5 m; at least 3 stripes each side | number inside the stripes | A14 §5.2.4.5 |
| India proposal | fixed 1.6 m width and spacing | **secondary** (search snippet only, not adopted as far as found) | IN-WP |
| Transverse stripe | recommended | displaced threshold, or threshold not square to the centreline | A14 §5.2.4.6 |
| Transverse stripe width | ≥1.80 m | — | A14 §5.2.4.7 |

## 4. Displaced threshold, pre-threshold area, blast pad

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Arrows before the threshold | required | permanently displaced threshold | A14 §5.2.4.8 |
| Arrow length h | ≥10 m (arrowhead) | — | A14 Fig 5-4 |
| Arrow cycle | 50 m: 30 m arrow then 20 m gap | — | A14 Fig 5-4 |
| Arrow width | about w/2 | w = stripe-module width (fig) | A14 Fig 5-4 |
| Temporary displacement | markings before the threshold obscured; centreline turned into arrows; temporary transverse bar ≥1.2 m wide, with h/12 and h/3 proportions in the figure | temporary | A14 §5.2.4.9, Fig 5-4 |
| Area before the threshold unusable | use closed markings instead | — | A14 §5.2.4.9 Note 2 |
| Pre-threshold chevrons | recommended where the paved area before the threshold is >60 m long and not suitable for normal use by aircraft | — | A14 §7.3.1 |
| Chevron direction | pointing toward the runway | — | A14 §7.3.2, Fig 7-3 |
| Chevron colour | conspicuous and contrasting with the runway markings; preferably yellow | — | A14 §7.3.3 |
| Chevron stroke width | ≥0.9 m overall | — | A14 §7.3.3 |
| Chevron geometry | 45° chevrons on a 30 m pitch; other figure dimensions 15 m, 7.5 m max, 1.5 m max | figure | A14 Fig 7-3 |
| Blast pad (paved area <60 m) | no separate marking value found | — | not found |

## 5. Centreline, aiming point, touchdown zone, side stripe

### 5.1 Runway centreline (A14 §5.2.3)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Stripe plus gap | 50–75 m | — | A14 §5.2.3.3 |
| Stripe length | ≥ the gap, and ≥30 m | — | A14 §5.2.3.3 |
| Width | ≥0.90 m | CAT II/III precision | A14 §5.2.3.4 |
| Width | ≥0.45 m | non-precision code 3/4; CAT I | A14 §5.2.3.4 |
| Width | ≥0.30 m | non-precision code 1/2; non-instrument | A14 §5.2.3.4 |
| Example drawn | 30 m stripe, 20 m gap | — | A14 Fig 5-2 |

### 5.2 Aiming point (A14 §5.2.5, Table 5-1)

Required on paved instrument runways of code 2–4. Recommended on non-instrument code 3/4 and instrument code 1 (§5.2.5.1–2). The start distance is a minimum. Where a visual approach slope indicator is installed, the marking starts at the indicator's slope origin (§5.2.5.3). It is made of two conspicuous stripes (§5.2.5.4).

| LDA (landing distance available) | <800 m | 800 to <1 200 m | 1 200 to <2 400 m | ≥2 400 m | Source ref |
|---|---|---|---|---|---|
| Start, from threshold | 150 m | 250 m | 300 m | 400 m | A14 Table 5-1 |
| Stripe length | 30–45 m | 30–45 m | 45–60 m | 45–60 m | A14 Table 5-1 |
| Stripe width | 4 m | 6 m | 6–10 m | 6–10 m | A14 Table 5-1 |
| Lateral gap between inner edges | 6 m | 9 m | 18–22.5 m | 18–22.5 m | A14 Table 5-1 (fn b: may vary to reduce rubber build-up; fn c: from OMGWS) |

India (secondary, search snippet only): an APAC 2025 working paper discusses aiming-point markings on 30 m wide runways. It was not read.

### 5.3 Touchdown zone (TDZ) (A14 §5.2.6)

Required on precision runways of code 2–4. Recommended on non-precision and non-instrument runways of code 3/4 (§5.2.6.1–2).

| LDA, or distance between thresholds | Pairs of markings | Source ref |
|---|---|---|
| <900 m | 1 | A14 §5.2.6.3 |
| 900 to <1 200 m | 2 | A14 §5.2.6.3 |
| 1 200 to <1 500 m | 3 | A14 §5.2.6.3 |
| 1 500 to <2 400 m | 4 | A14 §5.2.6.3 |
| ≥2 400 m | 6 | A14 §5.2.6.3 |

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Pattern A | one block per side, ≥22.5 m long × 3 m wide | — | A14 §5.2.6.4 |
| Pattern B (distance-coded) | stripes ≥22.5 m × 1.8 m with 1.5 m gaps; the number of stripes in each pair falls with distance, per the drawing (count per pair not extracted from the figure) | — | A14 §5.2.6.4, Fig 5-5(B) |
| Lateral spacing | same as the aiming point | — | A14 §5.2.6.4 |
| Pair positions | every 150 m from the threshold | — | A14 §5.2.6.4 |
| Pairs that are dropped | any pair within 50 m of the aiming point | — | A14 §5.2.6.4 |
| Extra pair | 150 m beyond the start of the aiming point | non-precision code 2 | A14 §5.2.6.5 |
| Worked example | LDA ≥2 400 m: aiming point at 400 m; TDZ pairs at 150, 300, 600, 750, 900 m (450 m dropped); spacing 18 or 22.5 m | — | A14 Fig 5-5 |

### 5.4 Side stripe (A14 §5.2.7)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Required | where the runway edge does not contrast with the shoulders or terrain | — | A14 §5.2.7.1 |
| Recommended | on all precision approach runways | — | A14 §5.2.7.2 |
| Position | two stripes, outer edge of each about on the runway edge; or 30 m from the centreline | runway >60 m wide | A14 §5.2.7.3 |
| Width | ≥0.9 m | runway ≥30 m wide | A14 §5.2.7.5 |
| Width | ≥0.45 m | runway <30 m wide | A14 §5.2.7.5 |
| At a turn pad | continued along the turn pad | — | A14 §5.2.7.4 |

### 5.5 Runway end
No separate runway-end paint marking was found in A14. The end is shown by the threshold and designation markings of the opposite direction, plus the red end lights. Status: **not found as a separate marking**.

## 6. Taxiway and turn-pad lines

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Taxiway centreline | required | code 3/4 | A14 §5.2.8.1 |
| Taxiway centreline | recommended | code 1/2 | A14 §5.2.8.2 |
| Width, continuous | ≥15 cm | — | A14 §5.2.8.10 |
| On a curve | keeps a constant distance from the outside edge | — | A14 §5.2.8.6 |
| Exit lead-in | runs parallel to the runway centreline for ≥60 m beyond the tangency point | code 3/4 | A14 §5.2.8.7 |
| Exit lead-in | ≥30 m beyond the tangency point | code 1/2 | A14 §5.2.8.7 |
| Enhanced centreline | recommended; where used, at every taxiway/runway intersection | — | A14 §5.2.8.4–5 |
| Enhanced centreline extent | up to 47 m from the pattern A holding line, on the side away from the runway | — | A14 §5.2.8.9 a), Fig 5-7 |
| Enhanced centreline dashes | 3 m long, 1 m gaps; dash width 15 cm; centreline itself 15–30 cm | — | A14 Fig 5-7(a) |
| Black background behind enhanced line | 7.5–15 cm | light pavement | A14 Fig 5-7(a) |
| Break at a crossed holding line | 0.9 m either side; then continues for ≥3 dashes or to 47 m | — | A14 §5.2.8.9, Fig 5-7 |
| Break at a taxiway intersection | 1.5 m either side | — | A14 Fig 5-7 |
| Converging lines | inner dash ≥3 m | — | A14 Fig 5-7 |
| Holding positions <94 m apart (facing each other) | marking runs over the whole distance between them | — | A14 Fig 5-7 |
| Turn-pad line | curve meets the runway centreline at ≤30° | — | A14 §5.2.9.2 |
| Turn-pad line parallel to runway centreline | ≥60 m beyond the tangency point | code 3/4 | A14 §5.2.9.3 |
| Turn-pad line parallel to runway centreline | ≥30 m beyond the tangency point | code 1/2 | A14 §5.2.9.3 |
| Turn-pad nose-wheel steering angle | ≤45° | design | A14 §5.2.9.5 |
| Turn-pad line width | ≥15 cm, continuous | — | A14 §5.2.9.7 |
| Taxiway edge (taxi side stripe) | pair of 15 cm lines, 15 cm apart, taxiway colour (yellow) | edge does not contrast with non-load-bearing surface | A14 §7.2.3 |
| Taxiway edge marking as a separate standard | **not found**; A14 covers it only as the taxi side stripe | — | A14 §7.2 |
| VOR checkpoint | 6 m circle with a 15 cm line; optional 6 m direction line with arrow; preferably white | — | A14 §5.2.12.4–6 |

## 7. Runway-holding and intermediate holding positions (A14 §5.2.10–5.2.11, Fig 5-8)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Pattern A | non-instrument, non-precision and take-off runways; a single holding position at a precision runway; the nearest of two or three at a precision runway | — | A14 §5.2.10.2–5.2.10.3 |
| Pattern B | the farther holding positions where there are two or three at a precision runway | — | A14 §5.2.10.3 |
| A2 / B2 before 2026 | recommended where more conspicuity is needed | — | A14 §5.2.10.7 |
| Pattern A1 | 4 lines and 3 spaces, each 0.15 m: total depth 1.05 m | valid until 26 Nov 2026 | A14 §5.2.10.5, Fig 5-8 |
| Pattern A2 | 4 lines and 3 spaces, each 0.30 m: total depth 2.10 m | the only A form from 26 Nov 2026 | A14 §5.2.10.5–6, Fig 5-8 |
| Pattern B1 | 2 lines of 0.30 m with a 0.60 m space: total 1.2 m | valid until 26 Nov 2026 | A14 Fig 5-8 |
| Pattern B2 | 2 lines of 0.30 m with a 1.50 m space: total 2.10 m | the only B form from 26 Nov 2026 | A14 Fig 5-8 |
| Dash length | 0.9 m; B dash period 3.0 m | dashed lines of A and B | A14 Fig 5-8 |
| Dashed side faces | the runway | — | A14 Fig 5-8 |
| CAT II / CAT III text on pattern B | at each end and at ≤45 m intervals; letters ≥1.8 m high; ≤0.9 m beyond the line | pattern B >60 m long | A14 §5.2.10.8 |
| Runway/runway intersection | pattern A2, square to the centreline of the runway that is part of a standard taxi route | — | A14 §5.2.10.9 |
| Intermediate holding position | a single broken line. Fig 5-6 shows 0.15 m, 0.3 m and 0.9 m beside it, but the text extraction cannot tell which is dash, gap or width (the page render was not checked) | — | A14 §5.2.11.5, Fig 5-6 |
| Intermediate holding vs stop bar | coincides with the stop bar or intermediate holding position lights, where provided | taxiway/taxiway intersection | A14 §5.2.11.3 |
| Distance from the runway centreline | in the runways/taxiways file (A14 Table 3-2) | — | out of scope |

**Change in Amendment 18:** A1 and B1 stop being valid on 26 Nov 2026. A simulation set after that date should draw only A2 and B2.

## 8. Mandatory instruction and information markings (A14 §5.2.16–5.2.17, App 3)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Mandatory marking used | where a sign is impracticable; or as an extra on taxiways >60 m wide | — | A14 §5.2.16.1–2 |
| Placement | across the taxiway, centred on the centreline, on the holding side of the holding line | OMGWS <9 m | A14 §5.2.16.3, Fig 5-10(A) |
| Placement | both sides of the centreline, on the holding side | OMGWS 9 to <15 m | A14 §5.2.16.4, Fig 5-10(B) |
| Distance from holding line or centreline | ≥1 m to the nearest edge of the marking | both cases | A14 §5.2.16.3–4 |
| On a runway | not used, unless operationally needed | — | A14 §5.2.16.5 |
| Colour | white on red; "NO ENTRY" variant | — | A14 §5.2.16.6–7 |
| Border | white or black | where contrast is poor | A14 §5.2.16.8 |
| Character height | 4 m | OMGWS 6 to <15 m | A14 §5.2.16.9 |
| Character height | 2 m | OMGWS <6 m | A14 §5.2.16.9 |
| Red background | rectangular; extends ≥0.5 m beyond the inscription | — | A14 §5.2.16.10 |
| Information marking, replacing or adding to a location sign | yellow on black | — | A14 §5.2.17.6 a) |
| Information marking, replacing or adding to a direction or destination sign | black on yellow | — | A14 §5.2.17.6 b) |
| Information marking border | where contrast is poor | — | A14 §5.2.17.7 |
| Information marking characters | 4 m | — | A14 §5.2.17.8 |
| Character form | paint characters are 2.5× vertical stretches of sign characters | — | A14 App 3 |
| Example | "10" painted 4 000 mm high: spacing 384 mm | — | A14 App 3 |

## 9. Stands, apron safety lines, road-holding

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Lead-in, turning and lead-out lines | ≥15 cm wide, continuous; where stand markings are superimposed, continuous for the most demanding aircraft and broken for others | — | A14 §5.2.13.6 |
| Stand identification | in the lead-in line, a little after its start (e.g. "2A-B747") | — | A14 §5.2.13.4 |
| Turn bar | ≥6 m long × ≥15 cm wide, with an arrowhead; square to the lead-in line, abeam the left pilot position | — | A14 §5.2.13.9 |
| Alignment bar | on the aircraft's extended centreline when parked; ≥15 cm wide | — | A14 §5.2.13.11 |
| Stop line | ≥6 m long × ≥15 cm wide; square to the alignment bar, abeam the left pilot position | — | A14 §5.2.13.12 |
| Apron safety lines | wing-tip clearance and service-road lines; continuous, ≥10 cm wide | — | A14 §5.2.14.3–4 |
| Road-holding position marking | at every road entrance to a runway, across the road at the holding position; follows local road traffic rules | — | A14 §5.2.15.1–3 |

## 10. Closed areas (A14 §7.1)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Closed runway | X at each end, plus more so that the gap between them is ≤300 m | — | A14 §7.1.2.3 |
| Closed runway colour | white | — | A14 §7.1.2.4 |
| Runway X size | 36 m long, 14.5 m spread, 1.8 m stroke | figure | A14 Fig 7-1 |
| Closed taxiway | yellow X; 9 m arms, 1.5 m stroke, 3.75 m (figure) | — | A14 §7.1.3.4, Fig 7-1 |
| Closed-area lights | across a closed entrance, at ≤3 m spacing (unserviceability lights) | — | A14 §7.1.1.3 |
| Lighted closed-runway X | on the centreline near each end; flashing variable white, 1 s on / 1 s off; reverts to steady if flashing fails; ≥5 lights per branch | — | A14 §7.1.4.2–7.1.4.5, Table 7-1 |
| Lighted X spacing | 5 lights → 1.5 m; 7 lights → 1.0 m; 9 lights → 0.8 m | — | A14 Table 7-1 |

## 11. Things not found
- A separate runway-end marking: not found in A14.
- Blast-pad marking other than pre-threshold chevrons: not found.
- The CAR Sec 4 Series B Part I text and any differences from A14: **not retrieved**. Paragraph numbers are assumed equal and are unverified.
- FAA marking dimensions (AIM 2-3, AC 150/5340-1): not read.
