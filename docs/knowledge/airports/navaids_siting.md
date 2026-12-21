# Siting of navaids, PAPI, wind indicators, beacons, met sensors, ARFF, and frangibility

Scope: where navigation and support equipment stands around a runway, and how far from it: ILS localizer and glide path, DME and VOR, PAPI/APAPI and the MEHT, the wind direction indicator, the aerodrome beacon, met sensors, apron floodlights, ATC tower, the rescue and firefighting (ARFF) station, and which of these must be frangible.
Not covered: lighting intensities and colours (lighting files), signs, markings.
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14 Vol I, 9th ed. July 2022, consolidated with Amendment 18. https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[9157-6]** ICAO Doc 9157 Part 6, *Frangibility*, 1st ed. 2006. https://www.bazl.admin.ch/dam/en/sd-web/zkIk22uaKQd2/icao_doc_9157_aerodromedesignmanual-part6.pdf. ICAO guidance.
- **[9157-4]** ICAO Doc 9157 Part 4, *Visual Aids*, 5th ed. 2021. https://www.bazl.admin.ch/dam/en/sd-web/xXpEcvJZxI1S/icao_doc_9157_aerodromedesignmanual-part4.pdf
- **[A10]** ICAO Annex 10 Vol I, Attachment C (ILS siting, critical and sensitive areas). **Not obtained.** Every ILS area dimension that would come from it is "not found".
- **[WP-BCN]** Wikipedia, "Aerodrome beacon" (https://en.wikipedia.org/wiki/Aerodrome_beacon), citing the FAA AIM. **Secondary**; used only for the military beacon pattern. The FAA AIM page (faa.gov, AIM Ch 2 Sec 1) returned HTTP 403 and was not read.
- The CAR (DGCA Sec 4 Ser B Pt I) follows A14 paragraph numbers (see runways_strips.md). The current text of its Chapter 5 and 9 was **not retrieved**.

## 1. ILS, DME, VOR

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Localizer antenna | on the extended centreline beyond the far (stop) end of the runway | preferred site | 9157-6 §2.1.7 |
| Localizer typical distance | about 300 m beyond the runway end (given as the "typical location" for jet blast loads) | guidance | 9157-6 §4.9.25 |
| Localizer transmitter housing (not frangible) | never inside the RESA or its extension within 300 m of the runway end | | 9157-6 §2.2.6, §4.9.31 c) |
| Localizer antenna array within 300 m of the end | must be frangible, or moved beyond 300 m | | 9157-6 §2.2.3, §2.2.8 |
| RESA and the localizer | the RESA should extend as far as the localizer if practicable (the first upstanding obstacle) | | A14 Att A §9.1 |
| Glide path antenna, lateral offset | ≥ 120 m from the runway centreline | | 9157-6 §2.1.8, §2.2.6 |
| Glide path, longitudinal position | chosen so the ILS reference datum is as close as possible to the nominal **15 m** above the threshold | | 9157-6 §2.1.8 (it refers to Annex 10 Vol I Ch 3 and Att C) |
| Glide path transmitter housing | outside the runway strip where practicable; ≥ 120 m from the centreline | | 9157-6 §2.2.6 |
| Glide path tower | frangibility applied as far as practicable given its mass; the 3000 kg aircraft impact criterion is kept for the localizer | | 9157-6 §4.9.31 a)–b) |
| ILS critical and sensitive areas: dimensions | **not found** (Annex 10 Vol I Att C not obtained) | | A10 |
| ILS areas and holding positions | holding positions and taxiways must keep aircraft out of the ILS critical and sensitive areas; holding distance may need increasing | | A14 §3.12.9, Table 3-2 note b, §3.9.7 Note 2 |
| Old guidance on holding for CAT III | increase "of the order of 50 m" | pre-2018 | 9157-2/2005 Table 2-1 note b (see taxiways_aprons.md) |
| DME siting | **not found** (often co-located with the glide path; not confirmed by a source read) | | — |
| VOR siting | **not found** | | — |

## 2. PAPI and APAPI

