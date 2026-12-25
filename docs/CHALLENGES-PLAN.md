# Challenges plan (tier 1)

**Status:** built. There are six challenges (table below); the sixth, `valley_leh`, came with the Ladakh region. Current behaviour: USAGE "Challenges" and "Challenge data". Tests: `tests/test_challenges.gd`, `test_challenges_page.gd` and the other `test_challenge_*.gd` (not the names planned in section 5). Since 2026-12-18 a broken rule gives part marks instead of no score.

The dated notes below record changes from this plan, found by flying each challenge with the scripted pilot (`tests/landing_probe.tscn -- --challenge=ID`). Aircraft lists in them are as of their dates:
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
- **Aircraft choice (2026-12-07):** a challenge's `"aircraft"` list is its candidates (the aircraft it was written for); eligible = a candidate that fits its runway (`training/challenge_fit.gd`, "Aircraft eligibility" below). The Challenges page shows a row of aircraft for a challenge with several candidates, greyed with the reason when one does not fit; the choice is for that challenge only; bests are per aircraft (`id@a320`); `--challenge=ID --aircraft=X` refuses with the reason. **The A320 is offered on the Pune crosswind, the Mumbai ILS and, light, the Aamby Valley strip (2026-12-07 / 08, section 3c)**, flown by hand, with its own weather, weight, air start, rules and bands (`per_aircraft.a320`); Aamby passes the fit check through a measured `fit` block (section 3a); Juhu and the Konkan strip stay Cessna-only (runways of 992 and 1,128 m). **Aircraft per challenge (2026-12-08): Pune and Aamby offer the Cessna and the A320; the Mumbai ILS is A320-only (the Cessna version was dropped by the user's decision, `"aircraft": ["a320"]`; Cessna bests saved under the old key are ignored, not deleted); Juhu and the Konkan strip are Cessna-only.**
- **Derived, scaled, shared data (2026-12-07, section 3b):** the challenge data says the scenario in real terms (wind as head / cross components, a target density altitude) and `training/challenge_resolve.gd` works out the rest from the sim's own sources (wind direction from the runway heading, `temp_c` from the density altitude, card texts from the resolved setup), expresses speeds and the stop line against the aircraft's `performance` block (Vso, Vref, book landing distance), shares abort rules and grade bands by id and validates everything at load. Motivated by the Aamby card that said 5,100 ft while its setup gave 4,504 ft. A golden test freezes the five C172 challenges (`tests/test_challenge_golden.gd`): the resolved values equal the old file except the listed fixes (`temp_c` / `qnh_hpa` are now always stated, never inherited from the pilot's Free-flight setup; the Aamby card's field elevation is 2,280 ft, was 2,260).
- Still open: section 4 (fixed weather seed), step 4 (tuning the bands by flying), step 5 (looking at the marks in every graphics form).

Scored challenges on the Training lesson engine (the first plan had four, for the C172). Each sets a hard situation, gives one goal, turns off the coaching and scores the result out of 1,000 against your personal best.

| id | Challenge | Where | Aircraft | Tests |
|---|---|---|---|---|
| `xwind_pune` | Crosswind at Pune | VAPO 28 | Cessna 172, Caravan, A320 | crosswind landing technique |
| `ils_mumbai_night` | Monsoon ILS into Mumbai at night | VABB 27 | A320 only | instrument approach in rain and low cloud |
| `spot_juhu` | Spot landing | VAJJ 08 | Cessna 172, Caravan | landing on a chosen point |
| `short_konkan` | Short field at a Konkan strip | IN-0259 18 | Cessna 172, Caravan | short-field approach and stopping |
| `strip_aamby` | Mountain strip at Aamby Valley | VAAV 32 | Cessna 172, Caravan, A320 (light) | thin air (density altitude about 5,100 ft), a gusty approach with sink in the lee, landing short and stopping (added 2026-12-06, section 3.5) |
| `valley_leh` | Down the Indus valley into Leh | VILH 07 | Cessna 172, Caravan, A320 | a curved valley approach and a landing in thin air |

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
- **Aircraft: A320 only (2026-12-08).** The Cessna version below is the original design and is no longer offered (`"aircraft": ["a320"]`; the base entry in `challenges.json` stays as the Cessna text and `per_aircraft.a320` is what is flown; section 3c has the A320 numbers). The rest of this section describes the Cessna design for the record.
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

