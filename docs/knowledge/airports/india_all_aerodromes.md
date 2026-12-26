# Every aerodrome in India: the rules by kind of field, and how to work on one

Scope: which rules apply to each kind of Indian aerodrome (licensed, defence, unlicensed strip, heliport, water), what they ask for (permitted heights and objects, boundary, equipment, lights, fire cover, surroundings), where the official facts of each aerodrome are, and the steps to follow whenever an airport or strip is added or changed.
Not repeated here: surface geometry (obstacle_surfaces.md), strip and RESA sizes (runways_strips.md), the Indian height law (india_height_rules.md), objects in detail (airport_objects.md), lights, paint and signs (lighting.md, markings.md, signs.md).
Every number has a source. **[secondary]** = not read in the official text. "not found" = looked for and not found; never fill it in from memory.

**This file is binding** (CLAUDE.md, "Every airport follows the official rules"). The same rules as data: `tools/ref/airport_rules.json`. The check: `tools/airport_rules.py`.

## Sources used

- **[AIP]** AAI eAIP India, AIRAC 29-10-2026: GEN 1.7, AD 1.1 to 1.5, and all 133 AD 2 pages listed in AD 1.3. https://aim-india.aai.aero.in/eAIP_Archive/. Extract: `tools/ref/aerodromes_india.json`.
- **[ASR2023]** *Aircraft (Security) Rules, 2023*, MoCA gazette copy: https://www.civilaviation.gov.in/sites/default/files/2023-09/ASR%20Notification_published%20in%20Gazette.pdf (a scan; rules 17 to 19 compared with the clean text at https://taxguru.in/corporate-law/aircraft-security-rules-2023.html, which agrees).
- **[AR1937]** *Aircraft Rules, 1937*, MoCA copy: https://civilaviation.gov.in/sites/default/files/migration/moca_000947.pdf.
- **[CAR-II]** DGCA CAR Section 4 Series B Part II, temporary helicopter landing areas, 21 Dec 2005: https://indianflyservice.com/D4B-B2.pdf (copy).
- **[CAR-V]** DGCA CAR Section 4 Series B Part V, helicopter landing areas used regularly, 4 Aug 2011: https://rwsi.org/wp-content/uploads/2025/08/DGCA-Min-Safety-Reqmt-for-Regular-helipad.pdf (copy).
- **[CAR-VI]** DGCA CAR Section 4 Series B Part VI, unlicensed aerodromes, 22 Mar 2012: **full text not obtained**; only search extracts of https://www.scribd.com/document/441697480/ **[secondary]**.
- **[DGCA2026]** DGCA advisory to uncontrolled airstrips, 11 Jun 2026, DGCA-11011/24/2020-DOAS, as summarised at https://teamleaseregtech.com/updates/article/57084/ **[secondary]**.
- **[LIC]** A DGCA public-use licence, Hisar, AL/Public/081: https://cdnbbsr.s3waas.gov.in/s3333ac5d90817d69113471fbb6e531bee/uploads/2025/09/202509151191621740.pdf.
- **[CCZM]** AAI *Guidelines for Colour Coded Zoning Map*, 18 Aug 2017: https://portal.mcgm.gov.in/irj/go/km/docs/documents/EODB/BuildingCircular/AAI/Guidelines_CCZM.pdf.
- **[CAG2019]** CAG Report 13 of 2019, Chapter I (airport security at AAI airports), cag.gov.in.
- **[MOCA2011]** MoCA *Compendium … for Greenfield Airport*, Dec 2011 (the DGCA inspection lists): https://civilaviation.gov.in/sites/default/files/migration/moca_001421.pdf.
- **[AAI-AYJ]** AAI pre-feasibility report for Ayodhya airport (environmentclearance.nic.in): one project, an example and not a rule.
- **[AAIB-UDN]** AAIB final report VT-UDN, Lalgarh, 26 Aug 2018: https://aaib.gov.in/Reports/2018/Accident/Final%20Report%20VT-UDN%20,%20Lalgarh%2026.08.2018.pdf. **[AAIB-GLK]** VT-GLK, Hadapsar, 2016: https://aaib.gov.in/Reports/2016/Accident/Accepted%20Report%20VT-GLK.pdf.
- **[A14]** ICAO Annex 14 Vol I (see SOURCES.md). India files **no difference** from Annex 14 Vol I (to Amendment 17) or Vol II (to Amendment 9): AIP GEN 1.7. So the ICAO figures in the other files are the Indian ones, unless a DGCA exemption is published for the aerodrome.