| Item | Value | Condition | Source ref |
|---|---|---|---|
| PAPI | wing bar of 4 sharp-transition units | | A14 §5.3.5.24 |
| APAPI | wing bar of 2 units | | A14 §5.3.5.25 |
| Side | left side of the runway unless impracticable | | A14 §5.3.5.24–5.3.5.25 |
| Signals (PAPI) | on slope: the 2 units nearest the runway red, the 2 outer white; slightly high 1 red 3 white; high all white; slightly low 3 red 1 white; low all red | | A14 §5.3.5.26 |
| Mounting | as low as possible, frangible, appearing as a horizontal line | | A14 §5.3.5.28 |
| Lateral layout | inner unit 15 m (±1 m) from the runway edge; units 9 m (±1 m) apart | basic configuration | A14 Fig 5-19 |
| Lateral layout, small runways | 6 m apart, inner unit ≥ 10 m from the edge | code 1 or 2 | A14 Fig 5-19 notes |
| APAPI layout | 2 units 6 m apart, inner unit 10 m from the edge (or 9 m apart with the inner unit at 15 m) | | A14 Fig 5-19 |
| Unit height tolerance | ≤ 5 cm difference between units; lateral gradient ≤ 1.25 % | | A14 Fig 5-19 notes |
| General spread from the runway edge | light units between 15 m and 42 m from the edge | T-VASIS and PAPI, guidance | 9157-6 §2.1.4 |
| Distance D1 from the threshold, no ILS | set so that the pilot seeing the lowest on-slope signal (angle B; APAPI angle A) has the Table 5-2 wheel clearance over the threshold | | A14 §5.3.5.38–5.3.5.39, Fig 5-19 |
| D1 with ILS | the visual slope matches the ILS glide path as closely as possible: D1 = distance threshold → GP origin + (average eye-to-antenna height × cot of the approach angle) | | A14 §5.3.5.37, Fig 5-19 notes |
| Red/white transition | within 3′ of arc at ≥ 300 m | | A14 §5.3.5.30 |
| Elevation adjustment range | 1°30′ to at least 4°30′ above horizontal | | A14 §5.3.5.34 |
| Setting angles, 3° PAPI | A 2°30′, B 2°50′, C 3°10′, D 3°30′. A is the unit farthest from the runway (lowest setting); B is the third unit from the runway | | A14 Fig 5-20; §2.12 e) |
| 3° PAPI with a 30′ on-course sector | 2°25′, 2°45′, 3°15′, 3°35′ | | A14 Fig 5-20 |
| 3° APAPI | A 2°45′, B 3°15′ | | A14 Fig 5-20 |
| Nominal approach slope | PAPI (B + C)/2; APAPI (A + B)/2 | | A14 Fig 5-20 |
| MEHT published (minimum eye height over the threshold of the on-slope signal) | PAPI: setting angle of the third unit from the runway (B) minus 2′; APAPI: the unit farther from the runway (A) minus 2′ | | A14 §2.12 e) |
| Both sides (roll guidance) | corresponding units set at the same angle | | A14 §5.3.5.41 |

### Table 5-2, wheel clearance over the threshold (A14 Table 5-2)

| Eye-to-wheel height in approach configuration | Desired wheel clearance | Minimum wheel clearance |
|---|---|---|
| < 3 m | 6 m | 3 m (1.5 m allowed for runways used mainly by light non-turbojet aircraft) |
| 3 m to < 5 m | 9 m | 4 m |
| 5 m to < 8 m | 9 m | 5 m |
| 8 m to < 14 m | 9 m | 6 m |

### PAPI obstacle protection surface (OPS), A14 Table 5-3 (§5.3.5.42–5.3.5.46)

| Dimension | NI code 1 | NI 2 | NI 3 | NI 4 | Instr 1 | Instr 2 | Instr 3 | Instr 4 |
|---|---|---|---|---|---|---|---|---|
| Inner edge length | 60 m | 80 m | 150 m | 150 m | 150 m | 150 m | 300 m | 300 m |
| Distance from the PAPI unit position | D1 + 30 m | D1 + 60 m | D1 + 60 m | D1 + 60 m | D1 + 60 m | D1 + 60 m | D1 + 60 m | D1 + 60 m |
| Divergence (each side) | 10 % | 10 % | 10 % | 10 % | 15 % | 15 % | 15 % | 15 % |
| Total length | 7500 m | 7500 m | 15 000 m | 15 000 m | 7500 m | 7500 m | 15 000 m | 15 000 m |
| Slope | PAPI: A − 0.57°; APAPI: A − 0.9°; T-VASIS 1.9° | | | | | | | |

