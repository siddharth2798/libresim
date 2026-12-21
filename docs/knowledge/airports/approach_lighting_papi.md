# Approach lighting systems and PAPI/APAPI

Scope: approach lighting systems (simple, CAT I, CAT II/III, sequenced flashers, lead-in lights) and visual approach slope indicators (PAPI, APAPI) for building airports in libresim.
Not covered here: runway and taxiway lights, beacons and colours (lighting.md). The PAPI obstacle protection surface is given here because it sets where PAPI units go. The other obstacle limitation surfaces are in the OLS file.
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14, Volume I, *Aerodrome Design and Operations*, 9th edition, July 2022 (applicable 3 Nov 2022), consolidated with Amendment 18. Mirror at the Swiss FOCA (BAZL): https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[AIM]** FAA *Aeronautical Information Manual*, Chapter 2 Section 1: https://www.faa.gov/air_traffic/publications/atpubs/aim_html/chap2_section_1.html (fetched Dec 2026). US system names (ALSF-2, MALSR, SSALR) and lengths come only from here. FAA AC 150/5340-30 was **not read**.
- **[CAR]** DGCA India, CAR Section 4 Series B Part I. **Not retrieved**; numbering assumed to equal A14, unverified.

## 1. Simple approach lighting system (A14 §5.3.4.2–5.3.4.9)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Centreline length | ≥420 m from the threshold, where possible | — | A14 §5.3.4.2 |
| Crossbar | 18 m or 30 m long, at 300 m from the threshold | — | A14 §5.3.4.2 |
| Crossbar gaps either side of the centreline | ≤6 m each (30 m crossbar only); crossbar light spacing of 1–4 m is in use | — | A14 §5.3.4.3 and Note 1 |
| Centreline spacing | 60 m; 30 m where better guidance is wanted | — | A14 §5.3.4.4 |
| Innermost centreline light | 60 m or 30 m from the threshold, matching the spacing | — | A14 §5.3.4.4 |
| Shortened system | to 300 m (keeping the crossbar); if even that is impossible, as far as possible, with each light a ≥3 m barrette | recommended | A14 §5.3.4.5 |
| Optional extra crossbar | at 150 m | when the 300 m crossbar exists | A14 §5.3.4.5 |
| Plane of the lights | as close as possible to the horizontal plane through the threshold; only an ILS/MLS azimuth antenna may stick through it within 60 m of the system centreline | — | A14 §5.3.4.6 |
| Light type | fixed; colour easy to tell apart from other aeronautical lights | — | A14 §5.3.4.7 |
| Coverage | all azimuths (non-instrument) or limited azimuth (non-precision) | recommended | A14 §5.3.4.8–9 |
| FAA non-precision systems | 1 400–1 500 ft long | **FAA** | AIM 2-1-1 |

## 2. Precision approach CAT I system (A14 §5.3.4.10–5.3.4.21)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Centreline length | 900 m, where possible; shorter systems may limit operations | — | A14 §5.3.4.10 and Note |
| Crossbar | 30 m long, at 300 m | — | A14 §5.3.4.10 |
| Crossbar gaps | ≤6 m each side of the centreline | — | A14 §5.3.4.11 |
| Centreline spacing | 30 m; innermost light at 30 m | — | A14 §5.3.4.12 |
| Plane | only an ILS/MLS azimuth antenna may stick through within 60 m of the centreline; it is then marked and lit as an obstacle | — | A14 §5.3.4.13 |
| Colour | fixed variable white (centreline and crossbars) | — | A14 §5.3.4.14 |
| Centreline option a): distance-coded sources | 1 light source per position in the inner 300 m, 2 in the central 300 m, 3 in the outer 300 m | — | A14 §5.3.4.14 a) |
| Centreline option b): barrettes | barrettes ≥4 m long; lights ≤1.5 m apart | — | A14 §5.3.4.14 b), 5.3.4.16 |
| Reduced option | single source or barrette, where serviceability can be shown | — | A14 §5.3.4.15 |
| Sequenced flashers | one per barrette, recommended; flash twice a second, in sequence from the outermost to the innermost; on a separate circuit | barrette option | A14 §5.3.4.17–18 |
| Extra crossbars | at 150 m, 450 m, 600 m and 750 m (plus the one at 300 m) | single-source option a) | A14 §5.3.4.19 |
| Crossbar outer ends | on two lines either parallel to the centreline, or converging to meet the runway centreline 300 m beyond the threshold | extra crossbars | A14 §5.3.4.20 |
| Photometry | App 2 Fig A2-1 (20 000 cd minimum average, white) | — | A14 §5.3.4.21, App 2 |