## 3a. Aircraft eligibility (2026-12-07)
A challenge may be flown in an aircraft only if (1) the challenge is written for it (its `"aircraft"` candidates: the scripted pilot, speeds and stop line exist for it) and (2) its runway is big enough for it, calculated by `ChallengeFit.check` from the aircraft's `performance` block, never hand-listed.
- **Rule:** needed length = `landing_distance_m × safety_factor ÷ σ`; σ = the air density at the threshold over 1.225 kg/m³ from `AtmosphereISA`, with the challenge's `temp_c` as the sea-level temperature (the air up at the strip is cooler by 6.5 K per km, as the flight model sees it) and its QNH; `landing_distance_m` is from 50 ft to a stop at the reference weight, sea level, ISA, dry paved level runway, no wind. The runway must also be `min_runway_width_m` wide. **Weight credit:** a variant that states its own payload (`per_aircraft` with `fuel_gal`) has `landing_distance_m` scaled by `weight ÷ reference weight` (0.6 to 1.5; the reason reads "at 46.4 t"). **Measured override:** a variant may carry `"fit": {"landing_m": ..., "safety_factor": ...}` (validated; the factor defaults to the aircraft's): the check then needs `landing_m × safety_factor` and does not use the book figure. It exists for the one case below where the book rule refuses an aircraft that the sim, flown with a known technique, stops with margin; it is data in the variant, not a branch for one challenge, and no other challenge has one.
- **Assumptions:** (1) distance ∝ 1/σ: touchdown speed is fixed in indicated terms, the true speed squared grows with 1/σ, and both the air phase and the braking at a fixed deceleration grow with it. It is a little harsher than the POH rule of thumb (+10 % per 2,500 ft), the safe side. (2) Headwind, slope and wet runway are not credited; a weight below the reference weight is credited only where the variant states its payload (the table is at the reference weight). (3) Safety factor 1.5 for the Cessna (the general-aviation margin on POH figures, which are test-pilot numbers), 1.67 for the A320 (dispatch: landing distance at most 60 % of the runway). (4) Reference distances: Cessna 172S POH 1,335 ft over 50 ft at 2,550 lb (407 m); A320 1,410 m from the sim's own landing check at 63.7 t, medium autobrake (`probe_a320_landing.tscn`, `ld50_m` 1,408). (5) Every challenge states `temp_c` and `qnh_hpa` (the data format, section 3b, resolves them to the game default if a challenge says nothing, never to the pilot's own Free-flight value), so the fit never depends on who is flying. (`ChallengeFit.conditions` still falls back to 30 °C / 1012 hPa for a hand-made challenge without them, as a test does.)
- **Numbers** (runways from `runways.json`, weather from each challenge; `tests/test_challenge_fit.gd` prints this table):