## 1. Which kind of aerodrome is it?

Take the first row that fits. `tools/airport_rules.py <IDENT>` prints it.

| Class | Test | How many | Consequence |
|---|---|---|---|
| defence | AD 1.3 names the Air Force, Navy or Coast Guard, AD 1.4 says CIVIL ENCLAVE, or another official source says so | 21 in the AIP; many more have no page | height NOCs come from the service (GSR 751 r 5(2)); arresting barriers, few published details |
| licensed | a licence number in AD 1.5 | 107 (3 without an AD 2 page: VEJP, VEUK, VISV) | every rule below applies in full |
| published | an AD 2 page, no licence in AD 1.5, no service named | 8: VASL, VEST, VIDD, VIHX, VIND, VISP, VOPN, VOVI | hold to the licensed rules; say the licence is not listed |
| heliport | OurAirports type `heliport`, or a pad inside a town, hospital or company site | about 305 in OurAirports | helicopter rules (section 9) |
| water | seaplane base | 1 in OurAirports | section 10 |
| unlicensed | everything else: state strips, flying clubs, gliding fields, private strips | the rest | section 9 |

Licence rules: scheduled services, or series of flights for hire or reward, need a licensed aerodrome (AR1937 r 78(1)); a licence is for public or private use (r 78(2)); no flight from a temporary or unlicensed aerodrome unless it meets the DGCA minimum safety requirements (r 78(4)). A licence can limit use, e.g. day VFR only (AD 1.5: VECT, VEUK, VIHR) or VFR non-instrument (VEPY). Follow such limits: no approach lights or ILS where the licence allows none.

## 2. Which source wins

1. The aerodrome's own AD 2 page (each operator supplies and signs for its page): runway, strip, RESA, obstacles, lights, fire category, exemptions.
2. What its operator, the state or DGCA publishes itself (licence, zoning map, tender, accident report).
3. The class rule in this file and the ICAO figures in the other files, when 1 and 2 are silent.
4. Imagery and OSM, for position and look only. Say "estimate".

Where the published figure falls short of the rule, build what is published and note it: 41 of the 147 runways in the AIP have a 150 m strip, not 280 m. DGCA exempts some of them by name (CAR Pt I para 3.4.3, AD 2.23: VABV, VEAT, VEGT, VEIM, VEPT, VIDN, VIDP, VOBM, VOCB, VOCL, VOHY, VOMD, VOML, VOTV). Others are exempt for objects: VABB for its security fence inside the strip at the starts of 27 and 14, buildings in the strip of 14/32, and hangars and an ATS block through the transitional surfaces; VAOZ for an arrestor barrier and its hut on the strip; VOML for a group of trees south of 06/24 through the transitional surface; VOHB for a runway exit sign. Several of these printed end dates have passed: check the newest AIRAC.

## 3. Heights allowed