**"Calvert" vs "ALSF":** Annex 14 does not use either name. In A14 terms, the CAT I option a) (1/2/3 sources plus crossbars at 150/300/450/600/750 m) is the British "Calvert" layout, and option b) (barrettes plus sequenced flashers) is the US-style layout. This naming is a reading of the text, not a source statement. FAA names (AIM 2-1-1): ALSF-1, ALSF-2, SSALR, MALSR. AIM gives precision systems as **2 400–3 000 ft** long. Civil ALSF-2 may run as SSALR when conditions allow. Per-system FAA drawings (AC 150/5340-30) were not read: **not found**.

## 3. Precision approach CAT II and III system (A14 §5.3.4.22–5.3.4.39, Figs 5-14, 5-15)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Centreline length | 900 m where possible | — | A14 §5.3.4.22 |
| Side rows | 2 rows of red barrettes to 270 m from the threshold (Fig 5-14) | — | A14 §5.3.4.22 |
| Side rows, reduced | to 240 m (Fig 5-15) | where serviceability can be shown | A14 §5.3.4.22 |
| Crossbars | at 150 m and 300 m | — | A14 §5.3.4.22 |
| Centreline spacing | 30 m; innermost at 30 m | — | A14 §5.3.4.23 |
| Side-row spacing | as the centreline (first at 30 m); or 60 m (first at 60 m) where serviceability can be shown | — | A14 §5.3.4.24 |
| Side-row gauge (between innermost lights) | 18–22.5 m, preferably 18 m; always equal to the TDZ-light gauge | — | A14 §5.3.4.24 |
| 150 m crossbar | fills the gap between the centreline and the side rows | — | A14 §5.3.4.25 |
| 300 m crossbar | extends 15 m either side of the centreline | — | A14 §5.3.4.26 |
| Extra crossbars | 450 m, 600 m, 750 m | when the centreline beyond 300 m uses 2/3 sources or single sources | A14 §5.3.4.27 |
| Inner 300 m centreline | barrettes, variable white; single sources only where the threshold is displaced ≥300 m; other mixes where serviceability can be shown | — | A14 §5.3.4.30 |
| Centreline beyond 300 m | a barrette; or 2 sources (central 300 m) and 3 sources (outer 300 m); variable white | — | A14 §5.3.4.31 |
| Barrettes | ≥4 m long; lights ≤1.5 m apart | — | A14 §5.3.4.33 |
| Sequenced flashers | recommended on barrettes beyond 300 m; flash twice a second, outermost to innermost | — | A14 §5.3.4.34–35 |
| Side-row barrettes | red; same length and light spacing as TDZ barrettes | — | A14 §5.3.4.36 |
| Crossbar lights | fixed variable white; ≤2.7 m apart | — | A14 §5.3.4.37 |
| Red intensity | compatible with the white | — | A14 §5.3.4.38 |
| Related spacings in Fig 5-14 | threshold lights ≤3.0 m apart; runway edge lights ≤60 m; runway centreline lights 15 m; TDZ barrettes 3.0–4.5 m long on a 30 m or 60 m pitch | — | A14 Fig 5-14 |
| Photometry | App 2 Figs A2-1 (white, 20 000 cd) and A2-2 (red side row, 5 000 cd) | — | A14 §5.3.4.39 |

