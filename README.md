<p align="center"><picture>
  <source media="(prefers-color-scheme: dark)" srcset="game/branding/logo_wide_dark.png">
  <img src="game/branding/logo_wide.png" alt="libresim" width="560">
</picture></p>

# libresim

A free, offline flight simulator of the Mumbai–Pune region and the Konkan coast down to Kochi, built with Godot 4.

- **Two aircraft:** a Cessna 172 with a JSBSim-derived flight model checked against the POH, and a simpler A320-family jet with fly-by-wire and glass cockpit ([status](docs/A320-STATUS.md)).
- **Real world data:** 30 m elevation, Sentinel-2 imagery, land cover, and OpenStreetMap runways, roads, rivers and 3D buildings with roof forms, podiums and rooftop clutter.
- **Sky and weather:** volumetric clouds, fog and haze, rain, ridge lift off the Western Ghats, time of day and night lighting.
- **Airports:** terminals, jetways, stands, pushback, ramp traffic, follow-me and airport lighting.
- **Flying:** free flight, guided training lessons, scored challenges, ATC, radios (VOR, ILS, DME, ADF, GPS), failures, replays and save/load.

## Screenshots

In-game captures at 1600x900, Max preset, not edited.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/cockpit-golden-hour.jpg" alt="Cessna 172 cockpit on final for Mumbai (VABB) runway 27 at sunset, approach lights ahead." width="100%"><br><sub>C172 on final for Mumbai runway 27 at sunset.</sub></td>
    <td width="50%"><img src="docs/screenshots/coast-juhu.jpg" alt="Cessna 172 over the sea off Juhu, Mumbai: waves, shore foam, beach and the city behind." width="100%"><br><sub>Off Juhu: waves, shore foam and the city.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/buildings-mumbai.jpg" alt="Dense Mumbai neighbourhood of 3D OSM buildings with rooftop clutter among trees." width="100%"><br><sub>Mumbai's 3D buildings from OpenStreetMap.</sub></td>
    <td width="50%"><img src="docs/screenshots/a320-night-final.jpg" alt="A320-family jet on final at dusk over lit Mumbai suburbs, gear down." width="100%"><br><sub>A320 on final at dusk over lit suburbs.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/a320-gate.jpg" alt="A320-family jet at a gate with the jetway docked, stairs, tug and ramp vehicles." width="100%"><br><sub>A320 at the gate, jetway docked.</sub></td>
    <td width="50%"><img src="docs/screenshots/apron-vabb.jpg" alt="Cessna 172 on stand V15 at Mumbai (VABB) with a fuel truck, jetways and the terminal." width="100%"><br><sub>Stand V15 at Mumbai: fuel truck, jetways, terminal.</sub></td>
  </tr>
</table>

The start screen, at 1920x1080 with the Forward+ renderer:

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/menu-home.jpg" alt="Home screen: Free flight, Training and Challenges over a live view of a Cessna 172 above a river and forest." width="100%"><br><sub>Home: Free flight, Training, Challenges.</sub></td>
    <td width="50%"><img src="docs/screenshots/menu-free-flight.jpg" alt="Free flight setup: a satellite map of the coast at Mangaluru with a planned route, and a panel with Where, Aircraft, Conditions and Extras tabs set for an air start." width="100%"><br><sub>Free flight: pick on the map, set up in four tabs.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/menu-training.jpg" alt="Training: the lesson list beside a satellite map of an airfield with the takeoff runway marked." width="100%"><br><sub>Training: ten lessons, each shown on the map.</sub></td>
    <td width="50%"><img src="docs/screenshots/menu-challenges.jpg" alt="Challenges: the challenge list with a crosswind landing at Pune selected, its approach path drawn on the map." width="100%"><br><sub>Challenges: scored landings with a leaderboard.</sub></td>
  </tr>
</table>

## Install a package

From version 0.1.0 on, ready-made packages for macOS and Linux are on the [releases page](https://github.com/siddharth2798/libresim/releases), about 200 MB each:

- **macOS 14 or later:** unzip `libresim-<version>-macos-universal.zip`, move libresim to Applications and open it. macOS blocks it the first time; allow it in System Settings → Privacy & Security → **Open Anyway**.
- **Linux, one file:** `chmod +x libresim-<version>-x86_64.AppImage`, then open it.
- **Linux, a folder:** extract `libresim-<version>-linux-x86_64.tar.gz` and run `libresim/libresim.sh`.

The scenery comes separately, so you only download the part of the coast you want to fly:

| Region | Download | On disk |
|---|---|---|
| Mumbai–Pune, always included | 0.7 GB | 0.9 GB |
| Konkan and Goa | 0.4 GB | 0.5 GB |
| Karnataka coast | 0.3 GB | 0.3 GB |
| Kerala | 0.8 GB | 0.9 GB |

The first start asks which regions you want. You can add one later at an airport that shows a download symbol, or in Options → Scenery, where you can also remove it. A computer without internet can use files brought from another one.

After that the game works offline. It looks for new versions only if you allow it, and can then update itself. An update downloads only the regions you have that changed.

## Build it yourself

```bash
./run.sh
```

This builds the whole coast, so there are no regions to download. The first run checks and installs what is missing (asking before any `sudo`), downloads about 2.5 GB of raw data, builds the game data (a few hours) and opens the game; later runs start in seconds. Without a terminal, double-click **Start libresim** (`.command` on macOS, `.desktop` on Linux). `./run.sh --help` lists the options.

**Requirements:** Linux (Ubuntu 24.04 / Pop!_OS tested) or macOS, Godot 4.7.2 (`run.sh` offers to download it), GDAL and Python 3 (on macOS `brew install bash gdal python`), about 3 GB of disk.

## Docs

- [docs/USAGE.md](docs/USAGE.md): install, data pipeline, keys, options, tests and developer reference
- [Player handbook](docs/site/index.html): how to fly, screens and procedures
- [PLAN.md](PLAN.md): roadmap
- [docs/LIBRESIM-VS-FLIGHTGEAR.md](docs/LIBRESIM-VS-FLIGHTGEAR.md) and [docs/PROVENANCE.md](docs/PROVENANCE.md): how libresim relates to FlightGear and JSBSim (a separate GDScript simulator that reuses their aircraft models and data, not a fork)
- [CREDITS.md](CREDITS.md) and [docs/LICENSING.md](docs/LICENSING.md)

## Licence

libresim's own code is GPL-2.0-or-later ([LICENSE](LICENSE)). The bundled FlightGear c172p and airport data are GPL-2.0 (some "or later") and the A320-family data is GPL-2.0-only, so a full distribution is GPL-2.0 as a whole. Other assets keep their own licences ([CREDITS.md](CREDITS.md)).

The A320 is the FlightGear A320-family model (GPL-2.0-only) with a generic livery; it is not affiliated with or endorsed by Airbus or any airline ("Airbus" and "A320" are Airbus trademarks, used factually).

Screenshots show Sentinel-2 cloudless imagery by EOX IT Services GmbH (contains modified Copernicus Sentinel data 2024), Copernicus GLO-30 DEM © DLR e.V. and Airbus Defence and Space GmbH, ESA WorldCover 2021 v200 (CC BY 4.0) and map data © OpenStreetMap contributors (ODbL). The imagery is CC BY-NC-SA 4.0 (non-commercial), so the screenshots are too; do not sell or ship the game with it in paid or ad-supported stores ([docs/LICENSING.md](docs/LICENSING.md)).
