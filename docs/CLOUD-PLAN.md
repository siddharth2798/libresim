# Cloud plan: real cumulus and cumulonimbus

Status: C0 and C1 done (2026-12-04; what was built, the numbers and the C0 answers: docs/USAGE.md "Cloud shape"). C2 in progress: adaptive stepping is built, checked in pictures and off on every preset (it costs more march time, not less; USAGE "Adaptive cloud stepping"); taller cumulus (2.5 km slab, per-cell tops in metres, the physics on the same cells) is built, tested and checked in pictures and GPU parity (USAGE "Taller cumulus"); height-aware ground shadows (a second shadow plane for the tall cores) and height shading (by the cell's own height) are built, tested and checked in pictures. C2 is done. Adaptive stepping stays off on every preset by the owner's decision (2026-12-05): it sharpens near cloud but costs march time on every preset and saves none; the code and the A/B tool stay for a later re-check. C3 done headless (2026-12-09): cumulonimbus towers and anvils over the storm cells on High and up, the physics flying through the same towers (USAGE "Cumulonimbus towers"); far towers are marched to 60 km instead of a billboard (option chosen without numbers; to revisit if the pictures or cost say so); pictures pending. C4 done headless (2026-12-09): the daily cycle of cover and base and the cells' life (USAGE "Clouds through the day"); the dew-point setting for the normal presets was left out (no new input, base setting kept). C5 done headless (2026-12-09): the far field replaces the mean-density veil (the march fades into the same coverage pattern) and a mid-level altocumulus layer is drawn in the sky (USAGE "Far field and the mid layer"); the general layer list and a second raymarched slab were left out. C6 done in part (2026-12-09): lightning has a place in its storm cell, lights its cloud from inside, dims with distance and times its thunder (USAGE "Lightning inside its cloud"); sound cues per cloud kind, sun shafts and a tall-cloud in-cloud look are left. Pictures of C3-C5 checked on High (2026-12-10, scenes `cshape_towers*`, `cshape_cycle_am/pm`, `cshape_alto`, `cshape_fl100/fl350`): FL100 shows distinct tops and a patterned horizon (the C2 haze is gone); morning and afternoon skies differ as the cycle says; altocumulus puffs show between the low cells; the towers were reworked from a smooth pipe to a lumpy, swelling column but still read as a pillar; then (2026-12-10) made broader (core 1.1, anvil 3.2 x the cell radius) with 2 km turrets, the clouds' haze thinning with height (2.5 km scale height) and an up-aimed scene `cshape_towers_up` for the anvils; FL350's horizon is only faintly patterned. Lightning (C6) is random in time and was not caught in a picture. Written 2026-12-04 from reading the code; where a statement is unchecked it says "check in C0".

C0 / C1 findings that change later steps: the shader's density() is now one include (`world/cloud_density.gdshaderinc`) shared with the parity probe, so C2+ shape changes are made there and in `CloudField.density` / `CloudShape`. The physics uses the detailed shape on every preset (flying does not depend on graphics); only the picture differs on Low / Medium. Long march steps (hundreds of metres on far rays) average detail away: C2's adaptive stepping is what makes the C1 billows visible at a distance. Whole-frame bench rows were too noisy on a shared machine; the interleaved cost probe (`tests/debug_cloud_cost.tscn`) is the better tool for shader cost.

Goal: clouds that look like volumes from every side (below, beside, above, inside) and behave like weather: cumulus that grow through the day with their own tops, cumulonimbus with a tower and an anvil that match the storm cells the physics already has, and a horizon that does not go flat. Procedural only: no art team, no new textures from artists. Every step obeys the standing rules (CLAUDE.md, docs/PERFORMANCE-RULES.md) and ships on its own.

Related: docs/GRAPHICS-PLAN.md G7 (clouds at full quality, done: half / quarter resolution, reprojection), "Not modelled" in docs/USAGE.md ("drawn towers and wave clouds (towers are physics only)", "clouds only drift"), the deferred item "drawing tall CB towers on High+".

## 1. What exists now (verified in code)

- **Visual pass:** `world/volumetric_clouds.gdshader`, a full-screen raymarch, depth-aware (in front of or behind terrain and the aircraft, from below, inside and above the layer). Driven by `world/cloud_layer.gd` (child of the camera). Half resolution up to Ultra, quarter on Max (`cloud_upscale.gd`, `cloud_temporal.gd`, depth copy `cloud_depth_copy.gd`); Compatibility stays full resolution (no CompositorEffect).
- **Shape (the root of the "2D" look):** `density(p)` samples ONE 2D coverage noise (`noise_lo`, 256 px tiling over 9,000 m) at (east, north), turns it into a dome with a height profile (`dome = cov*2.6 - h*h*1.1 - base ramp`), and erodes it with a 2D detail noise (`noise_hi`, sampled at `q*6` with a small height offset). So every cloud is the same map extruded up. Flat base at one altitude.
- **One slab:** `cloud_thick = 900 m` (`WeatherFx.CLOUD_THICK`), one `cloud_base`, one `coverage`. The march only covers that slab.
- **Far field:** the march ends at `max_dist` (25 km; Max 60 km); beyond it the layer continues as a uniform veil from `mean_density` (20 / 50 / 80 % of the layer).
- **Lighting:** two-lobe Henyey-Greenstein phase, multiple-scattering octaves, powder term, 1..4 light samples per step by preset (`cloud_light`); steps per preset: Low 10, Medium 16, High 24, Ultra 40, Max 64 (`core/graphics_settings.gd`).
- **Physics twin:** `world/cloud_field.gd` is a CPU copy of `density()` ("the cloud the aircraft meets is the cloud on screen"). Cumulus physics depth is 2,500 m and cumulonimbus top 11,000 m, but ABOVE the drawn 900 m only `density_deep()` exists: a CPU-only estimate, never drawn.
- **Storm cells:** `world/cloud_storm.gd`: 10 km hash grid, a cell holds a storm with probability about 1.3 x `storms`, radius 1 to 3 km, strength, drifts at 0.6 x the wind aloft, updraft core, downdraft, outflow. Pure functions of place and time. A rain curtain under a cell is already drawn (`vfog_rain.gdshader`, `volumetric_fog.gd`).
- **Other:** cirrus in `sky_clouds.gdshader` (`weather/cirrus`), in-cloud look (`cloud_inside.gd`, `cloud_look.gd`), wisps (`cloud_wisps.*`), cloud shadows on ground and water (`cloud_layer._publish_shadow`, `terrain.gdshader`, `terrain_water.gdshaderinc`; the shadow plane is `cloud_base + 360 m`), convection (`cloud_convection.gd`, `heating(sun_elev)`), kind selection `CloudField.kind(cover, precip, convection, storms, sun_elev, turbulence)`.
- **Dew point:** exists only for live weather (`weather/dewpoint_c`, `use_humidity` in `world/live/live_apply.gd`). No dew point for the normal presets.

## 2. Why it reads flat

1. One 2D map drives every height, so no overhangs, no separate towers, no different top per cloud.
2. One thin slab (900 m): a cumulus cannot be taller than a stratus deck.
3. Detail noise is 2D: erosion looks the same at every height, no billowy cauliflower.
4. No wind shear (a cloud stays vertical).
5. Cumulonimbus and tall cumulus exist for the physics but are not drawn.
6. Beyond `max_dist` everything becomes a uniform veil, so from altitude the horizon is a flat sheet.
7. Nothing changes over the day (no growth, decay or base height change).

## 3. Rules every step obeys

- Rule 24/25/29: all graphics forms and chips; Low (Mobile), High (Forward+) and the Compatibility fallback are all checked; no vendor, OS or processor checks; say what could not run.
- Rule 14: half-resolution march, cloud alpha capped by the pixel's own depth, cleared within 6 m of the camera (`near_m`), outside-view pocket (`clear_r`).
- Rule 10: write a shader uniform only when it changed (`SkyParams`, `CloudLayer._GLOBAL_STEP`).
- Rule 2/16-style budgets: new quality comes in new preset keys, the lowest preset keeps today's look and cost; cost is judged per preset, never tuned to this Mac.
- Rule 5/20-22: any generated texture is small, built off the main thread, cached to `user://` keyed by version if it costs more than about 50 ms.
- Rule 26: renderer guards `#if CURRENT_RENDERER == RENDERER_COMPATIBILITY`; the fallback gets the cheap path, never a broken one.
- Rule 27/33: benchmark through Vulkan (`DRIVER=vulkan GPU_PROFILE=1 tools/bench.sh`), interleaved old/new, several runs, label "measured on Apple M4 only".
- Rule 32: rendering cannot be tested on the dummy renderer, so tests check structure (shader constants twin the script, preset keys, write counts, the CPU twin's formula) plus a muted frame-capture check.
- Rule 35/39/42: files under 300 lines (new `.gdshaderinc` includes, `cloud_*` helpers), docs and handbook updated, re-read shared files before editing.
- The CPU twin: any change to the shape in the shader MUST be mirrored in `CloudField` in the same step, with a test. This is the main cost of the whole plan.

## 4. Steps (each ships alone, in this order)

### C0. Baseline and tools (about 2 days, no risk)
- Showcase scenes for clouds (`tests/showcase_*`, `--bench=<s>`): cumulus field from the side, from below at the base, from above at FL100 and FL350, a layer at dusk, an overcast deck, a storm cell at 20 km. Same camera and time every run.
- Bench rows per preset and renderer (Mobile, Forward+, Compatibility if it runs): frame ms, GPU ms (Vulkan), CPU ms, steps, draw calls.
- A parity probe: a muted, non-headless debug scene that reads back density at fixed points and compares with `CloudField.density` (catches shader/CPU drift; not part of `test_all.sh`, it needs a GPU).
- Check: how the temporal history copes with moving clouds (does `wind_offset` already compensate), what the Compatibility path draws, the current cost of `density()` per step (GPU timestamps).
- Done when: before images and numbers are stored (in the bench output, not the repo) and the parity probe runs.

### C1. 3D detail, shear and per-cell tops (about 1 week, low-medium risk, shader plus CPU twin)
- **3D erosion noise:** a small `NoiseTexture3D` (for example 64 x 64 x 64, R8, seamless, cellular / worley-billow plus fbm), about 260 KB. Replaces the 2D `noise_hi` lookup on presets that can afford it (new preset key `cloud_detail_3d`; Low keeps the 2D path). Generated off the main thread; cached if slow.
- **Wind shear:** offset the lookup `q` by `h * shear`, where shear comes from the surface wind versus the wind aloft (both already properties), so cumulus lean downwind with height. Small, capped.
- **Curl warp:** warp `q` by the gradient of the coverage noise (already sampled), so edges swirl instead of repeating.
- **Per-cell tops:** sample the coverage noise a second time at a different scale and offset (no new texture) to give each cell its own top height: `h` is normalised by that cell's top, so some domes are low and some tall inside the same slab. The layer thickness stays 900 m in C1.
- **Twin:** `CloudField.density()` gets the same three changes (CPU side uses `NoiseTexture3D.get_data()` as 3D images, trilinear). Constants shared in one place (`cloud_look.gd` or a new `cloud_shape.gd`).
- **Cost:** replaces one 2D sample with one 3D sample per density call (density is called per march step and per light sample, so up to 5 calls per step on Max). Measure per preset; if Medium regresses, Medium keeps the 2D path.
- **Tests:** shader constants equal script constants; shear is zero when the winds match; per-cell top bounded; CPU density equals the reference formula on fixed points; preset key present on every preset; Low does not use the 3D path.
- **Done when:** side and below views show billowy tops and non-identical cells on High and up, Low and Medium cost not above baseline.

### C2. Tall cumulus drawn, with real height (about 1.5 weeks, medium risk)
- Raise the drawn slab for the `cumulus` kind from 900 m to a per-cell height up to about 2,500 m (`CloudField.CU_DEPTH`, already the physics depth). `density_deep()` is retired: the physics and the picture use the same function up to the top.
- **Cost control is the work here:** a thicker slab means longer rays inside it. Use density-adaptive stepping (big steps through empty air, small inside cloud), skip columns where the coverage noise is below the threshold before any 3D sample (the early `dome < -0.3` exit already does part of this), and keep `steps` per preset as the hard cap. Per-preset thickness cap (Low and Medium may keep the 900 m slab and show lower cumulus).
- Shadows: the ground shadow plane (`cloud_base + 360 m`) moves to a height-aware version so tall cells throw offset shadows.
- Cloud look: height-dependent shading (bright tops, dark flat bases) tuned in `cloud_look.gd`.
- **Tests:** twin test for the thicker profile; thickness per preset; the steps cap; no cloud within `near_m` of the camera; cockpit view at the layer top still clear.
- **Done when:** a cumulus day shows separate, differently tall clouds with flat bases from the side and from below, and the aircraft meets the same cloud it sees (parity probe).

### C3. Cumulonimbus tower and anvil on High and up (about 2 weeks, medium-high risk)
- Draw each storm cell from `CloudStorm` (position, radius 1 to 3 km, strength, drift) as an analytic density added inside the same march: a core column with a cauliflower tower to the 11 km top, an anvil spreading at the top and sheared downwind (aloft wind), eroded with the C1 3D noise. Bounded by a ray / cylinder test, so empty sky costs nothing.
- A fixed small number of cells in the uniform array (for example the 4 nearest in view), written only when a cell's position moved a few hundred metres or the set changed (rule 10). Cells already move slowly and deterministically.
- The rain curtain (`vfog_rain`) already follows the same cells, so tower, rain and the physics updraft line up.
- Presets: High and up draw towers; Low and Medium keep today's physics-only towers plus the darkened deck and rain curtain (graceful degrade, no break). Compatibility: no towers.
- Far towers: beyond `max_dist` a tower is the only cloud worth keeping at 40 to 60 km. Options to decide in C0: a longer march only for cell bounds, or a cheap procedural billboard lit by the same function. Decide with numbers.
- Flight levels: cruise (FL350, about 10.7 km) is near the anvil top. Check the in-cloud look, the exposure cap (`CloudLook.exposure_cap`) and the A320 cockpit at those heights (the cockpit precision note in USAGE: render y = altitude).
- **Tests:** cell list from the same hash as the physics; the same cell is drawn and sampled by `CloudStorm.sample`; write-on-change count; none on Low/Medium/Compatibility; tower top equals `CB_TOP_M`.
- **Done when:** a monsoon storm day shows towers and anvils with the physics core inside them, on High and above, with the cost per preset recorded.

### C4. Behaviour: base from humidity, daily growth and decay (about 1 week, low-medium risk, data and physics)
- **Cloud base from the dew point:** lifting condensation level about 125 m per degree of temperature minus dew point (AGL). Add a dew point setting for the normal presets (default derived from the preset, for example a larger spread on "Fair" than on a monsoon day), keep the live-weather dew point as it is, keep old saves loading (missing key = derived). The `cloud_base_ft` setting stays as an explicit override.
- **Daily cycle:** cumulus cover grows with the heating history (`CloudConvection.heating(sun_elev)`, with a lag of 1 to 2 hours), peaks in the afternoon, decays in the evening. Cells have a life phase from a hash plus the sim clock (appear, grow, mature, decay): tops rise and fall. Runs on the sim clock (`weather/time_rate`), holds in pause and replay (`SimHold`).
- Keeps "cover" the slider the pilot sets as the maximum coverage; the cycle scales around it. The Weather step and the training lessons get no new required input.
- **Tests:** LCL formula; cycle bounds and continuity over 24 h; holds when `SimHold` is active; old saves load; deterministic for a place and time (same as the storm field).

### C5. Layers and the far field (about 1.5 weeks, medium risk)
- A small list of layers (low cumulus or stratus, mid altocumulus, existing cirrus) with base, thickness, kind and cover per layer; at most two raymarched slabs, the rest drawn in the sky shader. Mid-level altocumulus is thin, so a 2D-like layer is correct there.
- **Far field:** replace the flat veil beyond `max_dist` with a cheap horizon layer drawn in `sky_clouds.gdshader` from the same coverage noise, with parallax by cloud-top height, so the near-to-far change is seamless and the horizon from altitude has structure. The hand-off is a fade in distance, never a step.
- **Tests:** layer data parse (bad input ignored, like `Livery.parse`); the veil / horizon share the same coverage as the march (twin); fade is continuous.

### C6. Polish (as time allows)
- Lightning lit from inside the cell that makes it (`WeatherFx._lightning` currently flashes the whole scene); in-cloud look for tall cloud; sound cues from `CloudField.kind`; sun shafts / crepuscular rays at cloud edges (G5 notes).

## 5. Per preset behaviour (target)

| Preset | Detail noise | Slab | Towers | Layers | Far field |
|---|---|---|---|---|---|
| Low (Mobile) | 2D (today) | 900 m | physics only | 1 | veil (today) |
| Medium | 2D or 3D by measurement | 900 m | physics only | 1 | veil |
| High | 3D | per-cell, capped | drawn | up to 2 | horizon layer |
| Ultra | 3D | per-cell | drawn | 2 | horizon layer |
| Max | 3D | per-cell | drawn, longer range | 2 | horizon layer |
| Compatibility | today's full-resolution path, no new features | | | | |

Preset keys follow the existing style (`cloud_detail_3d`, `cloud_towers`, `cloud_layers`) in `core/graphics_settings.gd`; the choice comes from the preset's cost, never from a vendor or OS check.

## 6. Test and verification plan

- **Unit tests (headless):** pure functions only: LCL, lifecycle, cell selection, shear, preset keys, layer parsing, write-on-change counts, constants shared between shader and script (parse the `.gdshader` text, as the other twin tests do).
- **Structure tests:** `terrain`-style: no new file over 300 lines; every new `_physics_process` declares a tick rate (none expected); nodes freed; no leaked RIDs.
- **Muted visual checks (non-headless, `--audio-driver Dummy`):** the C0 scenes, at 06:30 / 12:00 / 18:30 / night, clear / scattered / broken / overcast / storm, outside and cockpit cameras, A320 at FL350, Low / High / Max and the fallback if it runs. Screenshots under `review_screenshots/clouds/<step>/`, key before and after pairs only, deleted after checking (rule 41).
- **Bench:** `tools/bench.sh` rows before and after per preset, Vulkan GPU passes, interleaved and repeated, noise reported.
- **Regression:** `tests/test_landing.gd`, the e2e sweep, `tools/check_cockpit_clouds.py` (cockpit clouds drawn over the cockpit is the known failure).
- **Physics parity:** the C0 probe after every shape change.

## 7. Risks and open questions

- CPU / GPU drift is the biggest risk; it is why C0 builds the parity probe first.
- March cost with a thicker slab (C2) and with towers (C3) could break Low / Medium budgets: those presets keep the thin slab and no towers by design.
- Temporal reprojection with moving cells could ghost: check in C0 how `wind_offset` is handled, reset on camera cuts as today.
- Towers at cruise altitude: precision (render y = altitude), exposure, the in-cloud fog.
- Save and replay: new properties default to the old look; a replay writes flight-model state only.
- Existing weather presets, training lessons, ATC and live weather must keep their meaning of "cover" and "cloud base".
- Unchecked: the Compatibility path's exact behaviour, Mobile cost of a 3D texture sample, whether `NoiseTexture3D` generation is fast enough without a disk cache. All three are C0 questions.

## 8. Not in scope

Art assets or hand-modelled clouds, a real weather simulation grid, radar, global live cloud data, multiplayer weather. Live weather stays the one opt-in online feature (docs/LIVE-WEATHER-PLAN.md).

## 9. Docs to update when a step ships

`docs/USAGE.md` (the "Not modelled" line, the weather and graphics sections), the player handbook `docs/site/index.html`, `docs/GRAPHICS-PLAN.md` (G7 notes), `docs/PERFORMANCE-RULES.md` (evidence for any new rule), and the new preset keys in the `graphics_settings.gd` header comment.

## 10. Effort and order

| Step | What | Effort | Risk |
|---|---|---|---|
| C0 | baseline, bench, parity probe | 2 days | none |
| C1 | 3D detail, shear, per-cell tops | 1 week | low-medium |
| C2 | tall cumulus with real height | 1.5 weeks | medium |
| C3 | cumulonimbus tower and anvil | 2 weeks | medium-high |
| C4 | humidity base, daily cycle | 1 week | low-medium |
| C5 | layers, far field | 1.5 weeks | medium |
| C6 | polish | open | low |

Start with C0 and C1: together they make the biggest visible change at the lowest risk, and they put the measuring in place for everything after.