| Item | Rule | Source |
|---|---|---|
| Licensed, defence and other scheduled aerodromes | nothing above the lowest of the OLS, CNS and PANS-OPS limits within 20 km of the ARP; nothing at all on Schedule I areas | GSR 751; india_height_rules.md §2 |
| Zoning map (CCZM) | a grid square's height is a **top elevation above mean sea level**: subtract the ground for a building height | CCZM §6.3, 6.7 |
| CCZM ceiling | local bodies may clear up to the grid height, at most 150 m; red squares, approach, take-off and transitional areas always need an AAI NOC | CCZM §3.1, 5.2, 6.2 |
| Unlicensed state or private strip | the state government is responsible | GSR 751 r 5(3), r 13 |
| | surfaces for the runway's own code, as Annex 14 | CAR-VI refers to CAR Pt I **[secondary]** |
| Real obstacles already there | AD 2.10 lists them with top elevation and lighting: build those, even where they break a surface | AIP |
| Grid heights for each aerodrome | on AAI's NOCAS site only; **not read** | CCZM §2.1 |

In the sim: generated heights are capped by `tools/building/ols.py`, trees by `game/world/tree_clear.gd`. A mapped height is real and stays. Never cut a real building to fit a surface, and never invent one that breaks it.

## 4. Strip, RESA and objects

- Sizes by code: runways_strips.md §5 and §6. Published sizes per runway: `strip` and `resa` in the extract. Published RESAs run from 30 x 46 m to 312 x 90 m, and some fields publish NIL: do not draw 240 m everywhere.
- On the strip, RESA and clearway: only frangible equipment that must be there (airport_objects.md §1). No building, wall, pole, parked vehicle, tree or open drain.
- Unlicensed strips: strip levelled, free of vegetation and flush with the runway; no fixed object except visual aids or safety items, nothing mobile during landing or take-off **[secondary: Tribune 2022 on the CAR-VI revision; adoption not verified]**.
- DGCA inspectors also look for obstructions along the landing area, vegetation in runway cracks, working fences or walls and cattle, and gates that open at both runway ends (MOCA2011 inspection list; its scan is poor).

## 5. Boundary: wall, fence, gates, road, lights

| Item | Value | Applies to | Source |
|---|---|---|---|
| Perimeter wall | **2.438 m (8 ft)** high | every aerodrome operator; BCAS may order another specification | ASR2023 r 17 |
| Fence on top of it | **0.457 m (1.5 ft)**, overhung; 2.895 m in all | same | ASR2023 r 17 |
| Check against real walls | 9.5 ft required and built at five audited AAI airports; 2.45 m + 0.45 m with concertina coil in an AAI project | examples | CAG2019 Table 1.5; AAI-AYJ |
| Patrol road | all-weather, along the perimeter | licensed | ASR2023 r 18 |
| | 3.75 m wide, inside the wall | one project | AAI-AYJ |
| Lights | the perimeter and other vulnerable areas | licensed | ASR2023 r 18 |
| Watch towers | platform 8 ft (2.44 m) above the ground, cabin at least 2.10 m high above it; not near the strip (four were refused for being too close to it) | AAI airports | BCAS 2002 in CAG2019 §1.2.4.1 |
| Spacing of towers and lights | **not found** (security orders) | | — |
| Protected inside | power supply and substation, control tower, communication sites | licensed | ASR2023 r 19 |
| Unlicensed strip | a fence or other barrier that keeps out animals big enough to be a hazard | | CAR-VI §4.1 **[secondary]**; A14 §9.11.1 |
| Defence field | **not found** | | — |
| Bird scarers | electrical or mechanical | AAI airports | CAG2019 §1.2.4.1 |

**Where the wall stands.** Not at a fixed distance. `boundary` in the extract has 612 published wall and fence points at 70 aerodromes, with position and top elevation (their base is not given: take it from the terrain). Beside the runway the middle value is 91 m from the centreline at Mangaluru, 97 m at Guwahati, 142 m at Udaipur and 260 m at Chennai. At Agatti it is 51 m. Past the runway end it can be under 50 m. Most points call it "airport boundary wall with fencing on top". Use, in order: the published points; the outline seen in imagery or OSM (estimate); nothing. Do not draw a wall across a strip because the rule says there must be one.

