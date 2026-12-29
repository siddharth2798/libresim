# Adding a state or union territory

The steps from "we want Rajasthan" to a pack that players can download. Do them in order. Each step says what to do, what to run and when it is done.
The commands run from the project root. `<region>` is a build region such as `gujarat`, `<ICAO>` an airport code such as `VASU`.

Written from the west coast work of December 2026 (Gujarat, Daman and Diu, South Kerala, Lakshadweep). What goes where is in [WORLD-PLAN.md](WORLD-PLAN.md), and how each script works in [USAGE.md](USAGE.md).

## The rules

1. **One state, one pack.** A state or union territory is in exactly one download, its own or one shared with a neighbour. The download's name or its line of places names every state in it.
2. **Published facts before maps, maps before estimates.** The order of sources is in [step 3](#3-airports-and-runways). An unknown stays unknown: write `null` and list it as a gap.
3. **Buildings look local.** Every airport's towns are researched from photos and articles. A look is reused only when it really fits.
4. **Both building sources are used.** OpenStreetMap first, Google Open Buildings wherever OSM is thin. Whether it is thin is measured ([step 5](#5-buildings-osm-and-google)).
5. **Special buildings come before the area is final.**
6. **Buildings are generated from data.** No hand-placed models, and no height limit without a published source.
7. **Nothing is uploaded before all tests pass** and the owner has agreed.

## The steps at a glance

| Step | Result | Done when |
|---|---|---|
| 1. Scope | List of airports, region file, pack | The pack is chosen, the map frame fits, the region file loads |
| 2. Research | `docs/research/india/airports/<ICAO>.json` | `india_research.py --check` is clean |
| 3. Airports and runways | `tools/ref/aerodromes_aip.json`, `obstacles_aip.json`, a sheet per airport | Every published runway is in, every gap named |
| 4. Local building look | Card and colours | `test_building_styles.py` passes with the new airports |
| 5. Buildings | OSM and Google data | `state_check.py buildings` shows nothing marked THIN |
| 6. Special buildings and terminals | `landmarks_reference.json`, `terminals_reference.json` | The top of the list is built or left out for a reason |
| 7. Build | `data/processed/` | All steps ran without an error |
| 8. Cross-check | Airports against AAI | Every `!` line is put right or explained |
| 9. Pack | `regions.json`, tests | `state_check.py packs` finds no wrong pack |
| 10. Game data, tests, documents | Names, trees, radio | The full suite passes |
| 11. Release | Published pack | The owner has signed it |

## Before you start

- **Work in a git worktree of its own**, with its own copy of `data/`. A build in a shared `data/` changes what other sessions test. On a Mac `cp -c -R` copies it without using more disk space.
- A worktree that only changes documents can link to the main folder's `data` and `tools/.venv`. **Never commit those links:** Git shows them as new files, so add files by name.
- **Ask early** for what needs the owner's yes: changes to `run.sh`, `CLAUDE.md` or `tools/*.sh`, large downloads, windowed runs, uploads.
- **Tests on a shared machine:** `tools/test_all.sh` waits for a run in another checkout by itself. Do not change what a running suite reads. `test_update_flow.py` can time out on a busy machine; run it again alone before you call it a failure.

## 1. Scope

- **Airports.** `docs/research/india/phases.json` lists the 105 airports with scheduled flights that were missing, by phase, and all are researched. Take every airport of the state from it, including ones in another phase. Fields without scheduled flights (Daman, flying clubs, air bases) are not in it: look for them in OurAirports, and in `tools/ref/aerodromes_india.json` for those that have an official page. Decide for each one whether it is built, and say which are not. In Karnataka six stayed outside the circles: Bidar and Vidyanagar, which have official pages, and Ballari, Raichur, Koppal and Harihar.
- **A circle round a sight can hold an airport too.** Vijayapura's circle has the city's new airport: paved, on OSM, on no list, and not open (the DGCA inspects it in January 2027). Look at the names step 9 prints (`09_runways.py`). A runway over 50 km from every listed airport stays in the scenery as pavement. When it opens it needs its facts, wall and sheet.
- **A circle brings in more airfields than you planned.** The circles round Bengaluru also hold HAL (VOBG), Yelahanka (VOYK) and Jakkur (VOJK). Each needs its runway facts, wall and sheet like any other, so list them before you start.
- **The pack.** Look for the state in `game/core/scenery/regions.json`.
  - The state has a pack already: the new area joins it. Nagpur goes into Maharashtra, Bengaluru into Karnataka.
  - It has none: give it a pack, or join a small neighbour. Say in the name who is in it, as in "Kerala and Lakshadweep".
  - A state's few tiles sit in a neighbour's pack until it has its own. Kanyakumari is in Kerala's pack now and moves to Tamil Nadu's when that is built.
- **The map frame.** The present frame is centred on 73.4° E and is good from about 68° to 78.6° E. A state east of that needs the frame work in WORLD-PLAN.md steps 4 to 6 first. Stop here until it is done.
- **OSM extract.** The build reads Geofabrik's `western-zone` and `southern-zone`. A state outside both needs one or more of the others (`northern-zone`, `central-zone`, `eastern-zone`, `north-eastern-zone`):
  1. Name them in the region file (next point): `"extracts": ["northern-zone"]`.
  2. Fetch them with `tools/.venv/bin/python tools/39_fetch_region.py <region> osm`.
  3. Add each file to `run.sh` in every step where `leh.osm.pbf` stands. `test_run_inputs.py` fails until you do.
  4. A state that a file's edge cuts needs its districts in `BY_DISTRICT` in `state_check.py`.

  Extracts may overlap anywhere. Each file says how far it reaches, and an object that two of them hold is built once.
- **The region file.** Steps 5 and 6 need it, so write it now: `tools/regions/<region>.json`. The keys are explained at the top of `tools/region_defs.py`, and `gujarat.json` is the example to copy. Use `"kind": "zones"`: a circle of about 25 km round each airport and 12 to 22 km round a sight, with coarse land between them. A build region need not be a whole state, because the packs are cut later. Give it its own `outer`, as `gujarat.json` has: then the shared outer ring (`OUTER_TOTAL`, `OUTER_REST`, `OUTER_SOUTH` in `tools/common.py`) stays as it is. The shared ring ends at x = 491 km, so a region reaching further east always needs its own, and two regions must not claim the same level-4 tile (122,880 m).
- **Its tests.** Add the region to the lists in `tools/test_regions.py`, and to the `where.regions` of a card in `tools/ref/building_styles.json`.

## 2. Research

One file per airport, in the format of [research/india/FORMAT.md](research/india/FORMAT.md). [BRIEF.md](research/india/BRIEF.md) is the brief for a research agent; neighbouring airports go to one agent because their towns build alike.

```bash
python3 tools/india_research.py --status
python3 tools/india_research.py --check <ICAO>
python3 tools/india_research.py --render
```

If the file exists, read it again before building: `gaps`, `status` and `conflicts` say what is still open, and airlines, new terminals and closures change. Update what is older than about six months.

## 3. Airports and runways

### Which source for which fact

| Fact | First source | Check against | If the first has nothing |
|---|---|---|---|
| Runway numbers, thresholds, length, width | AAI eAIP, AD 2.12 | OSM, OurAirports | OSM, checked against OurAirports, listed as a gap |
| Declared distances, displaced thresholds, stopways | AAI eAIP, AD 2.13 | the thresholds in AD 2.12 | none: full length both ways |
| Runway, approach and PAPI lights | AAI eAIP, AD 2.14 and 2.15 | photos | the game's defaults |
| Real ILS: identifier, frequency, category, antennas | AAI eAIP, AD 2.19 | the runway's direction | a simulated ILS, marked as simulated |
| Elevation and reference point | AAI eAIP, AD 2.2 | OurAirports, the height map | OurAirports |
| Obstacles and their lights | AAI eAIP, AD 2.10 | OSM masts and chimneys | OSM only |
| Closed ends, one-way runways | AAI eAIP, AD 2.20 and remarks | airline and pilot reports | leave open and list as a gap |
| Transition altitude, station names | AAI eAIP, ENR 1.7 and AD 2.18 | `facilities.json` neighbours | the game's default |
| Taxiways, stands, aprons, buildings | OSM | satellite picture | generated stands |
| Licence, and whether public or private, day only or defence | AAI eAIP, AD 1.3 to 1.5 (the DGCA licence numbers) | DGCA's own licence, news of the last year | "licence not listed" in its sheet |
| Marking, strip and obstacle surface rules | DGCA CAR Section 4 Series B | ICAO Annex 14 | Annex 14, which the CAR adopts |
| Building heights near the airport | Height Restrictions Rules 2015 (GSR 751(E)) and amendments; AAI's colour-coded zoning maps | state building rules | no limit is set |
| Terminal, tower, surroundings | operator, contractor and press pages, photos | a second source | an estimate with its basis |

What we have and have not read, so nobody assumes more:

- **AAI eAIP:** read by script, AIRAC 29-10-2026. The details are in [knowledge/airports/SOURCES.md](knowledge/airports/SOURCES.md).
- **DGCA:** licence numbers come from the eAIP (AD 1.5), not from a DGCA list. Of its rules (CAR Section 4 Series B), Part I on aerodromes was not found in the text in force: the topic files use ICAO Annex 14, from which India files no difference, and say so. DGCA exempts some airports by name (eAIP AD 2.23).
- **AAI zoning maps (NOCAS):** not read. They give a permitted top height above sea level per map square; subtract the ground height.
- OurAirports and Wikipedia are leads. They never overrule the eAIP.

### Read them in

```bash
tools/.venv/bin/python tools/aip_aerodromes.py --compare
tools/.venv/bin/python tools/aip_aerodromes.py <ICAO> <ICAO>
tools/.venv/bin/python tools/aip_obstacles.py
```

1. `--compare` first: it holds the script against the airports read by hand, so a changed page layout shows up.
2. Read every new entry once against its page. Look for closed ends, thresholds described only in words, and amended text.
   If a runway or a figure is missing, look at how the page writes it before you blame the page: HAL's has spaces inside its numbers ("125655 . 63N"), which `tidy()` now removes.
3. **Use the newest AIRAC cycle for all airports or for none.** One file holds one cycle.
4. Name only airports that have an eAIP page: one without a page stops the script, and nothing of that call is written. An airport with none is usually military (Bhuj, Jamnagar) or small (Diu, Ratnagiri). Its runway comes from OSM. Say so in the research file's `gaps`.
5. A real ILS fact found elsewhere goes in `tools/ils_overrides.json` with its source. An airport where a straight-in 3° path meets a hill goes in `NO_SIMULATED` in `tools/14_ils.py`.
6. An airport on ground levelled after the height data was made (about 2011 to 2015) goes in `LEVELLED` in `tools/17_airport_fixups.py`.

### No official runway figure

Air force fields and small ones often have no eAIP page. For them:

1. Look in two official papers first. The height rules gazette, [GSR 751(E) of 2015](https://www.civilaviation.gov.in/sites/default/files/migration/GSR%20751(E)%20-%20Bilingual.pdf), lists defence and state airfields with runway, length, width, elevation and owner (Yelahanka page 94, Jakkur page 89). An AAIB accident report at the field describes its runway, thresholds, wall, tower and fire cover. Put such figures under `other_papers` in `tools/ref/aerodromes_aip.json`, with the source: row 4 then builds them like the AIP's. Jakkur came out 45 m wide without that; AAIB says 20 m.
   Then search once for a paper of the operator, the ministry or the state. A web directory is not one: directories copy each other, and a search engine's summary of a paper is not the paper.
2. After row 4 of the build, look at the pavement:

   ```bash
   tools/.venv/bin/python tools/runway_picture.py <ICAO>
   ```

   Red rings are the built ends, blue ones OurAirports. Pavement out to the red rings means that OSM traced something real. The picture cannot show whether all of it is runway or partly overrun.
   Look at every runway of the field, not only the main one. An unnamed bare-earth strip beside a paved runway is left out (`without_earth_strips` in `tools/09_runways.py`), because the game paves every runway: Jakkur's came out as a second asphalt one.
3. Keep the length from OSM if it is paved. Do not cut it to a directory's figure, and do not call either one official.
4. Write "not found", where you looked and both lengths in the airport's sheet.

Bhuj is the example: 3,360 m built and paved, about 2,510 m in the directories, nothing official found.

### The official rules and the airport's sheet

`CLAUDE.md` makes this binding for every airport, strip and helipad that is added or changed.

```bash
tools/.venv/bin/python tools/airport_rules.py <ICAO>
```

1. Read `docs/knowledge/airports/india_all_aerodromes.md` first. Its section 11 is the order of work.
2. The command prints the airport's class, its official facts and what is allowed or required: heights, strip and RESA, wall or fence, equipment, lights, fire cover.
3. Fill its sheet in `tools/ref/airport_sheets.json`: `built`, `partial`, `estimate`, `gap` or `not_found` for each item, with sources.
4. A published fact for the airport wins over the general rule. A mapped height is real and stays.
5. Check these against the build before you write `built`. Each was wrong or missing at some west coast airport:
   - **Wall:** a `gap` until the wall is drawn (row 16 of the build).
   - **Beacon:** `aip_aerodromes.py` uses 24 flashes, white and green, when it does not understand the wording. Keshod (red and green), Thiruvananthapuram (every 5 s) and Agatti (28 a minute) came out wrong.
   - **Landing T:** the reader takes it only where AD 2.15 gives coordinates, which it rarely does. Place it by hand from the words, as `at` with `est` (the reason) in `aerodromes_aip.json`; a second read keeps it. OSM's taxiway letters and windsocks help: at Bengaluru the windsock stands exactly where the AIP describes it. Leave the T out where the map does not fit the words: at HAL the AIP measures from a tower that is not the one in OSM. `wdi_lit` for lit windsocks goes the same way.
   - **Fire truck:** the game draws one only beside a control tower that OSM has.
   - **Exemptions** (AD 2.23) have an end date. Bhavnagar's ended on 31.07.2026.
   - **Length:** the built length is all the pavement. If it is longer than published because of stopways, say so under `known`.
   - **Every runway:** Jamnagar's second one, 06/24, and a crossing strip at Diu are not in the game as runways. The picture above shows them.
   - **Trees:** the game cuts every tree that pierces the general surfaces. Where AD 2.10 lists real ones and the picture shows them (palms 200 m past Agatti's runway end), add the airport to `AIRPORTS` in `tools/airport_trees.py`, run it, and look at both approaches.
   - **Not checked is a `gap`:** AAI's zoning map, rubbish and slaughter sites, roads and railways by the wall.
6. After the build, `tools/airport_rules.py --audit` and `tools/test_airport_rules.py` must pass.

### The perimeter wall

Walls ship in the game, not in the pack, and are not made by `run.sh`. For every new airport with an OSM outline:

1. Look at pictures of the boundary from two or three sides (Street View, then the airport's or the builder's pages). Tagged barriers in OSM can be wrong: Chipi's "fence" is a wall. A level picture also tells how far off the wall stands: camera height (2.5 m) x focal length / (foot row - horizon row), all in pixels, with focal length = half the picture's height / tan(half the vertical view angle). Compare that with the OSM outline. Where no road runs beside the wall, look at it on a satellite picture.
2. Add the airport to `tools/ref/airport_wall_looks.json`: material, colours, wire and height, each picture with its address and date. Without a picture, write `"basis": "estimate"` and why: it then gets the plain wall of the law. If the AIP calls every point a fence, add `official` and `"kind": "fence"` (Agatti).
3. Run the two commands below, after the buildings are built, and look at the line. A real perimeter is closed. Check that the wall stops only at a gate, a building face or water, does not stand on an apron or taxiway, and does not enter a building. Compare any other hole with a satellite picture: where it shows the wall inside the runway strip, add `in_strip` (Daman, Diu). "No outline", or an outline round the terminal only, often means that the base is mapped as a military area: put that way in `OUTLINE_WAYS` (Bhuj). In the sheet's `boundary`, write its metres and where a picture shows the wall somewhere else.

```bash
tools/.venv/bin/python tools/airport_walls.py --fresh
```

```bash
tools/.venv/bin/python tools/test_airport_walls.py
```

Then run `tools/test_all.sh --suite=test_airport_walls`: it measures each wall against the runways. If one is too near, look at AAI's surveyed points and the published strip before you change the wall or the test (Bhavnagar's wall really stands 23 m past the pavement).

How it works: [USAGE.md](USAGE.md) "Perimeter walls".

## 4. Local building look

The research gives walls, roofs, colours, verandahs or upper rooms, storeys and height rules for the towns within about 15 km.

1. **Compare** with the looks in [BUILDINGS-PLAN.md](BUILDINGS-PLAN.md) "Regional looks". Keep one only if the photos fit, and write why in `fits_reason`.
2. **One look per building tradition**, not per airport. The proposed names are in the research files as `proposed_id` (for example `tamil`, `metrosouth`, `slabstone`).
3. **Add the card** to `tools/ref/building_styles.json`. The first matching card wins, so a small area goes above the large one around it. A border follows 7,680 m tiles.
4. **Add its colours** to `game/world/building_looks.json`, in the same order as `palettes`. A new name in `palettes` also needs its entry in `legacy_regions`, or every building step stops.
5. **Height limits** need `height_max_source`: a published building rule, with its link and what was not read. A limit applies to untagged buildings only.
6. **Add every airport** of the state to `tools/test_building_styles.py`.
7. **Say what is an estimate** and from how many photos.
8. **Look at the height of untagged buildings** in the game or in a tile. A look made for a large state gives a village its apartment blocks: Agatti had some of 28 to 37 m among one-storey houses. `height_scale` in the card lowers them.
9. **Check with Google Maps and Street View** where the photos are few: roofs, storeys, trees, jetties. Use them to look, never copy a picture into the game, and write the month of the picture.

```bash
tools/.venv/bin/python tools/test_building_styles.py
```

## 5. Buildings: OSM and Google

### Which source wins

- **OSM wins wherever it has a building.** Google fills the gaps.
- A Google outline is dropped if more than 15 % of it lies on an OSM building, or if it stands on a runway, taxiway, apron or water.
- Google gives outlines only. Heights, names, roof shapes and special buildings come from OSM tags, the AIP's obstacles and the research. Everything else gets its height from the look's rules.

This was tested on 2026-12-26 on Gujarat and South Kerala, about 356,000 OSM buildings, against a satellite picture:

- Where both have a building, they mostly show the same one a few metres apart. For rows of houses OSM is finer: it has each house where Google has one block.
- Google often cuts one large building into pieces.
- Google is better where OSM drew a whole yard as one building. Only 70 plain OSM outlines in Gujarat are over 2,500 m² with three or more Google buildings inside that cover at most 40 % of them. Of the 30 looked at, roughly a third were real factories or large halls that Google had only seen in part.
- So letting Google win automatically would replace real factories with fragments. If a large block looks wrong near an airport, correct it in OSM.

### Is OSM thin here?

```bash
tools/.venv/bin/python tools/state_check.py buildings <ICAO> <ICAO>
```

It counts buildings within 10 km of the airport for each km² of built-up land. It needs rows 2 and 8 of the build, so run it after a first pass.

| Buildings per built-up km² | Seen at | Do |
|---|---|---|
| under 310 | Rajkot 1, Bhuj 58, Mangaluru 62, Surat 93, Kolhapur 144, Kandla 305 | Google Open Buildings is needed |
| 370 to 440 | Goa Dabolim 371, Ahmedabad 384, Vadodara 387, Mumbai 438 | use it: at Ahmedabad it more than doubled the buildings |
| over 440 | Juhu 470, Navi Mumbai 768, Pune 944, Kochi 1,565 | OSM is enough |

The script marks everything under 400. It is a guide, so look at the satellite picture as well.

### Get the Google outlines

Add `"open_buildings": {"min_confidence": 0.7}` to the region file, then:

```bash
tools/.venv/bin/python tools/43_open_buildings.py <region>
```

- It streams far more than it keeps, so tell the owner both numbers. Inland Karnataka was estimated at 3.7 GB of traffic for everything together, mostly this; 0.9 GB stayed on disk.
- If photos or a neighbour already show that OSM is thin, fetch the outlines before the first pass and build once. Around Kalaburagi OSM has 29 buildings within 10 km and Google adds 21,531; Bengaluru's centre needed almost none.
- Then add `data/raw/<region>/open_buildings/*.npz` to `IN[04]` in `run.sh`, and build again from row 2.
- It works for `zones` regions only. The first coast (`konkan_kerala`, a `corridor`) and the Mumbai area (a `grid`) cannot use it yet, although Mangaluru, Goa, Belagavi, Kolhapur and Ratnagiri are thin.
- A tile holds at most 24,000 buildings, largest first. OSM's own are never cut. A tile of more than 1.2 million triangles is written in 4 x 4 cells with a draw distance each (`tools/building/tile_file.py`). Central Bengaluru, with 92,000 OSM buildings in a tile, needed it: Low would have drawn 6.4 million triangles there, now about 2.6, as in Mumbai (counted, not timed).
- The licence line for Google's data must be on the pack ([step 9](#9-the-pack)).

## 6. Special buildings and terminals

```bash
tools/.venv/bin/python tools/special_buildings.py <region> --top 60
```

1. Take the temples, mosques, churches, forts, palaces, stadiums, towers, stations, lighthouses and bridges that stand out from the air. Those marked "have" are done.
2. Add the landmarks named in the research files. A place that OSM draws only as an area carries its own `ring` or `size_m`. So does a building tagged `building=roof` (Bengaluru's Glass House): step 4 leaves roofs out, so no footprint holds its point.
3. Write each to `tools/ref/landmarks_reference.json`: height from OSM or a published source, and a `basis` that says what is estimated.
4. Terminals go in `tools/ref/terminals_reference.json`, linked to their OSM outline. A large airport gets `"recipe": "generic"`; [TERMINALS.md](TERMINALS.md) section 6 explains the rest.
5. Look at every new shape once in a rendered picture before the build.

```bash
tools/.venv/bin/python tools/test_building_landmarks.py
```

## 7. The build

### Fetch

About 1 GB per state for heights and pictures. Say how much before a large download, and ask the owner first. The satellite pictures are licensed for non-commercial use only, and we found no published limit for bulk downloads (WORLD-PLAN.md "Settle before publishing").

```bash
tools/.venv/bin/python tools/39_fetch_region.py <region>
```

It continues where it stopped. The parts `dem`, `dem90`, `img` and `outer` can run side by side, and the Google outlines beside them. Afterwards look for `*.part` and empty files, and at the mosaic once as a small picture: a black hole in it is a missing piece.

### Build, in this order

Only the two scripts of row 9 can run at the same time. The rest go one after another.

| | Script | |
|---|---|---|
| 1 | `05_airports_navaids.py` | airports and radio aids |
| 2 | `04_osm_extract.py` | OSM, with Google's outlines |
| 3 | `02_dem_tiles.py --region <region>` | heights |
| 4 | `09_runways.py` | runways |
| 5 | `40_region_outer.py <region>` | coarse land |
| 6 | `03_imagery_tiles.py --region <region>` | pictures |
| 7 | `11_landclass.py --region <region>` | land classes |
| 8 | `12_outer.py`, then `19_worldcover.py` | outer ring, land cover |
| 9 | `13_airport_ops.py`, `15_terminals.py` | stands, terminal outlines |
| 10 | `17_airport_fixups.py` | airport ground |
| 11 | `20_roads_rivers.py`, then `21_shore.py` | roads, shores |
| 12 | `09_runways.py` again, then `27_pavement.py --force` | runways on the final ground |
| 13 | `29_ils_aip.py`, then `14_ils.py` | landing aids |
| 14 | `28_airways.py`, then `31_procedures.py` | airways and procedures |
| 15 | `16_terminal_models.py`, then `10_buildings.py` | terminals, all buildings |
| 16 | `airport_walls.py --fresh` | perimeter walls |

Run each as `tools/.venv/bin/python tools/<script>`. Stop at the first error. `airport_walls.py` draws from the wall points in AD 2.10, then OSM's walls and fences, then the airport's outline in OSM (an estimate); an airport without an outline gets no wall. Rows 9 to 15 take about 15 minutes for all regions together (measured on Apple M4 only); the first pass is longer.

**Finish step 6 first.** Row 9 makes terminal outlines only for airports that are in `terminals_reference.json` when it starts, and row 10 levels the ground round them. For airports added later run `15_terminals.py <ICAO> ...`, then again from row 10.

**After a second row 10, look at what it changed.** Compare a fingerprint of the height tiles before and after. Rows 11 to 16 read them, so run those again, in order, if any tile differs. For Karnataka the five new terminals moved five tiles at HAL.

**Walls stop at the first airport without a look.** `airport_walls.py` ends there and writes nothing, so give every airport of the new data its entry in `airport_wall_looks.json` first. An airport that another branch is still adding stops it too (Rajkot's old airport did).

**A coral island's land cover depends on the order.** Row 19 reads the land-class tile that row 17 has changed by then or not, so Agatti's two `terrain/wc` tiles come out differently (103 pixels round the runway) after a second build. That alone gives the Kerala and Lakshadweep pack a new id. Compare them with the published ones before packing.

**Row 14 needs the internet.** Without it the row still ends well, and its log says `chart list: ... urlopen error` for each airport it missed. Look, and run it again. It reads the departures of Mumbai, Navi Mumbai and Pune only: Bengaluru's 44 files with coded tables are not read yet.

**On a busy computer** the background priority (`taskpolicy -b`) can stop a build almost entirely: rows 9 to 14 took nine hours for inland Karnataka. `nice -n 19` alone is enough.

**After changing how a step reads its data**, compare its output for the old regions before and after, on the real files. A test on a small made-up file does not show a lost building.

**`run.sh` must know every new input.** `tools/test_run_inputs.py` fails if it does not, also for Google outlines that are missing. Changing `run.sh` needs the owner's approval, so ask early.

## 8. Cross-check

```bash
tools/.venv/bin/python tools/state_check.py airports <ICAO> <ICAO>
```

It holds each built runway against the eAIP, and against OurAirports where there is no eAIP page: numbers, length without stopways, width and elevation. It also prints the real ILS, which you compare by eye with the eAIP's AD 2.19. A line with `!` is put right, or explained in the research file.

- **"published, not built":** OSM lacks the runway, or has its old number.
- **"built, not published":** a closed runway or a taxiway.
- **A different length:** a displaced threshold or stopway is missing, or OSM shows an extension that is not in use yet.

Open today: Aamby Valley, Bhuj, Diu, Jamnagar and Ratnagiri have no eAIP page and differ from OurAirports, by 859 m at Bhuj ([no official runway figure](#no-official-runway-figure)). Leh has more pavement than its published runway.

**Small islands:** ESA WorldCover can have open sea where an island is (Agatti, Kavaratti). The ground is then tinted like water, without grass, and the trees are the wrong kinds. Compare the land classes with the satellite picture. If they are wrong, add a box to `tools/ref/coral_islands.json`; it must hold only sea and such islands. The Andaman and Nicobar Islands are the next to check.

Then check by eye, for each airport: the runway numbers, the thresholds, a stand to start from (or a runway start if there is none), and that nothing stands on or in line with a runway.

## 9. The pack

### Cut it

A pack is an entry in `game/core/scenery/regions.json`. The first region with a box round a tile's middle gets the tile. If none has one, the first region whose `south_m` line it is north of gets it.

1. Set `label` (the state names), `about` (its cities, and any other state's place in it) and `outline` for the map.
2. Set `boxes` in metres, as `[west, south, east, north]` on 30,720 m borders. This prints the ones the state needs:

   ```bash
   tools/.venv/bin/python tools/state_check.py boxes <pack id> "<State>"
   ```

   Name every state and union territory of the pack. `none` means that `south_m` lines give it all its land already.
3. Set `"addon": true` for a state away from the first coast. It is then never part of the first download.
4. **Boxes hold only the pack's own states.** Then no box covers another state's land, and the order in the list does not matter. `south_m` is what catches the sea and the states without a pack, so a new state needs boxes and no `south_m`. `test_scenery_pack.py` fails if two packs' boxes overlap.
5. The map in the menu ends at 24.1° N (`coast_map.gd`). A state further north needs an `inset`, as Ladakh has, or a new map.
6. Copy the Google `licence` lines from `gujarat` if any tile has Google outlines.
7. **Never change the id of a published pack.** Installed games look for it. Tiles may move between packs: the game keeps a file that another installed pack has.
8. **Do not widen Maharashtra lightly.** Every player downloads it first, and the west coast build already takes it from about 0.7 to 1.04 GB. Tell the owner the new size before the build is packed.
9. **When a border moves,** built tiles change packs: players download both packs again, and the size tables are wrong until step 11. Move it only for a reason, and check it with the command below.

```bash
tools/.venv/bin/python tools/state_check.py packs
```

It compares the packs with the state borders in OSM and names every airport that is in the wrong one. A few border tiles always fall in the neighbour's pack.

### How a pack is made

**Make the packs once as a trial and read which are "new".** Only the state's own pack and Maharashtra (the shared files) should be. A new id means that every player of that state downloads it again. Inland Karnataka first changed Kerala's too, for two reasons to look for:

- **Far ground outside every box.** 28 coarse tiles south-east of Bengaluru, in Tamil Nadu, fell to Kerala, the last line in the list, so somebody with only Karnataka had a gap there. Karnataka has a box for them now (`[491520, -860160, 614400, -675840]`). It is lent: when Tamil Nadu gets its pack, take it out again, since boxes otherwise hold only the pack's own state.
- **A few height samples at the common edge** (six in three tiles, at most 0.7 m). The published tiles were put back.

`tools/package/scenery_pack.py` sorts the built files into packs, writes the licence text into each and compresses them. Parts stay under GitHub's 2 GiB per file, so a large state is sent in parts and is still one download. A pack's id is made from its content: an unchanged pack is not uploaded or downloaded again.

### Tests to extend

- `game/tests/test_scenery.gd`: each new airport in its pack, and the state in `test_each_state_is_in_one_pack_that_names_it`. A new pack also goes in `ALL` and, if it is one, `ADD_ONS`.
- An area that joins an existing pack changes that pack's line of places, outline, licence (Google's line, if it is new there) and size. A town label on the small map may collide with one that is there: look before you add it.
- `tools/test_regions.py` makes throwaway regions: give them orders far above the real ones (90 and up).
- `game/tests/scenery_fixture.gd`: the new pack's sizes in `BYTES`.
- `tools/package/test_scenery_pack.py`: one tile of the pack in `TILES`, and its licence.
- `game/tests/test_scenery_ui.gd`: `test_the_longest_pack_name_fits_its_buttons`, if the name is long.

## 10. Game data, tests and documents

| File | What |
|---|---|
| `game/world/airport_cities.json` | City of each airport |
| `game/atc/facilities.json` | Published station names, transition altitude, one-way runways |
| `game/world/tree_species.gd` | Trees that suit the climate |
| `tools/mag_grid.py` | Only if the area leaves 6 to 38° N, 66 to 98° E |
| `CREDITS.md`, `docs/LICENSING.md` | Any new source |
| `README.md`, `docs/USAGE.md`, `docs/STATUS.md`, `docs/site/index.html` | Pack table with sizes, airports, what is new |
| `docs/BUILDINGS-PLAN.md`, `docs/TERMINALS.md` | New looks and terminals |
| `docs/releases/<version>.md` | One "- " line for players, six at most |

Then run every `tools/test_*.py` and `tools/package/test_*.py`, and the full game suite:

```bash
tools/test_all.sh
```

Fly one flight per group of airports, on Low and on High, by day and by night. Look at the houses, the runway, the terminal and the frame rate. Windowed runs come to the front, so ask the owner first.

## 11. Release

1. **Set the version** in `game/project.godot`: `make_release.sh` takes only that one.
2. **Commit** after the full suite passed on that tree (new scenery changes `data/`, which `--changed` cannot see). Show the owner the diff of the trusted test scripts first.
3. **Build the packs** with `tools/package/make_release.sh`. Write the sizes it prints into the tables.
4. **Upload** after the owner's yes: `tools/package/publish_release.sh scenery <version>`. Then commit and push `packaging/scenery.json`. An add-on that is not ready can stay behind: leave its entry out of `build/scenery-need.json` before the upload, and the game shows it as "not out yet" (Gujarat, 2026-12-26). The other packs cannot go one by one: the runway list and the terrain index of every airport are in Maharashtra's pack, and tiles move between neighbours when a border moves.
5. **Make the draft:** the Release workflow on GitHub (USAGE.md "Making a release", step 2) builds the game with the new packs.
6. **Install the draft** and try it: download the new pack, start at one of its airports, remove it, download it again.
7. **The owner signs** the draft (the same section, step 4). Until then no player sees the new state.

## After it is out

- Set the phase in WORLD-PLAN.md and `docs/STATUS.md` to done.
- Write what was left out, with the reason, in the research file's `gaps`.
- **Write what you learned into this page, in the step where it was needed**, before the session ends: a step that was missing or wrong, a trap, a source that turned out empty. Put it in the order of work, not in a list of its own.

## Next states

All of these are researched. The order follows the map frame and the packs that exist.

| Order | State | Pack | Needs first |
|---|---|---|---|
| done | Karnataka inland (Bengaluru, Mysuru, Hubballi, Kalaburagi) | joined Karnataka | built 2026-12-29; its runways and looks are the nearest example |
| 2 | Tamil Nadu west (Coimbatore, Madurai, Thoothukudi) | new; takes Kanyakumari from Kerala | nothing |
| 3 | Maharashtra inland (Nashik, Shirdi, Aurangabad and more) | joins Maharashtra | a decision: the first download grows beyond 1.05 GB |
| 4 | Telangana, Kurnool in Andhra Pradesh | new | nothing |
| 5 | Madhya Pradesh west, Rajasthan, Delhi, Haryana, Punjab, Chandigarh, Himachal, Jammu and Kashmir, Uttarakhand, Uttar Pradesh west | new, some shared | more OSM extracts (step 1) |
| 6 | Everything east of 78.6° E | new, or joins its state | the central and east map frames |
