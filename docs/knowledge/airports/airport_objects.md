# Objects on and around an airport: what may stand where, fences, buildings, wildlife, lights

Scope: which objects may stand in the runway strip, RESA, clearway, taxiway strip and approach area, and how high; fences and perimeter roads; blast fences, floodlight masts, hangars, terminals, fuel farm, ARFF station; wildlife rules; ground lights that endanger or confuse pilots; and a checklist of objects a sim airport needs to look believable.
Not covered: surface dimensions (obstacle_surfaces.md), navaid siting distances (navaids_siting.md), Indian height rules (india_height_rules.md).
Every number has a reference. "not found" means no primary source was found; nothing was filled in from memory.

## Sources used

- **[A14]** ICAO Annex 14 Vol I, 9th ed. July 2022, consolidated with Amendment 18. https://www.bazl.admin.ch/dam/en/sd-web/PzvzqQpFptul/an14_v1_cons.pdf. Primary source.
- **[9157-6]** ICAO Doc 9157 Part 6, *Frangibility*, 1st ed. 2006. https://www.bazl.admin.ch/dam/en/sd-web/zkIk22uaKQd2/icao_doc_9157_aerodromedesignmanual-part6.pdf
- **[9157-4]** ICAO Doc 9157 Part 4, *Visual Aids*, 5th ed. 2021. https://www.bazl.admin.ch/dam/en/sd-web/xXpEcvJZxI1S/icao_doc_9157_aerodromedesignmanual-part4.pdf
- **[9157-2]** ICAO Doc 9157 Part 2, 5th ed. 2020 (Appendix 2, jet blast). https://www.bazl.admin.ch/dam/en/sd-web/h7SYVJZ5kRTq/9157_p2_cons_en.pdf
- **[9137-3]** ICAO Doc 9137 Part 3, *Wildlife Hazard Management*, 5th ed. 2020. https://www.bazl.admin.ch/dam/en/sd-web/XSnUVm20PMvg/icao_doc_9137_airportsevicesmanual-part3.pdf
- Not read: Doc 9981 PANS-Aerodromes (list of incompatible land uses, Part II Att. to Ch 6), Doc 9977 (fuel farms), Doc 9184 Part 2 (land use), Doc 9137 Part 6 (scanned; no text). Values that would come from them are "not found".
- The DGCA CAR follows A14 numbering (see runways_strips.md); its current Chapter 5 and 9 text was not retrieved.

## 1. What may stand where

| Area | Rule | Condition | Source ref |
|---|---|---|---|
| Runway strip, RESA, taxiway strip, within Table 3-1 col 11 | no equipment or installation that would endanger an aircraft, unless its air-navigation or safety function needs it there | all runways | A14 §9.10.1 a) |
| Clearway | nothing that would endanger an aircraft in the air, unless functionally needed | | A14 §9.10.1 b); §3.6.6 |
| Strip within 75 m (code 3–4) / 45 m (code 1–2) of the centreline; RESA; taxiway strip; clearway | functionally needed equipment must be frangible and as low as possible | | A14 §9.10.2 |
| Non-graded part of the strip | functionally needed equipment is an obstacle, should be frangible and low | | A14 §9.10.3 |
| Precision runway: within 240 m beyond the strip end and within 60 m (code 3–4) / 45 m (code 1–2) of the extended centreline | nothing unless functionally needed; if needed, frangible and low | CAT I, II, III | A14 §9.10.4–9.10.5 |
| Precision-runway strip between the inner transitional lower edges (±60 m, code 3–4) | only frangible visual aids or safety items that must be there; no mobile objects (vehicles, aircraft) during landing or take-off | | A14 §3.4.7; §4.2.18 (old), §4.4.1–4.4.3 (new) |
| Any object on a strip or RESA that may endanger aircraft | treated as an obstacle; remove as far as practicable | | A14 §3.4.6, §3.5.7 |
| Graded strip | objects buried ≥ 0.3 m; drains with suitable covers; no open ditch structure above ground | | A14 Att A §8.2; §3.4.6 Notes 1–2 |
| Approach area | heights limited by the approach surface (and the inner approach for precision runways); new objects above it only if shielded (old) / not permitted (new OFS) | | obstacle_surfaces.md; A14 §4.2.3, §4.4.4 |
| Holding aircraft and vehicles | stay out of the OFZ (or, from 2030, the inner surfaces), the approach and take-off climb surfaces and the ILS critical/sensitive areas | | A14 §3.12.9 |
| Next to a taxiway | objects ≥ Table 3-1 col 11 from the centreline (A 15.5 … F 51 m); next to a stand taxilane ≥ col 13 (A 12 … F 47.5 m) | | A14 Table 3-1; taxiways_aprons.md |
| On a stand | 3 m (A, B), 4.5 m (C), 7.5 m (D–F) between a moving aircraft and buildings, other aircraft or objects | | A14 §3.13.7 |

