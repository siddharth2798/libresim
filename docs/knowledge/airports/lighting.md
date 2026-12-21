# Aerodrome lighting: runway, taxiway, apron, beacons, intensities, colours

Scope: the lights on and around runways, taxiways and aprons (positions, spacing, colours, intensities, flash rates), plus beacons and light chromaticity, for building airports in libresim.
Not covered here: approach lighting systems and PAPI/APAPI (approach_lighting_papi.md); paint (markings.md); signs (signs.md).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14, Volume I, *Aerodrome Design and Operations*, 9th edition, July 2022 (applicable 3 Nov 2022), consolidated with Amendment 18. Mirror at the Swiss FOCA (BAZL): https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source. References are to this edition's paragraphs, figures, appendices (App 1 colours, App 2 photometry) and Attachment A.
- **[AIM]** FAA *Aeronautical Information Manual*, Chapter 2 Section 1, "Airport Lighting Aids": https://www.faa.gov/air_traffic/publications/atpubs/aim_html/chap2_section_1.html (fetched Dec 2026). US practice; used only for comparison, and for pilot-controlled intensity steps, which A14 does not give.
- **[CAR]** DGCA India, CAR Section 4 Series B Part I. **Not retrieved.** It is understood to follow A14 paragraph numbering; unverified.

## 1. General

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Elevated runway, stopway and taxiway lights | frangible, low enough to clear propellers and engine pods | — | A14 §5.3.1.6 |
| Elevated approach lights | frangible, except where >300 m from the threshold, where only the top 12 m need be frangible | — | A14 §5.3.1.4 |
| Inset light interface temperature | ≤160 °C over 10 min of exposure | recommended | A14 §5.3.1.8 |
| Separate intensity controls | approach, runway edge, threshold, end, centreline, TDZ, taxiway centreline | high-intensity systems | A14 §5.3.1.10 |
| Main-beam uniformity | maximum ≤3 × minimum inside the main-beam ellipse or rectangle | App 2 figures | A14 §5.3.1.11–12 |
| Lights for daytime use | need ≥2 000–3 000 cd; approach lights about 20 000 cd desirable | guidance | A14 Att A §15.1 |
| Dark clear night | about 100 cd (approach) and 50 cd (runway edge) found suitable | guidance | A14 Att A §15.1 |
| Fog | little gain above 2 000–3 000 cd at night | guidance | A14 Att A §15.2 |
| Ground lights that could be confused with aerodrome lights | shield or extinguish within: 4 500 m before the threshold and beyond the end × 750 m each side (instrument code 4); 3 000 m (code 2/3); the approach area (code 1 and non-instrument) | recommended | A14 §5.3.1.3 |
| Laser-free flight zone (LFFZ) | ≤50 nW/cm²; up to 600 m above runway level; 3 700 m and 5 600 m figure dimensions; 9 300 m and 1 500 m for multiple runways | guidance | A14 §5.3.1.2, Figs 5-11 to 5-13 |
| Laser-critical flight zone (LCFZ) | ≤5 µW/cm²; 18 500 m radius from the aerodrome reference point (ARP); band labelled 2 400 m above ground | guidance | A14 Figs 5-11 to 5-13 |
| Laser-sensitive flight zone (LSFZ) | ≤100 µW/cm² | guidance | A14 Figs 5-11 to 5-13 |

## 2. Runway lights

