# libresim — Claude guide
Local desktop flight sim in Godot 4 and GDScript (Mobile renderer; Forward+ on High and above). Three aircraft: Cessna 172S, Cessna 208B Grand Caravan EX, A320. Five scenery regions in India: Mumbai–Pune (every install has it), Konkan and Goa, Karnataka coast, Kerala, Ladakh. Full plan: PLAN.md.

## Conventions
- Files < 300 lines, one responsibility each. snake_case files/functions, PascalCase class_name.
- SI units internally (m, s, kg, rad, Pa). Convert only at instruments/UI (units.gd).
- World frame: local ENU metres, origin 18.75N 73.40E. Data projection = local TM centred there (tools/common.py WORLD_PROJ), so projected metres == ENU. Render = Vector3(e-ox, up, -(n-oy)) via FloatingOrigin autoload (shifts every 5 km).
- FDM at fixed 120 Hz in _physics_process; rendering interpolates. All sim state lives in the property tree (e.g. /fdm/ias_mps, /systems/electrical/bus_volts); modules talk only via properties.
- Aircraft behaviour is data (game/aircraft/<id>/*.json, read through AircraftDef), not code.
- Buildings near an airport look local. For every new airport or region, find out from photos and articles how the towns round it build (walls, roofs, colours, verandahs or upper rooms, heights) and check which look its tiles get (`tools/ref/building_styles.json`, first matching card). Keep an existing look only if it really fits; otherwise add a card, with its colours in `game/world/building_looks.json`: data, not code. Say what is an estimate, and take height limits only from a published source. Add the airport to `tools/test_building_styles.py`. How it works: docs/BUILDINGS-PLAN.md "Regional looks".
- Every airport follows the official rules. Whenever an airport, airstrip or helipad in India is added or changed, first read docs/knowledge/airports/india_all_aerodromes.md and run `tools/.venv/bin/python tools/airport_rules.py <ICAO>`: it gives the class, the official facts (AAI eAIP, DGCA, BCAS, the airport's own papers) and what is allowed or required (heights, objects, strip and RESA, wall or fence, equipment, lights, fire cover, surroundings). Follow them; where a published fact for that airport differs from the general rule, the published fact wins. Keep its sheet in `tools/ref/airport_sheets.json` complete and true (`built`, `partial`, `estimate`, `gap`, `not_found`), with sources, and never fill a missing figure from memory. Before finishing, `tools/airport_rules.py --audit` and `tools/test_airport_rules.py` must pass.
- Adding a state, union territory or scenery region: follow docs/ADDING-A-STATE.md step by step, and write what you learn back into it.
- Heavy data work = Python in tools/, run locally. Never read files in data/ into context.

## Layout
tools/ offline pipeline · data/raw, data/processed (gitignored) · game/{core,fdm,systems,avionics,instruments,world,aircraft,input,ui,atc,training,tests}
Aircraft are folders under game/aircraft/<id>/ (c172, c208, a320: aircraft.json, config.json, aero.json, ...) read through AircraftDef; generic aircraft code is in game/aircraft/common/ (docs/USAGE.md, "Adding an aircraft").

## Status
What is done and what is next: docs/STATUS.md (read it before choosing what to work on; add a line there when a milestone lands). How things work: docs/USAGE.md; plans: docs/.
Next in short: release 0.5.0, ATC A3 (recorded voices), the beginner plan (docs/BEGINNER-PLAN.md), dawn mist. Set aside: the rest of graphics G7–G10 and the A320 (docs/A320-FINISH-PLAN.md).

Standing reqs: PLAN.md §8b.

Tests: when a change affects behaviour, add or update a test that fails on the old behaviour and passes on the new one. Before every commit, run `tools/test_all.sh --changed`: every quick suite, and the slow ones that the changed files can affect. Before every merge or push to main, run the full suite once, `tools/test_all.sh`, on the code as it will be on main (the branch with the current main merged in), and also after a rebuild of `data/`, which `--changed` cannot see. Runs from all checkouts on this computer wait for each other, and a full run is skipped when the same code and data already passed (details in docs/USAGE.md "Automated tests"). The single process `~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/run_tests.tscn` is the reference run and also works. If the changes are just text files (documents such as `.md`, not code, scripts, shaders, scenes or data like `.json`), don't run the full suite. A new failure blocks the commit and the merge. A known unrelated failure may remain only when it is already recorded.
CI: `.github/workflows/tests.yml` (manual trigger) runs the Python tool tests and the suite on Linux with `TEST_SKIP_DATA=1`, which leaves out the tests that need `data/` (it is gitignored); they are listed in `game/tests/needs_data.gd`, and a new test that needs data must be added there or CI fails. A local full `tools/test_all.sh` stays the gate before a merge (docs/USAGE.md "Automated tests").
Godot 4.7.2 at ~/.local/bin/godot (not on PATH). After pulling commits that add `class_name` scripts, re-run `~/.local/bin/godot --headless --audio-driver Dummy --import --path game` or the suite floods with parse errors (stale `game/.godot` class cache). Python: tools/.venv. Keep docs/USAGE.md updated each milestone.

Releases: a push alone does not reach players. After every push to main, run `gh release list` and end the report with a reminder:
- A `v*` draft, or a latest release without `update.json`: the user has to open `tools/package/Publish release.command` (step 4 of docs/USAGE.md "Making a release"), which signs it and makes it public. Say what to try in the draft first.
- No draft: one line that players get the change only with the next release (the Release button, then step 4).
- Only the user signs. Never ask for, read or type the passphrase or the private key, and never put a secret on GitHub.

Shell commands (agents and main session): every unanalysable command makes Claude Code ask the user, so keep them plain.
- Prefer Edit / Write / Read / Grep / Glob over shell. Never edit files with `python3 - <<EOF`, sed or awk.
- One simple command per call. Absolute paths or `$HOME`, never `~` in an assignment; no globs in paths (`*.gd`); no loops, `$()` or long `;` / `&&` chains. Multi-step logic goes in a script file.
- Every Godot launch, windowed or headless, passes `--audio-driver Dummy`.
- Run tests from the project root with `tools/test_all.sh` (runs queue by themselves while other agents share the machine; do not stop a waiting one). The exact allowed forms are in the local `.claude/settings.json`; agents must not edit `.claude/`, `tools/*.sh`, `run.sh` or this file without the user's approval.
- Before every commit, `git diff` the scripts the allow list trusts (`tools/test_all.sh`, `tools/bench.sh`, `game/tests/parallel/`) against HEAD and show the user.

## Performance and efficiency rules (every change obeys these; evidence, numbers and checks: docs/PERFORMANCE-RULES.md, same numbering)
Goal: fast loading and good frame rate on low-end and mid-range machines of every make, not only the Apple M4 this is developed on. Say "measured on Apple M4 only" for any number; reason about other hardware; never tune to this machine.

Loading and startup
1. Work only for what is near the aircraft. Never plan, build or register the whole region at flight start (pushback for 44 airports cost 2.9 s; 1,070 runway nodes were built). The start airport (and anything within about 2 km) is built before the first frame, airports within about 15 km are prepared on a worker thread nearest first, far ones are freed with hysteresis (about 1.3 times the build range).
2. Ranges come from visibility, not timings: the pixel rule (about 3 px at 1080p; `world/vis_ranges.gd`), scaled by preset (0.75 to 1.5) and zoom.
3. Stream under per-frame time and byte budgets, nearest first, with a cap on work in flight; `WorkerThreadPool` for CPU generation; the main thread only for scene-tree changes and GPU uploads; never read a file synchronously on a cache miss in the frame loop.
4. Load in the background as soon as the intent is known (`ResourceLoader.load_threaded_request` for the flight scene and aircraft; `ui/scene_preload.gd`); keep the loading film playing; decode its frames off the main thread.
5. Bake lazily near the camera and free far bakes; persist slow, deterministic bakes to `user://` keyed by version and preset (the tree atlas is planned).
6. Merge and share: one mesh per airport for all its taxiways with a shared material, not one MeshInstance3D and one ShaderMaterial per item (draw calls limit Mobile and integrated GPUs).
7. Parse each data file once and share the result.
8. Do not ship unused assets (480 of 720 loader frames were used) or store assets lossless that never need it.
9. Heavy data work is offline Python in `tools/`, cached by input hash in `run.sh` (register inputs and dependencies for a new step); download external data at build time into `data/raw`, do not commit copies.

Frame time
10. Write a shader uniform or sky value only when it changed (about half a colour level): Godot rebuilds the sky after any write (15 writes a frame cost 7 to 12.7 ms; write-on-change and INCREMENTAL cost 0.1 ms). `world/sky_params.gd`.
11. Tick rates: only the flight model and anything feeding forces or surfaces back into it runs at 120 Hz; systems 60 Hz; instruments, radios, GPS, annunciators 30 Hz, through `core/tick_rate.gd` (true elapsed time). Every `_physics_process` script must declare its rate (a test fails otherwise).
12. One edge filter, not two: SMAA on Low and Medium, MSAA from High, TAA or FSR replace SMAA where active.
13. Shadows: Medium has one cascade and a 2048 map; terrain does not cast below High.
14. Clouds are half-resolution on lower presets, with cloud alpha capped by the pixel's own depth and cleared within 6 m of the camera (otherwise cloud draws over the cockpit).
15. Visibility ranges and stand-ins for small or detailed objects; occlusion culling only where it pays (near terminals, below about 150 m AGL).
16. Particles: no GPU collision; counts per preset, none on Low, soft sprites, nothing near the camera.
17. Fake lights and transparent surfaces need an explicit draw order (`render_priority`); cockpit and other opaque materials must write depth.
18. Floating origin: positions in world coordinates, no per-node loops on a shift, per-instance phases from a seed, never from a render position.
19. Measure before optimising (`tests/debug_perf.tscn`, `tests/debug_tick_cost.gd`, `tools/bench.sh`): script CPU was about 2 ms; the cost was GPU passes, memory and one-off startup work.

Memory
20. Budget per preset: 2 GB video cards and 8 GB laptops must fit; per-preset caches (ground tiles 120 Low, 150 Medium, 400 High and up).
21. Compress: VRAM-compressed textures with mipmaps for 3D models (except textures repainted at run time), share duplicates between exterior and cockpit, block-compress baked atlases.
22. Right-size helper data: categorical maps shrink by nearest texel (never blended), smooth maps bilinear, half size for coarse tiles, CPU copies only where code reads them.
23. Free what you build, including RIDs from `RenderingServer.*_create` (the test run fails on leaked nodes).

Every graphics form, every chip, every renderer
24. Every change, not only graphics changes, must work well in every graphics form and on every chip. Forms: all presets (Low to Max), Mobile, Forward+ and the Compatibility fallback, every render scale and Auto resolution, every UI scale, cockpit and outside cameras, day and night. Chips: integrated and discrete; Apple, NVIDIA, AMD, Intel; Metal, Vulkan, Direct3D 12; macOS, Windows, Linux; 2 GB cards to high-end. Check at least Low (Mobile), High (Forward+) and the fallback, look at the result (muted screenshots), compare cost per preset, and say which combinations you could not run and why the result should hold. What cannot work on the lowest form must degrade gracefully (fewer, simpler, or off), never break.
25. One rule for all machines: no brand, vendor, OS or processor checks in graphics code (a test fails if it names one); defaults from the preset and the feature's cost; platform-only features (MetalFX) only as optional extras beside an equivalent path.
26. Guard shader code per renderer with `#if CURRENT_RENDERER == RENDERER_COMPATIBILITY` (no `dFdxFine`, no per-instance uniforms past the 4,096 limit, no fog shaders there).
27. Do not depend on GPU timestamps (Metal reports none): auto resolution falls back to frame time; benchmark through Vulkan (`DRIVER=vulkan`) for GPU passes.
28. Below about 15 fps the 120 Hz sim runs in slow motion (Godot catches up at most 8 steps a frame); keep per-frame cost low, do not raise the cap blindly.
29. State what could not be tested (an M5, Windows, an integrated GPU) and why the result should hold.

Tests
30. Run the suite with `tools/test_all.sh` (parallel; cores minus one, capped by free memory, longest first; the single process, 14.5 min, is the reference only): with `--changed` before a commit, in full once before a merge. A suite that grows past about 15 s gets a line in `game/tests/parallel/slow_suites.gd`. Split any test over about a minute into independent parts (the every-stand pushback test is 13 parts covering the same 1,922 pairs).
31. Tests are independent and clean: no order dependence (restore props you set, even to unset), no shared `user://` files between concurrent runs, free every node, declare a tick rate for each new `_physics_process` script.
32. Fail on the old behaviour: rendering cannot be tested on the dummy renderer, so test the structure (materials write depth, ranges, counts, shader constants twin the script) and keep a muted frame-capture check for visual regressions (`tools/check_cockpit_clouds.py`).
33. Measure properly: interleave old and new builds on a quiet machine, several runs, report the noise, label "measured on Apple M4 only"; whole-frame times drift up to 25 % on a fanless laptop, so prefer GPU pass timestamps (Vulkan) and counts (objects, draw calls, triangles, memory).
34. Headless runs are muted too: every Godot launch passes `--audio-driver Dummy`.

Code and repository
35. Files under 300 lines, one job each; split helpers early.
36. Find code with `grep -i "<word>" .cache/code_map.md` (refreshed by the git hooks) before exploring; `graphify query` for tools and docs; never read `data/` into context.
37. Plain shell commands (see above).
38. Commit hygiene: fetch before pushing (others push to main); run `tools/test_all.sh --changed` before a commit and the full suite once before a merge (neither when the changes are just text files); never commit screenshots, caches or generated data; revert unrelated edits that tool installers make to tracked files (graphify touched `.gitattributes`).
39. Update `docs/USAGE.md` and the player handbook `docs/site/index.html` with every change.

Working with agents
40. Short briefs that point here for the standing rules; two or three agents at a time; resume a stopped agent instead of starting a new one.
41. Screenshots are temporary: tidy, only key before and after pairs in `review_screenshots/<task>/`, deleted after checking unless the user asks to keep them; delete large scratch copies when done.
42. Stay off files another running agent owns, and re-read shared files (`tests/run_tests.gd`, docs, the handbook) right before editing them.

Before you commit: did this add whole-region startup work, a per-frame write, a per-frame allocation, a new 120 Hz script or an uncompressed texture? Does it work in every graphics form and on every chip (rule 24), and which combinations did you run? Is there a test that fails on the old behaviour, did `tools/test_all.sh --changed` pass on this tree (before a merge: the full `tools/test_all.sh`), are the docs and handbook updated, and are the screenshots deleted?
