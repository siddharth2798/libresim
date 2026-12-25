# Cessna 172S — dimensions, weights, balance, fuel

Primary source unless noted: **[IM]** Cessna *Model 172S NAV III Information Manual* 172SIMAUS-03 (original 25 Feb 2005,
Rev 3 12 Oct 2006; it reproduces POH 172SPHAUS-04, serials 172S9810 and on). Page refs are the manual's own
(section-page). Full list of documents: SOURCES.md.

Scope note: the sim's C172 is the steam-gauge 172S (KX-155 radios). The only 172S manual obtained is the NAV III (G1000)
edition. Airframe, engine, weights and performance are the same model and type certificate (FAA TCDS 3A12); the panel,
the electrical system (standby battery, two buses) and the gauge markings differ. Where a number is NAV III only, it says so.
The Nav I/II manual (172S8001–172S10431) could not be fetched (file too large for the fetch tool; other mirrors refused).

Second pass (Dec 2026): shape and exterior are in c172_exterior.md, new sources in SOURCES_c172_2.md; lines changed say so.

## Dimensions ([IM] Fig 1-1, pp. 1-3/1-4; Section 1 Specifications)

| Item | Value | Source |
|---|---|---|
| Wing span (with strobes) | 36 ft 1 in (11.00 m) | [IM] Fig 1-1 sheet 1 |
| Length | 27 ft 2 in (8.28 m) | [IM] Fig 1-1 sheet 2 |
| Height (max; a parked aircraft is lower, see c172_exterior.md) | 8 ft 11 in (2.72 m) | [IM] Fig 1-1 sheet 2 |
| Horizontal tail span | 11 ft 4 in (3.45 m) | [IM] Fig 1-1 sheet 1 |
| Wing area | 174 ft² (16.17 m²) | [IM] Fig 1-1 note |
| Wheelbase | 65 in (1.65 m) | [IM] Fig 1-1 note |
| Propeller ground clearance | 11¼ in | [IM] Fig 1-1 note |
| Propeller diameter | 76 in max, 75 in min | [IM] Fig 1-1 ("76" MAX"); Section 1 Propeller |
| Minimum turning radius, pivot point to outboard wingtip | 27 ft 5½ in (8.37 m) | [IM] Fig 1-1 note |
| Normal ground attitude | nose strut about 2 in extended, wings level | [IM] Fig 1-1 note |

Derived check (not in the manual): with the nose wheel castored to 30° (the limit with differential braking, see
c172_systems.md) the turn centre lies on the main-axle line 65 / tan 30° = 112.6 in (2.86 m) from the centreline; plus the
5.50 m half span gives 8.36 m to the outboard tip — the published 27 ft 5½ in. So the published radius *is* the 30° castor
pivot geometry.

Wing loading 14.7 lb/ft², power loading 14.2 lb/hp ([IM] Section 1).

## Weights ([IM] Section 1 and Section 2 Weight Limits)

| Item | Normal category | Utility category |
|---|---|---|
| Max ramp weight | 2,558 lb (1,160 kg) | 2,208 lb |
| Max take-off weight | 2,550 lb (1,157 kg) | 2,200 lb |
| Max landing weight | 2,550 lb | 2,200 lb |
| Standard empty weight | 1,663 lb (754 kg) | |
| Max useful load | 895 lb | 545 lb |
| Baggage area A (FS 82–108) | 120 lb | |
| Baggage area B (FS 108–142) | 50 lb | |
| Baggage A + B combined | 120 lb | |

Sample loading ([IM] Section 6, sample problem): basic empty 1,642 lb, moment 62.6 kin·lb (arm ≈ 38.1 in). A real
aircraft's empty weight is on its own weight-and-balance record; 1,642–1,700 lb is the usual range for the model
(1,663 standard).

## Centre of gravity ([IM] Section 2 Center of Gravity Limits, Section 6 envelope)

Datum: lower portion of the front face of the firewall. Arms in inches aft of datum.

| Category | Forward limit | Aft limit |
|---|---|---|
| Normal | 35.0 in at 1,950 lb or less, straight line to 41.0 in at 2,550 lb | 47.3 in at all weights |
| Utility | 35.0 in at 1,950 lb or less, straight line to 37.5 in at 2,200 lb | 40.5 in at all weights |

Mean aerodynamic chord 58.8 in, its leading edge at 25.9 in (added Dec 2026, see c172_exterior.md). So 35.0 in is 15 % and 47.3 in is
36 % of the chord (derived).

Other published empty weights: 1,641 lb standard empty (2015 specification, units 172S11662 on), 1,680 lb basic empty (2024 card).

## Loading stations ([IM] Fig 6-5 Loading Arrangements; sample loading)

| Item | Arm | Range |
|---|---|---|
| Pilot and front passenger | 37 in | 34–46 in (seat travel) |
| Rear passengers | 73 in | |
| Baggage area A | 95 in | 82–108 in |
| Baggage area B | 123 in | 108–142 in |
| Fuel (usable) | 48.0 in | |
| Fuel (unusable, 18 lb; FAA 3A12) | 46.0 in | |

## Fuel ([IM] Section 1, Section 2 Fuel Limitations, Section 7 Fuel System)

| Item | Value |
|---|---|
| Total capacity | 56.0 US gal (28.0 per tank) |
| Usable | 53.0 gal (26.5 per tank) |
| Unusable | 3.0 gal (1.5 per tank) |
| Reduced fill (filler indicator tab) | 17.5 gal usable per tank |
| Fuel grade | 100LL (blue) or 100 (green) |
| Weight for planning | 6.0 lb/gal |
| Take-off and landing | selector BOTH |
| Max slip / skid with one tank dry | 30 s |
| Quantity indication | reads up to about 24 gal per tank (sensor limit); LOW FUEL annunciation below about 5 gal for more than 60 s (steam panel too, [R-IM] Sec 7) |

## Inertia

Not found in any Cessna document. The sim's inertias (ixx 1285, iyy 1825, izz 2667 kg·m²) come from the JSBSim c172p model
(`config.json`); no primary source to compare.

## Sim values (read, for the audit; see FINDINGS.md)

`game/aircraft/c172/config.json`: wing 16.165 m², span 10.91 m (tip contacts), empty 754.3 kg (1,663 lb) at x 0.968 m
(38.1 in; both corrected since the first pass), pilot 36 in, rear seats 70 in, baggage 95 in, tanks at 56 in with 76.2 kg capacity each (28 gal at
2.72 kg/gal, corrected), unusable 4.08 kg per tank (1.5 gal — correct), propeller 1.905 m (75 in).
`game/aircraft/c172/aircraft.json`: MTOW 1,157 kg (correct), cg_envelope polygons (correct), datum_note admits the fuel
and rear-seat arms differ from the book.