| Item | Value | Condition | Source ref |
|---|---|---|---|
| **Edge lights**: position | along the declared runway edges, or ≤3 m outside them | — | A14 §5.3.9.4 |
| Edge light spacing | ≤60 m; opposite lights on a line square to the axis | instrument runway | A14 §5.3.9.6 |
| Edge light spacing | ≤100 m | non-instrument runway | A14 §5.3.9.6 |
| Edge light colour | fixed, variable white | — | A14 §5.3.9.7 |
| Edge lights before a displaced threshold | red toward the approach | — | A14 §5.3.9.7 a) |
| Edge-light caution zone | yellow over the last 600 m or one third of the runway, whichever is less (at the end away from the take-off start); optional ("may"); not limited to instrument runways | ICAO | A14 §5.3.9.7 b) |
| Edge-light caution zone | yellow over the last 2 000 ft or half the runway, whichever is less | **FAA**, instrument runways | AIM 2-1-4 |
| Edge light intensity | ≥50 cd up to 15° elevation; may be 25 cd where there is no extraneous lighting | — | A14 §5.3.9.9 |
| Edge light photometry | App 2 Figs A2-9 / A2-10 | precision runways | A14 §5.3.9.10 |
| **Threshold lights**: number | ≥6 | non-instrument and non-precision | A14 §5.3.10.4 a) |
| Threshold lights | at least as many as 3 m spacing between the edge rows would need | CAT I | A14 §5.3.10.4 b) |
| Threshold lights | uniform, ≤3 m apart between the edge rows | CAT II/III | A14 §5.3.10.4 c) |
| Threshold light layout | equal spacing; or two symmetrical groups with a gap equal to the TDZ gauge (or ≤ half the edge-row separation) | a), b) cases | A14 §5.3.10.5 |
| Threshold light position | at or ≤3 m outside the runway extremity; across the runway at a displaced threshold | — | A14 §5.3.10.2–3 |
| Threshold and wing bar colour | fixed unidirectional green toward the approach | — | A14 §5.3.10.9 |
| **Wing bars** | ≥5 lights each side, extending ≥10 m outward, square to the edge-light line; the innermost light is in the edge-light line | — | A14 §5.3.10.8 |
| Wing bars required | non-instrument and non-precision runways with a displaced threshold where threshold lights are needed but not provided | — | A14 §5.3.10.7 |
| Wing bars recommended | precision runways, for added conspicuity | — | A14 §5.3.10.6 |
| **End lights** | ≥6, across the runway as near the end as possible (≤3 m outside) | recommended count | A14 §5.3.11.2–3 |
| End light spacing | ≤6 m (except the gap between the two innermost) | CAT III | A14 §5.3.11.3 |
| End light colour | fixed unidirectional red toward the runway | — | A14 §5.3.11.4 |
| **Runway threshold identification lights** | flashing white, 60–120 flashes/min; about 10 m outside each edge line | — | A14 §5.3.8 |
| **Centreline lights** required | CAT II/III; take-off below about 400 m RVR | — | A14 §5.3.12.1, 5.3.12.3 |
| Centreline lights recommended | CAT I, especially where the edge-light width is >50 m | — | A14 §5.3.12.2 |
| Centreline offset | ≤60 cm to one side, where needed | — | A14 §5.3.12.5 |
| Centreline spacing | about 15 m; about 30 m if serviceability is shown and RVR ≥300 m; existing 7.5 m systems may remain | — | A14 §5.3.12.5 |
| Centreline colour | variable white up to 900 m from the end; alternate red and white from 900 m to 300 m; red over the last 300 m | runway ≥1 800 m | A14 §5.3.12.7 |
| Centreline colour, short runway | alternate red and white from the midpoint of the landing length to 300 m from the end | runway <1 800 m | A14 §5.3.12.7 |
| Centreline (FAA RCLS) | 50 ft spacing; white, then alternate red/white for the last 3 000 → 1 000 ft, red for the last 1 000 ft | **FAA** | AIM 2-1-5 |
| Take-off guidance before a displaced threshold | approach lights, centreline lights, or barrettes ≥3 m long every 30 m | recommended | A14 §5.3.12.6, Fig 5-23 |
| **TDZ lights** required | CAT II/III | — | A14 §5.3.13.1 |
| TDZ extent | 900 m from the threshold; to the midpoint if the runway is <1 800 m | — | A14 §5.3.13.2 |
| TDZ layout | pairs of barrettes, symmetrical, lateral gauge equal to the TDZ marking; every 30 m or 60 m | — | A14 §5.3.13.2 |
| TDZ barrette | ≥3 lights ≤1.5 m apart; barrette 3–4.5 m long | — | A14 §5.3.13.3–4 |
| TDZ colour | fixed unidirectional variable white | — | A14 §5.3.13.5 |
| TDZ (FAA TDZL) | from 100 ft to 3 000 ft, or to the midpoint | **FAA** | AIM 2-1-5 |
| **Simple TDZ lights** | one pair each side, 0.3 m beyond the upwind edge of the last TDZ marking; lights ≤1.5 m apart; variable white | approach angle >3.5° or overrun risk | A14 §5.3.14.1–4 |
| **Rapid exit taxiway indicator lights (RETILs)** | yellow, unidirectional; 3 lights at 300 m, 2 at 200 m, 1 at 100 m before the exit tangency point; offset 2 m from the centreline, 2 m apart; separate circuit | recommended | A14 §5.3.15, Fig 5-25 |
| **Stopway lights** | full length in two rows in line with the edge lights, plus across the end (≤3 m beyond); fixed red toward the runway | stopway used at night | A14 §5.3.16.1–3 |

