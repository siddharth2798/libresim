# What `./run.sh` does

`./run.sh` is the one-shot setup and launch script. It is idempotent: every step runs only when it is needed, so the first run takes hours and later runs start the game in seconds. Option list: `./run.sh --help`. General usage: [USAGE.md](USAGE.md) section 1.

It builds the whole coast on your computer. The scenery regions a player downloads belong to the packages only: `tools/package/make_release.sh` cuts them out of the finished `data/processed` ([USAGE.md](USAGE.md#scenery-in-a-package)). `--region` below chooses what to build and has nothing to do with them.

```
./run.sh [options] [--] [game args...]     e.g. ./run.sh --airport=VABB --stand
```

Options not listed below (and everything after `--`) go to the game.

| Option | Effect |
|---|---|
| `--setup-only` | do everything except launch the game |
| `--skip-data` | skip downloads and the pipeline; launch even if data is incomplete |
| `--region=all\|<id>` | default `all` also fetches the corridor regions; `<id>` is a file in `tools/regions/` (`mumbai_pune`, `konkan_kerala`, `leh`), the corridor is fetched when that region's `kind` is `corridor`. Ladakh's raw data is never fetched here: run `tools/39_fetch_region.py`; unknown or path-like ids are refused |
| `--a320` | also fetch the FlightGear A320-family data and regenerate `game/aircraft/a320/{aero,config}.json` (step 06a) |
| `--force-step=NN` | re-run pipeline step NN (repeatable) |
| `--dry-run` | print the plan and what would run or be skipped, and why; change nothing |
| `--yes`, `-y` | answer yes to every prompt |

## Before step 1

- **bash:** macOS ships bash 3.2; the script needs bash 4+ (associative arrays). It re-executes itself under Homebrew's bash (`/opt/homebrew/bin/bash` or `/usr/local/bin/bash`), or tells you to `brew install bash`.
- It changes into the repo root and starts logging: all output is also appended to `data/run.log`. A failure prints the step it was in and the log path.

## The 8 steps

1. **System tools and Godot.** Checks for python3, `gdalwarp`, the GDAL Python bindings, venv/ensurepip, curl or wget, git, unzip and pdftotext. Missing packages are found for apt, dnf (Fedora), pacman or Homebrew; the install command is printed and run (with `sudo` where the manager needs it) only after you say yes. Then looks for Godot 4.7.2 at `~/.local/bin/godot` or on `PATH`; if missing it offers to download it into `~/.local/share/godot` and symlink it. On macOS, Homebrew auto-update is switched off for the run.
2. **Plan.** Prints the raw data still to download (size of each file, total in GB), the pipeline steps that will run with the reason and the usual time (from `data/run.log`, else a built-in table). Asks `Continue? [y/N]` when there is real work. With nothing stale it says "Everything is up to date".
3. **Python venv (`tools/.venv`).** Creates it (with system site-packages, for GDAL) and pip-installs whatever is not importable: osmium, jsbsim, mapbox_earcut, shapely, matplotlib, pillow, numpy.
4. **Raw data (`data/raw`).** Downloads what is missing: Copernicus DEM 30 m and 90 m tiles, the Geofabrik western-zone OSM extract, OurAirports CSVs, the JSBSim aircraft data, Sentinel-2 imagery (inner and outer), the corridor pack (`--region=all`), the A320 data (`--a320`), and the loading-screen films (199 MB, a GitHub release asset named in `tools/loader_films.env`; optional: a failed download only warns, `LOADER_FILMS=0` skips it; docs/USAGE.md "Loader films").
5. **Data pipeline (`tools/NN_*.py`).** Runs the stale steps in this order: `05 28 29 31 04 02 03 06 09 11 12 19 13 15 17 20 21 09 27 14 16 10` (airports and navaids, airways, real ILS records, SIDs and STARs, OSM, terrain heights, imagery, c172 model json, runways, land class, outer ring, WorldCover, stands, terminals, airport fixups, roads and rivers, shore, runways again, pavement, ILS, terminal models, buildings). Each step is described in the next section.
6. **Godot first-run import.** Runs `godot --headless --path game --import` once, when `game/.godot/imported` does not exist or a `class_name` script is missing from the class cache (after a `git pull`).
7. **Summary.** Warns if `terrain/meta.json`, `runways.json` or `airports.json` is missing, and prints disk use and total time.
8. **Launch.** On macOS exports `SDL_JOYSTICK_MFI=0` and `SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1` (joystick detection, see USAGE.md). Registers the applications-menu entry via `launch.sh --register-only`, then `exec`s `godot --path game -- <game args>`. It refuses to launch if the data is incomplete (unless `--skip-data`).

## The pipeline steps, one by one

Rows are in run order (`PIPELINE` in `run.sh`). "Needs" lists the upstream steps that re-trigger a step when they run (`DEP` in `run.sh`). Ground tiles are indexed by level L (0 = finest) and tile x/y in the local ENU world frame.

| Step | Script | What it does | Writes (under `data/processed/` unless noted) | Needs / notes |
|---|---|---|---|---|
| 05 | `05_airports_navaids.py` | Reads the OurAirports CSVs for the Mumbai-Pune box and the Konkan-Kerala corridor; converts to world metres plus lat/lon. The 15 eAIP aerodromes take the published elevation and reference point from `tools/ref/aerodromes_aip.json`. | `airports.json`, `navaids.json` | none; `ref/aerodromes_aip.json` is an input |
| 28 | `28_airways.py` | Reads ATS routes from the AAI eAIP HTML pages (designator, ordered points, coordinates) for routes crossing the regions. Not for navigation. | `airways.json` | network the first time (cached in `data/raw/aai`) |
| 29 | `29_ils_aip.py` | Reads the ILS of each sim airport from its AAI eAIP AD 2.19 page (runway end, ident, frequency, category, antenna coordinates, glide angle where the remarks give one). Not for navigation. | `ils_aip.json` | 05; network the first time (cached in `data/raw/aai`); offline it keeps the old file |
| 31 | `31_procedures.py` | Reads the published SIDs and STARs from AIP supplements and the AD 2.24 SID charts (PDF), with altitude and speed limits. Not for navigation. | `procedures.json` | 05, 28; pdftotext, and network the first time (cached in `data/raw/aai`); without them it keeps the old file |
| 04 | `04_osm_extract.py` | One pass over the OSM extracts: runways and taxiways, aprons, major roads, water polygons, building footprints per level-0 tile (BFP2, `building/tags.py`: tags, all outer and inner rings, `building:part`), land-use polygons per tile, tagged structures per tile (STR1, `building/structure_tags.py`: chimneys, tanks, silos, cooling and water towers, roof-only canopies), and a tag-coverage count. Corridor building density follows `building_density.py`. | `osm/aeroways.json`, `osm/roads.json`, `osm/water.json`, `osm/buildings/`, `osm/landuse/`, `osm/structures/` | raw OSM pbf |
| 02 | `02_dem_tiles.py` | Copernicus DEM to world-frame heightmap tiles (16-bit), flattening runways and aprons. Corridor tiles come from their own packs. | `terrain/meta.json`, `terrain/h/<L>/` | 04, 05 |
| 03 | `03_imagery_tiles.py` | Sentinel-2 mosaic to BC1/DXT1 DDS imagery tiles with mip chains, same tiling as the heights. Corridor tiles use the 20 m mosaic, flat sea/land colour where there is no imagery. | `terrain/img/<L>/` | 02 |
| 06 | `06_jsbsim_to_json.py` | Converts JSBSim aircraft, engine and propeller XML into the game's aero expression trees and config. Outputs are committed, so this runs only if they are missing. | `game/aircraft/c172/{aero,config}.json` | none (06a does the A320 with `--a320`) |
| 09 | `09_runways.py` | Merges OSM runways and taxiways into start positions and render geometry; heights are sampled from the flattened DEM. Thresholds, declared distances and lights of the 15 eAIP aerodromes come from `tools/ref/aerodromes_aip.json` (an input). | `runways.json` | 02, 04, 05, 17. Runs twice: once early, once after 17 so heights match the levelled ground |
| 11 | `11_landclass.py` | Land-class mask per imagery tile: water (sea or OSM water), tree density from a vegetation index (minus buildings, roads, aeroways), other. Higher levels are downsampled. | `terrain/lc/<L>/` | 02, 03, 04 |
| 12 | `12_outer.py` | The outer ring: coarse heights (GLO-90/30 warped at 240 m, gaps filled), imagery and land class for levels 3-6, so the world never ends abruptly (reaches Kochi). Overwrites the clamped levels from 02/03/11. | `terrain/h/6`, `img/6`, `lc/6` (levels 3-6), extends `meta.json` | 02, 03, 11 |
| 19 | `19_worldcover.py` | ESA WorldCover 2021 (10 m, 11 classes) windowed reads into per-tile class masks for the per-class ground shader. | `terrain/wc/` (raw in `data/raw/worldcover/`) | 11, 12; network the first time |
| 13 | `13_airport_ops.py` | OSM airport ground infrastructure per airport (nearest OurAirports airport within 6 km): stands (gate or remote, jetbridge flag, heading), with `airport/stand_aim.py` repositioning stands whose left door no bridge could reach. | `airport_ops.json` | 04, 05 |
| 15 | `15_terminals.py` | Passenger terminal complexes per airport: terminal areas, parts and canopies, jet bridges, car parks, elevated roads. | `terminals/<ICAO>.json` | 04, 05 |
| 17 | `17_airport_fixups.py` | Edits the terrain tiles (levels 0-2) in place: levels the cut-and-fill airports (VANM, VOKN, VOSR), makes ground follow taxiway profiles, apron and stand ground, no water or trees on airfields. | `terrain/fixups.json` (tiles patched in place) | 02, 04, 05, 11, 12, 13, 15. Must run after 02/11/12; 09 is not a dependency because it re-runs after |
| 20 | `20_roads_rivers.py` | OSM roads and waterways rasterised as 4 m signed-distance tiles (plus ribbon class) so thin roads and rivers stay crisp in the shader. Roads never cross water. | `terrain/ro/0/` (cache `osm/ways.npz`, first pass about 5 min) | 04, 11, 17 |
| 21 | `21_shore.py` | Shore distance and "openness" of water per land-class tile, for foam, depth colour and calm backwaters. | `terrain/sd/<L>/` | 11, 12, 17 |
| 09 | (second run) | Runways again, now with the levelled airport ground. | `runways.json` | see above |
| 27 | `27_pavement.py` | Airport pavement masks: aprons, stands, runway and taxiway shoulders as 4 m RGBA tiles (concrete or asphalt, tyre marks, oil stains). There is no apron mesh. | `terrain/pv/0/` | 04, 09, 13, 17. Always rebuilt (`--force`), about 1.5 min |
| 14 | `14_ils.py` | Matches the real ILS records (`ils_aip.json`, `tools/ils_overrides.json`) to the runway ends (course check against the localizer antenna, mismatches logged) and writes them with `"simulated": false`, category and source; the other runways of 2000 m or more get a simulated ILS (made-up ident, cycling channel that no real ILS within 150 nm uses, `"simulated": true`). | `ils.json` | 09, 29 |
| 16 | `16_terminal_models.py` | Landmark terminal 3D models from the footprints plus per-airport recipes (`terminal/styles.py`), seated on the levelled ground. Lists their footprints so 10 skips those buildings. | `terminals/<ICAO>.glb`, `<ICAO>_model.json`, `terminals/landmarks.json` | 15, 17 |
| 10 | `10_buildings.py` | Extrudes OSM building footprints into per-tile meshes (BLD4: class per vertex, regional look per tile from `ref/building_styles.json`) with roof colours from the imagery, ground from the DEM, a roof form per building (`building/roofs.py`, `building/roof_mesh.py`), podium + tower setbacks, courtyards and `building:part` volumes (`building/footprints.py`, `building/massing.py`), near rooftop clutter and house shapes in `<tx>_<ty>.det` (`building/clutter.py`, `building/shapes.py`), tagged structures (`building/structure_mesh.py`), a class and height per building (`building/classes.py`, `building/context.py`, `ref/building_classes.json`: tags, footprint, OSM land use, WorldCover built-up), leaving out the landmark terminals; untagged (class-rule) heights stop 2 m under the runways' approach and transitional surfaces (`building/ols.py`, from `runways.json`); the AIP's obstacles (`building/aip_tops.py`, `ref/obstacles_aip.json`); ends with the `building/stats.py` budget report. | `buildings/<tx>_<ty>.bin`, `.col`, `.det`, `obstacles.json` | 02, 04, 09, 13, 16, 17, 19. Slowest step, about 20 min |

Ordering in one line: 17 patches what 02, 11 and 12 wrote, so it follows them (and 13 and 15); 20, 21 and 27 read the final water mask or stands, so follow 17; 16 needs 17's base heights; 10 goes last because it needs the landmark list from 16.

## When does a pipeline step re-run?

A step is stale when any of these hold (logic in `tools/run_stale.sh`):

- an output is missing, or the step was cut off last time;
- the content of an input changed, compared with the record of what the step was built from (`data/.stamps/<step>.hashes`);
- a step it depends on gave new results;
- there is nothing to compare with, so it cannot be known to be current;
- you passed `--force-step=NN`.

**Content decides, nothing else.** `tools/code_hash.py` takes a fingerprint of every input. A script counts by its code, so comments, docstrings and formatting rebuild nothing; other files count by their bytes. File times and the Python version do not matter, so a git checkout or a Python upgrade rebuilds nothing, and cannot hide a change either. `data/.stamps/file_hashes.json` remembers the fingerprints of big files to save time; you can delete it.

**New results or the same?** After a step ran, `tools/what_changed.py` compares the finished maps with those before. If nothing differs, the steps after it are skipped. That is why the plan says "if step 04 gives new results" and gives its time as "at most".

**Tiles.** Steps 03, 19, 20 and 21 keep finished tiles. `tools/made_from.py` records what each tile was made from (`data/.stamps/made_from/`), and only tiles whose own inputs changed are made again. The three files kept from the OSM extracts (`osm/ways.npz`, `osm/aeroway_areas.json`, `osm/aerodromes.json`) are kept the same way, through `made_from.extract_is_current`: they are read again when any extract changes or a far region's own one arrives. A step that keeps files must use `made_from.py`. Step 27 (pavement) always makes all its tiles.

**The same maps, whichever steps ran.** Step 17 changes height tiles in place, after steps 03 and 11 have read them. Run again by themselves, those two would read the raised ground and find less water next to airports. They read the heights through `tools/raw_heights.py`, which gives the originals that step 17 keeps (`terrain/fixups_orig/`). A new step that comes before 17 and reads heights must do the same (`tools/test_raw_heights.py`).

**Older records.** A record written before 2026-12-17 is compared the old way if this Python wrote it. If another Python wrote it, nothing can be compared and the step runs again, once.

**Moving helper modules.** The first line of a record ends in `layout N`. Raise `LAYOUT` in `code_hash.py` only in a commit that moves modules and rewrites their imports: the records are then written again without rebuilding.

**Keep the `IN[..]` lists exact.** A helper a step imports but `IN` leaves out never rebuilds it; one `IN` lists but the step does not import rebuilds it for nothing. A glob such as `tools/building/*.py` stands for a whole package that only that step uses; modules shared with other steps (`building/tags.py`, `terminal/ref.py`) are listed by name in each of them. `tools/test_run_inputs.py` checks every step against its real imports (it also guards the layout-tag re-record), and fails with the step and module when they differ. `common`, `regions`, `osm_regions` and `region_defs` are shared by nearly every step and left out on purpose. A far region's own OSM file (`data/raw/leh/leh.osm.pbf`) stands in the list of every step that reads all extracts (04, 13, 17, 20 and 27), so fetching it makes them stale; where it is not fetched it counts for nothing. The same test fails when a new far region is left out.

## Files involved

| File | Role |
|---|---|
| `run.sh` | the script; pipeline table (`OUT`, `IN`, `DEP`) and step functions |
| `tools/run_stale.sh` | decides which steps run |
| `tools/code_hash.py`, `tools/what_changed.py`, `tools/made_from.py` | fingerprints of inputs, of a step's results, and of single tiles (`tools/test_made_from.py`) |
| `tools/raw_heights.py` | the heights before the airport fixes, for steps 03 and 11 |
| `tools/run_raw.sh` | raw download list, sizes and fetch |
| `tools/run_progress.sh` | plan printing, progress lines, 15 s heartbeat (`RUN_HEARTBEAT=secs`) |
| `launch.sh` | double-click launcher: starts the game if ready, else opens a terminal running `./run.sh` |
| `tools/test_run_sh.sh` | tests all of the above in a scratch copy |
| `data/run.log`, `data/.stamps/` | log; per-step stamps and hashes |

`RUN_OFFLINE=1` uses the built-in size estimates instead of asking servers.