## 2. Fences, gates, perimeter roads

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Animal fence | a fence or barrier to keep animals large enough to be a hazard out of the movement area (Standard) | | A14 §9.11.1 |
| Security fence | deters people from non-public areas; includes barring sewers, ducts, tunnels | | A14 §9.11.2 and Note 1 |
| Location | separates the movement area and vital facilities from public areas | | A14 §9.11.4 |
| Cleared strip and perimeter road | cleared area on both sides of the fence where more security is needed; perimeter road **inside** the fence for maintenance and patrols | Recommendation | A14 §9.11.5 |
| Security lighting | fence lit at a minimum essential level, both sides, especially at gates | where needed | A14 §9.12 |
| Fence distance from runways and taxiways | as far as practicable from the centrelines; heavy remote-controlled gates outside operational areas and away from the extended centreline; "crash gates" give ARFF exits | | 9157-6 §2.1.15–2.1.16 |
| Frangibility | normally not frangible but segmented; a lightweight frangible fence between frangible approach-light towers or around ILS critical areas | | 9157-6 §3.1.11–3.1.12 |
| Wildlife fence | complete perimeter fence; buried below ground where possible; cattle grids at vehicle gates; gates kept closed | | 9137-3 §4.3.3.1–4.3.3.3 |
| Fence height, ICAO | **not found** in the ICAO sources read | | — |
| Perimeter wall, India | wall 2.438 m (8 ft) with an overhung fence of 0.457 m (1.5 ft) on top | every aerodrome operator, unless BCAS orders otherwise; where it stands and how real ones look: india_all_aerodromes.md §5 | Aircraft (Security) Rules 2023, r 17 |
| Watch tower, India | platform 2.44 m above the ground, cabin at least 2.10 m high, clear of the strip | AAI airports | BCAS 2002, quoted in CAG Report 13 of 2019 §1.2.4.1 |

## 3. Buildings and masts

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Height limit near the runway | under the transitional surface (14.3 % for code 3–4 instrument runways, from the strip edge, up to 45 m) and the approach and take-off surfaces; see obstacle_surfaces.md §3 for formulas | | A14 Table 4-1 |
| Example: terminal or hangar beside a code 4 precision runway | permitted height ≈ 0.143 × (distance from the centreline − 140 m) above the runway; 10 m at ≈ 210 m, 20 m at ≈ 280 m, 45 m at ≈ 455 m (arithmetic from the table) | old OLS | derived from A14 Table 4-1, §4.1.13–4.1.16 |
| Wildlife-friendly design | screen holes in hangars; remove perching ledges; remove unused sheds and old fences | | 9137-3 §4.3.2.1–4.3.2.3 |
| Apron floodlight masts | mounting height ≥ 2 × the highest pilot eye height; within the obstacle surfaces; must not block the tower's view; light each stand from ≥ 2 directions | | 9157-4 §14.3.8, §14.4.1; A14 §5.3.24.2 |
| Blast fences | behind stands next to public roads and service roads, between self-manoeuvring stands, near taxiway turns by hangars, where roads cross runway-end areas; must not themselves endanger aircraft or vehicles | | 9157-2 App 2 §10–11, Figs A2-6 to A2-8 |
| Fuel farm siting | **not found** (Doc 9977 not read) | | — |
| Isolated aircraft parking position (security, dangerous goods) | ≥ 100 m from other stands, buildings and public areas; not over fuel or gas lines | | A14 §3.14.2 |
| ARFF station | direct access to the runway with the fewest turns, able to meet the 3 min response time; satellite stations if needed | | A14 §9.2.26, §9.2.36–9.2.37 |
| ATC tower | **no siting rule found**; must be counted against the OLS like any building | | — |

## 4. Wildlife

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Hazard assessment | national strike reporting; information from operators and staff; ongoing evaluation | Standard | A14 §9.4.1 |
| Reporting | strike reports sent to ICAO IBIS | | A14 §9.4.2 |
| Management | measures to reduce the risk; a wildlife hazard management programme per PANS-Aerodromes Part II Ch 1 and 6 | | A14 §9.4.3 and Note |
| Garbage dumps and other attractants | eliminate or prevent near the aerodrome unless an assessment shows little risk | Standard | A14 §9.4.4 |
| Land use | States consider aviation safety in land development near the aerodrome | Recommendation | A14 §9.4.5 |
| **13 km circle** | land use within a 13 km circle centred on the **aerodrome reference point** should be assessed for wildlife hazard; the circle may be enlarged or reduced after a wildlife evaluation | guidance | 9137-3 §4.4.2; §2.4.3.1 |
| Basis of 13 km | 95 % of bird strikes occur below 2000 ft, and an aircraft on a normal approach descends into that zone about 13 km from the runway | | 9137-3 §2.4.3.1 footnote 1 |
| Attractants named | landfills and dumps; food waste, slaughterhouses, open-air markets; agriculture; ponds, wetlands, wastewater ponds, flooded quarries; parks, golf courses, amenity grassland; nature reserves; trees with fruit or seeds; hangar beams | | 9137-3 §4.2.1.3–4.2.3.8 |
| Grass height | no single recommended height; choose by a site study for the target species | | 9137-3 §4.3.4.1–4.3.4.2 |
| Water on the aerodrome | remove water bodies if possible; otherwise steep banks, nets, covers | | 9137-3 §4.3.7.1–4.3.7.6 |
| Land-use survey | about every 5 years | general guidance | 9137-3 §4.4.4 |
| List of incompatible land uses | in PANS-Aerodromes (Doc 9981) Part II, Attachment to Ch 6: **not read** | | 9137-3 §4.4.3 Note |