## 3. Taxiway lights

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Centreline lights required | RVR <300 m | — | A14 §5.3.17.1 |
| Centreline colour | green | taxiways other than exits | A14 §5.3.17.6 |
| Exit taxiway centreline | alternate green and yellow from near the runway centreline to the edge of the ILS critical/sensitive area or the inner transitional surface (whichever is farther); green after that; first light green, last of the coded section yellow | — | A14 §5.3.17.7, Fig 5-26 |
| Lead-on (toward a runway) | same green/yellow coding recommended | — | A14 §5.3.17.8 |
| Offset | ≤30 cm from the marking | — | A14 §5.3.17.12 |
| Straight spacing | ≤30 m; ≤60 m where weather allows; ≤15 m for RVR <300 m | — | A14 §5.3.17.13 |
| Curve spacing, RVR <300 m | ≤15 m; ≤7.5 m on curves of radius <400 m, extending 60 m before and after the curve | — | A14 §5.3.17.15 |
| Curve spacing, RVR ≥300 m | radius ≤400 m → 7.5 m; 401–899 m → 15 m; ≥900 m → 30 m | Note 1 | A14 §5.3.17.15 Note 1 |
| Rapid exit taxiway | start ≥60 m before the curve; keep ≥60 cm from runway centreline lights; ≤15 m spacing (≤30 m without runway centreline lights) | — | A14 §5.3.17.16–17, Fig 5-27 |
| Other exit taxiways | start where the marking curves off; first light ≥60 cm from runway centreline lights; ≤7.5 m spacing | — | A14 §5.3.17.18–19 |
| On a runway used as a taxi route | ≤15 m spacing | RVR <300 m | A14 §5.3.17.20 |
| **Edge lights** | blue, fixed; visible up to ≥75° elevation | — | A14 §5.3.18.7 |
| Edge light spacing | ≤60 m on straights; closer on curves | — | A14 §5.3.18.3 |
| Edge lights, turn pad | ≤30 m | — | A14 §5.3.18.5 |
| Edge light position | at the edge, or ≤3 m outside | — | A14 §5.3.18.6 |
| Edge light intensity | ≥2 cd from 0° to 6°; ≥0.2 cd from 6° to 75° | — | A14 §5.3.18.8 |
| **Turn-pad lights** | green, unidirectional; ≤15 m straight, ≤7.5 m on curves | — | A14 §5.3.19.4–6 |
| **Stop bars** required | each runway-holding position for RVR <550 m (unless procedures or other aids prevent incursions) | — | A14 §5.3.20.1 |
| Stop bars: only one lit | per taxiway/runway intersection | — | A14 §5.3.20.2 |
| Stop bar lights | red, ≤3 m apart across the taxiway, unidirectional toward the runway | — | A14 §5.3.20.5, 5.3.20.7 |
| Stop bar elevated pair | at each end; ≥3 m from the taxiway edge | recommended | A14 §5.3.20.4, 5.3.20.6 |
| Stop bar circuit | centreline lights beyond it off for ≥90 m when lit; interlocked (bar off ⇔ lead-on lights on) | — | A14 §5.3.20.12 c), d) |
| FAA stop bars | used below 1 200 ft RVR | **FAA** | AIM 2-1-10 |
| **Intermediate holding position lights** | 3 fixed unidirectional yellow lights, 1.5 m apart, 0.3 m before the marking | RVR <300 m where there is no stop bar | A14 §5.3.21.1–4 |
| FAA clearance bar | 3 yellow lights | **FAA** | AIM 2-1-10 |
| **De-icing pad exit lights** | yellow, in-pavement, 6 m apart, 0.3 m inside the marking | — | A14 §5.3.22.2–3 |
| **Runway guard lights**, configuration A, required | RVR <550 m with no stop bar; 550–1 200 m with heavy traffic | — | A14 §5.3.23.1 |
| Configuration A | two pairs of elevated yellow lights, one pair each side of the taxiway, alternating | — | A14 §5.3.23.5, 5.3.23.7, 5.3.23.17 |
| Configuration B | in-pavement yellow lights 3 m apart across the taxiway; adjacent lights alternate | — | A14 §5.3.23.6, 5.3.23.9, 5.3.23.18 |
| Guard light rate | 30–60 cycles/min | — | A14 §5.3.23.19 |
| **No-entry bar** | red, ≤3 m apart, across an exit-only taxiway; centreline lights beyond not visible from the runway side | recommended | A14 §5.3.29.1–9 |
| **Road-holding position light** | at road crossings for RVR <300 m; 1.5 m (±0.5 m) from the road edge; red/green traffic light, or flashing red at 30–60 /min | — | A14 §5.3.28.1–7 |
| **Runway status lights (RWSL)**: runway entrance lights (RELs) | offset 0.6 m from the taxiway centreline, from 0.6 m before the holding position; ≥5 units 3.8–15.2 m apart; on within 2 s | where provided | A14 §5.3.30 |
| RWSL: take-off hold lights (THLs) | 1.8 m either side of the runway centreline; from 115 m beyond the start of the runway, every 30 m, over ≥450 m | where provided | A14 §5.3.30 |
| FAA THLs | extend 1 500 ft from a point 375 ft past the threshold | **FAA** | AIM 2-1-6 |

