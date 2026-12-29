# libresim: setup and usage

libresim is a desktop flight simulator for the Mumbai–Pune region, India's west coast from Kutch to Kanyakumari with Agatti in Lakshadweep, and Ladakh. You can fly a Cessna 172, a Cessna 208B Grand Caravan and an A320-family airliner. It runs on your own computer and works offline.

This file covers setup, running, keys and options, followed by a reference for developers.

- **Learning to fly the aircraft?** Read the [player handbook](site/index.html). It has the procedures, screens and step-by-step flights.
- **Working on the code?** Read [CLAUDE.md](../CLAUDE.md) for the conventions and [STATUS.md](STATUS.md) for what is done and what is next.

## Contents

- [Quick start](#quick-start)
- [1. Requirements](#1-requirements)
- [2. Getting the raw data](#2-getting-the-raw-data)
- [3. Building the game data](#3-building-the-game-data)
- [4. Playing](#4-playing): [start screen](#start-screen), [training](#training-mode), [challenges](#challenges), [options](#options-and-controls), [in flight](#in-flight), [command line](#command-line), [keys](#key-map), [airports](#airport-operations), [radio](#radio-and-atc), [damage](#landing-takeoff-and-damage), [navigation](#navigation-and-radios), [weather](#weather), [icing](#icing-and-rain), [Captain Pack](#thrustmaster-tca-captain-pack-x), [your files](#where-your-files-are)
- [5. Developer reference](#5-developer-reference): [tests](#automated-tests), [tick rates](#tick-rates), [flight log](#flight-log), [pilots](#pilots), [logbook](#logbook), [leaderboard](#leaderboard-and-result-card), [challenge data](#challenge-data), [debug scenes](#debug-scenes-and-probes)
- [6. Aircraft data](#6-aircraft-data): [adding an aircraft](#adding-an-aircraft), [limits and payload](#limits-systems-and-payload), [model and cockpit](#model-cockpit-lights-and-audio), [livery](#aircraft-data-livery), [displays](#displays), [A320 autoflight](#a320-autoflight), [Cessna 208B](#cessna-208b-grand-caravan-ex)
- [7. World and graphics](#7-world-and-graphics): [presets](#graphics-presets), [weather physics](#weather-physics), [clouds](#cloud-shape), [scenery](#scenery), [Godot quirks](#godot-quirks)
- [8. Building and installing release packages](#8-building-and-installing-release-packages): [making a release](#making-a-release), [packaging by hand](#packaging), [scenery by region](#scenery-in-a-package), [updates](#updates)
- [9. Models and licences](#9-models-and-licences)
- [10. Troubleshooting](#10-troubleshooting)

## Quick start

**With a package** (macOS or Linux): install it from the releases page, open it and choose your scenery. See [Installing on macOS](#packaging) and [Scenery in a package](#scenery-in-a-package). The rest of this section is for running from the project folder, which builds every region itself.

From a terminal, in the project folder:

```bash
./run.sh
```

This installs what is missing, downloads the raw data, builds the game data and starts the game. The first run downloads about 2.5 GB and takes hours. Later runs start in seconds.

Without a terminal, double-click the launcher:

- **Linux:** `Start libresim.desktop`. On GNOME, right-click it once and choose **Allow Launching**. Fedora's file manager does not offer that: run `./launch.sh` once in a terminal, and from then on open libresim from the applications menu.
- **macOS:** `Start libresim.command`. If macOS blocks it, right-click and choose Open. From macOS 15, allow it in System Settings → Privacy & Security → **Open Anyway**.

Each launch also adds libresim to the Linux applications menu. `./launch.sh --register-only` adds only the menu entry.

On macOS, install these first:

```bash
brew install bash gdal python
```

### What run.sh does

It first prints a plan: what it will download, which steps will run and why, and how long they should take. It then asks before continuing, and asks again before any `sudo` install. Everything is logged to `data/run.log`.

A step runs again only when its output is missing or the content of something it reads changed: a script's code, a data file, or the results of an earlier step. File times, comments and the Python version do not count. Steps that make many tiles redo only the tiles that are affected. Details: [RUN-SH.md](RUN-SH.md#when-does-a-pipeline-step-re-run).

| Option | Effect |
|---|---|
| `--dry-run` | Show the plan and change nothing |
| `--setup-only` | Build everything but do not start the game |
| `--skip-data` | Start without touching the data |
| `--region=all` | Default. `mumbai_pune` leaves out the corridor to Kochi |
| `--a320` | Also fetch the A320 source data and regenerate its JSON |
| `--force-step=NN` | Run one pipeline step again |
| `--yes` | Answer yes to every question |

Anything else is passed to the game, for example `./run.sh --airport=VABB --stand`. How each step works is in [RUN-SH.md](RUN-SH.md).

Sections 1 to 3 describe the same setup by hand. You can skip them if `run.sh` works for you.

## 1. Requirements

Tested on Pop!_OS / Ubuntu 24.04 and macOS.

| What | How to install | Notes |
|---|---|---|
| Godot 4.7.2, standard build | See below | `run.sh` offers to download it |
| GDAL with Python bindings | `sudo apt install gdal-bin python3-gdal`; Fedora `sudo dnf install gdal python3-gdal` | |
| pdftotext | `sudo apt install poppler-utils` (the same name with `dnf`; `poppler` on Arch and macOS) | Reads the published departure and arrival procedures. Without it, step 31 keeps its old output |
| Python venv | `python3 -m venv --system-site-packages tools/.venv`, then `tools/.venv/bin/pip install -r tools/requirements.txt` | The system packages flag is needed for GDAL. `run.sh` creates it, and repairs it if Python moved. Python 3.12 and older get NumPy 1, because the GDAL of those systems needs it; if an older `tools/.venv` says "numpy.core.multiarray failed to import", delete it and run `./run.sh` again |
| Blender | `sudo apt install blender` | Only to regenerate aircraft models |
| QGIS | `sudo apt install qgis` | Optional, for looking at the data |
| Disk | About 3 GB | |

Install Godot by hand on Linux:

```bash
mkdir -p ~/.local/share/godot ~/.local/bin && cd ~/.local/share/godot
curl -LO https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
unzip Godot_v4.7.2-stable_linux.x86_64.zip && rm Godot_v4.7.2-stable_linux.x86_64.zip
ln -sf ~/.local/share/godot/Godot_v4.7.2-stable_linux.x86_64 ~/.local/bin/godot
```

`~/.local/bin` is often not on the PATH, so the commands here use the full path `~/.local/bin/godot`.

## 2. Getting the raw data

You do this once. Everything goes into `data/raw/`, which git ignores. Run the commands from the project folder. Sources are listed in `tools/01_fetch_notes.md`.

```bash
# Terrain heights: Copernicus GLO-30, 6 tiles, no account needed
mkdir -p data/raw/dem && cd data/raw/dem
for t in N18_00_E072_00 N18_00_E073_00 N18_00_E074_00 N19_00_E072_00 N19_00_E073_00 N19_00_E074_00; do
  curl -fLO https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_${t}_DEM/Copernicus_DSM_COG_10_${t}_DEM.tif
done; cd -

# Terrain heights for the outer ring: GLO-90. Tiles over open sea do not exist, so some fail.
mkdir -p data/raw/dem90 && cd data/raw/dem90
for lat in 16 17 18 19 20 21; do for lon in 70 71 72 73 74 75 76; do t=N${lat}_00_E0${lon}_00
  curl -fsLO https://copernicus-dem-90m.s3.amazonaws.com/Copernicus_DSM_COG_30_${t}_DEM/Copernicus_DSM_COG_30_${t}_DEM.tif || true
done; done; cd -

# OpenStreetMap, western India (about 220 MB)
mkdir -p data/raw/osm
curl -fL -o data/raw/osm/western-zone-latest.osm.pbf https://download.geofabrik.de/asia/india/western-zone-latest.osm.pbf

# Airports, runways and navaids
mkdir -p data/raw/ourairports
for f in airports runways navaids airport-frequencies; do
  curl -fL -o data/raw/ourairports/$f.csv https://davidmegginson.github.io/ourairports-data/$f.csv
done

# JSBSim aircraft data
git clone --depth 1 --filter=blob:none --sparse https://github.com/JSBSim-Team/jsbsim.git data/raw/jsbsim/src
git -C data/raw/jsbsim/src sparse-checkout set aircraft/c172p engine

# Satellite imagery (20-40 min, about 0.5 GB), then the outer ring (about 15 min).
# Run them again if they report download errors: the outer one resumes.
tools/01b_fetch_imagery.sh
tools/01c_fetch_outer_imagery.sh
```

`LAYER=s2cloudless-2023_3857 tools/01b_fetch_imagery.sh` uses another year's imagery.

### The corridor to Kochi

```bash
tools/.venv/bin/python tools/01d_fetch_corridor.py all
```

This takes about 40 minutes and can be resumed. It downloads about 1.1 GB of heights, 180 MB of imagery and 560 MB of OpenStreetMap data.

### Loader films

The short films on the loading screen (199 MB) are not in git. `run.sh` downloads them from a GitHub release, checks their hash and unpacks them into `game/ui/loader/`. They are optional: without them the loading screen is a dark backdrop with a spinner. `LOADER_FILMS=0 ./run.sh` skips them.

By hand: download the URL in `tools/loader_films.env` and unzip it into `game/`. Every frame also needs a `.import` file containing `[remap]`, an empty line and `importer="keep"`. Without it Godot imports each frame as a lossless texture, 484 MB in all.

To publish new films:

1. Shoot them with `tools/shoot_loader_films.sh [clip ...]` (`c172_gate`, `a320_ghats` ...). It needs a visible window. The scenes are in `game/tests/showcase_film_scenes.gd`: Max preset, motion blur and depth of field off, 1920x1080. The aircraft stays in the left third, clear of the briefing card.
2. Run `tools/.venv/bin/python tools/check_loader_films.py`. It looks at every frame for blur, stutter, repeated frames and things that pop in, and exits with 1 when it finds any. Look at the frames it names, and shoot that clip again. A set with an unexplained finding is not published. Saving the frames again at JPG quality 80 takes a set from 241 to 198 MB with no visible loss (39.5 to 40 dB); run the check again afterwards.
3. Run `python3 tools/pack_loader_films.py --version N` with a new number. It writes the zip, updates `tools/loader_films.env` and prints the `gh release create` command.
4. Publish the release before you push the commit.

The loading screen uses filmed frames, not a live 3D scene: a live scene would need the very terrain, aircraft and shaders that are being loaded, and would slow the load. A frame costs about 10 ms on a worker thread and one texture upload.

## 3. Building the game data

`./run.sh` does all of this in the right order. The scripts are in `tools/`, and each one is run as `tools/.venv/bin/python tools/<script>`. Output goes to `data/processed/`, which you can delete at any time and build again.

Run order: `05 28 29 31 04 02 03 06 09 11 12 19 13 15 17 20 21 09 27 14 16 10`. Step 09 runs twice because step 17 changes the ground under the runways.

| Step | Script | Makes |
|---|---|---|
| 05 | `05_airports_navaids.py` | Airports and navaids. The 15 eAIP aerodromes take the AD 2.2 elevation and reference point from `tools/ref/aerodromes_aip.json` |
| 28 | `28_airways.py` | Published airways (AAI eAIP). Needs the network the first time |
| 29 | `29_ils_aip.py` | Real ILS records (AAI AIP). Needs the network the first time |
| 31 | `31_procedures.py` | Published SIDs and STARs. Needs pdftotext, and the network the first time |
| 04 | `04_osm_extract.py` | Runways, roads, water, buildings and land use from OpenStreetMap |
| 02 | `02_dem_tiles.py` | Height tiles, with runways flattened |
| 03 | `03_imagery_tiles.py` | Imagery tiles. Redoes those whose imagery changed |
| 06 | `06_jsbsim_to_json.py [aircraft]` | `aero.json` and `config.json` of an aircraft (committed) |
| 09 | `09_runways.py` | Runways and taxiways, with the eAIP facts (see "Runways as published" below) |
| 11 | `11_landclass.py` | Water and tree masks. OSM lakes and backwaters keep their islands as land (`water_polys.py`). Takes the heights from before step 17 (`raw_heights.py`). Coral islands have their own tree thresholds (`coral_islands.py`) |
| 12 | `12_outer.py` | The outer terrain ring |
| 19 | `19_worldcover.py` | ESA WorldCover land classes. Downloads about 150 MB the first time. The source has open sea where Agatti and Kavaratti are: there the land comes from step 11's tree mask (`tools/ref/coral_islands.json`) |
| 13 | `13_airport_ops.py` | Stands, gates, jet bridges and the taxi network |
| 15 | `15_terminals.py` | Terminal footprints |
| 17 | `17_airport_fixups.py` | Levels airport ground; removes water and trees from airfields. At airports built on cut ground (`LEVELLED`: VANM, VOKN, VOSR) it also cuts a hill from the older DEM that pierces a runway strip or the transitional surface down to the platform (only ever lower, blended over 200 m, no trees on it; `tools/test_hill_cut.py`), which removes Navi Mumbai's Ulwe hill. Last, adds field relief to the heights (`terrain_relief.py`): gentle swells of up to 2 m, none on water or airfields |
| 20 | `20_roads_rivers.py` | Road and river tiles |
| 21 | `21_shore.py` | Shore distance, for foam and shallow water |
| 27 | `27_pavement.py --force` | Apron and shoulder pavement |
| 14 | `14_ils.py` | Matches ILS records to runway ends. The threshold is the landing threshold; a real ILS has its antennas where AD 2.19 puts them |
| 16 | `16_terminal_models.py` | 3D terminal models |
| 10 | `10_buildings.py` | 3D buildings, with the AIP's real obstacles (`tools/ref/obstacles_aip.json`), and `obstacles.json`, their red lights. About 20 minutes in a full run |

Scripts you run only when you need them:

| Script | Use |
|---|---|
| `07_preview.py 1` | Preview image of a terrain level. Add `x0 y0 x1 y1` to zoom in, or use `quicklook` for a mosaic |
| `india_research.py` | Checks and lists the research on airports to add (`docs/research/india`): `--status`, `--check`, `--render` |
| `state_check.py buildings\|airports\|boxes\|packs` | Where OSM is thin, the built runways against the AAI eAIP, the boxes a state's pack needs, and the packs against the state borders ([ADDING-A-STATE.md](ADDING-A-STATE.md)) |
| `runway_picture.py <ICAO>` | A satellite picture with the ends of the built runways, for an airport without an official runway figure (`.cache/runways/`) |
| `18_compare_fdm.py` | Flies 11 manoeuvres in libresim and in JSBSim and plots both ([FDM-VS-FLIGHTGEAR.md](FDM-VS-FLIGHTGEAR.md)) |
| `26_terrain_textures.py` | Rebuilds the ground textures, which are in git |
| `30_planform.py c172 a320` | Aircraft ground-shadow shapes |
| `apron_roughness.py` | Checks how flat the aprons are |
| `blender/convert_c172p.py`, `blender/convert_c172p_interior.py` | Rebuild the Cessna 172 model and cockpit, which are in git. Run them with Blender: `blender -b --factory-startup --python tools/<script>` |
| `prop_windmill.py` | Remakes the Cessna propeller's windmilling values in `config.json` |
| `blender/crease_normals_glb.py <glb> --check` | Finds model faces that would be drawn black ([Model normals](#model-cockpit-lights-and-audio)) |

What each step reads, and when it runs again, is in [RUN-SH.md](RUN-SH.md).

**Runways as published.** `tools/ref/aerodromes_aip.json` holds the eAIP (AIRAC 29-10-2026) facts of 15 aerodromes:
AD 2.2 elevation and reference point, and per runway the AD 2.12 width and threshold / end coordinates and the AD 2.13
declared distances, plus hand-read AD 2.14 / 2.15 lighting (see "Airport lights"). Step 09 matches
each OSM runway to it (both thresholds within 60 m of the axis) and writes per end, in metres from the paved end,
`thr` (the landing threshold) and `rex` (the runway extremity: pavement before it is a stopway or blast pad), and
`lda`, `tora`, `landing` / `takeoff` (false = closed that way) and `lights`. A runway the eAIP does not list at an
aerodrome it covers becomes a taxiway (Leh's 07L/25R and 06/24); an OSM way more than 60 m short of the published end
is moved out to it (Goa). The game reads these through `world/runway_info.gd` (defaults: no offsets, open both ways):
threshold paint, aiming point and touchdown zone from the landing threshold (touchdown-zone paint at every ILS end and on
every runway of 1200 m or more, A14 5.2.6.2; its lights only where AD 2.14 lists them, else at the ILS ends), arrows over a displaced threshold, yellow
chevrons over 60 m or more of stopway, threshold and end lights, PAPI and approach lights from the threshold, and no
taxi guidance to an end closed to take-off. Checks: `tools/.venv/bin/python tools/test_aip_runways.py` and the
`test_aip_runways` / `test_aip_runway_data` suites.

Things to know when changing the pipeline:

- **World frame.** Positions are metres east and north of 18.75° N, 73.40° E. Map metres and game metres are the same. Mumbai (VABB) is at about (-55997, 37576) and Pune (VAPO) at (54856, -18505).
- **Script numbers are unique.** A new script takes the next free number, now 43. `tools/test_script_numbers.py` checks it.
- **Helper packages.** `tools/building/`, `tools/terminal/` and `tools/airport/` hold shared modules. Run one with `PYTHONPATH=tools python3 -m building.stats`. `tools/test_run_inputs.py` fails if `run.sh` does not track a module that a step imports.
- **Corridor.** Steps 02, 03 and 11 take `--region` and `--workers N`. After running 09 again, run 02, 03 and 11 again for the corridor, because they flatten ground using its runways.
- **Jet bridges.** After changing them, check with `godot --headless --audio-driver Dummy --path game res://tests/debug_jetway_audit.tscn`.

### Adding a region

Adding an Indian state or union territory, from research to a published pack: follow [ADDING-A-STATE.md](ADDING-A-STATE.md). This section explains the build parts.

A region is one file, `tools/regions/<id>.json`. The keys are documented at the top of `tools/region_defs.py`.

1. Add the JSON file. `kind` is `grid` (a box), `corridor` (a strip along a coast) or `zones` (circles round airports and sights, with only the coarse ring between them: Gujarat, South Kerala).
2. Fetch its raw data. `01d_fetch_corridor.py` does this for a corridor, `39_fetch_region.py` for a region with its own `raw_dir` (Leh, Gujarat, South Kerala, inland Karnataka). A region outside the western and southern OSM extracts needs a new entry in `osm_regions.PBFS`.
3. If it lies beyond the outer ring, widen `OUTER_TOTAL` or `OUTER_SOUTH` in `tools/common.py`.
4. Run the pipeline. The game finds the new terrain by itself.
5. For every airport, strip and helipad in it, follow the rules for Indian aerodromes ([india_all_aerodromes.md](knowledge/airports/india_all_aerodromes.md), section 11) and add its sheet to `tools/ref/airport_sheets.json`:

```bash
tools/.venv/bin/python tools/airport_rules.py VOML       # one airport: class, official facts, heights allowed, what it must have, its sheet
tools/.venv/bin/python tools/airport_rules.py --audit    # every airport with a runway in the built data: sheet complete, runways as published
```

The official facts come from `tools/ref/aerodromes_india.json`: 136 aerodromes from the AAI eAIP. For a new AIRAC cycle, run `tools/aip_india.py DD-MM-YYYY`; it downloads the pages it does not have (`tools/aai_eaip.py`) into `data/raw/aai/`. `tools/test_airport_rules.py` fails when an airport in `aerodromes_aip.json` has no complete sheet.

**A far region** (Ladakh, `tools/regions/leh.json`) lies outside the outer ring and the Geofabrik extracts, so it brings its own raw data and coarse ring. It names `raw_dir` (its files under `data/raw/<raw_dir>/`, so the main steps' cached inputs do not change), `osm` (its own extract) and `outer` (a box of coarse tiles at levels 3 and 4 around it). Build it with:

```bash
tools/.venv/bin/python tools/39_fetch_region.py leh            # DEM, imagery, OSM (Overpass): about 30 min
tools/.venv/bin/python tools/04_osm_extract.py                 # reads the region's extract too
tools/.venv/bin/python tools/02_dem_tiles.py --region leh
tools/.venv/bin/python tools/09_runways.py
tools/.venv/bin/python tools/40_region_outer.py leh            # the coarse ring, levels 3 and 4
tools/.venv/bin/python tools/03_imagery_tiles.py --region leh
tools/.venv/bin/python tools/11_landclass.py --region leh
```

then `./run.sh --setup-only --force-step=19` for the rest. It sees the region's new OSM file and runs the steps that read it (04, 13, 17, 20, 27) and those that follow from them. It does not see that you ran 11 by hand, so 19 (WorldCover) is forced; the buildings read its classes. Step 40 is not part of `run.sh`, which is why the list above is run by hand. Without `data/raw/leh` the pipeline skips the region. In a package it is an add-on (`"addon": true` in `core/scenery/regions.json`): never offered at the first start nor by "Download everything", fetched when a flight there asks for it or from its own row in Options → Scenery.

**A `zones` region** (`tools/regions/gujarat.json`, `kerala_south.json`, `karnataka_inland.json`) is built the same way, but its pictures and heights come in pieces, which can run side by side: `39_fetch_region.py <id> dem`, `dem90`, `img` and `outer`. The base map's outer ring grew with it: `01d_fetch_corridor.py dem90` and `outer` fetch the added north, west and east strips.

**Buildings OSM does not have.** OSM is thin in Gujarat (two or three thousand buildings within 10 km of Bhuj, Jamnagar or Bhavnagar airport). A region with `"open_buildings": {"min_confidence": 0.7}` also gets the outlines of [Google Open Buildings](https://sites.research.google/gr/open-buildings/) (CC BY 4.0 or ODbL): `tools/43_open_buildings.py <id>` reads the big files as a stream and keeps only what lies in the region's circles, and step 04 adds them (`tools/open_buildings.py`). OSM always wins, nothing is put on a runway, an apron or water, small sheds far from any airport are left out, and outlines are added only until a tile holds 24,000 buildings, largest first (OSM's own are never cut), so that no filled city is much heavier to draw than Mumbai. Class, height and look follow the same rules as for an untagged OSM building. `"zones"` limits it to the named circles. Test: `tools/test_open_buildings.py`.

**Airport facts.** `tools/aip_aerodromes.py <ICAO> ...` reads runways, declared distances and lights of an Indian airport from the AAI eAIP into `tools/ref/aerodromes_aip.json` (entries marked `"auto"`; those read by hand are never touched; `--compare` checks one against the other). `tools/aip_obstacles.py` does the obstacles. `tools/mag_grid.py` makes the magnetic variation grid from NOAA's WMM2025.

**Special buildings.** `tools/special_buildings.py <id> --top 60` lists the forts, temples, stadiums, lighthouses and towers OSM knows in a region. Research them, then add them to `tools/ref/landmarks_reference.json`. A place OSM draws only as an area carries its own `ring` or `size_m`.

The look of its buildings is a style card in `tools/ref/building_styles.json`, with its colours in `game/world/building_looks.json` (BUILDINGS-PLAN.md "Regional looks"). Real ILS and airways exist for India only; elsewhere airports get a simulated ILS, except where a straight-in 3° path would hit terrain (`NO_SIMULATED` in `tools/14_ils.py`: Leh). Test with `tools/.venv/bin/python tools/test_regions.py`.

### A320 data

The A320 flight model comes from the FlightGear A320-family files, licensed GPL-2.0-only ([LICENSING.md](LICENSING.md)). The result is already in git, so you need this only to regenerate it. `./run.sh --a320` runs the first two commands. The downloaded files are treated as untrusted: they are read, never executed.

```bash
tools/22_a320_fetch.sh                                        # about 2.5 MB, at a pinned commit
tools/.venv/bin/python tools/06_jsbsim_to_json.py a320        # writes aero.json and config.json
tools/.venv/bin/python tools/test_jsb_convert.py              # converter tests
tools/.venv/bin/python tools/23_a320_reference.py             # flies the original in JSBSim, for tuning
```

The converter changes the original data in three places. It moves the thrust to the model's engines, increases rudder authority so an engine failure at V2 can be controlled, and raises maximum lift so stall speeds match the published ones. The reasons are in [A320-STATUS.md](A320-STATUS.md); the property names are in `tools/A320_DATA_NOTES.md`.

### A320 model

Also already in git. To rebuild it you need Blender 5 (tested with 5.2.3). Credits and changes are in `third_party/a320-family/SOURCE.md`.

```bash
tools/24_a320_models_fetch.sh                                 # about 87 MB; run 22_a320_fetch.sh first
tools/.venv/bin/python -I tools/35_a320_textures.py
B=/Applications/Blender.app/Contents/MacOS/Blender
$B -b --factory-startup --python tools/blender/convert_a320.py
$B -b --factory-startup --python tools/blender/convert_a320_cockpit.py
tools/.venv/bin/python -I tools/34_a320_sections.py
```

After the cockpit converter, also run `a320_seats.py` and the flight-deck half of `a320_bake.py` in `tools/blender/`. Check the result with `tests/debug_a320_model.tscn`.

## 4. Playing

Start the game with `./run.sh`, or directly:

```bash
cd game
~/.local/bin/godot --path .          # run the game
~/.local/bin/godot -e --path .       # open the Godot editor
```

On macOS, starting Godot directly needs two environment variables for joysticks to work: see [Captain Pack](#thrustmaster-tca-captain-pack-x).

This section is a summary. The [handbook](site/index.html) explains each screen and procedure.

### Start screen

The game first asks **who is flying**. Add a pilot, or pick one and press Enter. Each pilot has their own keys, scores, saved flights and logbook (see [Pilots](#pilots)). A new pilot is asked "Have you flown before?", which only sets where things start, and gets a short tour. Options → Training aids → First steps plays the opening and the tour again.

**Home** offers Free flight, Training and Challenges. Click one, or press 1, 2 or 3. Below them are the Saved flights, Controls and Options buttons; the top bar has Handbook, Credits and Quit (press Quit twice). When there is something to continue, a card lets you fly your last setup again (R) or start the next lesson (C).

**Free flight** opens on a map with a side panel of four numbered steps. **Next** at the bottom of the panel goes to the next step and **Back** to the one before; on the last step Next becomes **Fly**. A step you have been past gets a tick. Every step starts at a sensible value, so you can click any step, or press **Fly** (bottom left) at any time. You can also pick an airport, runway or stand on the map itself.

| Step | What you set |
|---|---|
| **Where** | Departure airport (a drop-down: click for the list, or type a code, name or city), runway, stand or a start in the air, and a route |
| **Aircraft** | Aircraft, call sign, fuel and load, paint |
| **Conditions** | Weather, time of day, wind |
| **Extras** | Failures and recording |

Keys: 1 to 4 open the steps, Page Up / Page Down step through them, Ctrl+Enter flies, Esc goes back. Longer explanations (loading limits, weather presets, turbulence, icing, recording cost) are in tooltips; hover over the short line.

If something looks wrong, the button reads **Fly anyway** and the game asks before it starts. It asks about: too much weight, centre of gravity out of limits, a runway that is too short, more than 5 kt of tailwind, too much crosswind, a route below the ground, or too little fuel for the route. It never blocks you.

**Starting positions**

- **Runway:** engine running. Tick "cold & dark" to start with everything off.
- **Stand or gate:** always cold and dark, with the parking brake set.
- **In the air:** on final approach at the aircraft's own height, distance and speed. With a route you can start on one of its legs instead. A start that would lie in the ground (straight in to Leh's runway 25) begins 150 m above it. With no runway chosen, Leh starts on 07, the only end open for landing.

**Call sign.** It is painted on the aircraft and used on the radio. The defaults are VT-LBR (Cessna 172), VT-CVN (Caravan) and VT-ZZA (A320).

**Paint.** Press Paint on the Aircraft tab to choose colours (also of the tail number), add pictures and save presets.

**Route.** Choose a destination and let the game plan it directly, from VOR to VOR or along airways, or build it yourself on the map. Click to add a point, drag to move one, right-click to remove one.

- Mumbai and Navi Mumbai have published SIDs and STARs. Pune has SIDs only, because its arrivals are radar vectored.
- The page shows a navigation log, the fuel needed and the ground along the route.
- Plans can be saved, and imported from or exported to MSFS and Little Navmap (`.pln`).
- In flight, change the route on the moving map (N, then E) or with Esc → Edit route.

**Weather.** Presets are Clear, Fair, Scattered, Broken, Overcast, Winter haze and Monsoon. "More weather" has the individual settings. **Live weather** reads the real report for the chosen airport. It is off by default, and sends only a station code or coordinates rounded to about a kilometre.

**Failures.** Choose a system and when it should fail: at the start, after some minutes, at an altitude or at a speed. Or ask for random failures without being told which.

**Recording.** Records picture and sound to `.mkv` in `recordings/` (about 5 MB/s at 720p). F8 starts and stops it in flight. If `ffmpeg` is installed you also get an MP4; if it is missing or does not run, the line shown at the stop says the file stays MKV.

### Training mode

Home → Training, or `--lesson=<id>`. Lessons do not change your Free flight setup.

| Aircraft | Lessons (id) |
|---|---|
| Cessna 172 | The controls (`controls`), The dials (`dials`), Straight and level (`level`), Turns, climbs and descents (`turns`), Cruise practice (`cruise`), Takeoff (`takeoff`), Landing (`landing`) |
| Caravan | Turboprop start (`c208_start`), Taxi with beta (`c208_taxi`), Takeoff (`c208_takeoff`), Circuit (`c208_circuit`), Landing with reverse (`c208_landing`), Engine failure and feathered glide (`c208_engine_failure`) |

**The controls** is for someone who has never flown. The aircraft hangs still in the air and cannot crash. You try each control and see what it moves. A bar at the bottom shows only the keys to hold; each fills over 2 seconds. When every way is held, the bar says what the control is for, **Why?** opens the steps from the input to the aircraft, and **Next** (or Enter) moves on, only when you press it. **Skip** leaves a control for later. All seven held gives three stars. "The controls, 1 of 7" at the top left opens the list of controls. The lesson shows the moves of the device that is plugged in (keyboard, joystick or gamepad, or the Thrustmaster Captain Pack once its profile is applied), with a picture of a joystick or Captain Pack; **Change** in the list overrides the choice.

**The dials**, **Straight and level** and **Turns, climbs and descents** follow on from it, in still air. At Full guidance a card explains each new idea while the flight waits (Enter goes on), a ring marks the dial to look at, and a live copy of that dial sits beside the instruction. The reason for each step is written under it, and after 25 seconds a hint takes its place. Keys are shown as you have set them. The dials ends with a check: point at the dial that answers each question.

In the other lessons:

- The current instruction shows as a subtitle with short cues such as "Airspeed 8 kt low". The coach's calls ("Too much bank") show in the same box. F4 shows the full lesson card. Options → Training aids makes the card the default.
- Help level is Full guidance, Hints only or Minimal. On the command line add `,full`, `,light` or `,off`.
- You get one to three stars. If the lesson can no longer be finished, it ends and says why. F5 or **Try again** restarts it.

### Challenges

Home → Challenges, or `--challenge=<id>`. These are difficult landings flown without help and scored out of 1000. 800 points is three stars and 550 is two. Every attempt has the same wind and gusts.

The chosen challenge is shown as a briefing: its length, runway and time of day, the aircraft choice, a wind card (the runway and wind on a compass, the crosswind in large figures with its gusts, and a bar with a red mark at the aircraft's crosswind limit), tiles for sky, time and start, then **To score well**: the goal and the scored items in order, and your best score.

| Challenge (id) | Aircraft | The problem |
|---|---|---|
| Crosswind at Pune (`xwind_pune`) | C172, Caravan, A320 | A gusty crosswind straight across runway 28 |
| Monsoon ILS into Mumbai (`ils_mumbai_night`) | A320 | Night, heavy rain, 600 ft cloud base |
| Spot landing at Juhu (`spot_juhu`) | C172, Caravan | Touch down on a white bar 150 m past the threshold |
| Short field in the Konkan (`short_konkan`) | C172, Caravan | Stop before the red line on a 992 m strip |
| Mountain strip at Aamby Valley (`strip_aamby`) | C172, Caravan, A320 | A hot, high 1,196 m runway in wind |
| Down the Indus valley into Leh (`valley_leh`) | A320, Caravan, C172 | 10,700 ft among snow-capped peaks, no straight-in final: down the valley and a late turn onto runway 07. Needs the Ladakh add-on |

**Leh.** The start is 8 nm out, 25° off the extended centreline over the Indus valley floor (`setup.air_offset`, `core/air_offset.gd`), heading for a point on final 2 nm out; a straight-in 3° path hits the hills from 3 nm. It is a clear February morning at 9:30, 80 km visibility, -14 °C at the field and a density altitude of about 9,300 ft. Snow lies above 11,800 ft (`setup.snow_line_ft`; without it the season's line, `world/snow_line.gd`): the ridges are white over a bare valley floor. Leh has no ILS and the game makes none (a 3° path from the west meets the hills). Runway 07 (landing only; 25 is for take-off, eAIP AD 2.13) climbs about 3 % (the elevation model; no official figure found), so the ground rises to meet the wheels: flare a little earlier. The probe pilots allow for it from the ground ahead (the Cessna's lean mixture and slope-aware pitch, the A320 crew's flare height and sink target, `tests/a320_challenge_crew.gd closure_factor`). Probe scores (2026-12-20, one run each): Cessna 1000, Caravan 997, A320 922, all three stars.

- Only a crash or a gear failure gives no score. Every other flight that ends is scored: the part marks (0 to 1000, `training/challenge_score.gd`) times one factor per broken rule (`training/challenge_faults.gd`). A rule in `challenges.json` has a `"severity"`: `minor` ×0.95, `moderate` ×0.85 (the default), `major` ×0.70, `severe` ×0.50. The factors multiply, so two mistakes cost less than twice one and the score never reaches zero. A rule that fires is kept once in `run.faults` (the flight goes on); `ChallengeFaults.apply` turns the list into the final score and the deductions (reason, tip, severity, points; the points add up to the loss).
- **A challenge ends when the aircraft stops.** The last step of every challenge is `"done": [["gs", "<=", 2], ["wow", "==", 1]], "hold": 1` (on the ground, 2 kt or less, for a second); the card appears by itself and the chime plays (`training/challenge_sound.gd`, `training/sounds/challenge_complete.ogg`: a cymbal swell into a crash, 4.8 s, on the `UI` bus, loaded in the background at the start of the challenge; made by `tools/sound/make_challenge_chime.py`, no sample used). A challenge that stands still on the ground for 2 s with steps unflown also ends, and those parts score 0. `left_runway` counts only above 15 kt, so a taxiway turn-off at a walking pace is not a fault.
- **Go-around.** Before the wheels touch (the roll-out step is not current, `wow` 0), climbing 300 ft above the lowest point of the approach (itself under 1000 ft AGL) at 300 ft/min or more for 3 s restarts the approach: step 0, no faults, no numbers, `run.go_arounds` + 1, a toast, the clock keeps running (`ChallengeFaults.go_around`, thresholds `GA_*`). A bounce after touchdown is not a go-around. The flight log has an `abort` event for each fault (with severity) and the result carries `base`, `deductions` and `go_arounds`.
- The A320 versions are flown by hand. Engaging the autopilot is a `major` fault. Autothrust and the flight director are allowed.
- An aircraft is offered only when the challenge was written for it and the runway is long and wide enough.

### Options and controls

**Options** are on the home screen and the pause screen, and save as you change them.

| Tab | Contents |
|---|---|
| Sound | Volume and mute for each group. The sliders follow loudness (50 % is −12 dB, 25 % is −24 dB). Changed while paused in flight, a group plays for 2.5 s so you can hear it. Master, Radio (ATC) and Cockpit (callouts) also set the spoken voices. Music is the piece in the menus and on the loading screen: one player (`ui/menu_music.gd`) carries on from screen to screen and fades out when the flight appears. The piece is generated by `tools/sound/make_menu_music.py` |
| Graphics | Preset, renderer, render resolution, edge smoothing, aircraft paint (surface detail, wear), effects |
| Display & units | UI size, reduce motion, units |
| Screen layout | Your own arrangement of instruments for the outside views, one for each aircraft: move, resize or hide every piece |
| Flight controls | Keyboard feel, smoothing, automatic rudder, flight log |
| Radio / ATC | Call sign, radio assist, circuit traffic, ILS auto-tune (C172), ATC voice |
| Training aids | Training callouts and their voice, A320 cockpit callouts, coaching style; on the start screen also a replay of the opening story and tour |
| Scenery | Download or remove regions of a packaged game (see [Scenery in a package](#scenery-in-a-package)) |
| Internet | Internet on or off, update checks |

**Control feel:**

- *Yoke keys.* Spring returns to centre when you let go. Sticky stays where you leave it.
- *Auto-coordination* moves the rudder with the ailerons. Use it if you have no pedals.

**Voices.** Spoken callouts and ATC use the system's text-to-speech. Linux needs `sudo apt install speech-dispatcher espeak-ng`, on Fedora `sudo dnf install speech-dispatcher speech-dispatcher-espeak-ng` (the .rpm brings them). Options shows the command for your distribution (`SpeechService.missing_note`).

**Controls** sets keys, joysticks and gamepads. Each action can have three keys. For a joystick, press **Bind** and move the axis; **Tune** sets inversion, range, deadzone and curve. A bound axis replaces the keyboard for that action.

**Saved flights** continue exactly where you saved.

### In flight

- **Esc** pauses. From there you can change the weather, save or load, set failures, edit the route, or leave.
- **F11** saves quickly and **Shift+F11** loads.
- **R** replays the last 10 minutes. Space plays, ← and → jump 5 seconds, [ and ] change speed. **Take control** continues flying from that moment.
- **F9** breaks or repairs any system.
- **Fast time.** Point at **▶▶ 1×** beside the flight data and choose 1×, 2×, 3× or 5×, or press Shift+. (faster), Shift+, (slower) and Shift+/ (back to 1×). It works in the air, not in lessons, challenges or a replay. See [Fast time](#fast-time).
- After a crash you can restart (F5), watch the replay or start a new flight.

### Command line

Options after `--` skip the start screen.

```bash
cd game
~/.local/bin/godot --path . -- --airport=VAJJ                          # Juhu, longest runway
~/.local/bin/godot --path . -- --airport=VAPO --air=2000               # on final to Pune at 2,000 ft
~/.local/bin/godot --path . -- --aircraft=a320 --airport=VABB --stand  # A320 at a gate, cold
```

| Option | Meaning |
|---|---|
| `--airport=ICAO` | Any airport in the data. Default VAJJ |
| `--aircraft=ID` | `c172` (default), `c208` or `a320` |
| `--runway=NN` | For example `27`. Default: the longest runway |
| `--stand[=NAME]` | Start at a stand, for example `--stand="Bay 40"` |
| `--air[=ft]`, `--air-nm=N`, `--air-kt=N` | Start on final: height above the field, distance, speed |
| `--cold` | Everything off |
| `--callsign=VT-ABC` | Call sign |
| `--livery=body=#c8101a,accent=#f2f2f2` | Paint colours; `number=` is the tail number. Add `c172:`, `c208:` or `a320:` in front for one aircraft |
| `--view=NAME` | cockpit, chase, orbit, free, tower, wing, tail or flyby |
| `--quality=NAME` | low, medium, high, ultra or max, for this run |
| `--tod=H`, `--day=N` | Local time in hours (IST), day of the year |
| `--weather=NAME` | clear, fair, scattered, broken, overcast, "winter haze" or monsoon |
| `--live-weather` | Real weather for the airport |
| `--wind=DDD/SS[GNN]` | For example `270/15G25` |
| `--vis=M`, `--rain=0..1`, `--clouds=0.6@3500`, `--icing=0..1` | Single weather settings. Put them after `--weather` |
| `--fail=ID[,ID]`, `--fail=ID@MIN` | Failures at the start or after some minutes. Ids are in `game/systems/failure_catalog.gd` |
| `--random-failures` | One random failure, 2 to 30 minutes in |
| `--lesson=ID`, `--challenge=ID` | Start a lesson or challenge |
| `--menu` | Open the start screen with these options filled in |
| `--record` | Record the session |
| `--clean` | Hide all UI |
| `--shot=FILE --time=S` | Fly hands-off for S seconds, save a picture, quit |
| `--no-flightlog` | Write no flight log |

### Key map

Flight keys can be changed under Controls. Keys match by position on the keyboard. F1 shows the keys of the aircraft you are flying.

**Flying**

| Key | Action |
|---|---|
| ↑ / ↓ | Nose down / up |
| ← / → | Roll |
| Z / X | Rudder left / right, and steering on the ground |
| Page Up / Page Down (or = / −) | Throttle |
| ' / ; | Mixture richer / leaner |
| Home / End (or Shift+↑ / Shift+↓) | Trim nose down / up |
| ] or F7, [ or F6 | Flaps down / up |
| B, or , and . | Brakes: both, or left and right |
| Shift+B | Parking brake |
| Y | Fly with the mouse |

The number pad also works: 8 2 4 6 for pitch and roll, 0 and Enter for rudder, 7 and 1 for trim.

**Switches**

| Key | Action |
|---|---|
| Shift+M / Shift+V | Master switch / avionics |
| M, hold S | Magnetos, starter |
| Shift+F / Ctrl+F | Fuel selector / fuel shutoff |
| Ctrl+B, N, S, L, T, H | Beacon, nav, strobe, landing and taxi lights, pitot heat |
| L / Shift+L | Panel lights brighter / dimmer |

**Views and windows**

| Key | Action |
|---|---|
| C, or 1 to 8 | Camera: cockpit, chase, orbit, free, tower, wing, tail, fly-by |
| Drag (left or right), wheel, V | Cockpit: look around, zoom, re-centre. Chase and orbit: drag circles the aircraft (chase: left button), the wheel sets the distance, double-click or V resets. Chase: a right drag looks around from where the camera is, while it keeps following the aircraft. Wing, tail, free: drag looks around (`ui/camera_orbit.gd`) |
| Ctrl+click in the cockpit | Zoom in on an instrument |
| Tab | Instrument layout in the outside views |
| H | Flight data: small, full or off |
| N | Moving map |
| ` | Radio |
| F1, F2, F3, F4 | Keys, checklists, performance, lesson card |
| F5 | Back to the start |
| F8, F9, F10, F11, F12 | Record, failures, settings, quick-save, credits |
| J, K, R | Controls, callouts, replay |
| Shift+. / Shift+, / Shift+/ | Fast time: faster / slower / back to 1× |
| Esc | Pause |

The free camera moves with W A S D and Q / E; Shift is faster.

**On the ground**

| Key | Action |
|---|---|
| T | Taxi route |
| P | Pushback. Release the parking brake first; P again stops |
| Shift+J | Jet bridge |
| O, Shift+O, Ctrl+O | Front left door, all passenger doors, all cargo doors |
| U | Ground vehicles |
| Backspace | Dismiss the taxi message |

Pushback starts only when the jet bridge is away and the doors are shut.

**A320**

| Key | Action |
|---|---|
| Alt+= / Alt+− | Thrust levers to the next / previous detent |
| Num * or Ctrl+X (hold) | Reverse |
| \\ / / | Speedbrake out / in. / again at the end arms the ground spoilers, as does Ctrl+/ |
| Ctrl+G, Ctrl+A | Landing gear, autobrake |
| Ctrl+E / Ctrl+D, Ctrl+I | Engine 1 / 2 master, engine mode |
| Ctrl+U, Alt+U | APU master, APU start |
| Ctrl+1 to Ctrl+5 | AP1, AP2, A/THR, LOC, APPR |
| Alt+[ ] / Alt+← → / Alt+↑ ↓ / Alt+; ' | Turn the speed, heading, altitude, vertical speed knob |
| Add Shift to those | Pull the knob with the "up" key, push it with the "down" key |
| Ctrl+Backspace / Ctrl+Shift+Backspace | Disconnect autopilot / autothrust |
| Ctrl+M | Acknowledge warnings and cautions (A320 MASTER WARN / CAUT; Caravan G1000 WARNING softkey: stops the repeating chime, `systems/cas_aural.gd`) |
| Ctrl+W, Alt+E / Alt+D | Wing anti-ice, engine 1 / 2 anti-ice |
| Alt+T, R, W, O | Take-off, runway turn-off, wing, logo lights |
| Alt+Z / Alt+X, hold Alt+Y | Rudder trim, pedals off the nose wheel |

**Caravan**

| Key | Action |
|---|---|
| Alt+Z / Alt+X, Alt+, / Alt+. | Rudder trim, aileron trim |
| Ctrl+Page Up / Page Down | Propeller lever |
| Ctrl+Home / End | Condition lever |
| Alt+− | Power lever one detent back, into beta |
| Num * or Ctrl+X (hold) | Reverse |
| Alt+A, F, Q | Autopilot, flight director, yaw damper |
| Alt+H, N, P, B | HDG, NAV, APR, BC |
| Alt+L, V, C, Shift+Alt+L | ALT, VS, FLC, LVL |
| Alt+G, hold Alt+S, Alt+K | Go-around, CWS, autopilot disconnect |
| Alt+Num 2 / Num 8 | Nose up / down |
| Ctrl+Shift+← → / ↑ ↓ / , . | Heading bug, selected altitude, course |
| Ctrl+Shift+H | Heading bug to the present heading |

**Mouse.** Click switches and levers in the cockpit. Turn a knob with the wheel or by dragging. On the A320, click pushes a knob and Shift+click pulls it.

### A first flight from Juhu

1. Page Up to full throttle. Keep straight with Z and X. You will need right rudder.
2. At 55 kt, hold ↓ gently to lift off.
3. Climb at 74 kt. Trim until it flies level by itself.
4. Reduce to about 2400 RPM to cruise. The Ghats are 45 km east and Pune is about 120 km east-southeast.

**Starting a cold Cessna:** Shift+M (master), hold ' (mixture rich), a little throttle, M three times (magnetos BOTH), then hold S until it fires.

### Airport operations

- **Taxi guidance (T).** Draws a green line along the real taxiways to the runway, or to the apron after landing. A follow-me car leads the way.
- **Pushback (P).** A tug pushes you back and turns the tail toward the taxiway.
- **Gates.** With the A320 parked, the brake set and the engines off, the jet bridge docks and the door opens. Baggage, fuel and ground power vehicles arrive. Ground power feeds the aircraft through EXT PWR until the first engine starts.
- **Callouts (K).** An instructor's voice for speeds, heights and warnings. Off by default.
- **Runway lights.** The PAPI shows two red and two white on a 3° path.

Mumbai, Navi Mumbai, Pune, Kochi, Kannur, Dabolim, Mopa, Mangaluru and Shivamogga have models of their real terminals ([TERMINALS.md](TERMINALS.md)). Parked service vehicles do not move. Other aircraft: see "Circuit traffic" below.

### Radio and ATC

Press ` or click the radio bar to see up to four calls, the suggested one first. Choose with the arrows and Enter, or 1 to 4. A asks for a repeat, H shows the history, V switches the voice.

- **Radio assist** is on by default. It tunes COM1 for you and suggests the next call. Turn it off in Options for a realistic radio.
- **E** in the open radio shows the emergency page: MAYDAY, PAN PAN, transponder 7700 and 7600. After an engine failure, a fire or with very little fuel, "Declare MAYDAY" heads the normal list by itself. The tower gives you a runway and priority, and other traffic leaves. "Cancel MAYDAY" ends it.
- **Circuit traffic.** Light aircraft fly the circuit and taxi at the nearest small or medium airport (Juhu, Kolhapur, Kochi's naval field, Ratnagiri and others): one on Low, two on Medium, three on High, four on Ultra and Max. The tower fits you in: "hold short, traffic on final", "line up and wait", "number 2", "continue approach", "go around". They keep clear of you. There are none in lessons and challenges, at large airports, at Leh, in bad weather, or from 22:00 to 05:00. Turn it off with Options, Radio / ATC, Circuit traffic. To check it without a window: `godot --headless --audio-driver Dummy --path game res://tests/debug_traffic.tscn -- --airport=VAJJ --runway=26 --stand=3 --dur=3000 --preset=ultra` runs the traffic fast, prints `BAD` for a jump, an aircraft below the ground or two too close, and gives the cost of a tick.
- Small fields have no controller, so your calls are announcements. Juhu and Navi Mumbai have no published frequency and answer on any.
- Flying without a clearance gives one note per flight and never stops you. ATC stays quiet in lessons.
- **Numbers follow the aerodrome**, not sea level. The VFR "not above" altitude is the 500 ft step above field + 1500 ft: 2000 ft at Mumbai, 3500 at Pune, 12,500 at Leh. Airline clearances work the same way: approach and go-around 3000 ft at Mumbai, 6000 at Bengaluru, 13,500 at Leh. The initial climb is never above the transition altitude, and a flight level is given only above it (FL130 at Kochi, FL260 at Leh). Transition altitudes are in `atc/facilities.json` (AIP ENR 1.7).
- **ATIS and tower** give the field's temperature (Leh is about 21 °C colder than sea level) and the cloud height above the field, rounded down to 100 ft. Wind is "calm" below 1 kt and a gust is said when it is 10 kt or more above the mean. Visibility and QNH are rounded down, as reports do.
- **Leh** lands on 07 and takes off from 25 whatever the wind (AIP AD 2.20, `runway_rules` in `atc/facilities.json`). The taxi route leads to the end ATC clears: it leaves out ends closed to take-off (`GroundChoice.takeoff_penalty`), and it scores the wind with the same helpers as ATC (`GroundChoice.headwind`, the grid wind vector against the grid heading; `headwind_true`, the true wind against the true heading), which agree to 0.01 m/s.

Phrases and logic: [ATC.md](ATC.md).

### Checklists

F2 opens the checklists of your aircraft. Items the game can detect tick themselves; tick the others with a click or Enter. Ctrl+Page Up and Page Down change the list. You can move, resize and fade the window, and it remembers.

### Landing, takeoff and damage

Mistakes have consequences. All of these numbers are data in each aircraft's `aircraft.json`.

| Event | Result |
|---|---|
| Touchdown faster than about 590 ft/min | Hard landing, airframe damaged |
| Faster than about 900 ft/min, or 510 on the nose wheel | Gear collapses |
| Touching down sideways: more than 8° (C172, Caravan) or 6° (A320) off your track | Gear damaged |
| More than 10° (C172, Caravan) or 12° (A320) | Gear folds |
| Propeller touches the ground | Engine destroyed; above about 25 kt, a crash |
| Wingtip touches the ground above 10 kt, or landing in water | Crash |
| Tail strike | Airframe damaged |
| Hitting a tree, building, terminal, jet bridge, vehicle or mast with any part | Crash at any speed |

Normal taxiing, parking and pushback never count as hitting something.

Flying too fast, after two seconds above the limit:

| Aircraft (KIAS) | Limit | Note above | Damage above | Breaks above |
|---|---|---|---|---|
| C172, clean | VNE 163 | 163 | 185 | 222 |
| C172, flaps 10° / 20–30° | 110 / 85 | 110 / 85 | 132 / 102 | – |
| Caravan, clean | VMO 175 | 175 | 215 | 258 |
| Caravan, flaps 15° / 30° | 150 / 125 | 150 / 125 | 180 / 150 | – |
| A320, clean | VMO 350 | 350 | 381 | 438 |
| A320, CONF 1 / 1+F / 2 / 3 / FULL | 230 / 215 / 200 / 185 / 177 | the limit | 276 / 258 / 240 / 222 / 212 | – |

Going beyond the load limit (C172 and Caravan +3.8 / −1.52 g, A320 +2.5 / −1 g) damages the airframe, and 1.5 times that breaks it. The damage speeds are estimates from certification rules, not published figures.

The limits are indicated airspeeds: `fdm/damage.gd` turns the flight model's calibrated airspeed into KIAS with the same table the airspeed indicator uses (`systems/airspeed_cal.gd`, from `aircraft.json` `systems.pitot_static`). The C172's indicator reads about 3 kt over CAS at speed, so 161 KCAS is already over VNE.

On the A320, OVERSPEED warns 4 kt above the limit shown on the PFD. Above 210 kt, CONF 1+F retracts to CONF 1 by itself. The PFD's amber VLS band and red low-speed strip are hidden on the ground: they appear 10 s (VLS) and 1 s (strip) after lift-off and go 1 s after touchdown, so a bounce keeps them (`instruments/pfd/vls_shown`, `alpha_shown`). VMAX always shows.

After each landing a card grades the touchdown: BUTTER (under 120 ft/min), SMOOTH (300), FIRM (600), HARD (900), DAMAGED.

Not modelled: tyre bursts, engine damage from heat or overspeed, bird strikes.

### Instruments

The Cessna 172 has the classic round gauges. Scroll or click the left or right half to turn a knob. Shift turns faster.

- The **heading indicator** drifts about 4° in 15 minutes. Middle-click it to match the compass.
- The **attitude indicator** is vacuum driven. The aircraft has two pumps, and either one is enough. If both fail, it slowly topples.
- The **warning lights** (`systems/annunciators.gd`, drawn by `ui/gauges/annunciator_strip.gd`) are L / R LOW FUEL, OIL PRESS, L / R VAC and VOLTS. Each flashes for 10 s, then stays on. They are on the 3D panel, in the Full layout, and as the piece "Warning lights" in a custom layout.
- The **compass** shows real turning and acceleration errors.
- The **airspeed indicator** follows the handbook's calibration table for each flap setting: it reads 48 KIAS at the clean stall (53 KCAS), 40 KIAS at the flaps-30 stall (48 KCAS), and 3 kt high in cruise (120 KIAS at 117 KCAS).

### Navigation and radios

**C172 radio stack.** Two COM/NAV radios, ADF, DME, transponder and GPS. Scroll over a standby frequency to tune it and click ⇄ to swap. VOR1, with the glideslope needle, uses NAV1; VOR2 uses NAV2 and has no glideslope. For an ILS, tune NAV1. Range depends on altitude and terrain: low behind the Ghats you lose the Pune VOR. The radios need avionics power.

**Moving map (N).**

| Key or mouse | Action |
|---|---|
| Wheel, + / − | Zoom |
| Drag | Pan |
| Space | Follow the aircraft |
| O | North up or heading up |
| G | Fit the route |
| Click an airport or navaid | Fly direct to it |
| Shift+click | Add a leg |
| E | Edit the route |
| Backspace | Clear the route |

The small round map in the Split layout works the same way. Double-click it for the full map.

**ILS.** Runways with a real ILS use the published ident, frequency and category: Mumbai 27, 09 and 14, Navi Mumbai 08 and 26, Pune 28, Kochi 09 and 27, Goa and others. Their other ends have none, as in reality. Shivamogga, whose ILS is not published, has a simulated one, marked `*` on the map.

**ILS auto-tune.** The A320 tunes NAV2 to the ILS you are flying: the arrival runway of your route, or the runway you are lined up with. On the Cessna and the Caravan it is an option, is off by default, and tunes NAV1: the Cessna's glideslope needle is on NAV1, and on the Caravan you set the CDI to NAV1. It replaces the VOR that NAV1 started on. Tuning that radio by hand overrides it. The radio is `radios.ils` in `aircraft.json`. To hand it back on the A320, type `AUTO` on the MCDU RAD NAV page and press L2. Above 6,000 ft without a route, the A320 tunes the ILS only once LOC or APPR is armed.

**A320 route.** The planned route is already in the MCDU. You can also type it on the INIT page as `VABB/BBB/VAPO`. Departure and arrival runways, SID and STAR are on the same page. With the autopilot on, NAV flies it, and managed climb and descent respect the altitude and speed limits.

### A320 autopilot

The handbook section [Flying with the autopilot](site/index.html#a320-ap) teaches this step by step. In short:

- **Push** a knob to let the aircraft manage it, **pull** it to fly the value you set.
- Turning a knob alone does not change the mode. For a climb, set the altitude and then push or pull.
- With both autopilots on and an ILS captured, it lands itself. It needs gear down and CONF 3 or FULL.
- EXPED is not modelled. The thrust levers do not move by themselves.

Technical detail is in [A320 autoflight](#a320-autoflight).

### Weather

Press F10 in flight to change it.

- **Wind** is stronger and slightly turned higher up. Gusts come and go around the mean. Hills give lift on the windward side, and sink and rotor behind them.
- **Clouds** act on the aircraft: rough air inside, lift under growing cumulus, sink between them. Storms have downbursts and strong shear, so avoid them.
- **Rain** reduces visibility, makes the runway slippery (a braked stop takes about 1.8 times as long in heavy rain) and slightly reduces lift.
- The A320's **weather radar** shows rain on the navigation display. Heavy rain hides what is behind it.
- **Sun and moon** are real for your position and date. Times are IST.
- **Cloud base** on the start screen (presets, the slider, `--clouds=0.5@3500`, lessons and challenges) is the height above the departure airport, as a METAR gives it. The flight adds the airport's elevation, so the Monsoon deck is 1200 ft above Pune or Leh, not below the ground. The F10 slider in flight is the height above the departure airport too; only the property `weather/cloud_base_ft` is above sea level. The temperature setting is the sea-level value.
- **Altimeter and temperature:** set to the QNH, the altimeter reads the airport's elevation on the ground. Above it, cold air makes it read high and warm air low, by about 4 % of the height above the airport for every 10 °C off the standard: 1,000 m above Leh on a day 30 °C colder than standard you are more than 100 m lower than it says. The flight-data bar and the pause screen show the same altitude as the gauge; the height above the ground is the true one. The station is the elevation of the airports around you, blended by distance (`FieldElev.around`, `environment/station_m`; `AtmosphereISA.altimeter_m`). Test: `test_altimetry.gd`.

**Live weather** combines the nearest METAR within 50 km with a forecast for winds aloft. Pune has no METAR, so it uses the forecast alone. Without a connection it uses the last download, then your preset. "Update during flight" refreshes every 15 minutes. Check the sources with `tools/check_live_weather.sh`. Only the observation is read: a TEMPO or BECMG trend, remarks, and weather in the vicinity (VCSH) or recent weather (RERA) do not make rain or storms now. Cloud up to 45,000 ft and sea-level temperatures from −40 to +60 °C are kept, so a cold Leh morning or a high Leh deck stays as reported.

### Icing and rain

Ice forms in cloud between about +2 and −20 °C. In this climate that is usually FL150 to FL250, so it concerns the A320 far more than the Cessna. The Icing setting decides how much.

- Ice adds drag, raises the stall speed and reduces engine power. A fully iced Cessna stalls about 12 % faster.
- An iced pitot tube makes the airspeed wrong. Use pitot heat (Ctrl+H) in the Cessna. The A320's probes are heated automatically.
- The A320 has wing and engine anti-ice, which cost some thrust. The display shows ICE DETECTED.
- Leave the icing conditions and the ice melts or sublimates.

Not modelled: the weight of the ice, ice on the tail, de-icing boots, ground ice.

**Rain you see.** Outside views draw faint, thin streaks stretched by the speed past the camera, none within about 4 m, at 60 % of the preset's particle count (`world/rain_particles.gd`, `look`). A streak is never drawn thinner than 1.5 pixels; one that would be thinner fades instead (`world/rain_streak.gdshader`, `MIN_PX`), so distant rain is not drawn as rows of dots. Tower and fly-by rain falls nearly straight down. The cockpit keeps its bolder streaks. Raindrops on the camera lens are an option in Graphics, off by default.

### Thrustmaster TCA Captain Pack X

The Airbus edition sidestick and quadrant have their own profile. The game offers it when it finds one, or use Controls → Joystick & gamepad → **Reset: Airbus Captain Pack**.

Before you start:

1. Set the switch on the back of the sidestick to **PC**. In Xbox mode macOS and Linux see no joystick.
2. Plug the quadrant into the computer or a hub, not into the sidestick.
3. In the game, move each lever once. macOS reports nothing until a lever moves.

| Control | Cessna 172 | A320 |
|---|---|---|
| Stick, twist, trigger, hat | Pitch and roll, rudder, brakes, trim | Same |
| Red button | Cockpit view | Same |
| Base keys X, Y, A, B | Map, flaps up, flaps down, parking brake | Same |
| Front of base | Next camera, pause | Same |
| Thrust lever 1 | Throttle | Engine 1, with CL, FLX/MCT, TOGA and reverse |
| Thrust lever 2 | – | Engine 2 |
| Flaps lever | Flaps | Flaps. Notch 1 is 1+F on the ground and 1 in the air |
| Speed brake lever | Mixture | Speedbrake. Arm with `/` |
| Engine masters | Master 1 is the magnetos | Engine masters |
| Engine mode | START is the starter | CRANK, NORM, IGN/START |
| Gear lever, autobrake | – | Same. Autobrake BTV and LO give LOW, 2 and 3 give MED, HI gives MAX |
| Parking brake | Parking brake | Same |

**Captain Pack map.** On the same page, a picture shows every control and lights it up when you move it. Click a control to see or change what it does for each aircraft. **Identify** teaches the game a button it does not know.

**Checking the hardware.** `./tools/check_a320_controls.sh` opens a checklist that ticks each control as you move it, and writes the result to `/tmp/a320_check_report.txt`.

The numbers were measured on macOS. On Linux they have not been checked, so use **Bind** if something is wrong.

**macOS joysticks.** On macOS 27, Godot finds no joysticks unless two variables are set. `run.sh`, the launcher and the packaged app set them. If you start Godot yourself:

```bash
SDL_JOYSTICK_MFI=0 SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1 ~/.local/bin/godot --path game
```

### Where your files are

Godot keeps your files in a folder written as `user://` in this document:

- macOS: `~/Library/Application Support/Godot/app_userdata/libresim`
- Linux: `~/.local/share/godot/app_userdata/libresim`
- Windows: `%APPDATA%\Godot\app_userdata\libresim`

| File | Contents |
|---|---|
| `options.cfg`, `audio.cfg`, `graphics.cfg`, `ui.cfg` | Options, sound, graphics, screen layout |
| `pilots.json` | The list of pilots |
| `pilots/<id>/` | One pilot's keys, joystick settings, scores, lessons, last flight, `saves/`, `plans/` and logbook |
| `liveries/` | Paint presets and pictures |
| `flightlogs/` | The last 10 flight logs |
| `updates/` | Update downloads and their log |
| `scenery/`, `scenery.cfg` | The installed scenery regions of a packaged game, and where they are ([Scenery in a package](#scenery-in-a-package)) |

Recordings go to `recordings/` in the game folder, or to this folder when the game's own folder is read-only.

**Files from other people.** A save, a plan or a livery preset may come from someone else, so none of them can run anything or reach outside its folder (`tests/test_security.gd`):
- Loading a save keeps this computer's recording settings (`Situation.LOCAL_KEYS`: record, its folder, size, rate, MP4). The save's own are ignored.
- Saved property values are plain data: text that would make an object or load a file (`Situation.UNSAFE_VAR`) is dropped, not parsed.
- Save names are files of the saves folder only (`SituationStore.plain`).
- The MP4 conversion passes the paths to the shell as `$1` and `$2` (`SessionRecorder.convert_args`). A quote in a folder name can no longer run a command.
- Scenery pack lists may only name paths below `data/` (`SceneryStore.rel_ok`). The update list's packs must name a region the game knows.
- Updates take only a release list signed with the release key, and every file must match its SHA-256 ([Making a release](#making-a-release)). Live-weather answers are capped at 2 MB.

## 5. Developer reference

Paths in this section are inside `game/` unless they start with `tools/`, `docs/`, `data/` or `third_party/`. `godot` stands for `~/.local/bin/godot`. Pass `--audio-driver Dummy` on every command that starts Godot for a test or a probe; it keeps the game silent.

### Project layout

```
tools/             offline Python pipeline (section 3)
data/raw           downloads (not in git)
data/processed     generated tiles and JSON (not in git)
game/core          shared state, files, options, pilots, updates
game/fdm           flight model
game/systems       electrical, fuel, hydraulics, autopilots, failures, replay
game/avionics      radios, GPS, route building
game/instruments   gauge and display data
game/world         terrain, weather, airports, scenery
game/aircraft/<id> one aircraft as data; aircraft/common is shared code
game/input         keyboard, mouse, joysticks
game/ui            menus, panels, maps, cameras
game/training      lessons and challenges
game/atc           radio and air traffic control
game/tests         test suites, probes and debug scenes
```

### Finding code

- **Code map.** `.cache/code_map.md` has one line per script and shader: path, class and purpose. Search it with `grep -i "route" .cache/code_map.md`. `python3 tools/code_map.py --install-hook` keeps it up to date through git hooks.
- **graphify** (optional) builds a searchable graph of the Python tools and the docs: `graphify query "<question>"`. It cannot read GDScript. `tools/gd_graph.py` adds the game's scripts and property paths to the graph. `graphify hook install` edits `.gitattributes`; undo that before you commit.

### Property tree

All shared state is in one tree of named values (`core/props.gd`), such as `fdm/cas_mps` or `systems/electrical/bus_volts`. Modules talk to each other only through it.

A path is just a string, so a typing mistake silently reads the default. Two checks catch that:

- `tests/test_props_paths.gd` fails when a script reads a path that nothing writes. A read that is meant that way goes into its `UNTRACED` list with a reason.
- `run_tests.tscn -- --props-misses` prints every path that was read before it was set.

When code needs an object rather than a value (the replay, the failure manager, the radios), it asks by role: `Services.find(get_tree(), Services.REPLAY)`. It returns `null` if there is none. To add a role, edit `core/services.gd`, add the node to that group, and add a row to `PROVIDERS` in `tests/test_services.gd`.

### Automated tests

```bash
tools/test_all.sh --changed                # before a commit: the quick suites, and the slow ones your changes can affect
tools/test_all.sh                          # before a merge: everything, in parallel
TEST_JOBS=2 tools/test_all.sh              # with 2 workers
tools/test_all.sh --suite=test_replay      # only suites whose name contains this
```

The same tests in a single process, which is the reference run:

```bash
~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/run_tests.tscn
```

Add `-- --only=fdm` for tests named `test_fdm*`, or `-- --suite=NAME`. On Windows, or without bash, start the parallel run with `godot --headless --audio-driver Dummy --path game -s res://tests/parallel/run_parallel.gd`.

Measured on Apple M4 only (18 cores, 17 workers, 2026-12-26): the full run took 144 to 170 s, a `--changed` run with no slow suite about 35 s, and a full run on code that already passed 3 s. The single process takes about 12 minutes or more.

**How the parallel run works**

- It uses one worker fewer than the number of CPU cores, or fewer still if memory is short. The first line of output says what it chose.
- Each suite runs in a fresh process with its own empty user folder, so tests never touch your saves.
- It fails on any failed test, script error, crash or timeout, and on any test that did not report.
- Timings are kept in `.cache/tests/timings.json` to plan the next run, and logs in `.cache/tests/logs/`. Both can be deleted.
- A long test can be split: declare it as `test_x(part := 0, parts := 1)` and check only the cases where `index % parts == part`.
- A suite whose tests each fly for minutes can run one job per test: add it to `SPLIT` in `tests/parallel/par_plan.gd`.

**Fewer and shorter runs**

- `--changed` compares your files with the last commit; `--changed=origin/main` compares them with where the branch left main. The slow suites and the files that affect them are listed in `tests/parallel/slow_suites.gd`. `tests/test_run_gate.gd` fails if a suite uses a script its line does not cover. A suite that is not listed always runs.
- `--changed` cannot see a rebuild of `data/`. Run everything after one.
- Runs started in several checkouts or worktrees wait for each other, oldest first. A run that died or froze is passed over after at most 30 seconds. `TEST_QUEUE=0` does not wait. Runs with `--suite=`, or with `TEST_JOBS` of at most half the cores, never wait.
- A full run ends at once if the same code and data already passed on this computer, in any checkout. `TEST_FORCE=1` runs it again. Documents do not count, except `docs/LICENSING.md`, which a test reads. A run during which files changed is not remembered as passed.
- The queue and the list of passed code are in the system's cache folder under `libresim-tests` (on a Mac, `~/Library/Caches/libresim-tests`). It can be deleted.

**Rules for a test**

- Put back every property you change. If it was unset, unset it again.
- Do not rely on another suite having run first.
- Free every node you create, also on early returns. A callback that captures `self` creates a reference cycle.
- A connected gamepad is visible to headless runs. Use `fake_axes` and `fake_buttons` in `input/joystick_controls.gd`.

**Leaks.** The last check, `leak_check`, names nodes that were not freed, and `-- --leaks` finds the test that made them. Leaked resources are printed only after the runner exits, so check those by hand:

```bash
~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/run_tests.tscn 2>&1 | grep -E "passed$|FAIL|leaked|still in use|SCRIPT ERROR"
```

Two leaks come from Godot 4.7.2 itself and appear only outside the suite: one object for some threaded loads, and "7 RIDs of type Texture" after any reflection probe. `tests/debug_exit_leaks.tscn` checks a normal session from start to quit. Code that quits the game must call `GameQuit.quit`, because quitting while a recording is being read back crashed on macOS.

**Tests that need `data/`.** A clean checkout has no `data/`. `TEST_SKIP_DATA=1 tools/test_all.sh` skips the tests listed in `tests/needs_data.gd`. Add a new test there if it needs data, or CI fails. After pulling a change to `tools/`, run `./run.sh --setup-only` before the suite.

**CI.** `.github/workflows/tests.yml` is started by hand, and runs in every release (see [Making a release](#making-a-release)). It runs the Python tests and the suite on Linux, without `data/`. It does not replace a full local run before a merge.

**Flight-model test cards** (`tests/test_fdm_cards.gd`): the Cessna 172 at 2,550 lb, sea level, standard day, against its handbook (POH).

| Card | Simulator | POH |
|---|---|---|
| Static RPM, full throttle | 2309 | 2300–2420 |
| Magneto drop | 84 RPM | 50–150 |
| Takeoff roll, flaps 10° | 987 ft | 960 ft |
| Climb at 74 KCAS, about 1,700 ft | 645 ft/min | 665 ft/min |
| Climb at 72 KCAS, 8,000 ft | 381 ft/min | 405 ft/min |
| Maximum speed, sea level | 127 KTAS | 126 KTAS |
| Cruise, 75 % power, 6,000 ft | 120 KTAS | 122 KTAS |
| Stall, clean / flaps 30° | 55.1 / 48.7 KCAS | 53 / 48 KCAS |
| Glide ratio | 8.7 | ~9 |

### Tick rates

The flight model runs at 120 Hz. Anything it does not depend on tick by tick runs slower, through `core/tick_rate.gd`:

```gdscript
const TICK_HZ := 30.0
var _tick := TickRate.new(TICK_HZ)

func _physics_process(dt: float) -> void:
    var h := _tick.step(dt)   # true time since the last run, or 0.0 when it is not due
    if h > 0.0:
        update(h)
```

| Rate | Scripts | Why |
|---|---|---|
| 120 Hz | `fdm/fdm_node.gd`, `systems/autoflight.gd`, `systems/gfc700.gd`, `world/weather.gd` | They produce forces or move the controls |
| 120 Hz | `world/ground_ops.gd`, `world/touchdown_fx.gd`, `world/tyre_smoke.gd` | Pushback moves the aircraft; touchdown needs the exact tick |
| 60 Hz | `systems/`: `electrical`, `airliner_electrical`, `fuel`, `airliner_fuel`, `airliner_hydraulics`, `apu`, `icing` | They feed the flight model, but change slowly |
| 60 Hz | `systems/replay.gd` | Samples at 20 Hz and needs a whole number of ticks per sample |
| 30 Hz | `avionics/nav_radios.gd`, `avionics/gps.gd`; `instruments/`: `adirs`, `air_data_instruments`, `airliner_air_data`, `airliner_engines`, `engine_instruments`, `gyro_instruments`, `magnetic_compass` | Radios and gauges |
| 30 Hz | `systems/`: `pitot_static`, `vacuum`, `annunciators`, `airliner_cabin`, `airliner_lights`, `failure_manager`, `cas_aural`; `aircraft/common/gpws_player.gd` (terrain and storm look-ahead once a second); `world/traffic/circuit_traffic.gd`; `training/training_session.gd`, `core/flight_logger.gd` | Gauges, lamps, lesson checks, the log |
| 4 Hz | `avionics/ils_autotune.gd`, `core/logbook_recorder.gd` | |
| 2 Hz | `instruments/nd_feed.gd`, `systems/airliner_warnings.gd` | Their own half-second timer |

A new `_physics_process` script must be added to `RATES` in `tests/test_tick_rate.gd`, or that test fails. Add it to this table too.

Measure the cost per script with:

```bash
~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/debug_tick_cost.tscn -- --airport=VABB --runway=27 --air=1500 --aircraft=a320
```

Things to know:

- **Slow motion below 15 fps.** Godot runs at most 8 physics steps per frame, so a frame longer than 67 ms slows the simulation down. Raising the limit makes a slow machine slower still.
- **Pause and replay.** `SimHold.active()` is true in both, and stops everything that builds up over time, such as battery charge and gyro drift. `SimHold.paused()` is true only when paused, so gauges keep following a replay.
- **Parked aircraft.** A braked wheel that stops is pinned in place, so a parked aircraft does not creep down a slope.

### Fast time

1×, 2×, 3× and 5× (`core/sim_rate.gd`). The pilot's choice is `sim/rate_step` (0 to 3); `sim/rate` is what runs now and goes into the flight log.

- **The physics step stays 1/120 s.** `Engine.time_scale` alone would make it 1/24 s at 5×. So `physics_ticks_per_second` goes up with it (600 at 5×), and the flight model, autopilot and systems do the same sums as at 1×.
- **The cost.** 5× is five times the physics work. The step cap per frame is 8, 12, 16 and 24, enough for 20 to 25 fps. When the computer reaches less than 80 % of the rate for 5 seconds, the rate goes down one step and a card says so. The same happens when it holds the rate but fast time has pulled the picture from 30 fps or more to below 30, unless a slower rate does not help. So every aircraft offers 5×, and each computer settles at what it can show smoothly.
- **Back to 1× by itself** (`core/sim_rate_guard.gd`), with a card naming the reason: stall warning, damage, an announced failure, autopilot off, below 1,000 ft above the ground, 2 nm before the top of descent (once per descent, where the flight computer works one out: the A320 on a managed route), or a controller calling. Speeding up again right away is allowed. Touchdown, a crash, a restart, a loaded flight, a replay and leaving the flight end it too. The pause screen only holds it.
- **What speeds up:** everything in the world, so also the clock, weather, fuel and logged hours. **What does not:** sound, the keys and joystick trim, camera, cards and maps. A script that serves the player uses `SimRate.real(dt)` instead of `dt`.
- Tests: `tests/test_sim_rate.gd`, `tests/test_sim_rate_button.gd`.

### North references

The world has three norths. Use the right one, and convert only at the edges.

| North | Where it is used |
|---|---|
| Grid | The world frame: the FDM's heading and track, every ENU bearing, the maps, runways.json `heading_true`, ils.json `course_true` (both are grid azimuths despite their names) |
| True | Weather: `weather/wind_dir_deg`, `aloft_dir_deg`, METARs, the setup and challenge winds, the start screen's head and cross wind |
| Magnetic | What the pilot reads and sets: compass, heading indicator, HSI, PFD and ND heading and track, heading bug, FCU heading, OBS, VOR radials, GPS bearing and leg courses, ILS courses, runway headings on the start screen, ATC and ATIS wind |

- `true = grid + convergence`, `magnetic = true - variation` (east positive), so `magnetic = grid + MagField.grid_to_mag_deg()`.
- Grid north is the north of the one Transverse Mercator projection centred at 18.75 N 73.40 E. Its convergence is about `(lon - 73.40) * sin(lat)`: 0 on 73.40 E, +1.0 deg at Bengaluru, +0.5 at Kochi, +2.3 at Leh.
- The table is in `core/mag_field.gd` (`MagField`): WMM variation and dip at Mumbai, Pune, Goa, Bengaluru, Kochi, Thiruvananthapuram and Leh, blended between them by inverse-distance weighting. Variation runs from 1.7 W (Thiruvananthapuram) to 2.45 E (Leh), dip from 4 to 53.5 deg.
- Instruments call `MagField.at(enu)` or `MagField.aircraft_offset()`. The result is cached per 2 km square, so a 30 Hz gauge pays one dictionary lookup.
- A wind direction becomes a world vector in `Weather._from_dir_to_ned`: grid = true - convergence at the aircraft.
- A VOR keeps its own declared variation (navaids.json `mag_var_deg`) when the data has one; `mag_off_deg` in the NavDatabase entry is its grid-to-magnetic offset.

### Flight log

Every flight writes a small log, so you can find out what happened without flying it again. The log only reads state. Turn it off in Options → Flight controls, or for one flight with `--no-flightlog`. Tests and probes write nothing unless you pass `--flightlog=<folder>`.

Logs are in `flightlogs/` in your [data folder](#where-your-files-are), named like `2026-12-08_1432_a320_xwind_pune`.

| File | Contents |
|---|---|
| `<name>.summary.md`, `.summary.json` | A one-page summary: outcome, touchdown, extremes and FLAGS |
| `<name>.log.gz` | The three files below, compressed when the flight ends |
| `<name>.header.json` | Setup, weather, graphics, aircraft limits, column names |
| `<name>.csv` | Samples. A blank cell means "same as the row above"; `-` means no value |
| `<name>.events.jsonl` | One event per line |
| `latest.summary.md`, `latest.stem` | The newest summary and its name |

**Read a flight** by starting with the summary. If it has FLAGS, look at the seconds around them:

```bash
python3 tools/flightlog.py summary latest
python3 tools/flightlog.py window latest --t0 120 --t1 130 --cols ias,agl,vs,pitch,along
```

Other commands are `list`, `touchdowns NAME`, `compare NAME1 NAME2` and `cols NAME`. `--dir FOLDER` reads another folder.

- **Columns:** `t ias gs alt agl vs pitch bank hdg trk crab drift along cross gp g thr1 thr2 eng1 eng2 brk pin rin yin wind_kt wind_dir turb`. Units are pilot units. `hdg`, `trk` and `wind_dir` are magnetic at the aircraft (logs before December 2026 have grid directions). `along` and `cross` are metres from the threshold of the start runway, and `gp` is degrees off the 3° path.
- **Events:** `start`, `config`, `warning`, `damage`, `crash`, `failure`, `wheel`, `touchdown`, `bounce`, `stopped`, `step`, `abort`, `result`, `restart`, `pause`, `slowdown`, `truncated`, `end`.
- **Flags:** `sink_over_hard_landing`, `slip_over_damage_line`, `ias_high_below_500`, `unstable_below_gate`, `item_outside_good_band`, `stop_past_red_line`, `stop_off_runway_end`, `abort_rule`, `damage`, `crash`, `bounce`, `slowdown`, `long_pause`.
- **Sampling:** up to 10 Hz around touchdown and down to 1 Hz in cruise. A row is written only when something changed, and at least every 5 seconds.
- **Limits:** 2 MB per flight, the newest 10 flights, 5 MB in all. No log is started with less than 100 MB of free disk.

Code: `core/flight_logger.gd` and the `core/flight_log*.gd` files.

### Pilots

A pilot is a name and a colour. There is no login, nothing leaves the computer, and there can be five at most.

- **Own files per pilot** (`user://pilots/<id>/`): keys, joystick settings, challenge scores, lesson stars, last flight, saved flights, route plans and logbook.
- **Shared by everyone:** graphics, sound and all other options, paint presets, the live weather cache, and the button numbers learned for the Captain Pack.
- **Old installs:** the first pilot gets a copy of the files from before pilots existed. The originals stay where they were.
- **"Have you flown before?"** is asked when a pilot is added, and can be changed later. It only sets where things start. *New to flying* points Home at lesson 1. *Other simulators* changes nothing. *Real aircraft* opens lessons on Hints only. The answers are data in `core/pilot_flown.gd`.
- **First launch:** three opening pictures, then the New pilot sheet, then a tour of the start screen for each new pilot. Options → Training aids → First steps plays them again. Code: `ui/menu/welcome_flow.gd`.
- **Reset:** delete the pilot in manage mode (M). To start from nothing, quit and delete `pilots.json` and `pilots/`.

In code, never build a pilot path yourself. Ask `Pilots.path("file")`, or `Pilots.resolve(own_path, "file")` where a test may use its own file. In a test, call `Pilots.use_store(PilotStore.new(scratch_dir))`, then `Pilots.reset_store()` when done.

### Logbook

Each flight adds one line to the pilot's logbook, which is kept for ever. The Logbook link on Home shows it.

| Outcome | When |
|---|---|
| Landed | At least one landing and the flight ended on the ground, or a lesson or challenge was completed |
| Crashed | The damage model says so |
| Abandoned | Anything else |

A landing counts after at least 5 seconds in the air and 15 m of height. A session under a minute in which the aircraft never moved is not logged. Time does not count while paused or in a replay. Restarting logs the flight it ends.

Files: `logbook.jsonl` is only ever added to. `logbook_totals.json` is a cache, and is rebuilt if it is missing or out of date.

| Key | Meaning |
|---|---|
| `d`, `ac` | Start date and time, aircraft |
| `from`, `to` | Airports. Empty for an air start, or when no airport is near |
| `air`, `tot`, `ld` | Seconds in the air, seconds in all, landings |
| `o`, `m` | Outcome; mode (`free`, `lesson` or `challenge`) |
| `id`, `sc`, `st` | Lesson or challenge, score, stars |
| `best`, `worst` | Softest and hardest touchdown, ft/min |

Code: `core/logbook*.gd`, `ui/menu/logbook_page.gd`.

### Leaderboard and result card

The leaderboard ranks this computer's pilots on each challenge, separately for each aircraft. Only completed challenges count. There is no export or sharing, by design, and a test checks that.

- Scores are in each pilot's `challenges.json`, under `<id>` for the Cessna and `<id>@a320` for another aircraft. The last 30 attempts are kept, and always the best one.
- Equal scores share a rank. The earlier one is listed first.
- The result card has three endings: a new best, landed but not a best, and no score (a crash, or a gear failure). A scored card is the score, the stars and a closed **Why this score?** dropdown (`training/challenge_card_why.gd`: the deductions with points and tip, then every part mark with the value flown and its target, from the `good` band in `grades`). A new best adds the last five attempts and the leaderboard. A score with deductions counts for the best and the leaderboard.

**Gusts are the same on every attempt.** They come from a random stream seeded with the challenge and the aircraft. To choose another stream for an aircraft, add `"gust_seed": {"c172": 3}` to the challenge. Try seeds first with the scripted pilot:

```bash
~/.local/bin/godot --headless --fixed-fps 120 --audio-driver Dummy --path game res://tests/landing_probe.tscn -- --challenge=spot_juhu --pilot=good --gust-seed=3
```

Free flights and lessons have random gusts.

Code: `core/leaderboard.gd`, `training/challenge_card*.gd`, `ui/menu/leaderboard_page.gd`.

### Lesson data

Lessons are in `training/lessons.json`: steps, conditions, gauges, grades and `abort` rules. The format is described in the file's `_doc`. "The controls" has its own code (`training/control_*.gd`), and its steps are data in the same file. Its screen is kept to one thing at a time (`training/control_lesson_ui.gd`): the bar (`control_card.gd`), the pill that unfolds the list (`control_list.gd`), and "Drag to look around" (`control_banner.gd`), which goes once the learner has dragged and returns when the lesson restarts. The texts are in the aircraft's `controls_lesson.json`; `use` is two lines of at most 36 letters, and `tests/test_controls_lesson_panel.gd` fails when more than 24 words are on screen. To see it: `tests/debug_controls_lesson.tscn` (needs a display).

Five optional step keys are for beginners, run by `training/lesson_guide.gd`; a lesson without them is unchanged. `why` is the reason under the instruction. `look` is the panel item to ring (`look_marker.gd`) and copy live (`dial_view.gd`). `idea` is a card that holds the flight first (`idea_card.gd`). `quiz` is the dial check (`dial_quiz.gd`). `{pitch_up}` in a text becomes the pilot's key. `look` and `idea` need Full guidance, `why` is left out at Minimal, and `quiz` is always part of the lesson.

Write "tap", not "hold", for the nose and the bank: 0.2 s on a pitch key moves the Cessna's nose about 4°, and one second about 37°. A bank under about 15° levels itself within seconds, and 20 to 30° stays.

`tests/test_first_lessons_flown.gd` has a careful and a clumsy beginner fly these lessons with the real keyboard controls (`tests/lesson_pilots_first.gd`). Both must finish. Run it after changing a lesson's text, its limits or the Cessna's handling.

### Challenge data

Challenges are in `training/challenges.json`. They use the lesson format plus the keys below. The file's `_doc` is the full reference, and the design is in [CHALLENGES-PLAN.md](CHALLENGES-PLAN.md).

- **Say the scenario, not the numbers.** `wind: {head_kt, cross_kt, side}` is turned into a direction using the runway heading. `da_ft` (density altitude) is turned into a temperature. `temp_c` is always the sea-level temperature.
- **Expressions.** A number can be written against the aircraft, such as `"vref*0.94"` or `"stop_m-250"`. Names come from the aircraft's `performance` block, the setup, the runway and `vars`.
- **Text.** `{name}` in a text is filled from the same names. `{da_ft:100}` rounds to the nearest 100.
- **Shared parts.** `shared` holds `vars`, `abort_rules`, `abort_sets` and `grades`, which challenges refer to by id and can change.
- **Per aircraft.** `per_aircraft: {"a320": {...}}` changes the setup, rules and bands for one aircraft. `null` removes a key.
- **Scoring.** Full marks inside `good`, falling to 40 % at the edge of `ok`, and zero outside. The total is the weighted mean out of 1000.

**Which aircraft may fly it.** An aircraft must be in the challenge's `aircraft` list, and fit the runway in length and width. The length it needs is `landing_distance_m × safety_factor ÷ air density ratio`. A `fit` block (`landing_m`, `safety_factor`) replaces that with a distance measured in the simulator. Only the A320 at Aamby Valley uses one. The rule is in `training/challenge_fit.gd`.

Every challenge is checked when the game loads. One with an error is left out, and the reason is in the log and in `ChallengeCatalog.errors()`. `tests/test_challenge_golden.gd` compares the Cessna versions with a frozen copy, because a changed band would make old scores meaningless. List deliberate changes in its `DELIBERATE` table.

**Scripted pilot.** `landing_probe.tscn` flies a lesson (`--lesson=ID`) or a challenge (`--challenge=ID`) and prints the score. `--pilot=` takes `good`, `fast`, `short`, `late_flaps`, `noflaps` or `nobrake`, and for `dials`, `level` and `turns` `good`, `clumsy` or `idle`. Choose another aircraft with `--aircraft=`.

The pilot reads where to land from the lesson's own data (`tests/landing_aids.gd`), never from a lesson id:
- **Aim point.** The 3° path aims 30 % into the good band of the touchdown distance recorded when the wheels touch, less a 15 m float. A stopping point recorded later in the roll-out is not a touchdown.
- **Flare.** Below 8 ft it times the sink to reach the ground at that point, rather than touching early. Past the middle of the band it lowers the nose to 2° and puts the aircraft down, rather than holding 5° and floating. Below 1.15 Vso it does neither.
- **Short fields.** When the lesson grades where the aircraft stops, the pilot raises the flaps once it is on the runway and brakes after 1 s, as the POH short-field landing does.

Scores on the default gust seeds (Cessna, December 2026): Juhu 874, crosswind Pune 884, Short Konkan 857, Aamby 928. Before this flare they were 333, 846, 716 and 918.

### Start screen code

The start screen is in `ui/menu/`. Every page writes to the same dictionary, `Session.setup`, and saved flights store that. The main pieces:

| File | Job |
|---|---|
| `start_screen.gd`, `home_screen.gd` | The screen itself, Home |
| `scenic_flow.gd`, `setup_panel.gd`, `setup_map.gd` | Free flight: the steps, the Back / Next footer and the map |
| `setup_step_tab.gd` | One numbered step tab (number, tick once passed, ▲ on a problem) |
| `airport_page.gd`, `aircraft_page.gd`, `conditions_page.gd`, `route_page.gd` | Contents of the steps |
| `airport_search.gd`, `airport_field_look.gd` | The departure airport drop-down (the list and how the closed field is drawn) |
| `challenges_page.gd`, `challenge_brief.gd`, `challenge_wind_card.gd`, `challenge_score_list.gd` | The Challenges page and its briefing: texts, the wind card, the score list |
| `core/setup_checks.gd`, `core/route_checks.gd`, `fly_confirm.gd` | The "Fly anyway" checks and question |
| `core/route_setup.gd`, `core/route_live.gd` | The route into the flight, and changes in flight |
| `options_page.gd`, `controls_page.gd`, `failures_page.gd`, `recording_page.gd`, `saves_page.gd` | The other pages |

- **Route.** `Session.setup.route` is `{dest, arr_rwy, wps, cruise_ft, kind, air_at, sid, star}`. The departure is always `airport`. An empty dictionary is no route.
- **Stand names.** Use `StandNames.label(name)` wherever a stand is shown, so a made-up name never appears as a painted number.
- **Call sign.** `core/callsign.gd` cleans and checks it. The paint and the radio both read it from there.

**UI scale.** The interface works in units of window size divided by UI scale, so 1280 × 720 at 200 % is 640 × 360 units. 150 % fits at 1920 × 1080. On a small window at a high scale, some pages scroll sideways.

**Focus.** Tab must reach every control once. `tests/test_focus_order.gd` checks each page.

**Fonts and colours.** Colours, sizes and fonts are in `ui/menu/menu_theme.gd` and `ui/menu/scenic_theme.gd`. The font is Fira Sans (OFL). Never edit or rename its files: the licence reserves the name. The menus' symbols (▶ ★ ✓ and so on) are in `LibresimSymbols.ttf`. To add one, put it in `SYMBOLS` in `tools/make_symbols_font.py` and run the tool. `tests/test_font_glyphs.gd` fails if a symbol is missing.

### Captain Pack code

The profile is `InputProfiles.captain_pack(os)` in `core/input_profiles.gd`. Devices are found by name, so the order you plug them in does not matter.

- The axis values were measured on one owner's hardware on macOS. Linux differences go into `OS_OVERRIDES`.
- Lever calibration is in the binding: `lo` (idle), `hi` (full), `rev` (full reverse) and `clicks`, which tie each physical click to an aircraft detent.
- `controls.flaps_lever` in `aircraft.json` maps lever notches to flap settings, with a separate map `on_ground`.
- macOS reports no position until a lever moves. Until then the second thrust lever stays at idle; it does not copy the first.
- The picture map is data in `ui/menu/captain_map/map.json`. Each control says whether its number is `measured`, `documented` or `unconfirmed`. Numbers a player teaches it are saved in `user://captain_map_learned.json`.
- To see the offer again, use **Offer the Captain Pack profile again** on the Controls page, or delete `captain_pack` from `options.cfg`.

Raw numbers (axis and button, as Godot counts them):

| Control | Raw values |
|---|---|
| Thrust lever 1 (axis 0) | Idle +0.48, CL −0.01, FLX/MCT −0.485, TOGA −1, full reverse +1 |
| Thrust lever 2 (axis 1) | Idle +0.47, CL −0.02, FLX/MCT −0.48, TOGA −1 |
| Flaps (axis 2) | −1, −0.456, −0.051, +0.47, +1 |
| Speed brake (axis 5) | −1, −0.523, −0.031, +0.465, +1 |
| Engine masters (buttons 2, 3) | Pressed = on |
| Engine mode (buttons 6, 7) | Crank, start. Neither = normal |
| Gear (button 20) | Pressed = up, so the binding is inverted |
| Autobrake (buttons 21–25) | BTV, LO, 2, 3, HI. None = disarmed |
| Parking brake (button 19) | Latching |

### Debug scenes and probes

These start the game in a special way to answer one question. The options of each are at the top of its script. Those that only print can run with `--headless`; those that save pictures need a visible window. They do not write to your own files unless their header says so.

| Question | Scene in `res://tests/` |
|---|---|
| Where does the frame time go? | `debug_perf.tscn -- --airport=VABB --runway=27 --air=1000 --quality=high --log=/tmp/f.csv --dur=60` |
| Does the scenery jump when the world origin moves? | `debug_origin.tscn -- --airport=VABB --runway=27 --air=1500 --dur=150` |
| Does a stand look right? | `debug_stand.tscn -- --airport=VOCI --stand=B7 --shots=/tmp/s` |
| What does one spot look like? | `debug_view.tscn -- --eye=e,n,alt --at=e,n,alt --wait=12 --out=/tmp/v.png` |
| Does something flicker? | `debug_flicker.tscn`, see [below](#flicker--scenery-check) |
| Do crashes register? Does normal taxiing hit anything? | `obstacle_probe.tscn -- --only=mirror,forest,city,taxi,airport,corridor,fast,scan,ops` |
| How do the first lessons look, step by step? | `debug_first_lessons.tscn -- --lesson=dials --shots=<dir> [--view=cockpit] [--scale=1.5]` |
| Can a beginner still land? | `play_landing.tscn -- --lesson=landing,off` with `--fixed-fps 120` |
| Can the A320 land from its air start? | `probe_a320_landing.tscn` with `--fixed-fps 120` |
| Do the tyres touch the ground? | `debug_tyres.tscn -- --aircraft=a320 --airport=VABB --stand --clean --shots=<dir>` |
| How does an aircraft look from a given angle? | `debug_a320_look.tscn -- --aircraft=a320 --airport=VABB --stand --clean --shots=<dir> --views="name\|chase"` |
| Do the cockpit levers move correctly? | `debug_levers.tscn` |
| Does the start screen really start a flight? | `probe_real_start.tscn -- --flow=fly_now` (or `fly_again`, `continue`, `fly_anyway`) |
| How do the menu pages look at a given UI scale? | `debug_ui_walk.tscn`, with `FREESIM_SIZE=1280x720 FREESIM_UISCALE=125%` |

**More scenes**, by topic:

| Topic | Scenes |
|---|---|
| Menus | `debug_menu`, `debug_home`, `debug_scenic_flow`, `debug_setup_map`, `debug_airport`, `debug_weather`, `debug_route`, `debug_tabs`, `debug_u7a` (failures, recording, training, saves), `debug_focus`, `debug_welcome`, `debug_updates`, `debug_scenery` |
| Pilots and scores | `debug_pilots`, `debug_logbook`, `debug_leaderboard`, `debug_challenge_picker`, `debug_challenge_report` |
| A320 panel and autopilot | `debug_a320_fcu`, `debug_fcu_panel`, `debug_fcu_loop`, `debug_athr_loop`, `debug_ap_controls`, `debug_autoland`, `debug_autoland_rig`, `debug_gs_sweep` |
| Aircraft | `debug_registration`, `debug_rigging` (hands-off balance; `--spin` flies a spin), `debug_air_start`, `debug_gear_bank`, `debug_overhead_shake` |
| Airports and scenery | `debug_terminal`, `debug_runway_preview`, `debug_runway_bench`, `debug_runways_nearby`, `debug_ground_fx`, `debug_hlod_census`, `debug_cloud_cost` |
| Captain Pack | `debug_captain_map`, `probe_a320_controls` (prints what each control does), `probe_pads` |

Most picture scenes of the menus take `FREESIM_SHOTS=<dir>`, `FREESIM_SIZE` and `FREESIM_UISCALE` as environment variables. On macOS a covered window is not drawn, so keep it in front.

**Terrain viewer.** A free camera without an aircraft:

```bash
~/.local/bin/godot --audio-driver Dummy --path game res://world/terrain_viewer.tscn -- --at=-15000,-20000,1400 --heading=70 --pitch=-12
```

`--at` is metres east, north and up. W A S D and E / Q move, Shift is 10 times faster, G drops to 50 m, R resets.

**End-to-end test.** `tools/e2e.sh <run>` flies a set of scripted flights and writes a report to `/tmp/e2e/<run>`. It opens game windows for about 15 minutes. It backs up your own files and puts them back. Add `menu` to test only the start screen. On macOS it needs Homebrew's bash, and the report needs the Python venv.

**Screenshots.** `tools/make_screenshots.sh [scene ...]` takes pictures from scenes listed in `tests/showcase_scenes.gd` and the other `tests/showcase_*_scenes.gd` files. For one scene:

```bash
~/.local/bin/godot --audio-driver Dummy --path game res://tests/debug_showcase.tscn -- --scene=coast_juhu --quality=ultra
```

The README gallery is six hand-picked shots. Turn off depth of field, motion blur and the lens effects before retaking them.

**Benchmark.** `tools/bench.sh` measures the showcase scenes on each preset and writes `bench.md`.

- `DRIVER=vulkan` is needed on macOS for GPU times, because Metal reports none.
- `GPU_PROFILE=1` adds the cost of single passes.
- `SCENES="a b"` picks scenes. `EXTRA="--no-vis-ranges"` passes options to the game.
- The GPU column leaves out the clouds, which are drawn separately. Their time is `cloud_gpu=` in `bench.log`.

## 6. Aircraft data

An aircraft is a folder of data in `game/aircraft/<id>/`. Shared code never names an aircraft; it reads the data through `AircraftDef`. A missing value falls back to the Cessna 172's.

### Adding an aircraft

```
game/aircraft/<id>/
  aircraft.json      name, specs, limits, systems, cameras, lights, sounds ...
  config.json        mass, gear, tanks, engines, controls
  aero.json          aerodynamic tables
  aero_extra.json    behaviour past the stall, propeller slipstream (optional)
  hull.json          collision outline (optional)
  checklists.json    (optional)
  panel.json         instrument panel layout (optional)
  breakers.json      circuit breakers, short circuits, over-voltage trip (optional)
  models/            exterior.glb, interior.glb (optional; a simple placeholder is drawn without them)
  sounds/            (optional)
```

**Flight model.** For an aircraft that exists in JSBSim, add an entry to `SPECS` in `tools/06_jsbsim_to_json.py` and run it with the id. Otherwise write `config.json` and `aero.json` by hand. `tests/test_generic_aircraft.gd` builds a twin, a taildragger and a twin jet from the Cessna's data, and is a good example to copy.

**Engines.** `engines` is a list. `type` is `piston`, `turbine` or `turboprop`. An engine with a `thrust_table` gets the detailed airliner engine model. An optional `reverse_speed_table` (`{"rows": [ground speed m/s], "cols": null, "data": [[share]]}`) fades reverse thrust as the aircraft slows on the ground; the A320 generator takes it from `SPECS["a320"]["engine_extra"]`.

```json
"engines": [
  {"type": "turbine", "pos_m": [1.0, 1.6, 0.9], "thrust_n": 12000, "idle_n1": 0.22,
   "spool_up_s": 5, "spool_down_s": 3, "tsfc_kg_per_n_s": 1.6e-5}
]
```

Positions are in metres: x aft, y right, z up. Engine 1 uses `controls/throttle`; the others use `controls/throttle_2` and so on.

**Gear.** Each contact can have a `role`: `nose`, `main`, `tail`, or `wingtip`, `tail_skid`, `skid` for parts of the structure. Without one it is worked out from the position and name. `retractable` adds retraction.

**On the ground.** The `ground` section says how much room the aircraft needs:

| Key | Meaning |
|---|---|
| `ahead_m`, `behind_m`, `across_m`, `height_m` | Size from the centre of gravity: forward, aft, half the span, height |
| `min_runway_m` | Shorter runways are marked "too short" |
| `stand_class` | `gate`, `ga` or `any`: which stands it prefers |
| `cg_to_door_m`, `door_y_m`, `door_height_m` | Front left door. `door_height_m` makes jet bridges dock to it |
| `doors` | Every door that opens |
| `nose_gear_m`, `tow_ahead_m`, `tug_scale` | Nose wheel and pushback tug |
| `max_taxi_kt`, `follow_gap_m`, `hold_short_m` | Taxi advice, follow-me car, "hold short" call |

`pushback` sets how far it goes straight back and the turn radius. `ramp` places the service vehicles (fuel, baggage, ground power). Missing keys are worked out from the aircraft's size.

**Other sections**

| Key | Meaning |
|---|---|
| `radio_type`, `atc` | Name on the radio, and whether it talks like an airliner |
| `cameras` | Chase, wing, tail, orbit and fly-by positions |
| `registration` | Where the call sign is painted |
| `exhausts` | Heat shimmer behind the engines |
| `icing` | How ice affects it, and its protection (defaults in `Icing.DEFAULTS`) |
| `failures` | `disabled`, `add` and `labels` change the list of failures |
| `callouts` | Speeds and heights for the spoken callouts |

After adding one, make its picture for the Aircraft tab (the chip and the big picture):

```bash
~/.local/bin/godot --audio-driver Dummy --path game --resolution 1680x350 --windowed res://tests/render_aircraft_previews.tscn -- --ids=<id>
```

Every aircraft's `preview.jpg` comes from this one tool, so all of them share the size (1680 x 350), the angle from the front left, the sky, the grey apron and the light. Do not use a picture made elsewhere: `tests/test_aircraft_previews.gd` fails on a picture of another size or without the tool's sky. Leave out `--ids` to render them all again after changing the look; `-- --out=<dir>` writes `<id>.jpg` files there instead, to compare first.

### Tuning

- `config.json` holds mass, gear springs, friction, surface limits, engine and propeller. `propeller.ct_factor_vs_j` and `cp_factor` affect performance most.
- `aero.json` holds the aerodynamic tables.
- Running `tools/06_jsbsim_to_json.py` again overwrites both, so put lasting changes in its `SPECS`.
- The Cessna's `drag_retune` there replaces JSBSim's c172p drag polar (CDo 0.031, the alpha-drag table × 0.70). The `ct_factor_vs_j` curve makes thrust fall with speed as a fixed-pitch propeller's does. Together they give the book's best-angle and best-rate speeds (62 and 74 KIAS), 730 fpm, 126 KTAS and a ground roll of about 1,000 ft (book 960); `tests/test_fdm_cards.gd` checks each. Parts of the curve: 0.47 sets the sea-level climb at Vy, about 0.51 the climb at 8,000 ft (1.0 from 0.52; 1.07 there climbed 483 fpm, book 405), 0.7 and up cruise and top speed. Do not raise static thrust (advance ratio 0): more widens the braked pivot turn while the nose wheel castors too little. The fixed aileron and rudder tabs (`aileron_rigging`, `rudder_rigging`) depend on thrust and drag: solve them again with `tests/debug_rigging.tscn` after a change like this one. `tests/debug_c172_polar.tscn` prints climb rate, thrust, propeller efficiency and every drag term against speed, and `-- --cd0= --kscale= --ctf=` tries values without editing the data.
- Piston engine friction (`fdm/engine_piston.gd` `friction_shape`) falls with crank speed as a spark-ignition engine's friction mean effective pressure does (Heywood): 1.0 at 2,700 RPM, 0.63 at 700. Power is calibrated at max RPM, so full power is the same. In the book's 68 kt glide the C172's propeller windmills at about 640 RPM (constant friction torque would stop it), and it stops below about 62 kt. The closed-throttle airflow (`closed_frac`, 0.33 of ambient) sets idle at about 590 RPM at 15 °C (570 at 27 °C; book about 600). Tests: `test_fdm_cards.gd` `test_fdm_glide`, `test_engine_start.gd`.
- Piston power at altitude: the low-manifold-pressure loss (`MAP_ZERO`, 4 inHg at sea level) follows the ratio of ambient to manifold pressure (exhaust gas left in the cylinder), not the manifold pressure itself. At 8,000 ft full throttle and 2,700 RPM give 76 % power (book 77 %), enough for the book's 75 % cruise there. Tests: `test_engine_power.gd`.
- Piston EGT (`_update_temps`): peak rises with power, and either side of peak the EGT falls by a fixed amount per unit of equivalence ratio (400 K rich, 300 K lean). Leaning to the book's 50 °F rich of peak then gives φ about 1.1 and the book's cruise fuel flows within about 5 % ([IM] Fig 5-8). Test: `test_fdm_cards.gd` `test_engine_lean_50f_rich_of_peak`.
- A320 flaps and slats (`systems/airliner_hydraulics.gd`, `fdm/flight_controls_airliner.gd`): `flaps_rate_factor` follows GREEN + YELLOW and `slats_rate_factor` GREEN + BLUE (1 both, 0.5 one, 0 none); each surface moves at its own rate, and the slat-first / flap-first lead waits only for a surface that can move. Tests: `test_airliner_systems.gd`, `test_a320_surfaces.gd`.
- A320 ram air turbine: `airliner_hydraulics.gd` puts it out when `systems/electrical/ac1_on` and `ac2_on` are both false in flight above 100 kt (`hyd/rat_pos` 0..1, `hyd/rat_out`), and it pressurises BLUE. `airliner_electrical.gd` then runs the emergency generator (`systems/electrical/emer_gen_on`, `emer_gen_load_pct`; `ac_ess_src` "EMER", `dc_ess_src` "ESS TR"). Numbers: `rat_*` in `systems.hydraulics`, `emer_gen_kva` and `emer_gen_psi` in `systems.electrical`. Test: `test_airliner_rat.gd`.
- Nose wheel `castor_deg` (config.json gear NOSE): the angle the wheel swings to past the pedal range in a braked turn. It sets the tightest turn: the centre sits wheelbase / tan(castor) off the centreline. C172 30°, Caravan 51.5° (the book's 33 ft 8 in wingtip radius; `tests/test_c208_ground_turn.gd`). The C172S battery is 12.75 Ah (`systems.electrical.battery_ah`).
- The alternate static source reads the cabin, 5 % of the impact pressure below ambient (`systems/pitot_static.gd` `ALT_STATIC_Q_FRAC`): the C172 book's table, ASI 2 to 5 kt high, altimeter 20 to 50 ft high. Test: `test_asi_calibration.gd`.
- The A320's main gear contacts are at y ±3.795 (a 7.59 m track, Airbus's figure; upstream had 8.65 m). `06_jsbsim_to_json.py a320` no longer reproduces the A320's `config.json` (it has hand edits), so change both by hand.
- Static friction must not be lower than dynamic friction, and neither may exceed 1.
- A hard landing on the A320 is softened by `damping_quad_n_s2_per_m2`, which grows with the square of the sink speed, like a real oil strut.
- A strut's damper works on the wheel's speed into the ground's surface, not its vertical speed (`fdm/gear_ground.gd` `ground_rate`). On a sloping runway the wheels rise or fall with the ground, and a damper on vertical speed takes that for the strut extending: up Leh's 3 % runway the Cessna sank 0.4 m and struck its propeller. Test: `tests/test_gear_slope.gd`.
- After a change, run the test cards and `tools/18_compare_fdm.py`.

Two behaviours of the Cessna are intended. It turns left on takeoff, because of engine torque and slipstream. Its fixed rudder and aileron tabs balance that at about 100 KIAS; slower it rolls gently left, and faster slightly right. It can also spin: full back stick and full rudder at idle starts one, and opposite rudder with the stick forward stops it. The comparison with JSBSim is in [FDM-VS-FLIGHTGEAR.md](FDM-VS-FLIGHTGEAR.md).

### Limits, systems and payload

| Section | Contents |
|---|---|
| `limits` | `vne_kias`, `vd_kias`, `vfe_kias` (flap angle and speed pairs), `g_pos`, `g_neg`, stall speeds, `vr_kias`, gauge ranges, `max_crosswind_kt` |
| `damage` | `hard_landing_ms`, `collapse_ms`, `nose_collapse_ms`, `side_damage_deg`, `side_collapse_deg`, `prop_hubs_m` |
| `systems` | Battery, alternator, electrical loads, fuel feed, airspeed position error (`pitot_static`: `pos_err_kcas` / `pos_err_dkt` flaps up, optional `pos_err_flaps` tables per flap angle, blended between them; the book table is the whole error, angle of attack included) |
| `performance` | Reference weight, stall and approach speed, landing distance and roll, minimum runway width, safety factor, `source`. Used by challenges |
| `payload` | Fuel slider, load `stations` and the point masses they fill. `fuel_unit: "kg"` makes the slider total fuel |
| `cg_envelope` | Weight and balance limits. The A320's is approximate; say so wherever it is shown |

`side_damage_deg` is the angle between where a wheel points and where it is going at touchdown. A `damage` key that nothing reads fails `tests/test_side_load.gd`.

**In the air.** `start.air` is the aircraft's own start on final approach: `alt_ft` above the field, `dist_nm`, `kias`, `gear`, `flaps`, and `limits` for the sliders. A 3° path is 318 ft per nautical mile.

| | Height | Distance | Speed | Flaps |
|---|---|---|---|---|
| C172 | 900 ft | 3 nm | 70 KIAS | 30° |
| Caravan | 1,300 ft | 4 nm | 90 KIAS | Setting 1 (TO/APR, 15°) |
| A320 | 2,200 ft | 7 nm | 160 KIAS | CONF 2 |

Missing values are worked out from the stall speed (`aircraft/air_start.gd`). `cruise_kias` is the speed of a start on a leg of the route.

### Model, cockpit, lights and audio

This is the section other documents call "Aircraft data: model, cockpit, lights, audio".

**Model.** The `.glb` uses x aft, y right, z up. Each moving part is a node called `pivot_<name>`.

- `model.surfaces` connects a pivot to a control: `{"drive": "elevator", "sign": 1}`. Airliners also have `slat_deg`, `gear_pos`, `reverser`, `nose_steer_deg` and others (`aircraft/model_drives.gd`).
- A surface entry may also have `slide`: a table of metres moved along the pivot's own axis against the drive, so a Fowler flap slides aft and down while it turns. The A320 flaps do this, and their flap track fairings (`fairing_*`) swing down with them, as in the FlightGear original (`tools/blender/a320_hinges.py`; a fresh `convert_a320.py` splits the fairings out, `tools/blender/a320_flap_fairings.py` fixes an existing glb in place; `tests/test_aileron_model.gd` checks no flap passes through a fairing).
- `model.propellers` lists the parts that spin.
- **Propeller disc.** A `disc` entry on a propeller (`color`, `tip`, `tip_from`, `blades`, `hub_m`) adds a faint disc (`aircraft/common/prop_disc.gd`).
  - It fades in between 250 and 1,500 prop rpm and is sized from the blade meshes.
  - It casts no shadow, draws before the canopy glass, and is 0.6 times as opaque on the Compatibility renderer.
  - Without it a spinning propeller showed as frozen dark spokes, at night especially. The C172 and C208 use it; the A320 keeps its fan-blur discs.
- **Tyres** are measured from the meshes and placed on the ground by themselves. Name the meshes so that they contain "wheel" or "tyre", or list them in `model.wheels`. See [TYRE-CONTACT-PLAN.md](TYRE-CONTACT-PLAN.md).
  - Tyre surfaces (material `wheel_mat`) are made matte rubber that gives off no light (`AircraftModel.matte_tyres`): night auto exposure turns even a faint glow white.

**Model normals.** Every vertex normal must point to the side its face is on. If not, the pixel turns black on the Mobile renderer and pale on the others. To repair a part, run `tools/blender/crease_normals_glb.py <glb> <node>` and import again. `tests/test_exterior_normals.gd` checks all three aircraft.

**C172 exterior.** `tools/blender/c172_hires/` rebuilds `exterior.glb` from the converted FlightGear model: it smooths the skin and replaces the gear, propeller, spinner, lamps and small parts, with sizes from [c172_exterior.md](knowledge/aircraft/c172_exterior.md). Node and pivot names stay the same; `span.py` brings the wing to the published span, `incidence.py` turns each wing section to the 172's incidence and washout (+1.5° inboard, 3°37′ less at the tip) with everything that hangs on it and lifts the cabin top to stay against it, and the propeller is built square to the thrust line, which is 5.2° off the drawing's own axis (`model.pitch_deg`). `test_c172_stance.gd` checks attitude, span, wing angles, the lights and crash outline on the wing, and the stance on the ground against the manual. What was changed is listed in `third_party/c172p/SOURCE.md`.

**C172 panel.** `tools/blender/c172_interior_pivots.py` adds the pivots of `interior.glb`, the 16 circuit breakers (`brk_<id>`) included, and the plates that close unused holes. Places are in `aircraft.json` `cockpit.spots`; `test_c172_panel.gd` checks them against the manual's drawing and the holes in the panel mesh. The engine dials are `ui/gauges/engine_strip.gd`, with `clock_gauge.gd` and `compass_gauge.gd`.

**High-detail A320 exterior.** `models/exterior.glb` is built by `tools/blender/a320_hires/` from the coarse glb kept in git (about 15 seconds; needs the A320 models in `data/raw`):

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/a320_hires/refine.py
```

- Add `-- <out.glb>` to write somewhere else first. Before importing the new model, run `a320_paint_hd.py` and `a320_spinner.py` (below): they put the current paint into the glb, or the import writes the old paint over `exterior_fuselage.png` and the spinner picture. Then import, and run `tools/.venv/bin/python tools/30_planform.py a320` for the ground shadow.
- `shape.py` holds the published dimensions, `parts.py` the added parts, `tess.py` the smoothing. Node names stay the same.
- `second.py` adds the second pass: door and hatch gaps, handles and hinges (`doors.py`), the lip of the wing fairing (`fairing.py`), a skin that is very slightly uneven between frames (`wavy.py`, normals only, about 0.3 mm), window shades and a simple cabin behind the windows (`cabin.py`), hydraulic lines, brakes, placards and tyre lettering (`gear.py`, `wheels.py`) and the signs (`decals.py`).
- Doors: the openings in the model must match `ground.doors` in `aircraft.json`; a test compares them.

**A320 paint.** Everything below is our own drawing, generated by scripts. Run them in this order after a change, then import:

```bash
tools/.venv/bin/python tools/a320_paint_hd.py
```
```bash
tools/.venv/bin/python tools/a320_sheets_4k.py
```
```bash
tools/.venv/bin/python tools/a320_spinner.py
```
```bash
tools/.venv/bin/python tools/a320_decals.py
```
```bash
tools/.venv/bin/python tools/25_a320_livery_masks.py
```
```bash
tools/.venv/bin/python tools/a320_surface_maps.py
```

- `a320_paint_hd.py` redraws every line and marking smoothly at 4,096 and 8,192 pixels, and the panel relief from the same lines. Where things are: `tools/a320_paint/layout.py`.
- `a320_sheets_4k.py` draws the engine and landing gear sheets at 4,096 pixels: lines and rivets are drawn again, small print is set again as type. Nothing larger exists upstream, so plain surfaces gain no new detail.
- **Aircraft textures** (Options, Graphics, Aircraft paint; `aircraft_textures`): Auto, Standard, High, 8K. Auto takes `aircraft_tex` of the preset: 8K on Ultra and Max, Standard below.

| | Standard | High | 8K |
|---|---|---|---|
| Fuselage, wing and tail paint | 4,096 | 4,096 | 8,192 |
| Fuselage panel lines | 4,096 | 4,096 | 8,192 |
| Gloss | 2,048 | 4,096 | 4,096 |
| Engine paint and panel lines | 2,048 | 4,096 | 4,096 |
| Landing gear | 2,048 | 4,096 | 4,096 |
| Shading in corners | 2,048 | 2,048 | 2,048 |

- The paint sheets of each level are listed in `livery.hd` of `aircraft.json` (level, sheet, masks, scale); `aircraft/common/paint_hd.gd` paints them and `finish_maps.gd` follows with the other maps, one at a time on a worker thread. Only the size in use is kept. Sheets are compressed on the graphics card (`bc7_encoder.gd`) and uploaded by `paint_texture.gd` (an `ImageTexture` would keep a 512 MB transfer buffer). A card or renderer that cannot hold them (Compatibility always) stays at Standard.
- Positions in `aircraft.json` are pixels of the Standard sheet; `scale` converts them. The livery editor always shows Standard.
- Pictures imported for a livery are kept up to 4,096 px on the long side (`LiveryStore.LONG_SIDE`; 2,048 before 2026-12-25, so an older picture has to be imported again to gain from it).
- **Signs** (doors, static ports, warnings) are a thin mesh of their own, so they stay sharp on every preset. `common/decals.gdshader` picks white or dark ink where the wanted colour could not be read on the livery. Wording and places: `tools/a320_paint/signs.py`; after a change there, build the model again as well.
- **Strengths.** Options, Graphics, Aircraft paint: `aircraft_detail` (Off, Subtle, Normal, Strong) picks one of four gloss maps and the strength of the rivets; `aircraft_wear` (Clean, Light, Used, Heavy) scales the dirt map. Rivets and dirt are drawn from Medium up (`common/weathering.gdshader`, `finish_detail.gd`).
- Small parts on the gear and doors stop being drawn where they could not be seen (`FinishDetail.SMALL`).
- `tests/test_a320_finish_detail.gd` checks doors, signs, strengths, window glow and draw distances; `tests/test_a320_textures.gd` the texture sizes: masks, positions, presets, and that replaced sheets are given back.
- 640.4k triangles, drawn with automatic simpler levels at a distance. Extra video memory of the second pass against the first, measured on Apple M5 Max only: 22 MB at Standard. High textures add about 75 to 130 MB to that, 8K 225 to 340 MB (the upper figures include a transfer buffer the engine keeps after a large upload). A repainted aircraft appeared 6 to 8 s after the flight began to load, at Standard and at 8K alike (the runs vary more than the settings), and the 8K maps followed 1.5 to 2 s later; the process peaked at 5.2 GB of memory against 4.4 GB. GPU time stayed within the run-to-run spread on every preset. A preset change that swaps the sheet costs one long frame (0.1 to 0.4 s; about the same as before the second pass, more while shaders compile the first time). Windows and other graphics chips have not been measured.
- `tests/test_a320_exterior_detail.gd` checks the dimensions, the window openings, the positions in `aircraft.json` that follow the engines, and the triangle budget.

**Textures.** Import model textures VRAM-compressed with mipmaps. The exceptions are the textures that paint and registration are drawn onto, which stay lossless. If the cockpit and the exterior use the same picture, set `share_textures_import.gd` as the import script of the cockpit, so it is stored once.

**Draw order** of transparent parts (`render_priority`): ground paint 0, light pools 1, light halos 2, canopy glass 3, rain on glass 4, clouds 10, sun glare 20.

**Cockpit**

- `cockpit.eye` is the pilot's eye. `cockpit.spots` and `cockpit.screens` place gauges and displays on the model.
- `cockpit.levers` makes a part move and clickable: `{"<pivot>": {"drive": "controls/...", "map": [[value, degrees], ...], "kind": "toggle"}}`. Kinds are `toggle`, `step`, `drag`, `select`, `knob` and `pulse`. For a part that has no mesh of its own, `at` and `half` give a clickable box.
- A lamp shows what the system does, never the press. A refused autopilot button springs back dark.
- A320 overhead buttons for systems the simulator does not have stay static.

**Cockpit precision and placard sharpness.** Cruising at FL350 puts the cockpit 11 km from the origin, where ordinary number precision is about 1 mm and the panel would shake. The cockpit is therefore drawn from coordinates relative to the aircraft (`aircraft/common/cockpit_precision.gd`). A new cockpit shader needs the same lines. `--cockpit-precision=off` turns it off for comparison.

**Lights.** `lights` has `nav`, `beacon`, `strobe` and `lamps`, each with a position on the model. `switch` names the cockpit switch, and `parent` fixes the light to a moving part. Measure positions with `tools/glb_probe.py <id>`.

Lights at the start: by day, only the beacon. At night, nav and beacon, plus strobes, landing and taxi lights depending on where you start. From a stand or cold and dark, none.

**Sound.** `audio.layers` is a list of sounds, each driven by a property, with tables for volume and pitch. The format is described at the top of `aircraft/common/audio_layers.gd`. A missing file is silent. Where each recording comes from is in `sounds/SOURCES.md`. The A320's recordings are rebuilt by `tools/36_a320_sounds.py`. Generated sounds come from `tools/32_c208_sounds.py`, `tools/38_generated_sounds.py` and `tools/a320_tones.py`. The plan is in [AUDIO-PLAN.md](AUDIO-PLAN.md).

**Cockpit callouts (A320).** `audio.gpws: true` in `aircraft.json` adds `aircraft/common/gpws_player.gd`: heights, minimum, RETARD, stall, ground proximity, terrain ahead, windshear, low speed and high pitch, with the warning tones, in the cockpit view only. What is said when, the sources and what is left out: [A320-CALLOUTS.md](A320-CALLOUTS.md). The voice is the computer's own (Options, Training aids, "A320 cockpit callouts"; `cockpit_voice`; which voice, and the pitch, speed and loudness of each call: `aircraft/common/callout_voice.gd`), or a file `sounds/voice/<key>.wav`, or a beep. The training callouts (K) do not repeat the heights aloud on such an aircraft. `tests/debug_callouts.tscn -- --scene=probe_a320_flight ...` prints every call of a flight.

### Aircraft data: livery

`livery` lists the painted textures (`atlases`), up to four colour `regions` per texture with a mask image each, boxes for pictures (`stickers`), and the side `view` that covering pictures and ready-made designs are painted through.

- Masks are made by `tools/37_livery_masks.py` (C172) and `tools/25_a320_livery_masks.py` (A320). White in a mask is recoloured.
- The new colour is multiplied by the original brightness, so panel lines and dirt stay visible.
- The order is fixed: art over whole regions, colours, badges, registration, mipmaps. Do not change it.
- **Pictures over a whole side or fin** (`aircraft/common/livery_view.gd`, `livery_art.gd`): the skin's triangles are sorted by the side they face and drawn into the texture with the picture projected from the side, so doors, belly and fin line up without a seam. `view` holds the extent of the side view in metres, the line where the fin meets the fuselage (`root`), and per texture the parts that take the picture with their half width. A slot holds `fit: "cover"` for this; without it the picture is a badge in its box.
- **Ready-made liveries** (`livery_ready.gd`, `livery_ready.json`): one side-view picture per design and aircraft in `aircraft/<id>/livery/ready/`, plus colours for the parts a side view does not show. `tools/42_ready_liveries.py [key...]` draws them; `tests/debug_livery_thumbs.tscn -- --aircraft=<id>` makes the gallery thumbnails (then import). The designs are original: no airline name, logo or tail mark may go in, and a test looks for the names. A region with `under_art: true` is hidden from the colour list while a design covers it.
- **Colour of the registration** (`registration_ink.gd`): automatic unless the pilot picks one. It keeps the colour in `aircraft.json` where that stands out from the paint under the letters, else turns white or near-black, whichever reads on more of it. Where a stripe or a band still comes too close to it, the letters get a thin outline, also in a colour the pilot picked. The pilot's colour is `"number": "#rrggbb"` in the livery entry; it stays when another design is chosen, and Reset takes it out. `tests/test_registration_ink.gd` checks every ready-made design.
- **The number in the texture** (`registration.baked`, C172): its sheet is left alone only while it keeps the factory paint and the automatic colour. On any other paint the old number and its white box are wiped and it is painted again.
- The choice is kept in `Session.setup.livery`, and presets in `user://liveries/<aircraft>/`.
- The A320's wings and tailplane are one region, because their top and bottom share the same part of the texture. `tools/41_a320_atlas_fix.py` removes two black patches and stray fin blue from the shipped texture and the one inside `exterior.glb`; `tools/35_a320_textures.py` has the same fix for a rebuild.
- If you change a mask or the colour rule, raise `KEY_VERSION` in `aircraft/common/livery.gd`.
- The C172's masks and boxes are tied to the UV layout of its `exterior.glb`: a rebuild may move vertices, but it must keep the UVs, mesh names, materials and embedded images. `tests/test_livery_uv.gd` fails when the wing, struts or registration boxes no longer match.

Check the result with `tests/debug_livery.tscn` (textures), `tests/debug_livery_thumbs.tscn -- --aircraft=<id> --out=<dir> [--picture=<png>]` (four views of every design, or of one picture over both sides and the fin) and `tests/debug_livery_flight.tscn` (in flight). More in [LIVERY-PLAN.md](LIVERY-PLAN.md).

### Displays

Screens are drawn in code from properties (`ui/displays/` for the A320, `ui/gauges/g1000_*.gd` for the Caravan). They never read the flight model directly.

**Circuit breakers** (`breakers.json`, read by `systems/circuit_breakers.gd`; only the C172 has the file, others behave as before):

- `controls/electrical/breakers/<id>` is 1 when in and 0 when pulled or tripped. Panel buttons only write it. The Controls page action "Circuit breakers: push all in" (no default key) resets them all, and so does a new flight.
- An open breaker takes its share of the load off the bus and sets `systems/electrical/feeds/<consumer>` false. A module that needs power asks `CircuitBreakers.feed("nav1")`, which is true on aircraft without breakers.
- Current over the rating trips it: 10 % over in about a minute and a half, a short circuit in a fraction of a second. Pushed in with the fault still there, it trips again.
- Failures: `overvoltage` (the regulator goes past 31.5 V and ALT FLD opens every time), `overvoltage_spike` (once: one reset cures it), `short_flap`, `short_pitot_ht`, `short_ldg_lt`, `short_radio_1`. A short needs its circuit switched on.
- Published: every rating (172S wiring diagrams; the shared landing and taxi breaker from the older 172's), the 31.5 V trip and one reset. The trip times follow a published curve of a similar breaker (`test_c172_breaker_ratings.gd`). Which radio is on which RADIO breaker is an estimate (`_doc` in the file).
- A replay records them (see [Replay and saved flights](#replay-and-saved-flights)).

In `panel.json`, each gauge has a `script` and a `cell` in the grid, or a `rect` in pixels. `"kind": "display"` marks a glass screen. Preview them with `tests/debug_displays.tscn`. `overlay` lists the pieces of each outside-view layout (`items`, `anchor`, `height`, and `lift` to stack one above another) and `pieces` what Options > Screen layout offers. A piece is one rectangle round its items, so keep other instruments out of it. Full must show every item and leave the middle of the screen clear, and every item needs a piece (`tests/test_panel_layouts.gd`).

**Text over the outside views.** Nothing at the bottom of the screen covers a panel piece or another text: `ui/bottom_text.gd` puts the map credits, the replay bar, the "Engine stopped" line, the camera name and the training callouts beside the pieces of the current layout, or above them if there is no room, and each gives way to the ones before it. To add another, put its kind in `BottomText.ORDER`, `join()` it and call `settle()` while it shows, and add it to `tests/test_text_over_panels.gd`, which tries every aircraft, layout and screen size. The replay bar folds into two rows where one does not fit between the pieces, so it stays below the aircraft in the chase view. The credits are a licence condition: they wrap, and shrink only where the UI scale leaves a small screen, but always show in full.

**Main properties**

| Path | What |
|---|---|
| `instruments/pfd/*`, `instruments/adirs/*` | Speeds, altitude, attitude, heading |
| `instruments/engines/<n>/*` | Engine display values |
| `instruments/nd/*`, `avionics/*` | Map, radios, GPS, flight plan |
| `controls/fcu/*` | Autopilot panel: buttons and target values |
| `controls/nd/*`, `controls/efis/*`, `controls/baro/*` | Display controls |
| `ap/*` | What the autopilot is doing |
| `ewd/*`, `sd/page`, `mcdu/*` | Warnings, system page, flight computer |

**MCDU.** Pages: INIT, F-PLN, DIR, PROG, PERF and RAD NAV. The GPS uses the same route: a click on the moving map goes direct to a point, and DIR adds one ahead of the rest of the plan.

**Autopilot panel in the outside views.** It is part of the Full layout (lower left, above the PFD and ND), and optional in Custom. It uses the same actions as the 3D knobs: wheel or drag turns, click pushes, Shift+click pulls. It also has AP DISC, which the 3D cockpit lacks.

### Airliner flight model

When `config.json` has flap detents, retractable gear or thrust tables, the aircraft gets extra parts:

- **Surfaces:** each with its own speed and limit, slats, spoilers and speedbrake.
- **Ground spoilers** deploy when armed, or with reverse selected, above 72 kt ground speed (`AirlinerControls.GROUND_SPOILER_MPS`; a take-off rejected slower keeps them in, and so the autobrake does not fire), and stay out through a bounce.
- **Speeds** (`systems/autoflight_speeds.gd`): V2 = 1.16 x Vs1g of the take-off configuration (Airbus performance book: CONF 1+F, 82.4 t, 160 kt); S = 1.22 x the clean Vs1g (Airbus 1.21 to 1.23); F = Vls of one detent less + 5. Bank with protections active is limited to 45° (`fbw_params.gd` roll.limit_prot_deg). The IDGs come on line at 54 % N2.
- **Speedbrake** retracts at full flaps, at high thrust and in the high angle-of-attack protection. It stays in until the lever has been put back to zero. Full lever: panels 3 and 4 at 40°, panel 2 at 20°; with an autopilot engaged 25° and 12.5° (`speedbrake_max_deg`, `speedbrake_ap_max_deg` in `config.json`, from pilots' accounts, not the FCOM). Ground spoilers: all panels at 50°.
- **Autobrake** starts 4 seconds (LO) or 2 seconds (MED) after the ground spoilers, and brakes to a full stop. Pedal pressure disarms it.
- **Reverse** fades as the aircraft slows, from the engine's `reverse_speed_table` (share of reverse thrust against forward ground speed in m/s, ground only; without it reverse keeps its full share). A320: full from 60 kt, 0.12 standing still, none rolling backwards. C208: full from about 30 kt. Standing still, full reverse gives at most a slow powerback of about 2 kt.
- **Parking brake** brakes the wheels as its own input (`GearGround.set_brakes`). It is not written into the toe-brake props, so the pedals do not move with it. The A320 handle turns clockwise (to the right) to ON.
- **Standstill:** every wheel has sticking friction below walking pace, so a stopped aircraft at idle with the brakes off stays put and reads a steady 0 kt.
- **Nose wheel:** the tiller fades out by 70 kt, and the pedals by 130 kt.
- **Engines:** N1, N2, EGT, start sequence, reverse and APU.

**Fly-by-wire.** `"fcs": {"law": "airbus_fbw"}` installs the Airbus-style control law (`fdm/fbw_*.gd`). Without it, the stick moves the surfaces directly.

| Law | When | What it does |
|---|---|---|
| Normal | Usually | Stick asks for load factor and roll rate. Auto-trim. All protections |
| Alternate | Loss of two or three air data references, ADIRS, both ELACs, or green hydraulics with blue or yellow | No protections, direct roll |
| Direct | Loss of ELAC and SEC or of all hydraulics, or alternate law with the gear down | Stick to surface, trim by hand |

The protections cover angle of attack, high speed, bank (67°), pitch (−15° to +30°) and load factor. Every number can be changed in `fcs`; the defaults are in `FbwParams.DEFAULTS`. The current law is in `fcs/law`.

**Seeing the law.** The PFD marks the bank and pitch limits with green `=` in normal law and an amber X in alternate or direct law. Direct law adds USE MAN PITCH TRIM (`ui/displays/pfd_law.gd`). The E/WD shows F/CTL ALTN LAW or F/CTL DIRECT LAW with the speed limit.

**Air data failures** (`adr_1`, `adr_2`, `adr_3` in F9; `instruments/air_data_source.gd`):

| Lost | Effect |
|---|---|
| One | NAV ADR FAULT caution. The PFD takes the next reference (1, then 3, then 2) by itself |
| Two | Alternate law. Autopilots and autothrust off, and they stay off |
| Three | Also no speed, altitude, V/S, TAS, wind or flight director. Attitude, heading and radio altitude stay |

### Replay and saved flights

**Replay** records a fixed list of values for the Cessna (`systems/replay_layout.gd`, never change it) plus the `replay` section of `aircraft.json`. The keys are `lerp`, `rad`, `deg`, `bool`, `int`, `enums`, `units` and `fcs`. Circuit breakers are not in the frames: `systems/replay_breakers.gd` keeps one entry (time, one bit per breaker) each time one opens or closes, and playback sets the buttons and the circuits they feed from it. A recording without such entries plays as before and leaves the breakers alone; an aircraft without `breakers.json` records none. Recordings live in memory only.

**The saveable rule.** A system that remembers something between ticks must save it. Join the group `saveable` in `_ready`, and write `save_key()`, `save_state()` and `load_state(d)`. Every key must be optional when loading, so old saves still work. Properties under `engines/`, `ap/`, `apu/`, `fcu/` and `hyd/` are saved by themselves.

### A320 autoflight

The player guide is in the [handbook](site/index.html#a320-ap); change it whenever this behaviour changes. Sources, and what could not be confirmed, are in [A320-FCU-REFERENCE.md](A320-FCU-REFERENCE.md). The same reference is a test: `tests/fcu_truth_table.json`.

**Knobs and windows**

- Turning a knob never changes the mode. The window shows the new value for 45 seconds (10 for speed), then goes back to dashes.
- Heading pushed without a route does nothing.
- Pulling or pushing a knob, by mouse, key or joystick, writes the same properties. They are in `SETS` in `input/control_actions.gd`.

**Autothrust**

- Moving the levers to TOGA, or to FLX/MCT with a flex temperature, arms it on the ground when a flight director is on.
- It works in flight with the levers at CL or below. The lever position is the most thrust it may use. LVR CLB flashes when you should move them to CL.
- Pulling the levers to idle in flight disconnects it.
- SPD/MACH holds a Mach number. The change-over at altitude is not automatic.

**Approach and landing**

- The glide slope is captured from below, or from up to one dot above.
- Autoland needs both autopilots, an ILS with glide slope, gear down, and CONF 3 or FULL. The display shows CAT3 DUAL.
- Phases: LAND below 400 ft, FLARE below 40 ft, RETARD at 10 ft, then ROLL OUT. The autopilot lets go at 20 kt.
- Without those conditions the autopilot disconnects at 50 ft.

**Disconnect.** Your own disconnect sounds for 1.5 seconds. Any other sounds until you press the button. The Autopilot failure in F9 disconnects both and refuses to engage again. So do alternate and direct law, any two hydraulic failures and any two air data failures (the last also drop the autothrust).

**Not modelled:** EXPED, CAT2 and CAT3 SINGLE, decision heights, autoland with one engine out, the autoland warning light, thrust lock, the change-over to Mach.

**A whole flight on the autopilot.** This probe flies Mumbai to Pune with a scripted crew that only does what a real crew would do. It ends with `FLIGHT RESULT PASS` or `FAIL`:

```bash
~/.local/bin/godot --headless --audio-driver Dummy --fixed-fps 120 --path game res://tests/probe_a320_flight.tscn
```

| Option | Meaning |
|---|---|
| `--from`, `--rwy`, `--to`, `--arr` | Airports and runways |
| `--kind=vor`, `airway` or `direct` | How the route is made |
| `--sid=NAME`, `--star=NAME` | Also checks every altitude and speed limit of the procedure |
| `--cruise=FT`, `--wind=DIR/KT` | Cruise altitude, wind |
| `--final` | Only the approach, about 4 minutes |

On an Apple M4 in calm air, it touched down 552 m past the threshold, 0.1 m from the centreline, at 165 ft/min.

**An ILS from 10,000 ft.** `tests/probe_a320_ils.tscn` flies the procedure from the [handbook](site/index.html#ils-a320-high) and checks each step (about 7 minutes): clean at 250 kt from 30 nm, slowing to 210 kt by 15 nm, the gear early while high, flaps one step at a time and FULL inside 5 nm. `--kt=own` starts from the normal "In the air" start (160 kt, gear down, CONF 2, 20 nm). `--managed --nm=20` shows the common mistake of slowing too early, and the recovery (V/S worked out from the height above the path). A crew that is not stable at 1,000 ft goes around and the run fails with "went around" (the clean start from 20 nm does, as it should: 3,600 ft high). Headless: `--fixed-fps 120` runs as fast as it goes; `--fps=50` without it steps real time as a window does. In a window never pass `--fixed-fps` (it plays in slow motion). `--record` films the flight; the probe finishes the recording before it quits (`tests/probe_quit.gd`), as the game does.

`tests/debug_autoland_sweep.tscn` flies 24 autolands in different winds and weights.

### Cessna 208B Grand Caravan EX

The Caravan (`c208`) has a PT6A-140 turboprop of 867 shp, a cargo pod and a G1000-style panel. The model, cockpit and sounds are original work, made by scripts in this project.

| Topic | Where |
|---|---|
| Every number with its source, and simulator against handbook | [C208-DATA.md](C208-DATA.md) |
| Autopilot (GFC 700 style): behaviour and limits | [C208-AUTOPILOT.md](C208-AUTOPILOT.md) |
| Properties, and the original plan | [C208-PLAN.md](C208-PLAN.md) |

**Engine.** Power comes from the power lever. The propeller lever sets 1,600 to 1,900 rpm or feather. The condition lever is CUTOFF, LOW IDLE or HIGH IDLE.

- Nothing stops you from overheating it. At altitude, set torque by watching ITT.
- Adding fuel below 12 % Ng risks a hot start, which is recorded when ITT passes 1,090 °C.
- At idle in flight the propeller causes a lot of drag. Land at HIGH IDLE, as the handbook says.
- The inertial separator (BYPASS) protects the engine from ice, and costs about 6 % power.
- After the fuel supply stops, the reservoir (9.5 kg) keeps the engine running for as long as its own fuel flow allows: about 3 minutes at high power, about 10 at LOW IDLE (130 lb/h, an estimate). The firewall shutoff stops the engine at once.
- A weak battery cranks slower and starts hotter. In the air the engine can restart without the starter from 100 KIAS (`fdm/turboprop_start.gd`).
- The standby alternator holds the bus 1 V lower and carries it only when the generator cannot. STBY PWR ON shows above 10 A.
- The starter drops out by itself at 46 % Ng (`starter_cutout_ng`). Switch it OFF at 52 %: the generator comes on line only then.
- Cabin bleed heat (`controls/cabin_heat`; the CABIN HEAT knob low in the centre of the panel, CABIN HT on the switch row, or a key you bind) costs 65 to 80 ft-lb below the torque limit and raises ITT. Left on for a start it gives a hot start. The knob slides out of the panel with it (`fdm/turboprop_bleed.gd`).
- Rudder trim is Alt+Z / Alt+X, aileron trim Alt+, / Alt+. ; either can go on an axis. The autopilot engages from 80 to 175 KIAS, and not in a stall.

**Handling** (`tests/test_c208_handling.gd`; numbers and sources in [C208-DATA.md](C208-DATA.md), "Handling"):

- Roll control is a table on the left aileron's angle, linear in the wheel and the same both ways. A constant rolls left 1.56 times faster, because the ailerons travel 25° up and 16° down.
- The spoilers' proverse yaw cuts adverse yaw by about 40 % per unit roll rate.
- Flaps 10 and 20 change the trim little (`Cmdf`).
- `Cmslip` in `aero.json` puts the slipstream on the tail, so power changes the trim little clean and with flaps 20.
- Full flap is unchanged, because the handbook's forward-CG stall speeds bound it.

The handling terms live in `tools/c208_handling.py`, called by `tools/33_c208_fdm_data.py`.

**Exterior model.** `c208_exterior.py` builds it from the published dimensions in [c208_exterior.md](knowledge/aircraft/c208_exterior.md), with the helpers `c208_wing_parts.py`, `c208_cowl.py`, `c208_prop.py`, `c208_foil.py`, `c208_solids.py` and `tools/blender/hires/`. `tests/test_ga_exterior_detail.gd` checks the C172 and the Caravan: triangles, dimensions, glass and names.

**Exterior shading.**

- `tools/blender/c208_ao.py`, run by `c208_exterior.py`, bakes ambient occlusion per paint atlas (`models/exterior_<atlas>_ao.png`, half size, VRAM-compressed) into the glTF occlusion slot. Sky light darkens where parts meet; the sun keeps its real shadows.
- The planform textures (the ground shadow on Low and the fallback renderer) must be VRAM-compressed with mipmaps, because lossless ones do not draw on the ground. `tests/test_perf_settings.gd` checks the C172, A320 and C208.
- Look checks: `debug_showcase.tscn -- --scene=ext_c208_<noon|golden|golden_back|dusk|night|night_rear|rain|overcast|air|prop_idle|prop_power|prop_day|prop_dark|prop_cockpit>`, and `ext_c172_*`.

**3D cockpit.** It follows a G1000 Caravan:

- **Panel:** a light grey panel under a low padded glareshield lip about 5 cm over the displays, running nearly flat to the windshield.
- **Displays:** one PFD left of centre and the MFD right of it, with the audio panel between them. The G1000 bezels are GDU 1040A size (0.300 × 0.196 m round the 10.4 in screens). The standby airspeed, attitude and altimeter (3 in class) are at the far left, with a plate of static toggles below them. The GFC 700 runs across the centre under the displays.
- **Switches** are on the overhead console above the windscreen, left to right:
  - ENGINE: starter, ignition.
  - MASTER: battery, generator, standby alternator.
  - AVIONICS.
  - FUEL PUMP: boost, fixed at NORM.
  - LIGHTS: beacon, landing, taxi, nav, strobe.
  - ANTI ICE: pitot heat.
- **Switch positions:** a switch is ON when tipped aft, toward its label. The starter is OFF, START (aft) or MOTOR (forward). The PANEL lights dimmer is the left knob on the strip under the console.
- **Static, with no system behind them:** the FLOOD, OVHD and CABIN knobs, the annunciators, the clock, the test buttons and the side-wall breakers.
- **Default eye:** 0.73 m from the PFD.

Surfaces:

- Six tiling detail maps from `tools/blender/c208_detail_maps.py`: leather, crinkle paint, headliner, carpet, brushed metal and textured plastic. They hold normal, colour and roughness variation on a second UV layer measured in metres.
- Grime and wear masks from `c208_interior_masks.py`, in the AO atlas baked by `c208_interior_ao.py`.
- Per-material settings in `aircraft.json` `cockpit.surface_detail`, drawn by `cockpit_lit_detail.gdshader`.
- These surfaces also get multi-bounce AO and the sun's bounce light inside the cabin (shader global `ckpt_bounce`, written by `CockpitPrecision` only when it changes, zero at night), so the cream walls stay warm in shade.
- `tests/test_c208_cockpit_look.gd` checks the detail maps, the sizes, the eye framing and the bounce.

Besides the levers, switches and GFC 700 keys, these work by hand:

- On the PFD bezel, the NAV (left) and COM (right) dual knobs tune NAV 1 and COM 1 standby: the outer knob whole MHz, the inner knob kHz. Each wraps on its own, as the real ones do (COM 118.975 up gives 118.000). The key above each swaps active and standby.
- The CRS/BARO knob: the outer ring sets the altimeter (0.01 inHg a notch, click for 29.92), the inner knob turns the course. RANGE on the PFD and the MFD steps the map range.
- The toe brakes tip the pedal plates forward, and a pointer beside the trim wheel shows the trim.

The MFD's own NAV and COM knobs, the volume, HDG, ALT and FMS knobs on the bezels and the softkeys do not work. The model is built by `tools/blender/c208_interior.py` from `c208_panel.py` (panel, glareshield, audio and lower panels), `c208_bezel.py` (G1000 bezels), `c208_controls.py` (pedestal, quadrant, overhead), `c208_yoke.py` (yokes and pedals), `c208_afcs.py`, `c208_cabin.py`, `c208_seats.py` and `c208_text.py` (labels and rounded boxes), plus `c208_detail_maps.py`, `c208_interior_masks.py` and `c208_interior_ao.py` for the surfaces (`--no-ao` skips the bake while iterating). It has about 77,000 triangles; the C172 cockpit has 58,000 and the A320 96,000.

**Rebuild the data:**

```bash
tools/.venv/bin/python tools/33_c208_fdm_data.py     # flight model and propeller
tools/.venv/bin/python tools/32_c208_sounds.py       # sounds
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/c208_exterior.py
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/c208_interior.py
```

`run.sh` does not track these steps, so run them by hand after changing a script.

**Not modelled:** opening doors, de-icing boots, vertical navigation (VNV), WAAS approaches. CWS has a key but no button in the 3D cockpit.

## 7. World and graphics

Three rules apply to all graphics work: it must work on every preset, every renderer and every make of graphics card; it must not check for a brand or system; and it must build only what is near the aircraft. The full list is in [PERFORMANCE-RULES.md](PERFORMANCE-RULES.md).

**Coordinates.** The world is measured in metres east, north and up. Godot draws at `Vector3(east - ox, up, -(north - oy))`, where the origin (ox, oy) moves every 5 km to keep numbers small (`core/floating_origin.gd`). Keep positions in world coordinates, and never derive anything lasting from a drawn position.

### Graphics presets

Choose a preset in Options, with F10, or with `--quality=`. The values are in `core/graphics_settings.gd`.

| | Low | Medium | High | Ultra | Max |
|---|---|---|---|---|---|
| Renderer | Mobile | Mobile | Forward+ | Forward+ | Forward+ |
| 3D resolution | 70 % | 85 % | 100 % | 100 % | 125 % |
| Edge smoothing | SMAA | SMAA | SMAA + MSAA 2× | TAA + MSAA 4× | TAA + MSAA 4× |
| Sun shadows | Off | 700 m | 1.8 km | 4 km | 6 km |
| Buildings drawn to | 4 km | 6 km | 9 km | 12 km | 16 km |
| Trees drawn to | 1.2 km | 1.8 km | 2.2 km | 3 km | 4 km |
| 3D tree models within | None | 90 m | 120 m | 150 m | 250 m |
| Cloud steps | 10 | 16 | 24 | 40 | 64 |
| Airliner paint (Aircraft textures: Auto) | Standard | Standard, rivets, wear | Standard, rivets, wear | 8K, rivets, wear | 8K, rivets, wear |
| Also | | Bloom, auto exposure | SSAO, 3D cloud shape, fog | SSR | SSIL |

**Changing the renderer needs a restart**, because Godot picks it at start. Moving between Medium and High therefore asks "Restart now?", and continues your flight afterwards. The choice is written to `game/override.cfg`, which git ignores. Delete that file to return to the default. A copy of the game without that file (a new install) whose saved preset wants the other renderer restarts itself once at launch, before the menu (`RendererRestart.match_now`). `--quality=` never writes it; add `--rendering-method mobile` or `forward_plus` for a single run.

**Render resolution** applies only to the 3D world. Menus and instruments stay sharp.

- *Auto* lowers the resolution when the graphics card cannot keep up with the screen, never below 70 %, and raises it again later. If the processor is the limit, it leaves the resolution alone.
- A fixed size replaces Auto.
- Below 100 %, Forward+ upscales with FSR2. Mobile uses simple scaling.

**Edge smoothing** is one filter at a time. SMAA runs unless TAA or FSR2 already does the job.

### Shaders at the first flight

A graphics driver compiles each shader when it is first used and keeps the result. After a new install, a new version, a change of renderer or a new driver nothing is kept, and the flight's shaders take from half a minute to several minutes.

- `core/shader_warm.gd` compiles them one by one on a thread while the menu is open. The loading screen waits for the rest with the film playing, and says "Preparing graphics for the first flight". `user://shader_warm.cfg` remembers for which version, renderer and driver this was done.
- On Forward+, `core/shader_view.gd` first draws a tiny, empty, unseen 3D view that asks for motion vectors. The engine compiles the variants for motion blur, TAA and reflections only when a view first needs them, and then for every shader at once. Without this view, that is the flight's first frame.
- On such a first flight `ui/pipeline_hold.gd` keeps the 3D view off behind the film until the driver has built what the scene needs, then draws a few frames under the film before it lifts.
- The Compatibility renderer cannot do this off the main thread, so nothing is compiled early there.
- Quitting while shaders compile ends the process at once, because the engine's own shutdown would wait for the driver. `GameQuit.guard` does this on every way out, after the queued background jobs have finished (Godot hangs on those).
- To measure a load: `tests/debug_load_stall.tscn` prints every stop of the picture and the total. `FREESIM_NO_WARM=1` gives the old load. Its header says how to start with empty shader caches.

### Compatibility renderer

`--rendering-method gl_compatibility` is the last resort for very old graphics cards. It draws simpler clouds and no volumetric fog. The terrain looks flatter and darker.

Rules for shader code there: guard it with `#if CURRENT_RENDERER == RENDERER_COMPATIBILITY`. Do not use `dFdxFine`, fog shaders or per-instance uniforms. Custom vertex data passes one channel per four bytes, so buildings send theirs as floats. `tests/test_compat_renderer.gd` checks the shaders.

### Post effects

Each effect runs only when its option is on, the preset is high enough and the renderer can draw it.

| Option | Default | From preset | Renderer |
|---|---|---|---|
| Bloom | On | Medium | Mobile, Forward+ |
| Motion blur | On | High | Forward+ |
| Sun shafts | On | Medium | Forward+ |
| Sharpening | On | Medium | All |
| Colour grading | On | Low | All |
| Heat shimmer (none behind the engines in rain or below about 8 km visibility, `PostFxLook.exhaust_clear`) | On | High | Forward+ |
| Raindrops on the camera lens (outside views; key `lens_drops`, an old saved `lens_rain` no longer applies; strength capped at 0.55) | Off | Medium | All |
| Volumetric fog | On | High | Forward+ |
| Lens effects (vignette, grain) | Off | Low | All |
| Depth of field (replay, free camera) | Off | Low | Mobile, Forward+ |

The rules are in `core/post_fx_rules.gd`. After changing a `.glsl` file, import the project before running it.

**Volumetric fog** gives light shafts, rain curtains and glow around lights at night (`world/volumetric_fog.gd`). Morning mist is built but switched off, because it still shows a hard edge. `--no-vfog` turns the fog off. Details: [GRAPHICS-PLAN.md](GRAPHICS-PLAN.md), G5.

### Weather physics

Wind, gusts and turbulence are calculated at 120 Hz in `world/weather.gd`. All vertical wind fades out over the last 10 m above the ground.

| Part | How it works |
|---|---|
| **Wind** | Grows with height to the wind aloft. `weather/wind_table` can give it by height |
| **Gusts** | A new target every 3 to 12 s, above and below the mean. Gone above 1,500 m |
| **Turbulence** | The MIL-F-8785C standard, as in JSBSim. The setting runs from none to severe |
| **Hills** | Lift on the windward side, sink behind. Above about 6 m/s across a ridge, waves downwind and rotor under them |
| **Thermals** | By day: 1 to 3 m/s up under cumulus, with sink between. On average a long flight neither gains nor loses |
| **Clouds** | Rougher inside (cumulus 2.2 times, cumulonimbus 2.5 times) and near them |
| **Storm cells** | Monsoon only. Downdraft to 10 m/s, shear to 13 m/s, updraft beside it |
| **Roll** | Lift is sampled at each wingtip, so a thermal under one wing rolls you away |

The weather stands still while paused or in a replay. Clouds and storms return to the same place when you load a flight.

The physics always uses the detailed cloud shape, so the preset does not change how the aircraft flies. On Low and Medium the drawn cloud layer is thinner than the one you feel, so you may be in cloud a little above its drawn top.

**Not modelled:** hail, wave clouds, clouds that depend on the terrain below, turbulence from buildings.

### Cloud shape

Clouds are drawn by marching through a density function in `world/cloud_density.gdshaderinc`. The same function exists in script (`CloudField.density`) for the physics. **Change both together.** `tests/debug_cloud_parity.tscn` compares them on the graphics card.

The names below are the ones used in [CLOUD-PLAN.md](CLOUD-PLAN.md), which has the design and the measurements.

| Part | What it does |
|---|---|
| 3D detail | High and up have billowy 3D edges; Low, Medium and Compatibility have a simpler 2D shape. All lean with the wind |
| Taller cumulus | High and up: a few cells grow to 2.5 km |
| Cumulonimbus towers | High and up, in Monsoon: the four nearest storm cells stand up to 11 km with an anvil |
| Clouds through the day | Cumulus grows until afternoon and thins at night. The cover you set is the most it reaches |
| Far field and the mid layer | Beyond 25 km (60 km on Max) a cheaper version continues to the horizon. A thin layer of altocumulus lies at 4.5 km |
| Lightning inside its cloud | A strike lights up its own storm cell. The thunder comes after the right delay |
| Adaptive cloud stepping | Sharper edges for more cost. Off on every preset. `--cloud-adaptive=1` tries it |

Clouds are drawn at half resolution (a quarter on Max) and blended over several frames. The Compatibility renderer draws them at full resolution. To keep cloud out of the cockpit, nothing is drawn within 6 m of the camera. Check that with `tools/check_cockpit_clouds.py`.

### Sky and light

- Sun and moon are calculated for the aircraft's position.
- **Write a sky value only when it has changed.** Any write makes Godot rebuild the sky lighting, which costs several milliseconds. `world/sky_params.gd` does this for you.
- The sky is calculated both in `world/atmosphere.gd` and in `sky_clouds.gdshader`. Keep them in step.
- Godot's own auto exposure works only on Forward+, so `world/auto_exposure.gd` estimates it on every renderer. It is off on Low.

### Scenery

**Buildings.** 579,000 footprints around Mumbai and Pune and 1.8 million in the corridor, from OpenStreetMap. They are hidden above 2,500 ft.

- Each gets a class, such as house, apartment, tower or warehouse, from its tags, or from its size and surroundings if it has none.
- The class decides height, roof shape and colours. Regional looks ([BUILDINGS-PLAN.md](BUILDINGS-PLAN.md) "Regional looks") set roof forms in `tools/ref/building_styles.json` and colours in `game/world/building_looks.json`. A colour change needs no rebuild; a change to the cards needs step 10.
- A card can hold `height_max` (metres per class) with its source: a published local limit on heights OSM does not give. Leh uses 15 m, and 18 m for commercial buildings, from a 2022 draft of the Ladakh bye-laws (the ones in force were not found). OSM heights are never changed.
- Near runways, a height the class invented (no OSM `height` or `building:levels`) is capped under the runway's approach and transitional surfaces, never below one storey (`tools/building/ols.py`, Annex 14 Table 4-1; checks: `tools/test_ols.py`). Tagged heights stay as mapped.
- 25 landmarks are built from researched recipes in `tools/ref/landmarks_reference.json`. To add one, give its position, height, colours and `model.features`. A jetty is one too: a `line` with `width_m` and the feature `jetty`; its height is the deck's above the sea.
- Water tanks and air conditioners appear close up, from Medium. So do verandahs in Goa, the Konkan and Kerala, and upper rooms in Ladakh.

More in [BUILDINGS-PLAN.md](BUILDINGS-PLAN.md).

**Trees.** Placed from satellite data, but never on runways, roads, water or buildings. They are hidden above 1,500 m. No tree stands in a runway's strip, end safety area or approach surface at any airport, and none whose top pierces the approach or transitional surface (Annex 14 sizes, smaller for runways under 1,200 m; `world/tree_clear.gd`). Ground cover keeps only the narrow runway ribbon.

- **Where the AIP lists real trees** through those surfaces, they stand: `game/world/airport_trees.json`, written by `tools/airport_trees.py` from AD 2.10. A tree may then stand within 60 m of a surveyed one or behind it, never taller, and never in the published strip. Only Agatti is listed. To add an airport, put it in `AIRPORTS` there, run the tool, and fly an approach to both ends.
- Lakshadweep is nearly all coconut palm (`TreeSpecies.coral_island`).

- The species depends on region, height and land type: forest, coconut palm, acacia scrub, casuarina, village trees.
- Near trees are 3D models. Far ones are flat pictures made at startup (`world/tree_atlas.gd`).
- Grass and bushes appear near the ground from Medium (`world/ground_cover.gd`).
- Trees, grass and ground turn green in the monsoon and dry by May.

**Roads, rivers and shores** are drawn from 4 m tiles within about 3.3 km. Bridges are not yet built as 3D.

**Water.** Waves, foam and glitter follow the wind. Sheltered water stays calm.

**Runways.** Markings follow ICAO Annex 14. The worn surface is painted once into a texture when you come within 15 km, and freed beyond 20 km. The meshes are built per airport, only for airports near enough to see. Anything that needs runway data must read `AirportBuilder.data`, which is always complete.

**Airport lights.** Edge, centre line, approach and taxiway lights, PAPI and stop bars, built within 25 km. Apron floodlights are real lights near the camera and cheaper light volumes farther away. Jet bridges are lit at night.

- At the 15 eAIP aerodromes the lights follow AD 2.14 / 2.15 (the `lights` of each end in `tools/ref/aerodromes_aip.json`): approach type (`cat2`, `cat1`, `sals`, `none`) and `approach_m`, PAPI side (`left`, `right`, `both`, `none`), `papi_deg` and, at VABB, `papi_m`; `centre_m` or `centreline: false`; `tdz`; `wing`; `stopway` (red stopway lights beyond that end, VAPO); an end with `edge_m` 0, no threshold, approach or PAPI is dark. Juhu (VAJJ) and Shirdi (VOSH) are unlit, as published.
- The aerodrome facts (`beacon` {fpm, colours} or null, `ldi` landing T, `wdi_lit`) go to the `aerodromes` key of `runways.json`. Beacons flash at the published rate (white only at VOSR). A landing T stands at 17 airports whose AIP lists one: VOCI, VOCL, VAKP and VOML have a published position, the other 13 are estimated from the AIP's words (`at` with `est` in `tools/ref/aerodromes_aip.json`); windsocks are floodlit at VOCI, VOGA, VOGO, VOBL and VOHB. An airport whose OSM data maps no windsock gets one beside its longest runway (`tools/airport/windsock_fill.py`, step 13).
- Without AIP facts the old rules apply: approach lights on ILS ends (CAT I, 900 m) and on runways of 1,200 m or more (420 m), PAPI on the left at 3°.
- Checks: the `test_aip_lights` and `test_aip_runway_data` suites, `tools/test_windsock_fill.py`.

**Ground particles.** Spray and rooster tails from wheels on a wet runway, rain splashes, spray blown by the engines, and dust on dry grass. Low shows only rain rings. The counts are in `world/ground_fx_quality.gd`. There is no particle collision, because it costs too much and Compatibility lacks it.

**Aircraft shadow.** A soft shadow under the aircraft on every preset. Where the real sun shadow is missing, one is drawn from the aircraft's outline. After changing a model, run `tools/30_planform.py`.

**Draw distances and stand-ins.** Airport objects are drawn while they are at least 3 pixels tall on a 1080p screen (`world/vis_ranges.gd`). The preset and the zoom scale that. Far jet bridges become a simple box. `--no-vis-ranges` turns it off.

**Occlusion culling.** Terminals hide what is behind them, only while the camera is below about 150 m. `--no-occlusion` turns it off.

**Memory.** The number of ground tiles kept is 120 on Low, 150 on Medium and 400 from High. Helper maps shrink on distant tiles: categories by nearest value, never blended.

### Perimeter walls

- `tools/airport_walls.py` works out each airport's wall line and writes `game/world/airport_walls.json` (committed, 88 KB). Run it by hand after adding an airport or renewing the OSM extracts; `--fresh` reads the extracts again (minutes instead of about 25 s). It is not a step of `run.sh`.
- The line is the OSM aerodrome outline. It prints how many metres a surveyed AAI point or a tagged OSM barrier backs; the rest is an estimate. The wall is closed: it opens only at a gate where a road crosses, at a building that is the boundary itself (it ends at the face, never inside) and at water. Beside an apron it goes on; round one that reaches past the outline it goes round. An estimated wall stays out of the graded strip (150 m wide, 80 m for a short runway, or the AIP's strip where that is narrower), unless only a corner of the strip clips it or a picture shows the wall there (`in_strip` in the looks: Daman, Diu). Where OSM's outline is missing or covers only the terminal, name the right way in `OUTLINE_WAYS` (Bhuj: the base). Buildings are taken as the game draws them (`data/processed/buildings/*.col`), so run it after `10_buildings.py`.
- `world/airport_walls.gd` draws them: 500 m chunks, one material a look, built at once at the start airport and on a worker elsewhere, freed when far. `world/wall_mesh.gd` makes the shape: a wall with a wire top leaning out, or a fence (mesh or bars) on a low wall. Wall thickness and lean are estimates.
- **Looks:** `tools/ref/airport_wall_looks.json` gives each airport its material (plaster, stone, panels), colours, streaks, heights and wire, with the dated pictures they come from (`seen`) or `"basis": "estimate"`. Heights are read off level street pictures (`px`: rows of wire top, wall top and foot; the horizon is at the camera's height), good to about 0.5 m. Values left out come from `default`, the law's 2.438 m and 0.457 m. `front` gives one stretch another look (Shivamogga's railing). `body2` is the colour of every second panel (Ahmedabad's red and white). `official` lets an estimate be a fence where the AIP says so (Agatti). After a change run `tools/airport_walls.py`. The test fails on a look with neither a source nor an estimate mark. No picture is stored.
- They are solid (the crash card says "the perimeter wall") and forgiven inside a taxiway or runway corridor, like other map data.
- Cost, measured on Apple M4 only: 20 to 28 ms once for the largest airports, about 43 chunks each.
- Tests: `tools/test_airport_walls.py`, `test_airport_walls.gd`.

### Real obstacles (AD 2.10)

- `tools/aip_obstacles.py` reads the obstacle tables of the eAIP into `tools/ref/obstacles_aip.json` (3,723 rows, 15 aerodromes). Run it by hand when the AIRAC in `aerodromes_aip.json` changes. Trees, hills, traffic and small fittings are left out; the file counts them.
- Step 10 puts them into the building tiles (`tools/building/aip_tops.py`): a building under an AIP point gets the published roof, a missing one becomes a plain block, and masts, pylons, poles, stacks and tanks are drawn (`mast_mesh.py`). They are solid. OSM-tagged heights stay unless the published roof is 10 m or more higher; landmarks and terminals never change.
- The AIP gives a position, a top and whether it is lit or marked. The plan of a missing building, the width of a mast and the roof under a rod are estimates.
- Lit obstacles get red lights at night (`obstacles.json`, `world/obstacle_lights.gd`): steady below 45 m, flashing from 45 m, after Annex 14 Chapter 6. The AIP does not say which kind. They are part of the airport's lights, so they appear and go with them.
- Without `obstacles.json` (older scenery) there are no obstacle lights and nothing else changes.
- `run.sh` rebuilds step 10 when the extract or the stands (step 13) change or the file is missing, and `tools/package/make_release.sh` packs it into the starter region (Maharashtra).
- Tests: `tools/test_aip_obstacles.py`, `test_aip_lights.gd`, `test_aip_runway_data.gd`.

### Godot quirks

Found in Godot 4.7.2 while building this:

- Metal reports no graphics card times. Auto resolution uses the frame time instead.
- FSR works only on Forward+.
- Mobile does not fade objects at their draw distance, and rejects some compositor callbacks. The clouds copy the depth after the transparent pass there.
- Global shader values read wrong inside fog shaders. Pass them as material parameters.
- A `Color` given to a `vec3` uniform is converted twice. Pass a `Vector3`.
- Thin volumetric fog disappears, because density is stored in steps of about 1/1024 per metre.
- Compatibility allows 4,096 per-instance values in total.

## 8. Building and installing release packages

### Making a release

GitHub builds the packages; you only sign them. No terminal is needed.

1. **Notes:** on GitHub, add `docs/releases/<version>.md`. The game shows its lines that start with "- ", six at most.
2. **Build:** open the repository's **Actions** tab, choose **Release**, press **Run workflow** and type the version. GitHub sets the version number, runs the tests, builds the Mac and Linux packages, checks that they start and makes a draft only you can see. Tick **Trial** to test and build without making a release.
3. **Try it:** download the draft's packages from the releases page and fly.
4. **Publish:** on the computer with your key, open `tools/package/Publish release.command` (macOS: double-click; Linux: right-click, Run as a Program). It asks for your passphrase, signs the draft and makes it public.

Installed games offer the new version within a day.

- **The key never goes to GitHub.** The workflow uses no secrets. Someone who took over the GitHub account could change the releases page, but installed games would refuse their update.
- **Do not skip step 4.** If you press Publish on GitHub instead, new players can download the version, but installed games are not told about it. Open `Publish release.command` afterwards: it finds that release and signs it.
- **You need**, on that computer: this project folder, the [GitHub CLI](https://cli.github.com) signed in once (`gh auth login`), Python 3, and the key in `~/.config/libresim/update_key.pem`.
- **Changed map data** is the exception. GitHub has no `data/`, so it builds with the published scenery (`packaging/scenery.json`). Build on a computer with `data/`, upload the new regions with `tools/package/publish_release.sh scenery <version>`, commit `packaging/scenery.json`, then press the button.
- **Differences from a build at home:** GitHub's computers have no graphics card, so the Linux package has no shaders baked in and its first flight loads longer. The tests that need `data/` are left out.

The code: `.github/workflows/release.yml`, `tools/package/ci_setup.sh`, `set_version.py`, `try_package.sh`, `sign_release.sh`. Tests: `tools/package/test_release_tools.py`.

### Packaging

This is how to build and publish by hand, in the project folder, after the data is built. It works on macOS and Linux.

1. **Once ever:** `tools/package/make_update_key.sh` makes the key that signs updates. The private half stays in `~/.config/libresim/`. **Back it up with its passphrase.** Without it, no installed game can be updated again. Commit the public half, `game/core/update/update_key.gd`. Until it exists, updates are off.
2. **Version:** `python3 tools/package/set_version.py <version>` raises it in `game/project.godot`, `game/export_presets.cfg` and `packaging/flatpak/`. `tests/test_updates.gd` checks that they agree.
3. **Notes:** write `docs/releases/<version>.md`. The game shows its lines that start with "- ", six at most. Commit.
4. **Build:** `tools/package/make_release.sh`. `ALLOW_DIRTY=1` allows a trial build. Start a flight in the built app: some faults only show in a package.
5. **Tag:** `v<version>` on the commit you built, and push it.
6. **Scenery:** `tools/package/publish_release.sh scenery <version>` uploads the scenery, one public release per region. It skips the regions that are there already, and updates `packaging/scenery.json`; commit that.
7. **Draft:** `tools/package/publish_release.sh draft <version>` signs the list and uploads a draft only you can see.
8. **Publish:** `tools/package/publish_release.sh publish <version>` checks everything and makes it public.

The first packaged version must be installed by hand. Only game releases may be marked "Latest" on GitHub, because the game looks there. Create any other release with `--latest=false`.

**You need** the loader films (`run.sh` downloads them), `mksquashfs` (`brew install squashfs` or `sudo apt install squashfs-tools`), `rpmbuild` (`brew install rpm`, `sudo apt install rpm` or `sudo dnf install rpm-build`) and the export templates (1.3 GB, once):

```bash
mkdir -p ~/.local/share/godot/export_templates && cd ~/.local/share/godot
curl -LO https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
unzip Godot_v4.7.2-stable_export_templates.tpz -d tpl && mkdir -p export_templates/4.7.2.stable
mv tpl/templates/* export_templates/4.7.2.stable/ && rm -rf tpl *.tpz
```

On macOS the folder is `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`.

**What you get in `build/`:**

| File | Size (0.5.0) | For |
|---|---|---|
| `libresim-<v>-linux-x86_64.tar.gz` | about 380 MB | Any 64-bit Linux: extract, run `libresim/libresim.sh` |
| `libresim-<v>-x86_64.AppImage` | about 375 MB | Any Linux: `chmod +x`, then run |
| `libresim-<v>-1.x86_64.rpm` | about 380 MB | Fedora: `sudo dnf install ./libresim-<v>-1.x86_64.rpm` |
| `libresim-<v>-macos-universal.zip` | about 410 MB | macOS 14 or later: unzip, move to Applications |
| `libresim-scenery-<region>-<id>.tar.gz` | 170 to 760 MB each | The scenery, one file per region. The game installs them |
| `update.json` | small | The signed list the game reads. Made by the draft step |
| `libresim-<v>-source.tar.gz` | 168 MB in 0.4.1 | Source code, required by the GPL |
| `libresim-a320-<v>.tar.gz` | 48 MB | The A320 on its own, from `tools/package/make_pack.sh` |

The same files serve a first install and an update. The build stops if a file is over 2 GiB, GitHub's limit. Scenery over that is split into parts by itself.

**Leaving an aircraft out.** The packages hold every aircraft. To leave one out, add its folder and its loading films to `exclude_filter` of both presets in `game/export_presets.cfg`, and leave its folder out of the source archive in `make_release.sh` (step 5). The game then does not offer its lessons, challenge entries or films, and a setup saved with it starts in the Cessna 172 (`AircraftDef.installed`, `tests/test_left_out_aircraft.gd`, where one test expects every aircraft to be in). Version 0.1.0 left the Caravan out.

**Shader baking.** The Linux export compiles the shaders in advance, so the first start is smoother.

- It needs a graphics card and opens a window for a moment. Without one, use `HEADLESS=1`; the packages still work.
- Only Forward+ shaders are included. Low and Medium compile theirs on the first start.
- It is off for macOS. Godot 4.7.2 could not read one of the baked Metal shaders back, and the packaged app crashed when a flight began. The first flight on a Mac takes longer to load instead (see "Shaders at the first flight"). Try again with a newer Godot, and start a flight in the built app before you release it.
- After exporting by hand from a window, check `git diff game/project.godot`: the editor rewrites that file. The script restores it for you, and also moves `game/override.cfg` out of the way.

**Installing on macOS.** The app is not notarised, so macOS blocks it the first time. Open it once, then go to System Settings → Privacy & Security → **Open Anyway**. Or run:

```bash
xattr -dr com.apple.quarantine /Applications/libresim.app
```

With a paid Apple Developer account you can sign it (`CODESIGN_ID=<identity>`) and notarise it.

**Flatpak**, made from the Linux package:

```bash
flatpak install --user flathub org.freedesktop.Platform//25.08 org.freedesktop.Sdk//25.08 org.flatpak.Builder
flatpak run org.flatpak.Builder --user --install --force-clean build/flatpak packaging/flatpak/org.freesim.FreeSim.yml
flatpak run org.freesim.FreeSim
```

**Fedora package** (`.rpm`). `make_release.sh` makes it from the finished Linux folder with `tools/package/make_rpm.sh`; what goes where is in `packaging/rpm/libresim.spec`.

- The game is in `/usr/lib/libresim`, the command is `libresim`, and it has an entry in the applications menu. `sudo dnf remove libresim` removes it; saves, settings and scenery stay in the home folder.
- It names the libraries Godot opens by itself, and brings the Vulkan drivers and the voice for the callouts (`Recommends`).
- It does not replace itself, because only dnf may write to `/usr`. When a new version is out, the update card gives the one `sudo dnf install <address>` command (`UpdateInstall`, kind `rpm`).
- It carries no GPG signature, so dnf cannot check who made it and says "skipped OpenPGP checks for 1 package"; it installs and updates all the same (Fedora 45). The signed `update.json` holds its SHA-256.
- To make one from a release that is out already: extract its `linux-x86_64.tar.gz` and run `tools/package/make_rpm.sh libresim <version> .` on a computer with `rpmbuild`.

**Options** work the same in every package: `./libresim.sh -- --airport=VABB --stand`. An airport whose scenery is not installed opens the menu instead. AppImage, Flatpak and the .rpm cannot save the renderer choice; start them with `--rendering-method forward_plus` instead.

### Scenery in a package

A packaged game comes without scenery and installs it by region. A source folder has every region, because it reads `data/processed`, and shows none of this.

| Region | Download | On disk |
|---|---|---|
| Maharashtra, always installed | 1.05 GB | 1.38 GB |
| Goa | 0.05 GB | 0.07 GB |
| Karnataka | 0.94 GB | 1.12 GB |
| Kerala and Lakshadweep, with Kanyakumari in Tamil Nadu | 0.97 GB | 1.17 GB |
| Gujarat with Daman and Diu, an add-on (not uploaded yet) | 0.96 GB | 1.13 GB |
| Ladakh, an add-on | 0.17 GB | 0.19 GB |

The regions a player downloads (`game/core/scenery/regions.json`) are not the regions the pipeline builds (`tools/regions/`): `kerala_south` (Thiruvananthapuram, Kanyakumari, Agatti) is built on its own and goes into the Kerala and Lakshadweep download, `karnataka_inland` (Bengaluru, Mysuru, Hubballi, Kalaburagi and the sights) joins the coast's tiles in the Karnataka download, and the coast from Vasai to Dahanu is built with `gujarat` and goes into Maharashtra.

**One state, one pack.** Every state or union territory is in exactly one download, its own or one with a neighbour, and the download's name or its line of places names it, so a player knows what they get and never needs two packs for one state. A new region follows this rule: join the pack its state already has, or give the state its own (`test_scenery.gd` `test_each_state_is_in_one_pack_that_names_it`). The ids (`mumbai_pune`, `konkan_goa`) are older than this and must stay, because installed games and their updater look for them.

**What the player sees:**

- **First start.** "Where do you want to fly?" lists the regions, before anything else. Add-ons are not listed: get Ladakh in Options → Scenery or by picking an airport there. Under the list, "Saves to" shows the whole path of the scenery folder (`SceneryStore.root()`), and **Change…** picks a folder for it (`SceneryFirstCard.use_folder`, which calls `SceneryStore.choose_root`). The game opens as soon as Maharashtra is in; the rest follows in the background.
- **An airport without its scenery** has a download symbol with the size at its right, in the list and in the field, and on the map. Fly becomes "Get Kerala and Lakshadweep". You cannot start there without the region, because the runway would sit in coarse land.
- **A route over a missing region** asks before takeoff: download, fly anyway or go back. That land is shown from the coarse tiles, without buildings.
- **Challenges, lessons and saved flights** ask for the region they start in.
- **Options → Scenery** downloads and removes regions. Nothing can be removed during a flight.

**How it works:**

- **Download.** Each region has its own GitHub release, `scenery-<region>-<id>`. A download waits during a flight and goes on after a pause, a lost connection or a restart. It never starts by itself, and with the internet switched off an unfinished one stays paused.
- **Progress.** The line under a region reads `214 of 682 MB · 12.4 MB/s · less than a minute left` and moves up to ten times a second. The speed is the average of the last 5 seconds. "Connecting…" means that nothing is coming in right now.
- **One connection.** A file comes over one connection that stays open (`core/update/download_stream.gd`, on its own thread) and is written as it arrives. A server address that does not answer is given up after 5 seconds and the next address of the server is tried (`core/update/host_connect.gd`; the project setting `network/limits/tcp/connect_timeout_seconds` is 5 too, Godot's own limit is 30). After 20 seconds without data the game connects again. Godot itself connects to the first address only, and the system lists them in a fixed order, so a retry does not get past a dead first address (seen with GitHub's file server from Mumbai, 2026-12-20): `HostConnect` goes through the whole list itself. An address that fails to connect, to take the request or to start its reply hands over to the next one, the address that worked is tried first the next time, and the TLS name and `Host` header stay the server's name (the certificate is checked as before). If the list gets nowhere, the engine's own connection by name is tried last.
- **Brought files.** "I have the file" takes the same files from another computer, several at once if you like.
- **Checks.** Every file must match its size and SHA-256. A region counts as installed only when its last file is in place. A move that was interrupted is finished at the next start.
- **Place.** `user://scenery/`: `data/` holds all regions together, `packs/<region>.json` lists the files of each. The player can choose another folder on the first start (Change… on "Where do you want to fly?") and while nothing is installed and the disk is full. The game makes `libresim-scenery` inside the folder picked and remembers it in `user://scenery.cfg`.
- **Splitting.** `core/scenery/regions.json` holds the borders (boxes and lines on 30,720 m tile borders, so a pack follows its state's border to about 15 km) and is read by the game and by `tools/package/scenery_pack.py`. Shared files, coarse tiles and everything in `terrain/meta.json` go to Maharashtra, so no file is in two regions. When a version moves a file to another pack, the pack that lost it leaves it where it is (`SceneryStore._others`).
- **Ids.** `<id>` is a hash of the content, so versions share the regions that did not change. `make_release.sh` writes what a version needs into `core/scenery/need.json`, which is not in git.
- **Not out yet.** A region in `regions.json` with no pack in the version's `need.json` (an add-on newer than the version's published scenery) is never queued: asking for it says it comes with a later version, and Options shows it without a size (`SceneryStore.out()`, test `test_scenery_later.gd`).

The code is in `core/scenery/` (`scenery_store.gd` files, `scenery_install.gd` the autoload `Scenery`, `scenery_regions.gd` places and routes) and `ui/menu/`: `scenery_first_card.gd`, `scenery_get_card.gd`, `scenery_gate.gd` (what is asked before a flight), `region_mark.gd` (the symbol), `scenery_tab.gd`. Tests: `test_scenery.gd`, `test_scenery_ui.gd`, `tools/package/test_scenery_pack.py`, `test_update_flow.py`. Screenshots: `tests/debug_scenery.tscn`.

### Updates

The game asks once whether it may use the internet. If you agree, it looks at GitHub at most every 20 hours. It sends nothing about you. Options → Internet changes the answer, and "Stay offline" also stops live weather.

- **Safety.** The list of files must carry a valid signature, and every file must match its size and SHA-256.
- **A failed check says why** in Options → Internet and in the game's log (`Update check: …`, from `UpdateFeed.check_failure`): the address was not found (DNS), GitHub did not answer, the secure connection failed (TLS, often a wrong clock), no answer within 15 seconds, too many redirects, or GitHub answered with an error number.
- **The check tries every address of GitHub's servers** (`core/update/feed_fetch.gd` on a thread of its own, through `HostConnect`). Versions up to 0.4.0 try only the first: where that one is dead (see "One connection" above), their players have to download a newer version by hand once. Tests: `tests/test_update_connect.gd` (a name with a dead first address, for a download and for the check).
- **Download.** It shows the speed and the time left, continues after a lost connection or a restart, and waits from the moment you press Fly until you are back in the menu. The loading screen says so (`SceneGate.flying`). It uses the same downloader as the scenery. Of the scenery it brings only installed regions that changed. They are unpacked beside the old ones and moved in when the new version starts.
- **Installing.** A script waits for the game to close, swaps the versions and starts the new one. Recordings and the renderer choice are kept. If the new version does not start, the old one comes back.
- **Files.** `user://updates/` holds the state and `swap.log`.

The code is in `core/update/`. Test it with `test_updates.gd`, `test_update_download.gd` (the downloader against a server on this computer, `tests/download_server.gd`), `python3 tools/package/test_update_swap.py` and `python3 tools/package/test_update_flow.py`. Not yet tried: updating an app that was downloaded with a browser and then allowed in System Settings.

## 9. Models and licences

| What | Source and licence |
|---|---|
| Cessna 172 model and cockpit | FlightGear c172p, GPL-2.0-or-later (`third_party/c172p/`) |
| A320 model and flight data | FlightGear A320-family, GPL-2.0-only (`third_party/a320-family/`) |
| Caravan | Original, GPL-2.0-or-later. In the packages from version 0.2.0 on |
| Satellite imagery | EOX Sentinel-2 cloudless, CC BY-NC-SA: **non-commercial use only** |
| Buildings, roads, airports | OpenStreetMap, OurAirports |

If you distribute a package, you must follow the GPL and include the source. The details are in [LICENSING.md](LICENSING.md), [PROVENANCE.md](PROVENANCE.md), [FLIGHTGEAR_NOTES.md](FLIGHTGEAR_NOTES.md) and [CREDITS.md](../CREDITS.md).

**Using your own model**

1. Model in Blender in metres with x aft, y right, z up, and export a `.glb`. `model.origin_m` in `aircraft.json` says where its origin is, and `model.pitch_deg` (optional, + = nose up) turns a model that was not drawn level: places in the glb's own frame (cockpit eye, spots, levers, exhausts) turn with it, structural ones (lights, hull, propeller hub) do not. See [Model, cockpit, lights and audio](#model-cockpit-lights-and-audio).
2. Name each moving part `pivot_<name>`, with its origin on the hinge line.
3. Save it as `models/exterior.glb` or `models/interior.glb` in the aircraft's folder.
4. Connect the pivots in `aircraft.json`.

## 10. Troubleshooting

| Problem | What to do |
|---|---|
| `godot: command not found` | Use `~/.local/bin/godot`, or add `~/.local/bin` to your PATH |
| `missing data file: .../terrain/meta.json` | Build the data: `./run.sh --setup-only` |
| The ground is a flat green-grey | Imagery is missing. Run `tools/01b_fetch_imagery.sh`, then step 03 |
| The imagery download stops with HTTP errors | Run it again. The server sometimes limits requests |
| No runway, or the aircraft starts in the wrong place | Run step 09 again |
| Many script errors after pulling changes | Import again: `~/.local/bin/godot --headless --audio-driver Dummy --import --path game` |
| A package: Fly says "Get Kerala and Lakshadweep" | That region's scenery is not installed. Press it, or choose an airport without a download symbol |
| A package: plain land without buildings | You are over a region that is not installed. Add it in Options → Scenery |
| A package: the scenery download stops | Press **Try again**: it goes on from where it stopped. Or bring the files from another computer ("I have the file") |
| A package: the disk is full | Remove a region in Options → Scenery. On the first start you can choose another folder |
| No joystick on macOS | See [Captain Pack](#thrustmaster-tca-captain-pack-x) |
| A lever does nothing | Move it once. macOS reports nothing until then |
| No sound | Check the system's output device, and Options → Sound |
| It runs slowly | Choose a lower preset, or a lower render resolution. F3 shows the frame times |
| The flight runs in slow motion | The frame rate is below 15 fps. Lower the preset |
| You want to report a bug | Send the newest `.summary.md` and `.log.gz` from the [flight log](#flight-log) folder |

### Flicker / scenery check

To find out what blinks from one frame to the next, save a burst of frames from a still camera and compare them:

```bash
~/.local/bin/godot --path game --resolution 800x450 --audio-driver Dummy res://tests/debug_flicker.tscn -- --out=<dir> --setup=<copy of last_flight.json> --cam=-30,-18,4:-13,-3,1 --sweep --wait=20 --burst=36
tools/.venv/bin/python tools/flicker_metric.py <dir>
```

- `--cam` is the eye and the aim point, in metres forward, right and up from the aircraft.
- `--sweep` waits a random moment between frames, so regular blinking is not missed.
- `--freeze` stops time. Anything that still changes is unstable.
- `--hide=NAME` removes one part of the scene at a time. `--tree` prints the names.

A still camera at a gate by day should change at most 0.4 % of the pixels. The history is in [FLICKER-PLAN.md](FLICKER-PLAN.md).