## 5. Ground lights that endanger or confuse

| Item | Value | Condition | Source ref |
|---|---|---|---|
| Dangerous non-aeronautical lights | must be extinguished, screened or modified | Standard | A14 §5.3.1.1 |
| Confusing lights (intensity, layout or colour) | should be extinguished, screened or modified, especially within: | Recommendation | A14 §5.3.1.3 |
| — instrument runway, code 4 | 4500 m before the threshold and beyond the runway end, ±750 m from the extended centreline | | A14 §5.3.1.3 a) |
| — instrument runway, code 2 or 3 | as above, length 3000 m | | A14 §5.3.1.3 b) |
| — instrument code 1 and non-instrument | the approach area | | A14 §5.3.1.3 c) |
| Laser-free flight zone (LFFZ) | ≤ 50 nW/cm² up to 600 m above aerodrome level; extends 3700 m either side of the centreline and 5600 m beyond the runway ends (single-runway example figure) | Recommendation; visible lasers | A14 §5.3.1.2, Figs 5-11 to 5-13 |
| Laser-critical flight zone (LCFZ) | ≤ 5 µW/cm²; up to 2400 m above aerodrome level within 18 500 m of the ARP | | A14 Figs 5-11 to 5-13 |
| Laser-sensitive flight zone (LSFZ) | ≤ 100 µW/cm² | | A14 Figs 5-11 to 5-13 |
| Lights confusing mariners | consider near navigable water (relevant for coastal airports such as Mumbai) | | A14 §5.3.1 Note before 5.3.1.4 |
| Inset lights | surface temperature ≤ 160 °C over 10 min of contact with a tyre | | A14 §5.3.1.8 |

## 6. Checklist: objects a believable sim airport needs

Derived list: each object is one these sources require or describe. The order and the "sim" column are our own judgement, not from a source.

| Object | Where | Source ref | Sim note |
|---|---|---|---|
| Wind direction indicator in a 15 m white circle, lit at night | visible from approach and the movement area | A14 §5.1.1 | every airport |
| Aerodrome beacon, green and white (20–30 flashes/min) | on or next to the airport, low background light; often on the tower or a mast | A14 §5.3.3 | night |
| PAPI (4 boxes) on the left, 15 m from the edge, 9 m apart | ~D1 from the threshold | A14 §5.3.5, Fig 5-19 | each instrument runway end |
| ILS localizer array beyond the far end, ~300 m; glide path antenna ≥ 120 m to the side, near the touchdown zone; small equipment shelters | | 9157-6 §2.1.7–2.1.8, §4.9.25 | ILS runways |
| Approach light stands (frangible; top 12 m frangible beyond 300 m) | extended centreline | A14 §5.3.1.4 | see lighting files |
| Met sensors: anemometer masts 6–10 m; transmissometers 1.5–4.5 m high, 60–120 m from the centreline; ceilometer ≤ 1.5 m | strip edge or outside it | 9157-6 §2.1.12–2.1.14 | low, frangible |
| Signs (frangible), markings | taxiway and runway edges | A14 §5.4.1.3 | signs.md, markings.md |
| Perimeter fence, inside perimeter road, crash gates, security lighting | aerodrome boundary | A14 §9.11–9.12; 9157-6 §2.1.16 | wall or fence drawn (`world/airport_walls.gd`); no road, crash gates or lighting yet |
| Emergency access roads to 1000 m before the thresholds | approach areas | A14 §9.2.33 | |
| Fire station with a direct run to the runway; ARFF vehicles (1 for cat 1–5, 2 for 6–7, 3 for 8–10) | airside, near mid-runway | A14 §9.2.36–9.2.40, Table 9-1 | A320 = cat 6 if fuselage width ≤ 5 m (length 37.57 m per Doc 9157 Pt 2 4th ed. 2005 Table 3-1, https://skybrary.aero/sites/default/files/bookshelf/3090.pdf; fuselage width not checked) |
| Apron floodlight masts | apron edges, not blocking the tower's view | 9157-4 §14.4.1 | night lighting |
| Blast fences | behind stands by roads, near hangar-side taxiway turns | 9157-2 App 2 | |
| Blast pads 60 m (120 m for B747/A380 class) | runway ends | 9157-2 App 2 §17 | paint as non-runway |
| Terminal, hangars, tower under the transitional surface | apron side | A14 Ch 4 | §3 example above |
| Isolated parking position ≥ 100 m from everything | remote apron | A14 §3.14.2 | optional |
| Holding bays, runway-holding positions at Table 3-2 distances | taxiways | A14 Table 3-2 | taxiways_aprons.md |
| Bird-scaring equipment, short grass, no ponds near runways | infield | 9137-3 Ch 4 | visual detail only |