## 4. Apron and stands

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Stand floodlighting, horizontal | average ≥20 lux; average:minimum ≤4:1 | recommended | A14 §5.3.24.4 |
| Stand floodlighting, vertical | ≥20 lux at 2 m height | recommended | A14 §5.3.24.4 |
| Other apron areas | 50 % of the stand average; ratio ≤4:1 | recommended | A14 §5.3.24.4 |
| Floodlight colour | must not distort the colours used for aircraft and surface markings | — | A14 §5.3.24.3 |
| Stand guidance lights | fixed yellow along lead-in, turning and lead-out lines; red at the stop position | — | A14 §5.3.27.3, 5.3.27.5 |
| Docking guidance colour | green = on centreline / may proceed; red = off line / stop | — | A14 §5.3.25.12, 5.3.25.19 |
| Advanced docking guidance (A-VDGS) | closure distance and rate from ≥15 m before the stop | — | A14 §5.3.26.12 |

## 5. Beacons

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Aerodrome beacon | white flashes only, or coloured alternating with white | — | A14 §5.3.3.6 |
| Aerodrome beacon rate | 20–30 flashes/min in total | ICAO | A14 §5.3.3.6 |
| Aerodrome beacon rate | 24–30 flashes/min (airport); 30–45 (heliport) | **FAA** | AIM 2-1-9 |
| Beacon colour | green (land aerodrome); yellow (water aerodrome) | coloured flashes | A14 §5.3.3.6 |
| Beacon colour | white/green = land; white/yellow = water; military = two quick white flashes between greens | **FAA** | AIM 2-1-9 |
| Beacon coverage | all azimuths; from ≤1° elevation upward | — | A14 §5.3.3.7 |
| Beacon intensity | ≥2 000 cd effective; up to 10× where background lighting is high | — | A14 §5.3.3.7 |
| Identification beacon | flashing green (land), flashing yellow (water); Morse code | — | A14 §5.3.3.12–13 |
| Morse speed | 6–8 words/min; dots 0.15–0.2 s | recommended | A14 §5.3.3.14 |

## 6. Intensity steps

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Number of intensity steps | **not found** in A14 (it says only "suitable intensity control"; details in Doc 9157 Part 4, not read) | ICAO | A14 §5.3.1.10, Att A §15.3 |
| High-intensity runway edge lights (HIRL) | 5 steps | **FAA** | AIM 2-1-4 |
| Medium-intensity runway edge lights (MIRL) | 3 steps | **FAA** | AIM 2-1-4 |
| Pilot-controlled lighting | 7 clicks within 5 s = high; 5 = medium; 3 = low; lights stay on 15 min | **FAA** | AIM 2-1-8 |
| RWSL brightness | 5 levels | **FAA** | AIM 2-1-6 |
| Indian practice (steps, pilot-controlled lighting) | **not found** | India | — |

## 7. Minimum main-beam intensities (A14 Appendix 2)