If an object penetrates the OPS: remove it, raise the slope, restrict the beam in azimuth, displace the system axis up to 5°, or move the system upwind (A14 §5.3.5.46).

## 3. Wind direction indicator, landing T

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Number | ≥ 1 per aerodrome | | A14 §5.1.1.1 |
| Location | visible from aircraft in flight and on the movement area; free of air disturbance from nearby objects | | A14 §5.1.1.2; 9157-6 §2.1.6 (may be outside the strip and RESA areas) |
| Shape | truncated fabric cone, length ≥ 3.6 m, large-end diameter ≥ 0.9 m | | A14 §5.1.1.3 |
| Visibility | clear indication of wind direction and a general idea of speed, from ≥ 300 m | | A14 §5.1.1.3 |
| Colour | one colour, preferably white or orange; or two colours in 5 alternating bands, darker colour at both ends: orange/white, red/white or black/white | | A14 §5.1.1.3 |
| Marker band around it | circle 15 m in diameter, band 1.2 m wide, preferably white | at least one indicator | A14 §5.1.1.4 |
| Night | at least one indicator lit | night use | A14 §5.1.1.5 |
| Frangibility | support must be frangible | | 9157-6 §1.3.6, §5.2.20 |
| Landing direction indicator (landing T) | 4 m × 0.4 m arms (shape and size in Fig 5-1) | where provided | A14 §5.1.2, Fig 5-1 |

## 4. Aerodrome beacon

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Required | at night if aircraft navigate mainly visually, visibility is often reduced, or the aerodrome is hard to find because of lights or terrain | | A14 §5.3.3.3 |
| Location | on or next to the aerodrome, low background lighting; not shielded in important directions; must not dazzle a landing pilot | | A14 §5.3.3.4–5.3.3.5 |
| Flashes | coloured alternating with white, or white only; 20–30 flashes per minute in total | | A14 §5.3.3.6 |
| Colour | green at land aerodromes; yellow at water aerodromes | | A14 §5.3.3.6 |
| Coverage and intensity | all azimuths; from ≤ 1° elevation upward; effective intensity ≥ 2000 cd (up to 10× where the background is bright) | | A14 §5.3.3.7 and Note |
| Identification beacon | flashing green (land) / yellow (water), Morse code at 6–8 words per minute | night use, aerodrome hard to identify | A14 §5.3.3.8–5.3.3.14 |
| Military aerodromes | **not in Annex 14**. US practice: white and green, with two quick white flashes between the green (white-white-green) | secondary source only | WP-BCN (citing FAA AIM) |
| Indian military beacon practice | **not found** | | — |

## 5. Met sensors (siting guidance)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Anemometer height | representative of 6–10 m above the runway; mast 6–10 m | | 9157-6 §2.1.12 |
| Anemometer location | normally outside the strip, below the transitional surface and outside taxiway strips; if inside a precision-runway strip, normally ≥ 60 m from the centreline and not penetrating the inner transitional surface or OFZ; frangible approach-light towers may carry it | | 9157-6 §2.1.12 |
| Ceilometer | precision runways: automatic, near the middle marker; otherwise in the strip but not penetrating the OFZ; NPA or non-instrument runways: outside the strip; height rarely > 1.5 m | | 9157-6 §2.1.13 |
| Transmissometer (RVR) | units on pylons about 1.5–4.5 m high; baseline 10–200 m; up to 3 sets per runway; ≤ 120 m from the centreline (so inside the strip), rarely < 60 m | | 9157-6 §2.1.14 |
| Forward-scatter meters | must be frangible (same test regime as wind indicators and transmissometers) | | 9157-6 §1.3.6, §5.2.20 |
| WMO / Annex 3 siting rules | **not checked** | | — |