## 4. Other approach aids

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Runway lead-in lighting | groups ≤ about 1 600 m apart, each able to be seen from the one before | recommended | A14 §5.3.7.2 |
| Lead-in light groups | ≥3 flashing lights (line or cluster), white, flashing in sequence toward the runway where practicable | recommended | A14 §5.3.7.4–6 |
| Runway threshold identification lights | flashing white, 60–120 /min, about 10 m outside each edge line | — | A14 §5.3.8.2–3 |
| FAA runway end identifier lights (REIL) | (AIM 2-1-3; values not extracted) | **FAA** | AIM 2-1-3 |
| Circling guidance lights | A14 §5.3.6 (values not extracted) | — | not extracted |

## 5. PAPI and APAPI (A14 §5.3.5.24–5.3.5.41, Figs 5-19, 5-20)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Which system | PAPI, T-VASIS or AT-VASIS | code 3/4 | A14 §5.3.5.3 |
| Which system | PAPI or APAPI | code 1/2 | A14 §5.3.5.5 |
| T-VASIS, AT-VASIS | no longer recommended as standard from 1 Jan 2020 | — | A14 §5.3.5.4 |
| PAPI units | 4, in a wing bar, equally spaced, on the left side of the runway (unless impracticable) | — | A14 §5.3.5.24 |
| Second wing bar | allowed on the right side, for roll guidance | — | A14 §5.3.5.24 Note, 5.3.5.41 |
| APAPI units | 2, on the left side | — | A14 §5.3.5.25 |
| PAPI on slope | 2 red (nearest the runway) + 2 white | — | A14 §5.3.5.26 a) |
| PAPI slightly high / high | 1 red + 3 white / 4 white | — | A14 §5.3.5.26 b) |
| PAPI slightly low / low | 3 red + 1 white / 4 red | — | A14 §5.3.5.26 c) |
| APAPI on slope / high / low | 1 red + 1 white / 2 white / 2 red | — | A14 §5.3.5.27 |
| Red-to-white transition | within 3′ of arc, seen from ≥300 m | — | A14 §5.3.5.30 |
| Red at full intensity | y ≤0.320 | — | A14 §5.3.5.31 |
| Elevation adjustment | lower edge of white settable anywhere from 1°30′ to at least 4°30′ | — | A14 §5.3.5.34 |
| With an ILS | siting and angles match the ILS glide path as closely as possible | — | A14 §5.3.5.37 |
| Obstacle clearance | a pilot seeing 1 white + 3 red (PAPI) or 1 white + 1 red (APAPI) clears all objects by a safe margin | — | A14 §5.3.5.38–39 |
| Unit settings for a 3° slope (PAPI) | A 2°30′, B 2°50′, C 3°10′, D 3°30′ (A = unit nearest the runway); slope = (B + C)/2 | — | A14 Fig 5-20 |
| Same, with a 30′ on-course sector | 2°25′, 2°45′, 3°15′, 3°35′ | — | A14 Fig 5-20 |
| APAPI settings, 3° | A 2°45′, B 3°15′; slope = (A + B)/2 | — | A14 Fig 5-20 |
| FAA PAPI | 2 or 4 units; visible about 5 mi by day and 20 mi by night; obstacle clearance ±10° of the centreline out to 3.4 NM | **FAA** | AIM 2-1-2 |
| FAA VASI | obstacle clearance ±10° to 4 NM; 3-bar upper glide path 1/4° higher | **FAA** | AIM 2-1-2 |