| Challenge | Runway has | DA at the threshold | Cessna needs (dry, factored) | A320 needs (dry, factored) | Cessna | A320 |
|---|---|---|---|---|---|---|
| `xwind_pune` VAPO 28 | 2,873 m × 45 m | 4,140 ft | 460 m, 690 m | 1,594 m, 2,663 m | fits | fits, written (2026-12-07) |
| `ils_mumbai_night` VABB 27 | 3,470 m × 60 m | 1,722 ft | 428 m, 642 m | 1,483 m, 2,477 m | fits, not written (A320-only since 2026-12-08: "Not yet written for this aircraft") | fits, written (2026-12-07) |
| `spot_juhu` VAJJ 08 | 1,128 m × 45 m | 1,554 ft | 426 m, 639 m | 1,476 m, 2,465 m | fits | refused: needs about 2,500 m |
| `short_konkan` IN-0259 18 | 992 m × 45 m | 2,750 ft | 441 m, 662 m | 1,529 m, 2,554 m | fits | refused: needs about 2,600 m |
| `strip_aamby` VAAV 32 | 1,196 m × 45 m | 5,101 ft | 474 m, 711 m | 1,641 m, 2,741 m (about 1,200 m, 2,000 m at 46.5 t) | fits | fits by its measured `fit` block (1,000 m x 1.15 = 1,150 m), written (2026-12-08); the book rule alone would refuse it |

  The runway data gives Juhu 1,128 m (not 1,143 m). Mumbai's and Juhu's rows moved a little when their `temp_c` became a stated value (27 and 28 °C) instead of the pilot's 30. Pune and Mumbai fit the A320 on length and width and list it as a candidate, so the page offers it there; Aamby lists it and passes by its measured block; Juhu and the Konkan strip are greyed with their runway reason. Reading the table: the Cessna's factored need is at most 67 % of the runway; the tightest is the Konkan strip (662 m of 992 m).
- **Adding an aircraft to a challenge:** write its scripted run and its `per_aircraft` block (bands, rules, weather, weight, air start), then add its id to that challenge's `"aircraft"` list. The picker then offers it wherever it fits. This is how the A320 came to Pune and Mumbai (section 3c).
- **Other pieces:** bests per aircraft (`ChallengeScore.best_key`), a challenge started in another aircraft keeps the Free-flight setup (`ChallengeCatalog.begin(ch, aircraft)`: the aircraft flies the challenge as resolved for it, keeps the payload and air start its `per_aircraft` block states and otherwise takes its own defaults; `TrainingLogic.current()` resolves for the flying aircraft), `--challenge=ID --aircraft=X`.

## 3b. The data format (2026-12-07)
Full key list: the `_doc` of `game/training/challenges.json` and docs/USAGE.md "Challenges" (Data format). A challenge now reads like this (shortened from `strip_aamby`):
```json
{"id": "strip_aamby", "aircraft": ["c172"], "title": "...",
 "summary": "A {runway_m:100} m strip at {elev_ft:10} ft ... density altitude is about {da_ft:100} ft ...",
 "vars": {"gust_spread_kt": "gust_kt - wind_kt", "vapp": "round(vref + gust_spread_kt/2)", "left_cross_m": 20, "off_end_rem_m": 0},
 "setup": {"airport": "VAAV", "runway": "32", "wind": {"head_kt": 13.4, "cross_kt": 4.2, "side": "left"}, "gust_kt": 22.0,
           "da_ft": 5100.0, "qnh_hpa": 1008.0, ...},
 "stop_m": "snappedf(ld_here*1.37, 10)",
 "abort": [{"rule": "before_runway", "tip": "..."}, {"set": "rollout", "with": {"off_end": {"for": 0.3}}}],
 "steps": [{"id": "configure", "role": "approach", "title": "Configure", "done": [["ias", "between", ["vapp-7", "vapp+5"]]], ...}],
 "grades": [{"use": "stop_along", "weight": 5}, {"use": "td_ias", "good": ["vso*1.175", "vso*1.35"], "ok": ["vso*1.075", "vso*1.55"]}]}
```
- **Why:** the numbers of a challenge must agree with each other and with the sim (the card said 5,100 ft, the setup gave 4,504 ft), and the same challenge must be flown on another aircraft. The resolver computes what can be computed; everything it cannot is an error at load, not a wrong card.
- **Rounding:** the wind direction is whole degrees and the speed 0.5 kt, `temp_c` 0.1 °C, expression results 0.01, so a derived value is the number a designer would have typed (and a saved best stays comparable).
- **Per aircraft:** an A320 version of a challenge is a `per_aircraft: {"a320": {...}}` patch (setup, vars, grades, abort rules and steps by id, texts), resolved by `ChallengeCatalog.find(id, "a320")` (the A320 blocks of `xwind_pune` and `ils_mumbai_night` are the first; section 3c); its numbers (`vso`, `vref`, `ld`) already come from the A320's own `performance` block, so only what differs by design (payload, air start, flaps, texts) needs to be written.
- **Not scaled (still C172 numbers in the data):** flap detents (`flaps >= 3`), the air start, payload, the cross-track and sink limits of the abort rules, touchdown-zone bands.

