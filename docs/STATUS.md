# libresim — project status

What is done and what is next. Moved out of CLAUDE.md on 2026-12-11 (CLAUDE.md is loaded in every session, so it keeps only
the rules and a one-line pointer here). Details of each item are in docs/USAGE.md; plans are in docs/. Keep this file current:
add a line when a milestone lands (docs/USAGE.md stays the place for how things work).

## Done
(The list below is the one CLAUDE.md carried; it was last written before the C208 work, so see "Added since" too.)

- Pipeline tools/0*.py (run order in docs/USAGE.md), region packs (tools/01d, regions.py, osm_regions.py, meta_*.json; Mumbai–Pune plus the konkan_kerala corridor), OSM roads/rivers (tools/20: 4 m SDF tiles; tools/21: shore foam, depth colour; 13 new airfields in the corridor), WorldCover land classes (tools/19, terrain/wc, per-class ground shader), 3D OSM buildings (tools/10), outer ring (tools/12), simulated ILS (tools/14_ils.py), terminals (tools/15-16, terminal_*.py, world/terminals.gd, docs/TERMINALS.md), terrain textures (tools/26-27), jetways (tools/airport/jetway_net.py), branding (tools/branding/make_logo.py), packaging (tools/package/make_release.sh, packaging/), e2e sweep (tools/e2e.sh), `./run.sh`.
- Sim: terrain viewer (game/world), FDM (game/fdm, tests/test_fdm_cards.gd), c172p model and cockpit (tools/blender), 8 cameras, credits/GPL screen, instruments, systems, failures (systems/failure_*.gd, F9), radios (game/avionics: VOR/ILS/DME/ADF, GPS, moving map), damage model, weather/night/moon, save/load (core/situation*.gd), replay (systems/replay*.gd), session recording (ui/session_recorder.gd, core/mkv_writer.gd, F8), joystick/gamepad and keyboard rebinding, audio/options, sound (every aircraft sound is data in aircraft.json audio.layers; distance/Doppler, PTU, APU, chimes, turbulence, thunder, airport vehicles and jetways; docs/AUDIO-PLAN.md, tools/38_generated_sounds.py).
- World: airport stands, taxi and follow-me, pushback, vehicles and ramp crew (world/ramp_*.gd), jetways (world/jetway_*.gd), apron floodlights (world/apron_*.gd), airport lighting, tyre contact (docs/TYRE-CONTACT-PLAN.md), aircraft lights (aircraft_lights.gd, light_parts.gd).
- Graphics G0–G6 (docs/GRAPHICS-PLAN.md): bench (tools/bench.sh), Max preset, Forward+ on High+, AgX, post effects (core/post_fx*.gd, world/postfx/), clouds, water, horizon curvature and haze LUT, volumetric fog (world/vfog_*.gd).
- UI: home (Free flight | Training), start flow with rail and footer chips, Fly anyway confirm (core/setup_checks.gd), airport search and map, wind dial, Options/Controls tabs, UI scale 100-200 % (tests/debug_ui_walk.tscn), in-flight notifications, optional callouts (K), touchdown smoke/marks, fly-by placement (ui/flyby_placement.gd). Route planner: optional Route step (ui/menu/route_*.gd; auto-route avionics/route_builder.gd; into the flight core/route_setup.gd, air start on a leg core/route_air_start.gd). Plan: docs/UI-IMPLEMENTATION-PLAN.md.
- Training mode (game/training: lessons.json, logic, markers, hud, session; ui/menu/training_page.gd). ATC A1 (game/atc: stateful controller, monitor, phraseology.json, panel; silent in lessons; docs/ATC.md). Stands, ATC text and checklists.
- A320: thrust at the fans, rudder x3 (docs/A320-STATUS.md).
- Game is named libresim; legacy user data is migrated (core/legacy_migrate.gd). Brand: runway "09/27" mark, Fira Sans wordmark (game/branding, one brand, no variants).
- Docs: FDM vs JSBSim in docs/FDM-VS-FLIGHTGEAR.md.