### 5.1 PAPI/APAPI siting (A14 Fig 5-19)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Inner PAPI unit to runway edge | 15 m (±1 m) | — | A14 Fig 5-19 |
| PAPI unit spacing | 9 m (±1 m) | — | A14 Fig 5-19 |
| PAPI, reduced | 6 m (±1 m) spacing; inner unit ≥10 m (±1 m) from the edge | code 1/2 | A14 Fig 5-19 |
| APAPI | inner unit 10 m (±1 m) from the edge; units 6 m (±1 m) apart | — | A14 Fig 5-19 |
| APAPI, if a PAPI may follow | 9 m spacing, 15 m from the edge | — | A14 Fig 5-19 |
| Height difference between units | ≤5 cm | — | A14 Fig 5-19 |
| Lateral slope of the unit line | ≤1.25 % | — | A14 Fig 5-19 |
| Distance D1 from the threshold (no ILS) | chosen so the wheels clear the threshold by the Table 5-2 amount at the lowest on-slope signal | — | A14 Fig 5-19 |
| Distance D1 (with ILS) | equals the distance to the ILS glide-path origin, plus a correction of (eye-to-antenna height difference) × cot(slope angle) | — | A14 Fig 5-19 |

### 5.2 Wheel clearance over the threshold (A14 Table 5-2)

| Eye-to-wheel height (approach) | Desired clearance | Minimum clearance | Source ref |
|---|---|---|---|
| <3 m | 6 m | 3 m (1.5 m on runways mainly for light non-turbojet aeroplanes) | A14 Table 5-2, fn e |
| 3 to <5 m | 9 m | 4 m | A14 Table 5-2 |
| 5 to <8 m | 9 m | 5 m | A14 Table 5-2 |
| 8 to <14 m | 9 m | 6 m | A14 Table 5-2 |

The most demanding aeroplane that regularly uses the runway sets the group (fn a). The minimum figures need an aeronautical study (fn c).

### 5.3 PAPI obstacle protection surface (OPS) (A14 Table 5-3, §5.3.5.42–5.3.5.46)

| Item | Non-instrument code 1 / 2 / 3 / 4 | Instrument code 1 / 2 / 3 / 4 | Source ref |
|---|---|---|---|
| Inner edge length | 60 / 80 / 150 / 150 m | 150 / 150 / 300 / 300 m | A14 Table 5-3 |
| Distance from the PAPI | D1+30 / D1+60 / D1+60 / D1+60 m | D1+60 m all | A14 Table 5-3 |
| Divergence each side | 10 % | 15 % | A14 Table 5-3 |
| Length | 7 500 / 7 500 / 15 000 / 15 000 m | 7 500 / 7 500 / 15 000 / 15 000 m | A14 Table 5-3 |
| Slope, PAPI | – / A−0.57° / A−0.57° / A−0.57° | A−0.57° all | A14 Table 5-3 |
| Slope, APAPI | A−0.9° / A−0.9° / – / – | A−0.9° / A−0.9° / – / – | A14 Table 5-3 |
| Slope, T-VASIS and AT-VASIS | – / 1.9° / 1.9° / 1.9° | – / 1.9° / 1.9° / 1.9° | A14 Table 5-3 |

"A" is the setting angle of unit A in Fig 5-20. The OPS starts at the PAPI's position, so moving the PAPI moves the OPS (fn e). If an aeronautical study finds an object above the OPS that matters, A14 requires one or more remedies (§5.3.5.46): remove the object; raise the approach slope; narrow the azimuth spread; turn the system axis by ≤5°; or move the system upwind of the threshold.

### 5.4 PAPI intensity (A14 App 2 Fig A2-23)

| Item | Value | Condition | Source ref |
|---|---|---|---|
| PAPI red, minimum | 4 000 / 7 000 / 10 000 / 15 000 cd (the figure gives 4 values) | — | A14 Fig A2-23 |
| APAPI red, minimum | 1 500 / 2 500 / 3 500 / 5 000 cd | — | A14 Fig A2-23 |
| White | 2 to 6.5 × the red | — | A14 Fig A2-23 notes |

## 6. Gaps and disagreements
- FAA ALSF-2, MALSR and SSALR layouts (light counts, spacing): not read (AC 150/5340-30 not retrieved). Only the AIM's 2 400–3 000 ft and 1 400–1 500 ft lengths are given.
- Which approach system each Indian runway uses (e.g. VABB, VAPO): not part of this file; see the per-airport files or the AIP.
- Number of approach-light intensity steps: not found in A14.