## 3c. The A320 on Pune, Mumbai and Aamby Valley (2026-12-07 / 08)
Written as `per_aircraft.a320` in `challenges.json`; every value below was flown headless with the scripted A320 crew (`tests/lesson_pilots_a320.gd`, `tests/a320_challenge_crew.gd`; `landing_probe.tscn -- --challenge=ID --aircraft=a320`). Numbers are measured on Apple M4 only, gusts unseeded.
- **Hand-flown (rule).** An autopilot engaged ends the run (new snapshot metric `ap`). Autothrust and the flight director are allowed (normal operations); the player sets Vapp by hand. **Vapp = Vls + a third of the headwind component, at least 5 and at most 15 kt**: the same rule as `tests/probe_a320_landing.gd`, which calls it the FMGC's; the sim's autoflight managed approach speed is only Vls + 5. The card's `vapp` is `round(vref*K + additive)` with K = sqrt(landing weight / 63,700 kg) (0.968 at 59.7 t, 0.990 at 62.8 t), a test checks it against the weight.
- **Pune.** 22 kt from the right at 90° to the runway, gusting 28 (gust crosswind 28 kt, inside the A320's 33 kt limit; the 15G20 of the Cessna is gentle for an airliner), turbulence 0.15; about 59.7 t; 5 nm, 1,650 ft (the 3° path plus 50 ft), 160 kt, CONF 2, gear down: about 50 s to configure before the 500 ft gate (VMC). 22G32 with turbulence 0.3 was tried first: the scripted pilot then had gear-damage warnings in about one run in three and touchdown sink up to 676 fpm, so the wind was eased.
- **Mumbai.** 17 kt headwind and 9.5 kt crosswind from the left (240° at 19.5 kt), gusting 26, turbulence 0.3 (the Cessna card has 0.45); about 62.8 t; 9 nm, 2,500 ft, 160 kt, CONF 2, below the glideslope (captured at about 8 nm); stable by 1,000 ft (IMC), decision height 200 ft, then visual.
- **Rules.** Stable-approach gates (flaps FULL, within Vapp +15 / -8, sink under 1,000 fpm (1,100 at Mumbai); Mumbai also loc / gs at full scale), the hand-flown rule, and the shared before-runway, too-low, float, landed-short, airborne-again, left-runway and off-end rules with A320 tips (RETARD at 20 ft, spoilers, reversers, autobrake).
- **Grades.** Same metric names as the Cessna's; A320 bands: centreline, nose off the line (good ±1.5°, ok ±3°: the sim damages the gear at about 3.3° of heading against the track at 70 m/s), drift (±0.5 / ±1.0 m/s), sink (good to 300 fpm, ok to 500: the sim calls 590 fpm, 3.0 m/s, a hard landing), touchdown zone 300 to 600 m (Pune) and 250 to 600 m (Mumbai), approach speed (Vapp -2 to +8), roll-out straightness (Pune); Mumbai keeps the Cessna's needle bands in dots.
- **Feasibility** (scripted crew, headless; N per cell): Pune good pilot N=6, all complete, 769 to 943 (mean 859), touchdown 347 to 685 m, sink 138 to 344 fpm; Mumbai good pilot N=10, all complete, 889 to 1000 (mean about 967), touchdown 220 to 621 m, sink 153 to 502 fpm. Faults (N=2 each, both challenges): fast (Vapp + 20) and late flaps end on the stable-approach rule, a path 200 ft low crashes (trees at Pune, buildings at Mumbai), no brakes still completes (spoilers and reversers stop the aircraft on 2,873 m and 3,470 m; stopping is not graded).
- **Second-hand figures (not verified here):** maximum landing weight 64,500 kg (common certified figure; the sim data holds only MTOW 73,500 kg), the 33 kt crosswind limit (FCOM figure, gusts included, in `aircraft.json`), VFE FULL 177 kt and CONF 3 185 kt.
- **Sim findings:** the gear side-load check used to fire more often than the measured heading-minus-track suggested (3 of 6 good-pilot Pune runs warned "gear damaged" at a 1 to 2° touchdown crab); it now judges the slip angle of a main wheel (6° damages, 12° folds on the A320), and the Pune and Mumbai numbers above were measured before that change and not re-run. The hard-landing threshold was 2.6 m/s (512 fpm) and is now 3.0 m/s (590 fpm, the design limit of about 10 ft/s); touchdown pitch is low, and the yaw damper opposes de-crab rudder.
- **Aamby Valley (2026-12-08): offered, light, as a short-field exercise.** VAAV 32 is 1,196 m at 694 m (density altitude about 5,100 ft). The book fit rule refuses the A320 there at any weight the card could use (about 2,000 m factored at 46.5 t), but the sim, flown by the scripted crew with the right technique, stops it with a margin, so the variant is written with a measured `fit` block (`landing_m` 1,000, `safety_factor` 1.15: 1,150 m against 1,196 m) and a card that says what it is.
  - **Technique and weight.** About 46.5 t (2,500 kg fuel, 600 kg cabin, 100 kg cargo; empty 43,277 kg), Vls about 114.5 kt, Vapp = Vls + 5 to 15 kt (the wind term), CONF FULL by 500 ft, aim point about 150 m (the crew `--aim=150`), then spoilers (automatic), **autobrake MAX and max reverse** (`--autobrake=3 --reverse=2`). The probe pilot needs those two switches; the card tells the player to select them, and the off-end tip says so too. (The probe's default, autobrake MED and idle reverse as on the Pune and Mumbai cards, was not measured here.)
  - **Setup.** Start 4 nm, 1,320 ft, 160 kt on the path, gust 20 kt, turbulence 0.2, convection 0.3 (a gustier setting was tried first: a hard landing at 633 fpm and a stop past the red line in 3 runs).
  - **Grades.** Stop (weight 5, good to 900 m, red line `stop_m` 1,000 m), touchdown 150 to 400 m (ok 50 to 600), path control 0.4 / 1.2 degrees, touchdown and approach speed (stall speed scaled with the weight, `vso*0.854`), centreline, sink.
  - **Feasibility** (headless, Apple M4 only, unseeded gusts, 46.4 t, with `--autobrake=3 --reverse=2 --aim=150`; N per row):

| Cell (weight 46.4 t) | N | Touchdown | Stop | Margin to the end (1,196 m) | Result |
|---|---|---|---|---|---|
| Good, final weather (gust 20, turb 0.2, conv 0.3) | 3 | 220, 294, 300 m | 818, 885, 919 m | 277 to 378 m (23 to 32 %) | all complete, 954 to 1000 |
| Good, the weather just before | 6 | 235 to 374 m | 795 to 971 m | 225 to 401 m (19 to 34 %) | all complete, 806 to 1000 |
| Good, an earlier gustier setting | 3 | 191, 397, 489 m | 894, 937, 1,048 m | 148 to 302 m (12 to 25 %) | all complete, 557 to 861; one hard landing (633 fpm) |
| Fast (Vapp + 20) | 1 | 371 m | | | not completed (stable approach: more than 15 kt over Vapp) |
| Late flaps | 1 | 296 m | | | not completed (flaps not FULL by 500 ft) |
| Short (path 200 ft low) | 1 | none | | | crash (wing hit trees) |
| No brakes | 2 | 308, 383 m | 1,190 m, then off the end | 6 m, then none | complete once (588), off the end once |

  - **Why 1.15, and what is not verified.** 1.15 is a design choice: the good runs stop 23 to 32 % of the runway before its end, so the check accepts a stop at 1,000 m on 1,196 m (about 16 % left). It is not an airline margin, and the card says no airline could use this runway. N is small (3 to 6 good runs per weather setting, 1 or 2 per fault cell), a human has not flown it, and the side-load check was the new slip-angle one only in the 3 final runs.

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