| Light | Minimum average main beam | Ratio to edge light (=1.0), collective note 4 | Source ref |
|---|---|---|---|
| Approach centreline and crossbars | 20 000 cd, white | 2.0–3.0 | A14 App 2 Fig A2-1 |
| Approach side row | 5 000 cd, red | 0.5–1.0 | A14 App 2 Fig A2-2 |
| Threshold | 10 000 cd, green | 1.0–1.5 | A14 App 2 Fig A2-3 |
| Wing bar | 10 000 cd, green | — | A14 App 2 Fig A2-4 |
| TDZ | 5 000 cd, white | 0.5–1.0 | A14 App 2 Fig A2-5 |
| Runway centreline, 30 m spacing | 5 000 cd | 0.5–1.0 | A14 App 2 Fig A2-6 |
| Runway centreline, 15 m spacing | 5 000 cd (CAT III) / 2 500 cd (CAT I/II) | 0.5–1.0 (CAT III) / 0.25–0.5 (CAT I/II) | A14 App 2 Fig A2-7 |
| Runway end | 2 500 cd, red | 0.25–0.5 | A14 App 2 Fig A2-8 |
| Runway edge (45 m runway) | 10 000 cd, white | 1.0 (reference); 1.0–1.5 | A14 App 2 Figs A2-9/A2-10 |
| Taxiway centreline, RVR <300 m | 200 cd minimum average (lights on curves toed in 15.75°) | — | A14 App 2 Figs A2-12/A2-13 |
| Taxiway centreline, RVR ≥300 m | 20 cd minimum average | — | A14 App 2 Figs A2-15/A2-16 |
| Enhanced rapid-exit centreline lights | 4× the taxiway figure (800 cd) | — | A14 App 2 collective notes |
| Runway entrance lights (RELs) | 2× | — | A14 App 2 collective notes |
| In service | never below 50 % of the figure values | maintenance | A14 App 2 collective notes |
| Design range | approach to about 150 m RVR; take-off to about 100 m RVR | beam coverage | A14 App 2 collective notes |
| Crossbar lights >22.5 m from the centreline | toed in 2° | — | A14 App 2 Fig A2-1 |
| Approach main-beam vertical coverage | 0–11° near the threshold, rising to 2.5–13.5° beyond 641 m | — | A14 App 2 Fig A2-1 |

## 8. Colours (CIE 1931 chromaticity, A14 Appendix 1)

Boundary lines of each colour region. The edges are listed; the region is the area they enclose.

| Colour | Filament (incandescent) boundaries | LED boundaries | Source ref |
|---|---|---|---|
| Red | purple: y = 0.980 − x; yellow: y = 0.335 (0.320 for VASIS and PAPI) | same as filament | A14 App 1 §2.1.1 a), 2.3.1 a) |
| Yellow | red: y = 0.382; white: y = 0.790 − 0.667x; green: y = x − 0.120 | y = 0.387; y = 0.980 − x; y = 0.727x + 0.054 | A14 App 1 §2.1.1, 2.3.1 |
| Green | yellow: x = 0.360 − 0.080y; white: x = 0.650y; blue: y = 0.390 − 0.171x | x = 0.310; x = 0.625y − 0.041; y = 0.400 | A14 App 1 §2.1.1, 2.3.1 |
| Blue | green: y = 0.805x + 0.065; white: y = 0.400 − x; purple: x = 0.600y + 0.133 | y = 1.141x − 0.037; white boundary printed as "y = 0.400 – y" (a misprint in the source); x = 0.134 + 0.590y | A14 App 1 §2.1.1, 2.3.1 |
| White | x = 0.500; x = 0.285; y = 0.440 and y = 0.150 + 0.640x; y = 0.050 + 0.750x and y = 0.382 | x = 0.440; x = 0.320; y = 0.150 + 0.643x; y = 0.050 + 0.757x | A14 App 1 §2.1.1, 2.3.1 |
| Variable white | yellow boundary x = 0.255 + 0.750y and y = 0.790 − 0.667x; other boundaries as white | same as LED white | A14 App 1 §2.1.1 f), 2.3.1 f) |
| Green for colour-deficient observers | yellow: y = 0.726 − 0.726x; white: x = 0.650y (filament) or 0.625y − 0.041 (LED); blue: y = 0.390 − 0.171x (filament) or y = 0.400 (LED) | recommended | A14 App 1 §2.1.2, 2.3.2 |
| Exit-taxiway yellow | y ≤0.40 recommended | green/yellow coded lights | A14 App 1 §2.2.2 |
| Variable white beside yellow | yellow x ≥ white x + 0.050 | recommended | A14 App 1 §2.2.3 |

For rendering in sRGB: Annex 14 gives no sRGB values. Pick a point inside each region and convert it. That is a design choice, not a source value.

## 9. Disagreements and gaps
- Edge-light caution zone: ICAO "may" show yellow over 600 m or one third (any runway); FAA requires yellow on instrument runways over 2 000 ft or one half.
- Beacon rate: ICAO 20–30 /min; FAA 24–30 /min.
- Centreline colour coding: ICAO 900 m / 300 m; FAA 3 000 ft / 1 000 ft (914 m / 305 m). Nearly the same.
- Intensity step counts and Indian pilot-controlled lighting: not found in primary ICAO or Indian sources.
- CAR Sec 4 Series B Part I lighting chapters: not retrieved.