## 6. Apron floodlighting, ATC tower

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Floodlighting needed | on aprons, de-icing facilities and isolated parking positions used at night | | A14 §5.3.24.1 |
| Arrangement | each stand lit from two or more directions to reduce shadows; minimise glare for pilots, controllers and ground staff | | A14 §5.3.24.2; 9157-4 §14.4.1 c) |
| Illuminance (stands) | average horizontal ≥ 20 lux, uniformity (average/minimum) ≤ 4:1; average vertical ≥ 20 lux at 2 m height in relevant directions | | A14 §5.3.24.4 |
| Illuminance (other apron areas) | 50 % of the stand values | | A14 §5.3.24.4 |
| Mast height (glare) | mounting height ≥ 2 × the highest pilot eye height of aircraft using the apron | guidance | 9157-4 §14.3.8 a), Fig 14-6 |
| Mast height (obstacles) | within the Chapter 4 obstacle surfaces; masts must not block the tower's view | | 9157-4 §14.4.1 a)–b) |
| ATC tower siting criteria (height, line of sight) | **not found** in the sources read (not in Annex 14). Only the 9157-4 rule above about not blocking the tower's view | | — |

## 7. Rescue and firefighting (ARFF)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Category by aircraft (overall length / max fuselage width) | 1: < 9 m / 2 m; 2: 9–<12 / 2; 3: 12–<18 / 3; 4: 18–<24 / 4; 5: 24–<28 / 4; 6: 28–<39 / 5; 7: 39–<49 / 5; 8: 49–<61 / 7; 9: 61–<76 / 7; 10: 76–<90 / 8 m | | A14 Table 9-1 |
| Vehicles (minimum) | 1 for categories 1–5; 2 for 6–7; 3 for 8–10 | | A14 §9.2.40 |
| Response time | ≤ 3 min to any point of each operational runway (Standard); 2 min recommended; ≤ 3 min to any other part of the movement area (Rec.); in optimum conditions (daytime, good visibility, no precipitation, dry route) | measured from the initial call to the first vehicle in position to apply foam at ≥ 50 % of the Table 9-2 rate | A14 §9.2.26–9.2.28 and Notes 1–2 |
| Following vehicles | ≤ 4 min (Std) / ≤ 3 min (Rec.) | | A14 §9.2.30–9.2.31 |
| Fire station | direct access to the runway with the fewest turns; satellite stations where one station cannot meet the response time | | A14 §9.2.36–9.2.37 |
| Link to the tower | discrete communication system and an alerting system | | A14 §9.2.38–9.2.39 |
| Emergency access roads | ready access to approach areas up to 1000 m from the threshold, or at least within the aerodrome boundary; surfaced where within 90 m of a runway; edge markers about every 10 m where the road is hard to see | | A14 §9.2.33–9.2.35 |
| Station building size and look | **not found** (Doc 9137 Part 1 not read) | | — |

## 8. Frangibility: what, where

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Equipment that must be frangible and as low as possible | any air-navigation equipment that must stand on a runway strip, RESA, taxiway strip (or within Table 3-1 column 11), or on a clearway where it would endanger aircraft in the air | | A14 §9.10; 9157-6 §1.3.3 |
| Precision runways | also anything within 240 m of the strip end and within 60 m (code 3–4) / 45 m (code 1–2) of the extended centreline, and anything penetrating the inner approach, inner transitional or balked landing surface | | A14 §9.10; 9157-6 §1.3.4 |
| Lists of such equipment | elevated runway, taxiway and stopway lights; approach lights; PAPI and VASIS; signs and markers; wind direction indicators; ILS localizer, glide path and monitor antennas; MLS; radar reflectors; anemometers; ceilometers; transmissometers; forward-scatter meters; fencing | | 9157-6 §1.3.6 |
| Approach lights beyond 300 m from the threshold | only the top 12 m of a taller structure must be frangible; only the part above surrounding non-frangible objects | | A14 §5.3.1.4; 9157-6 §1.3.2 |
| Overrun area | most overrun accidents end within 300 m of the runway end: everything there should be frangible and low mass | | 9157-6 §2.2.3 |
| Graded strip | most run-off aircraft stop within the graded strip: everything in it should be frangible | | 9157-6 §2.2.3 |
| Signs | frangible; break-away under the specified jet-blast wind pressure | | A14 §5.4.1.3; 9157-6 §4.9.5 |
| Fences | cannot be frangible but should be segmented; a light frangible fence is used between frangible approach-light towers or around ILS critical areas | | 9157-6 §3.1.11–3.1.12 |
| Test impact | designed against a 3000 kg aircraft; full-scale tests at 140, 80 and 50 km/h | | 9157-6 §4.9.31, §6.3 |
