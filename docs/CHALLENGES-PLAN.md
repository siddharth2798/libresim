# Challenges plan (tier 1)

**Status (2026-12-05):** the engine (sections 2.1–2.7) and the four challenges are built. Challenges are the home screen's third mode. Docs are in docs/USAGE.md "Challenges"; tests are `tests/test_challenges.gd` and `test_challenges_page.gd`. Changes from this plan, found by flying each challenge with the scripted pilot (`tests/landing_probe.tscn -- --challenge=ID`):
- **Spot landing** uses VAJJ **08**: a 3° approach to 26 hits a building about 250 m short of the threshold.
- **Short field** uses IN-0259 **18**: a ridge about 1.5 km short of 36 brings a 3° path down to 99 ft above the ground.
- **Gear failure ends a challenge.** Any landing-gear failure (for example a side-load fold) ends it "not completed". Before this, a landing that folded both main gears still scored 535.
- **No card or clock in flight (2026-12-06).** The goal card and its clock were removed (they were difference 3 below and the HUD of 2.6). While flying, the screen shows nothing of the challenge but the ground marks; a 10 s goal toast shows at the start, and there are no step-done toasts. The goal, the steps (done / not completed / not reached) and the time flown moved into the one report card at the end, success, "not completed" and crash alike (`training/challenge_hud.gd`, `challenge_report.gd`).
- **A fifth challenge, `strip_aamby` (2026-12-06, section 3.5):** the Aamby Valley hill strip, VAAV 32, in thin air with sink down the plateau's lee slope. Built, flown with every scripted pilot kind and tested (`tests/test_challenge_strip.gd`). Its setup was corrected from the first estimate: `temp_c` is the sea-level temperature, so 33 gave a density altitude of 4,500 ft (not 5,100): it is 38.5 now; the air start is on the 3° path (850 ft, not 750); turbulence 0.3 and convection 0.6 (0.45 / 0.8 put the scripted pilot into the trees or the sink abort on most runs); the red line is at 650 m (800 m was never reached by a braking pilot). `LessonPilots` has an integral on the path error for it (`--ti`, `--hk`, `--vk`).
- **ILS needles are in real dots** (2 dots = full scale, as on the PFD; NAV1 publishes full-scale units). The intercept step needs both within 1 dot for 3 s; "unstable" is full scale (2 dots) for 4 s below 1,000 ft; bands: average 0.5 / 1.2 dots, worst 1 / 2 dots.
- **ILS gates use height above the threshold** (`hat`), not altitude or AGL: the ground and buildings under the Mumbai 27 approach sit about 30 m above the field, so "agl < 200" ended the step 1.4 km out. Not established by 1,000 ft above the threshold ends the approach with that reason.
- **A lost ILS signal is not scored as centred.** Needle tracks carry `"when": [["ils_ok", "==", 1]]`; losing the signal for 5 s on the approach ends it.
- **Touchdown sink rate** is `td_sink`: the damage model's first-wheel-contact sink rate (120 Hz), not the 30 Hz `vs` sampled after contact.
- **Short field** starts at 75 kt with flaps up (70 kt is the C172's own air start, which comes with full flaps), so Configure is a real step.
- A gear failure's reason is the failure's own message (`Damage.gear_reason`), not the latest damage event.
- **A broken rule waits for the end of the flight.** In a challenge (`run.defer`) the first abort rule that fires is kept (`run.fault`) and the flight goes on; the "not completed" card shows after the last step or once the aircraft stands still on the ground. Crashes and gear failures still end it at once; lessons still stop at the rule.
- The scripted probe pilot (`tests/lesson_pilots.gd`) takes its flaps and speeds from the lesson's own data (no challenge ids), adds half the gust factor, keeps a full gust below VFE, flies wing-low near the threshold in a crosswind (rudder in the air: `e2e_pilot.gd air_rudder`, with an aileron integral against the slip's roll) and keeps a fading margin over ground higher than the runway.
- **Probe pilot touchdown** (`tests/landing_aids.gd`): the 3° path meets the runway where the lesson grades the touchdown (a recorded `along` or `mark`, 30 % into its good band, less a 15 m float; on an ILS the glideslope's own aim point), not one 286 m path for all. A hill short of the runway lifts the path only until it is passed; past the threshold the path is over the runway surface (Konkan's strip falls about 30 ft in 250 m). The flare is measured from the wheels (agl is the CG's height, about 4 ft on the ground), lets the sink shrink with height toward the ground under the wheels, holds off to 5° nose-up from 6 ft and idles over the threshold. Flown in batches (headless, muted; the last five on the same pilot apart from the idle over the threshold): Juhu from 180 m past the bar to between 21 m short and 12 m past it, Konkan from 336 m to 158–207 m (it crosses its hill about 10 ft up and the runway falls away), Pune 625–888, ILS 900–987 or the unstable-approach rule in heavy turbulence (shown after landing), landing lesson 3 stars; no crashes or gear damage in the last five batches.
- Still open: section 4 (fixed weather seed), step 4 (tuning the bands by flying), step 5 (looking at the marks in every graphics form).

Four scored challenges for the C172, built on the Training lesson engine. Each sets a hard situation, gives one goal, turns off the coaching and scores the result out of 1,000 against your personal best.

| id | Challenge | Where | Tests |
|---|---|---|---|
| `xwind_pune` | Crosswind at Pune | VAPO 28 | crosswind landing technique |
| `ils_mumbai_night` | Monsoon ILS into Mumbai at night | VABB 27 | instrument approach in rain and low cloud |
| `spot_juhu` | Spot landing | VAJJ 26 | landing on a chosen point |
| `short_konkan` | Short field at a Konkan strip | IN-0259 36 | short-field approach and stopping |
| `strip_aamby` | Mountain strip at Aamby Valley | VAAV 32 | thin air (density altitude about 5,100 ft), a gusty approach with sink in the lee, landing short and stopping (added 2026-12-06, section 3.5) |

Out of scope here: failures in challenges (not needed by these four; `Session.begin_lesson` clears `setup.failures`, [session.gd:133](../game/core/session.gd)), gates and courses, landing at another airport, ghosts and online leaderboards (tiers 2 and 3).

## 1. What the lesson engine already gives us

`training/training_logic.gd` and `training/training_session.gd` already provide:
- the setup: airport, runway, air start, weather, wind and payload
- steps with conditions and hold times
- abort rules with reasons and tips, and crash detection
- tracked and recorded values, graded good/ok/off into 1–3 stars
- the result card and Try again (F5)

The snapshot already has these metrics: `ias gs agl alt vs hdg bank pitch throttle rpm flaps wow brake along cross gp gp_dev dist rem`.

A challenge is a lesson with five differences:
1. Its own file and page.
2. Assist always off: no gauges, rings or hints. It keeps the coach warnings that stand in for real-world cues, such as the stall horn.
3. No step-by-step card (built first as a goal card; since 2026-12-06 nothing at all in flight, see the status note). The goal, steps and time are in the final report.
4. A score out of 1,000 with a saved best, not only stars.
5. A few ground marks that are part of the task (the spot, the stop line), shown even with assist off.

## 2. Engine changes

Every file stays under 300 lines. `training_session.gd` is at 239 and `training_hud.gd` at 262, so new work goes in new files.

### 2.1 Catalogue and session mode
- **`training/challenges.json`**: same schema as `lessons.json`, plus these keys:
  - `goal`: one line for the goal card
  - `radios`: radio setup, see 2.3
  - `marks`: ground marks, see 2.4
  - `mark_m`: distance of the target mark past the threshold, in metres
  - `weights`: per grade item, see 2.5
- **`training/challenge_catalog.gd`**: loads the file once and shares the result (rule 7). Provides `find(id)` and `for_aircraft(id)`.
- **`Session`**: add `mode := "lesson" | "challenge"` beside `training`. `TrainingLogic.begin` and `Session.begin_lesson` carry it. Everything that already checks `Session.training != ""` keeps working: ATC stays silent, there's no live weather and no route.
- **Command line**: `--challenge=ID`, parsed next to `--lesson` in `session.gd`, for tests and the e2e sweep.

### 2.2 Snapshot split and new metrics
Move `_snapshot()` and `_find_runway()` out of `training_session.gd` into **`training/training_snapshot.gd`**, then add:

| metric | meaning | source |
|---|---|---|
| `crab` | heading minus runway heading, wrapped ±180 | `fdm/heading_rad`, runway `heading_true` |
| `drift` | sideways speed relative to the runway, m/s (+ right) | ENU velocity · runway right vector |
| `mark` | `along - mark_m`, in m (+ past the mark) | challenge `mark_m` |
| `loc` | NAV1 localizer deviation in dots, unclamped | `avionics/nav1/cdi_raw` (1 = full scale) |
| `gs_dots` | NAV1 glideslope deviation in dots, unclamped (+ fly up) | `avionics/nav1/gs_raw` |
| `ils_ok` | 1 when localizer and glideslope are both valid | `avionics/nav1/valid`, `gs_valid` |

Check the exact `avionics/nav1/*` names in `avionics/nav_radios.gd` when wiring them. The snapshot stays at 30 Hz, so this adds no 120 Hz script and only the per-tick dictionary that already exists (rule 11).

### 2.3 Radios in the setup
`"radios": {"nav1": {"ils": ["VABB", "27"]}}` tunes NAV1 to that runway's ILS and sets the OBS to the localizer course at flight start. It's resolved from the nav database, not a frequency written by hand, so it follows `ils.json`.

The new file is **`core/setup_radios.gd`**, called where the flight applies its setup. NAV1 otherwise defaults to 116.6 (`nav_radios.gd`). Like the rest of the lesson setup, this is cleared by `end_lesson()`.

### 2.4 Ground marks shown with assist off
`"marks": ["spot", "stop_line"]` are drawn whatever the assist level:
- **`spot`**: a white bar 2 m deep across the runway at `mark_m`, with a 10 m band on each side in a darker paint.
- **`stop_line`**: a red bar at `stop_m`.

These are new functions in `training_markers.gd`, at 158 lines. If that file goes past about 250, split them into `training_marks.gd`. They use one shared material, sit on the strip with `LIFT`, set an explicit `render_priority` and write depth (rule 17). They're placed in world coordinates, so the floating origin needs no per-node work (rule 18).

### 2.5 Score and best
**`training/challenge_score.gd`**, pure functions with no nodes:
- **Each grade item scores from 0 to 1**: 1.0 inside `good`, falling linearly to 0.4 at the edge of `ok`, and 0 outside `ok` or when the value never happened (NaN).
  - A continuous score makes beating a best meaningful. The lesson rule of 2/1/0 points can't separate two good landings.
- **Total** = 1000 × Σ(weight × item) / Σ(weight), rounded. The default weight is 1.
- **Stars**: 3 at 800 or more, 2 at 550 or more, otherwise 1.
- **A run that was not completed** (aborted or crashed) gets no score and no best, only the reason and tip, as lessons do today.
- **Bests file** `user://challenges.json`, holding `{id: {best, stars, date, attempts}}`.
  - Written only when `Session.interactive()` is true, as with `save_stars`.
  - Tests redirect its path with a static `save_path`.

### 2.6 HUD and result card
- **`training/challenge_hud.gd`**, a small `CanvasLayer` that replaces `TrainingHud` when `Session.mode == "challenge"`:
  - During the flight: nothing (first built as a goal card with a clock; removed 2026-12-06). A goal toast at the start.
  - At the end: the report card: the score, stars, a row per grade item, the best (with "New best!"), the goal, the steps, the time flown, and Try again / Menu.
- The not-completed card reuses `TrainingHud.show_incomplete` / `show_ended` layouts through a shared helper, or it is copied if a shared helper would push either file past 300 lines.

### 2.7 Menu
- **`ui/menu/challenges_page.gd`**: a home tile, Challenges, beside Free flight and Training.
- It's a list of challenge cards with title, place, conditions in short (`15G20 kt crosswind · day`) and your best and stars. A detail panel shows the summary, what's scored and Fly.
- It's modelled on `training_page.gd` and `lesson_card.gd`, with no assist selector.

## 3. The four challenges

All four are for the C172 (`"aircraft": ["c172"]`), use `"assist": "off"`, `fuel_gal` 17 and no passengers.

- **Air starts** use the landing lesson's convention: the air start helper decides `air_ft` / `air_nm` / `air_kt`, on the extended centreline.
- **Wind directions** are in the same frame as the runway headings below (true). Check that `wind_dir_deg` is true and not magnetic before finalising.
- **Every challenge copies the landing lesson's touchdown and roll-out abort rules**: touched down before the runway, ran off the side or the end, took off again.

### 3.1 `xwind_pune` — Crosswind at Pune
- **Runway**: VAPO 28 (273.5° true, 2,873 m, elevation 590 m / 1,935 ft). This is a hot, high field, so the aircraft accelerates slowly and floats.
- **Setup**: air start at 3 nm, 1,000 ft, 80 kt; time 15:00; weather Clear; `temp_c` 34.
- **Wind**: `wind_dir_deg` 004 (90° from the right), `wind_kt` 15, `gust_kt` 20, `turbulence` 0.3. 15 kt is the C172's demonstrated crosswind, and the gusts take it past that.
- **Goal**: "Land on the centreline with no sideways drift at touchdown, and keep it straight on the roll-out."
- **Steps**:
  1. Final, done when `dist < 300` and `agl < 150`.
  2. Touch down, done when `wow == 1`. Records `td_cross`, `td_crab`, `td_drift`, `td_along` and tracks `sink`.
  3. Roll out, done when `gs <= 10`. Tracks `roll_cl` as the absolute maximum.
- **Abort**: those of the landing lesson, plus more than 60 m off the centreline inside 1 km for 4 s ("blown off the approach").
- **Grades** (weights in brackets):

| item | good | ok | weight |
|---|---|---|---|
| touchdown on centreline (m) | ±3 | ±8 | 2 |
| crab at touchdown (°) | ±3 | ±8 | 2 |
| sideways drift at touchdown (m/s) | ±0.5 | ±1.5 | 2 |
| sink rate (fpm) | −250…0 | −500…0 | 1 |
| roll-out straightness (m max) | 0–4 | 0–10 | 1 |

### 3.2 `ils_mumbai_night` — Monsoon ILS into Mumbai at night
- **Runway**: VABB 27 (269.4° true, 3,470 m, elevation 7 m). It has a real CAT I ILS (docs/USAGE.md "ILS"), so approach and touchdown-zone lights are already there.
- **Setup**: air start at 8 nm, 2,000 ft, 90 kt, below the glideslope (about 2,550 ft at 8 nm), so you catch it from below. Time 21:30.
- **Weather**: Monsoon, overriding `cloud_base_ft` 600, `visibility_m` 2,500, `precip` 0.9, `turbulence` 0.45 and `storms` 0. Storms stay at 0 because a random microburst makes runs unfair.
- **Wind**: 240/14G22, which is 13 kt headwind and 7 kt crosswind.
- **Radios**: `{"nav1": {"ils": ["VABB", "27"]}}`.
- **Goal**: "Fly the ILS by instruments through the cloud, see the lights at 200 ft and land."
- **Steps**:
  1. Intercept, done when `ils_ok == 1`, `loc` is within 1 dot and `gs_dots` within 1 dot, held 5 s.
  2. Fly the approach to minimums, done when `agl < 200`. Tracks `loc_avg` and `gs_avg` (average absolute deviation), `loc_max` and `gs_max`, and the average `ias`.
     - Stable-approach warnings: "Localizer" and "Glideslope" past 1 dot.
  3. Land, done when `wow == 1`. Records `td_along` and `td_cross` and tracks `sink`.
  4. Roll out, done when `gs <= 15`.
- **Abort**:
  - In step 2 below 1,000 ft, more than 2.5 dots on either needle for 4 s: "Unstable approach: this is a go-around."
  - Below 300 ft AGL more than 2 km from the threshold: "Too low, too far out."
  - Plus the landing lesson's touchdown and roll-out rules.
- **Grades**:

| item | good | ok | weight |
|---|---|---|---|
| localizer, average (dots) | 0–0.3 | 0–0.8 | 2 |
| glideslope, average (dots) | 0–0.3 | 0–0.8 | 2 |
| worst deviation, either needle (dots) | 0–1 | 0–2 | 1 |
| approach speed, average (kt) | 75–85 | 68–92 | 1 |
| touchdown point (m past threshold) | 150–500 | 60–800 | 1 |
| touchdown on centreline (m) | ±4 | ±10 | 1 |

- **Check**: the cloud must actually hide the runway down to about 600 ft on every preset, and the lights must show at night in rain. If Low shows the runway much earlier than Max, the challenge is easier there. The score comes from the flight, so it stays fair, but say so in the handbook.

### 3.3 `spot_juhu` — Spot landing at Juhu
- **Runway**: VAJJ 26 (260.0° true, 1,128 m, elevation 2 m). It's short and close to the sea and the city, which suits a precision task.
- **Setup**: air start at 2 nm, 700 ft, 75 kt; time 09:00; weather Fair; wind 260/8.
- **Marks**: `"marks": ["spot"]`, `"mark_m": 150`.
- **Goal**: "Touch down with your main wheels on the white bar, 150 m past the threshold."
- **Steps**:
  1. Final, done when `dist < 200`.
  2. Touch down, done when `wow == 1`. Records `td_mark` (the `mark` metric), `td_cross` and tracks `sink`.
  3. Roll out, done when `gs <= 10`.
- **Abort**: touchdown with `along < 0`, "Landed short of the runway"; plus the landing lesson's rules.
- **Grades**: touching down short of the bar is worse than long, so the bands are lopsided.

| item | good | ok | weight |
|---|---|---|---|
| distance from the bar (m) | −3…+6 | −12…+30 | 4 |
| touchdown on centreline (m) | ±3 | ±8 | 1 |
| sink rate (fpm) | −250…0 | −500…0 | 1 |

- **Check**: record `td_mark` against the main-gear position, not the aircraft origin. If the snapshot position is the reference point, add the main gear's offset along the runway from `AircraftDef`.

### 3.4 `short_konkan` — Short field at a Konkan strip
- **Runway**: IN-0259 36 (4.3° true, 992 m × 45 m, elevation 223 m). It's an asphalt strip in the Raigad hills, about 18.2°N 73.1°E. Its name isn't in `runways.json`, so read it from the airport page before writing the card.
- **Setup**: air start at 2.5 nm, 800 ft, 70 kt; time 07:30; weather Fair; `temp_c` 32; wind 010/6.
- **Marks**: `"marks": ["stop_line"]`, `"stop_m": 450`, plus `"mark_m": 60` for the target touchdown.
- **Goal**: "Short-field landing: full flaps, touch down near the start of the runway and stop before the red line, 450 m in."
- **Steps**:
  1. Configure, done when `flaps >= 3` and `ias` between 58 and 66, held 3 s.
     - The C172 short-field approach speed is 61 kt. Check how the flaps metric counts detents (0..3) before using `>= 3`.
  2. Final, done when `dist < 150`. Tracks the average `ias`.
  3. Touch down, done when `wow == 1`. Records `td_along` and `td_ias` and tracks `sink`.
  4. Stop, done when `gs <= 2`. Records `stop_along`.
- **Abort**:
  - Touchdown before the threshold.
  - Ran off the end (`rem < 0`).
  - Stopped past the red line is not an abort but scores 0 on that item.
- **Grades**:

| item | good | ok | weight |
|---|---|---|---|
| stopping point (m past threshold) | 0–330 | 0–450 | 3 |
| touchdown point (m past threshold) | 20–100 | 0–200 | 2 |
| touchdown speed (kt) | 45–52 | 42–57 | 1 |
| approach speed, average (kt) | 59–64 | 56–68 | 1 |

- **Check**: fly the approach once to see that the terrain and trees on the 36 approach leave a normal 3° path, using the route profile or a terrain height probe. If they don't, use 18 instead, or move to VARG 23 (Ratnagiri, 1,816 m) with the stop line at 450 m to make it short.

### 3.5 `strip_aamby`: Mountain strip at Aamby Valley (added 2026-12-06)
- **Runway** (read through the game, `tests/test_challenge_strip.gd`): VAAV 32, true heading 317.3°, 1,195.7 m × 45 m asphalt, threshold 694 m (2,277 ft) and the 14 end 686 m, so 32 slopes down 0.7 % (about 8 m). Terrain (probe along the extended centreline, High): the 3° path from 2.5 nm clears the ground by 10 m at the threshold and by more than 100 m from 1 km out (the ground falls to a lake, -88 m, 4-5 km out); the tallest trees on the centreline are about 11 m, more than 100 m below the path. Past the far end of 32 the ground falls 8 m along the runway, then 20-30 m within 250 m of the end, rises 5 m and then drops at the escarpment: -60 m at 2 km, -290 m at 3 km, -520 m at 4 km beyond the 14 end. 14 is clear too (the 3° path clears the drop by more than 20 m), but a 300° wind is a 13 kt tailwind on it, so 32.
- **Setup:** 16:30 on 30 April (day 120, sun about 34°, low and warm; thermals still alive), Fair with 50 % cloud at 4,300 ft AMSL and 14 km haze, wind 300° 14G22 (a 13 kt headwind and a 4 kt crosswind on 32), turbulence 0.3, convection 0.6, `temp_c` 38.5 (the sea-level temperature: 34 °C at the strip) and QNH 1008: density altitude about 5,100 ft, 24 gal, copilot 80 kg and 20 kg baggage (about 2,190 lb, the limit is 2,550). Air start 2.5 nm out at 850 ft above the field (on the 3° path), 75 kt, flaps up. Flaps 2 is 20° (detents 0, 10, 20, 30°).
- **Steps:** Configure (flaps 20°, 62-74 kt, 3 s: the card says 65 plus half the 8 kt gust, 69), Short final, Touch down, Stop. **Abort:** not set up by 600 m; touched down short; too low far out (below 100 ft over 900 m out); sinking faster than 1,200 ft/min below 300 ft for 3 s; floated to within 100 m of the end; the usual roll-out rules. Past the red line is not an abort: it scores 0 on the stopping item.
- **Grades (weights):** stopping point good 0-400 m, ok to 650 (5); touchdown point good 80-250, ok 20-420 (2); path control good 0.4° average off the path, ok 1.2° (1.5); touchdown speed 47-54 kt (1); approach speed 66-72 kt avg (1); centreline ±2.5 m (1); sink rate -250 fpm (1).
- **Checked against the sim (see docs/USAGE.md "Challenges"):** density altitude, the full-power climb (700 fpm at about 5,300 ft density altitude and 2,190 lb: right against the POH), TAS about 8 % above IAS, flap detents, wind profile (mean 20 kt at the aircraft on final), terrain flow (lee sink to -0.9 m/s over the last 2 km, no rotor for this wind direction).
- **Scripted pilots** (`landing_probe.tscn -- --challenge=strip_aamby`, headless, final setup; the stopping weight was 4 when these ran, 5 now). Good pilot (65 kt, flaps 20°): 867, 869 and 954 (three runs; 928-1,000 with the first, looser bands). `--pilot=nobrake`: touchdown at 158 m, stopped at 1,122 m, 597 with weight 4 (about 550 with weight 5, on the one-star / two-star edge). `--vbias=14` (about 80 kt): "not set up by 600 m out". `--pilot=short` (high on the path): floated to within 100 m of the end, "floated". `--pilot=fast` (95 kt, flaps up): "too low, too far out" (it dives). `--pilot=late_flaps` still configured in time (flaps at 25 s, 959): it does not test the rule, the unit test and `--vbias=14` do. A pilot with the sea-level throttle gains (no `--ti`, `--hk`, `--vk`) ends in the sink or the trees on most runs: this is a hard approach for a slow hand. Probes started while the machine is loaded can end at t = 2.5 s with "not set up by 600 m out" (the aircraft is not placed yet and `dist` is 0): rerun them.
- **Known gaps:** the gust generator is not seeded (run to run spread, section 4); the mixture model leans full rich by `sqrt(p0/p)` (about 2 % of power at this density altitude); the stop line is a 2 m deep bar, a thin line from short final.

## 4. Fairness
- **Random weather.** Gusts, turbulence and thermals draw random numbers. Before the bands are tuned, find what seeds them (weather, gusts, `world/` turbulence, `systems/`):
  - If a seed can be fixed per run, add `"seed"` to the setup so every attempt has the same gusts.
  - If not, write down the size of the run-to-run spread found in tuning, and widen the `ok` bands to cover it.
- **Graphics presets** change what you see (cloud, rain, fog), not the flight, so the score is the same on every preset.

## 5. Tests (each fails on the old behaviour)
- `tests/test_challenge_catalog.gd`:
  - every challenge loads
  - its airport and runway end exist in `runways.json`
  - grade names match a `track`/`record` in its steps
  - `marks` and `radios` keys are known
  - aircraft list is C172
- `tests/test_challenge_score.gd`:
  - inside `good` gives 1
  - the edge of `ok` gives 0.4
  - outside, or NaN, gives 0
  - weights sum correctly
  - the star thresholds hold
  - an aborted run gets no score
  - the best is kept, not lowered
  - nothing is written when not interactive
- `tests/test_training_snapshot.gd`:
  - `crab` wraps across 0/360
  - `drift` sign
  - `mark`
  - `loc` / `gs_dots` read from set props (restore them afterwards, rule 31)
- `tests/test_setup_radios.gd`: `ils VABB 27` tunes NAV1 to the frequency in `ils.json` and sets the OBS to the course. `end_lesson` restores the previous setup.
- `tests/test_challenge_run.gd`: a challenge driven by scripted snapshots through `TrainingLogic.step` finishes and scores. A touchdown short of the threshold aborts.
- Marks: the structural check runs on the dummy renderer, covering count, position along the runway, `render_priority` and depth write (rule 32).
- The full suite is `tools/test_all.sh`, with `TEST_JOBS=3` while other agents run.

## 6. Order of work
1. **Engine** (about 1.5 days): sections 2.1 to 2.5, with their tests.
2. **Content** (about 1 day): the four entries in `challenges.json`, then the checks in section 3 (wind frame, flaps detents, main-gear offset, IN-0259 approach terrain, ILS cloud and lights).
3. **UI** (about 1 day): the home tile, challenges page, goal card and result card at UI scales of 100–200 % (`tests/debug_ui_walk.tscn`).
4. **Tuning** (about half a day with the user): fly each challenge a few times and set the `good`/`ok` bands so a careful landing scores 800 or more and a scrappy one about 500. Windowed runs open over your work, so batch them with your consent.
5. **Graphics forms** (rule 24): look at the ILS and spot challenges on Low (Mobile), High (Forward+) and the Compatibility fallback, by day and night, with muted screenshots kept in `review_screenshots/challenges/` until checked and then deleted.
6. **Docs**: docs/USAGE.md (a Challenges section, `--challenge`, the json schema), the player handbook `docs/site/index.html`, and the CLAUDE.md status line (with your approval).

## 7. Open questions
- **One mode or two?** Should challenges reuse the lesson engine through `Session.mode` (this plan), or get their own session node? Reuse is less code. A separate node would only be worth it if challenges grow features lessons never need, such as gates and timers.
- **Score display.** Show the per-item breakdown on the result card, or only the total and best? This plan shows both.
- **Ratnagiri or the Raigad strip** for the short field, if the IN-0259 approach turns out to be blocked by terrain.