## Added since that list was written
(Only what was checked in the 2026-12 sessions; docs/USAGE.md and the plans below have the detail.)

- Cessna 208 Caravan: FDM data, G1000 and GFC 700 autopilot, failures, cockpit (docs/C208-PLAN.md, docs/C208-DATA.md, docs/C208-AUTOPILOT.md; tests/test_c208_*.gd).
- Clouds: cumulonimbus towers (docs/CLOUD-PLAN.md, world/cloud_tower.gd).
- Challenges, pilot profiles, logbook and leaderboard (game/training/challenges.json; tests/test_challenge_*.gd, test_logbook*.gd, test_leaderboard*.gd), and the per-flight log in user://flightlogs/ (tools/flightlog.py reads it).
- A320 overhead: pushbuttons move 2.3 mm, EXT PWR has working AVAIL and ON lights, ground power follows the ramp crew (`ground/gpu_connected`), the EWD N1 command ring (`engines/<n>/n1_cmd`); handbook sections "Electrical power" and "The engine and warning display".
- Strict `Props` mode (core/props.gd, tests/test_props_paths.gd: every literal `Props.get_*` path needs a writer; the `UNTRACED` list is the allowance).
- CI: .github/workflows/tests.yml (manual trigger; the Python tool tests and the whole Godot suite on Linux, with `TEST_SKIP_DATA=1` leaving out the tests that need data/, listed in game/tests/needs_data.gd; docs/USAGE.md "Automated tests"). Linux x86_64 only; Windows and macOS runners are not set up.
- Code structure (2026-12-11): replay, failure manager and nav radios are found by role (`core/services.gd`), not by scene path; tool script numbers are unique; the helper modules of the building, terminal and stand steps are packages (`tools/building/`, `terminal/`, `airport/`), and run.sh tracks each step's real imports (`tools/test_run_inputs.py`). The move rebuilt nothing (layout tag, docs/RUN-SH.md).
- Loader films (2026-12-11): the 720 loading-screen JPG frames (118 MB, half of the repo's packed size) left git; `./run.sh` downloads them from a GitHub release (`tools/loader_films.env`, `tools/pack_loader_films.py`, docs/USAGE.md "Loader films"). History still holds them until it is rewritten.
- Flight physics audit (2026-12-12; docs/FDM-VS-FLIGHTGEAR.md "Ground effect" and "windmilling propeller", docs/A320-STATUS.md): A320 main legs damp with c·v|v| (touchdown peak 1.56 g at 274 fpm, 2.63 g at 539 fpm); the C172 propeller windmills (`tools/prop_windmill.py`, `fdm/propeller.gd`: stops below about 70 KIAS, restarts at 80 to 90, overspeeds at idle in a dive); ground effect uses the wing's height (`FDM.h_ref`) and the C172 / C208 `kCLge` bump is gone; A320 wheel friction 0.8 / 0.5 (tests/test_fdm_a320_touchdown.gd, test_prop_windmill.gd, test_ground_effect.gd).

- Internet question and in-game updates (2026-12-15; docs/USAGE.md "Updates"): asked once, daily look at GitHub, signed release list, download in pieces, swap with roll back on macOS and Linux, Options > Internet; `make_release.sh` runs on a Mac, `publish_release.sh` drafts and publishes. Off until the release key exists (`make_update_key.sh`). Still to do: the first packaged release, its real sizes, and an update of a real package on a Linux PC and on a Mac that downloaded it.
## Next
ATC A2 (circuit traffic) and A3 (Piper voice, real radio sounds); finish the e2e re-run; radio UI = slim bar top-left + message card + short call list + History + radio assist option (docs/ATC.md "The radio on screen"); graphics G7–G10 (docs/GRAPHICS-PLAN.md); dawn mist and light shafts (G5 notes). A320 is paused (docs/A320-PLAN.md; overhead buttons with a system behind them are wired, the rest stay static; body and flight-deck finish in docs/A320-FINISH-PLAN.md).

## Standing requirements
PLAN.md §8b. Performance rules: docs/PERFORMANCE-RULES.md (short form in CLAUDE.md).