A single point can be a slip in the AIP (Jabalpur: nine points at about 109 m, one at 1 m). Trust the median, and drop a point that would stand on the runway.

**In the sim.** `tools/airport_walls.py` makes `game/world/airport_walls.json` from the published points, OSM barriers and OSM aerodrome outlines, and prints the metres of each kind. At Mumbai nearly all 69 published points lie within 7 m of the outline, at Mangaluru all 12 within 5 m, so there the outline is a trace of the wall. At Kolhapur and Goa (Dabolim) the one published fence point lies 160 m and 460 m inside it. Where no point or barrier backs the outline, the line is an estimate and the sheet says so. No outline, no wall. **A perimeter is closed.** It opens only for a gate, a building that is the boundary itself (often the terminal: the wall ends at its face) and water. It runs right beside some aprons, as satellite pictures of Kannur and Kochi show. The tool follows this, and leaves an estimated wall out only where it would stand in a runway strip (the published width, where that is narrower than the general one) and no picture shows it there. After adding an airport, run the tool, look at its line, and put the result in the sheet's `boundary`.

**What it looks like.** The law gives a height, not a look, and real walls differ. Look at dated pictures from two or three sides (Street View, then the builder's or the airport's own pages) and record in `tools/ref/airport_wall_looks.json` the material, colours, wire, date and address of each. Without a picture, mark it `estimate` and keep the default. Seen in 2017 to 2026 at 30 airports: most walls carry a barbed coil on Y or V arms, not only straight strands; Mumbai's is rubble stone, Navi Mumbai, Mopa and Chipi have precast slabs, the rest are plastered. In Gujarat five are painted red and white (or cream) panel by panel. Heights read off the pictures run from 2.4 m to 4.2 m of masonry, so the 2.438 m of the law is about the minimum in practice. AAI's published wall tops stand 3.5 m (Mumbai), 3.4 m (Juhu), 3.0 m (Mangaluru) and 2.7 m (Belagavi) above the sim's ground, median. Ratnagiri, though unlicensed, has a wall; Hadapsar has mesh and railings on a low wall. A single picture shows one stretch: other sides may differ.

A wall is a solid object. At Lalgarh (unlicensed, runway 4265 x 92 ft) a Cessna 208B overran and hit the boundary wall at the end of the strip (AAIB-UDN).

## 6. Equipment, lights and markings

| Item | Licensed or published | Unlicensed strip | Source |
|---|---|---|---|
| Wind direction indicator | at least one, lit for night use | yes (often the only aid: AAIB-GLK, "only wind sock is in use") | A14 §5.1.1 |
| Aerodrome beacon | as AD 2.15 (`beacon`); absent at some | none unless a source says so | AIP |
| Landing T | as AD 2.15 (`wdi`) | — | AIP |
| Approach lights, PAPI, edge lights | per runway end, as AD 2.14 (`approach`, `slope`); 91 of 294 ends publish no approach lights | none unless a source says so; day use only | AIP |
| ILS, VOR, DME, NDB and huts | as AD 2.19 | none | AIP; navaids_siting.md |
| Runway markings | markings.md | may be non-standard (AAIB-GLK: "not as per Annex 14"); designator, centreline and threshold at least when paved | A14; AAIB-GLK |
| Signs | signs.md | none unless a source says so | A14 |
| Standby power | as AD 2.15 (`power`); Leh publishes a 5 min change-over, Kandla 15 s | — | AIP |
| Arresting barrier | defence fields: AD 2.12 col 12 and remarks; lowered for civil flights at Pune | — | AIP |

Night use: AD 1.4 lists the aerodromes equipped for it. Do not light a day-only field.

## 7. Rescue and fire fighting

The category is the one in AD 2.6 (`rff` in the extract: from 3 to 10; 58 aerodromes are category 7). Vehicles and agents by category are in `airport_rules.json` (AIP AD 1.2 Tables 1, 3, 5): one fire vehicle up to category 5, two at 6 and 7, three at 8, **four at 9 and 10** (Annex 14 asks for three). A category may be one lower when the largest type makes fewer than 700 movements in the busiest three months (AD 1.2 §1.3.4). The fire station needs a grid map, a watch tower and a direct run to the runway (AD 1.2 §1.2.4; airport_objects.md §3). Unlicensed: agent by category **[secondary]**; no station unless a source shows one.

## 8. Surroundings

- Within 10 km of the ARP: no slaughter or flaying, no rubbish, fish, meat or bone waste that draws birds, unless DGCA permits it in writing (AR1937 r 91).
- Lights near an aerodrome that dazzle or can be taken for aeronautical lights may be ordered out (AR1937 r 66). The radius reads as 5 km in a poor scan.
- Level roads and railways within 1 km of the boundary wall need a NOC (GSR 751 r 4(4)). The AIP counts traffic as an obstacle: road surface + 5.0 m in the Kandla list.

## 9. Unlicensed strips and helipads

**Strips.** DGCA told their operators in June 2026 to meet CAR-VI, to inspect and maintain runway, apron, visual aids, markings, drainage, boundary fence and access control, and to get a licence if the strip is used regularly (DGCA2026). Real ones fall short: Lalgarh had a water body with birds beside it (AAIB-UDN). Build what evidence shows, and note what the rule would add.

**Helipads on the ground** (CAR-II temporary, CAR-V regular use, day VFR):

| Item | Value |
|---|---|
| Touchdown area (TLOF) | at least 2 x the longer of wheelbase or skid length and width, square |
| Final approach area (FATO) | at least 1.5 x overall length, square, clear |
| Safety area round it | at least 10 m wide; nothing in it over 1 m |
| Approach and take-off surface | 8 % slope, 10 % divergence, at least 245 m long; inner edge = FATO + safety area; at least one |
| Low hover path | the greater of 1.5 rotor diameters or 30 m from objects |
| "H" marking | white, 3 m high, 1.8 m wide, strokes 0.4 m |
| Wind | sleeve, flag or smoke; a wind indicator for regular use |
| Fire | at least one 12 kg dry powder extinguisher (temporary); by heliport category (regular) |
| Boundary | cordon or fence of light material against people, vehicles and stray animals |
| Parking | not under the approach or departure path; tie-downs for the night and in the hills |

Roof pads are outside CAR-II. CAR Part III (heliports, with lights and roof pads) was not obtained: use A14 Vol II once read, and say so.

## 10. Not found or not read

- CAR Section 4 Series B Part I in force, Part III (heliports), full Part VI, and the water aerodrome requirement of June 2018 (news only). For a water aerodrome, stop and find it first.
- NOCAS grid heights; BCAS orders on wall, tower and light spacing; walls and local rules of defence fields.
- Operators' own height or boundary notices for Cochin, Kannur and Navi Mumbai (searched 26 Dec 2026: news only).

## 11. Working on an airport or strip: the steps

1. Run `tools/.venv/bin/python tools/airport_rules.py <ICAO or ident>`. It prints the class, the official facts, the heights allowed at set distances, and what the class must have.
2. If the AIRAC in use is old, or the field has no AIP page, look for what its operator, the state, DGCA or AAIB publishes. Record each document, or "not found" and where you looked.
3. Add or update the airport in `tools/ref/airport_sheets.json`: class, `official`, and all eight topics with a status and a note. A `built` note names its source; an `estimate` says so.
4. Build from the sheet. Where the rule and the published fact differ, section 2 decides.
5. Run `tools/.venv/bin/python tools/airport_rules.py --audit` (needs `data/`) and `tools/.venv/bin/python tools/test_airport_rules.py`. Fix what they report, or record it as a `gap`.
   The audit covers aerodromes with a runway in the built data. Helipads without one have no sheet yet: add it when you work on one.
6. A new fact that is general goes into this folder with its source, not only into the sheet.
