# UI redesign, version C: Scenic map

Status: plan approved with decisions D1 to D5 (section 10, 2026-12-06); not started. No game code has changed yet.
Mock-ups: `docs/ui-rework/v2/index.html` (local, gitignored), section "C · Scenic map", screens C1 to C4.
Standing rules: CLAUDE.md (performance rules 1 to 42) and [UI-IMPLEMENTATION-PLAN.md](UI-IMPLEMENTATION-PLAN.md) (the current start screen, which this replaces).

## 1. Goal

A simple, professional interface where the scenery and the map are the interface:

- **Home** is a large text menu over the region's scenery.
- **Free flight** starts on the region map. You click an airport, then fill four tabs (Where, Aircraft, Conditions, Extras) in a side panel. A one-sentence summary sits beside the Fly button.
- **In flight** there is almost no chrome: a small data pill, lesson coaching as subtitles, and short cues at the side.
- **Pause** is a large text menu over the blurred frame, with three facts about the flight.

Every function in [USAGE.md](USAGE.md) stays. `Session.setup` keys and `last_flight.json` stay compatible.

## 2. What we keep and what we drop

| Keep | Drop or change |
|---|---|
| Brand: 09/27 mark, Fira Sans wordmark, accent blue | Three big Handbook / Credits / Quit buttons (now quiet text links) |
| `SetupChecks` as the one readiness function, "Fly anyway?" dialog | The rail, the "Ready to fly" box and the footer chips (one readiness pill and one summary sentence instead) |
| Every `Session.setup` key, `last_flight.json`, the start flow's `fly_requested` | Seven steps with Next (four tabs, any order) |
| Keyboard, gamepad and mouse parity, the 3 px focus ring, number keys | |
| `MapView`, `MapTiles`, `MapFeatures` (route map and moving map) | The separate airport search page (search moves into the map panel) |
| `pause_backdrop.gdshader` (already blurs the frozen frame) | The data strip as the default flight HUD (a small pill; the strip stays as an option) |
| The two-line data attribution on every menu screen (D3), restyled as a quiet footer | |
| Notifications, ATC, checklists, replay bar logic | The six-step lesson card as the default (subtitle coaching; the card stays as an option) |

## 3. Design system

### 3.1 Colour

| Token | Value | Use |
|---|---|---|
| `ACCENT` | `#7CC8FF` | Focus ring, selected item bar, the one filled button. Lighter than today's `#59BFFF` so it reads on photos (D1); contrast checked against the darkest and brightest backdrops. Replaces `#59BFFF` everywhere, in flight too, so the game has one accent |
| `ACCENT_INK` | `#05121B` | Text on the filled button |
| `TEXT` | `#F3F6FA` | Main text |
| `DIM` | `#C3CCD7` | Secondary text (at least 7:1 on `GLASS`) |
| `FAINT` | `#8995A4` | Labels, hints (at least 4.5:1 on `GLASS`) |
| `GLASS` | `rgba(10,14,20,.86)` | Side panel, Fly bar, cards. Flat fill, no live blur (see 6.2) |
| `GLASS_SOFT` | `rgba(10,14,20,.55)` | Small floating pills over the scene |
| `LINE` | `rgba(255,255,255,.14)` | Panel borders, dividers |
| `MAP_SEA`, `MAP_LAND` | `#0A141D`, `#141E1B` | Map base when imagery is off or still loading |
| `OK / WARN / BAD` | unchanged | Status only, always with a shape as well as a colour |

Text over photos always sits on a scrim: a left-to-right gradient on Home, a bottom gradient under subtitles. No text is placed straight on an unscrimmed photo.

### 3.2 Type

- **Fira Sans** (already shipped) for all body text, labels and buttons.
- **Fira Sans Condensed** SemiBold (new, same OFL family; D2) for the large menu words, airport codes and big numbers. Same licence steps as U0: `game/ui/fonts/`, `OFL.txt`, `third_party/`, credits screen, `CREDITS.md`, `docs/LICENSING.md`, `make_release.sh`. About 480 KB; only one weight is added.
- The symbols fallback (`LibresimSymbols.ttf`) is added to the condensed face too.

Type scale (UI units at 100 % UI scale, 1080p reference):

| Role | Size | Face |
|---|---|---|
| Menu word (Home) | 56 | Condensed SemiBold |
| Menu word (Pause) | 44 | Condensed SemiBold |
| Airport code, big stat | 30 to 38 | Condensed SemiBold |
| Panel title | 22 | Fira Sans SemiBold |
| Coaching subtitle | 21 | Fira Sans Medium |
| Body, list rows, buttons | 15 to 17 | Fira Sans Regular / Medium |
| Labels (upper case, +0.14 em tracking) | 12 | Fira Sans SemiBold |
| Hints | 13 | Fira Sans Regular |

### 3.3 Shape, spacing and motion

- Radius: 10 (rows), 14 (tabs, inner cards), 20 to 22 (panels), full (pills, round buttons).
- Spacing scale: 4, 8, 12, 16, 24, 32, 56, 96. Screen margins: 96 on Home and Pause, 32 on the map setup.
- Motion: fades and slides of 120 to 180 ms, ease-out. The selected menu word slides its accent bar in 120 ms. No motion at all when the OS or the game's "Reduce motion" option asks for it (new option, see 4.9). No looping animation anywhere in the menus.
- Attribution footer (D3): the full two-line data credit stays on every menu screen, as today. It is set in 12-unit `FAINT` text, centred, at most two lines, on the bottom scrim, 12 units from the bottom edge. Every layout reserves this band (about 40 units at 100 % UI scale) so nothing sits on top of it.

## 4. Screens

### 4.1 Home (C1)

Layout, left to right: scrim, wordmark top-left, three large menu words, a row of small links, the Continue card bottom-right, text links top-right.

- **Menu words:** Free flight, Training, Challenges. The selected one is full white with a 6 px accent bar to its left and a one-line description beside it ("Anywhere from Mumbai to Kochi", "2 of 3 lessons · next: Landing", "Best 742 of 1000"). The others are 45 % white.
- **Small links:** Saved flights, Controls, Options, in a row under the menu words.
- **Top right:** Handbook, Credits, Quit as plain text. Quit asks for a second press, as Pause does.
- **Continue card:** "Fly again" (filled, key R) with the last flight in one line, and "Next lesson" (key C) when a lesson has been flown. Hidden when there is no history, so a first-time player sees only the menu.
- **Backdrop:** the existing `menu_bg.jpg`, still, with the scrim (D4). No pan and no new image assets.
- **Footer:** the two-line data attribution under everything (D3, 3.3), with the key hints one line above it on the left.
- **Keys:** Up / Down or 1 to 3 choose, Enter opens, R and C use the shortcuts, Tab reaches the small links and the card, Esc does nothing on Home.

### 4.2 Free-flight setup: the map (C2)

The whole screen is the region map. A side panel (right, 470 units) holds the four tabs. A Fly bar runs along the bottom left. A readiness pill sits top-left with "Main menu" under it.

**Map** (new `SetupMap`, built from `MapView`, `MapTiles`, `MapFeatures`, as `RouteMap` already is):
- Opens fitted to the selected airport and its neighbours (about 80 nm across). Wheel and +/- zoom, drag pans, Home key refits.
- Shows satellite imagery dimmed, airports (names from `airport_cities.json`), and the departure ring. When a route is set, its legs in magenta, as on the Route step.
- Click an airport: it becomes the departure and the Where tab shows it. Hover shows its name and longest runway.
- Zoomed in close to the selected airport (under about 3 nm across), runways and stands are drawn from the same data as `airport_diagram.gd`, and clicking a stand or runway end picks it. Above that zoom the panel's lists do the picking.
- Air start: the start point and its approach line are drawn on the map (replaces the separate glide profile; the side view stays in the panel).

**Tabs** (keys 1 to 4; Ctrl+Tab / Ctrl+Shift+Tab or gamepad shoulder buttons switch tabs; each tab has a status dot from `SetupChecks.step_level`):

| Tab | Holds | Today's step |
|---|---|---|
| Where | Airport card (code, name, elevation, runways, stands), search box, start type chips (Runway, Stand, In the air), stand list or runway cards with crosswind, air-start height and distance, Route ("Add a route" opens the route editor in the map itself) | Airport & start, Route |
| Aircraft | Aircraft choice (C172, A320) with picture, call sign, fuel and payload with the weight bar, "Full specification", Livery as a "Paint" button that opens the livery editor as a sheet over the map | Aircraft, Livery |
| Conditions | Date and time with the day strip, weather presets, wind dial, visibility, cloud, pressure, live weather | Weather & time |
| Extras | Failures (armed list and "Arm a failure"), Recording | Failures, Recording |

**Attribution:** the two-line footer (3.3) runs under the Fly bar and the side panel across the full width; the map's own imagery credit is part of it, not a second line.

**Fly bar:** one sentence built from the setup ("Cessna 172S from Mumbai, stand Bay 1, at 18:00 with broken cloud and wind 270 at 8."). Each underlined part jumps to its tab. Then the Fly button: accent when ready, amber "Fly anyway" when `SetupChecks.worst` is bad, which then asks to confirm as today. Ctrl+Enter flies from anywhere.

**Readiness pill:** "Ready to fly" (green dot) or "2 things to check" (amber or red triangle). Clicking it lists the reasons; each jumps to its tab and field.

**Narrow screens and large UI scale:** below 1100 units of width (for example 1280x720 at 125 % and up), the panel takes the full width and the map moves behind a "Map" toggle in the panel header. Below 560 units of height the Fly bar shortens to the button and the readiness pill. Nothing scrolls sideways at any UI scale from 100 to 200 %.

### 4.3 Training and Challenges

Both use the same layout as the setup: the region map with the lessons or challenges pinned at their airports, and a side panel listing them.

- The list shows title, stars or best score, length and one line of what it teaches. Selecting one centres the map on it and shows "Where you start" on the map (fixes the open item that air starts are drawn off the edge of the small diagram).
- One filled button: "Start lesson" or "Start challenge". Keys: Up / Down, Enter, Esc back.

### 4.4 Saved flights, Options, Controls, Credits

These are full-screen sheets over the dimmed home backdrop: a title, a left tab rail (Options and Controls keep today's tabs), content in one centred column of at most 900 units. They use the same controls as today (`segmented.gd`, `switch_row.gd`, `slider_row.gd`), restyled. Saved flights show a card per save with a small map thumbnail drawn by `SetupMap` at the saved position.

### 4.5 Loading

The loading film stays. Text on it: the flight sentence from the Fly bar and a thin progress line at the bottom, nothing else.

### 4.6 In flight (C3)

- **Defaults (D5):** see 4.10. In short, the pill and subtitle coaching are the defaults for everyone; the full strip and the full card stay one key or one option away.
- **Data pill** (top centre, `GLASS_SOFT`): IAS, altitude and heading, plus vertical speed while it is beyond ±300 fpm and AGL below 1,000 ft ("61 kt · 2,370 ft · 274° · −470 fpm"). Options > Display: "Flight data: pill, full strip, off" (the full strip is today's `hud.gd`). H cycles pill, strip, off. Position and size still come from `ScreenLayout`.
- **Lesson coaching:** one subtitle line above the instrument panel, with step dots under it. The subtitle's height is taken from `ScreenLayout` and the aircraft's `panel.json`, so it never covers the panel in any camera. The full step list and the hint paragraph open with F3 (today's card) and stay open until closed. A new step's subtitle shows for at least 4 s and fades to 60 % once the step's condition is being held, so it never flickers.
- **Cues:** up to three short side cues on the left ("Glide path on", "Speed 4 kt slow") from the lesson's tracked values; the colour and a word both carry the state.
- **Challenge goal card:** the goal in one line at top left at the start, folding to a small pill after 6 s.
- **Notifications:** today's `Notifications`, restyled as pills under the data pill. Caution and warning keep their colours and add a symbol.
- **ATC:** the planned slim radio bar top-left plus message card (docs/ATC.md "The radio on screen"), drawn in the C style.
- **Results** (lesson, challenge, crash): a centred card over the blurred frame, with the score or stars in condensed type and one filled button (Try again or Next lesson).

### 4.7 Pause (C4)

The existing `pause_backdrop.gdshader` behind a large text menu: "Resume" as a 44-unit menu word, then the other items in 20-unit text in three groups (this flight: Weather & time, Save or load, Failures, Edit route; game: Options, Controls & keys, Checklists, Instant replay; leave: Restart flight, Main menu, Quit game). On the right: flying time, distance and fuel left, in condensed type. Selecting a page item opens that page as a sheet (4.4) over the backdrop. Keys and confirms stay as today.

### 4.8 Dialogs

"Fly anyway?", restart, quit and delete confirmations share one centred card: a title, one sentence of reason, Go back (focused) and the action.

### 4.9 New options

- Display > Flight data: pill, full strip, off.
- Training aids > Coaching: subtitles, card.
- Display > Reduce motion: off, on (also follows the OS where Godot reports it).

### 4.10 In-flight defaults (D5)

Chosen for the best experience for most players; every choice can be changed in Options and is remembered.

| Situation | Data | Coaching | Why |
|---|---|---|---|
| Free flight | Pill | none | The instrument panel already shows everything; the pill covers the outside views, where the panel is hidden |
| Training lesson | Pill | Subtitle and side cues | One instruction at a time is readable during a landing; the cues say on / off / how far in plain words, which is what the gauges were for |
| Challenge | Pill | Goal pill only | Challenges turn coaching off by design (CHALLENGES-PLAN.md) |
| Outside camera, any mode | Pill | as above | Same pill, so nothing jumps when the camera changes |
| Player chose strip or card before | as chosen | as chosen | A choice made in Options is never overridden by the new defaults |

The first time a player flies after the change, a notification says once: "Flight data is now a small pill. Press H for the full strip, F3 for the full lesson card." It is not shown again (`UserOptions.seen_hud_tip`).

## 5. Input and accessibility

- Every screen has a focus order test, as today (`test_focus_order`). The map is one focus stop: arrow keys pan, +/- zoom, Enter picks the airport under the centre cross, Tab leaves the map.
- Gamepad: left stick and d-pad move focus, right stick pans the map, triggers zoom, shoulders switch tabs, A confirm, B back, Start flies.
- Colour is never the only signal: dots, triangles and words go with it.
- Contrast: body text at least 7:1 and labels at least 4.5:1 on `GLASS`; text over photos only on scrims. Checked by an extended `test_menu_theme`.

## 6. Technical plan

### 6.1 Files

New files, each under 300 lines:

| File | Job |
|---|---|
| `ui/menu/scenic_theme.gd` | C tokens, fonts and style boxes (replaces `menu_theme.gd` after the switch; `MenuTheme` keeps its API and forwards during the change) |
| `ui/menu/scenic_home.gd` | Home layout, menu words, Continue card |
| `ui/menu/menu_word.gd` | The large selectable menu word (focus bar, description, key) |
| `ui/menu/setup_map.gd` | The map control: `MapView` + `MapTiles` + `MapFeatures`, airport pick, departure ring, route legs |
| `ui/menu/setup_map_airport.gd` | Close-zoom runways and stands on the map, and their hit tests (from `airport_map_math.gd`) |
| `ui/menu/setup_panel.gd` | Side panel with the four tabs and their status dots |
| `ui/menu/tab_where.gd`, `tab_aircraft.gd`, `tab_conditions.gd`, `tab_extras.gd` | Each tab, built from today's page parts |
| `ui/menu/fly_bar.gd` | Summary sentence with links, and the Fly button |
| `ui/menu/fly_sentence.gd` | Pure: setup to sentence and its link ranges (tested) |
| `ui/menu/ready_pill.gd` | Readiness pill and its reasons list |
| `ui/menu/sheet_frame.gd` | Full-screen sheet for Options, Controls, Saved flights, Credits |
| `ui/menu/lesson_map_page.gd` | Training and Challenges on the map |
| `ui/data_pill.gd` | In-flight data pill |
| `training/coach_subtitle.gd`, `training/coach_cues.gd` | Subtitle coaching and side cues |
| `ui/result_card.gd` | Shared lesson, challenge and crash result card |

Changed: `start_screen.gd` (routes to the new screens), `start_flow.gd` (tabs instead of steps; keeps `fly_requested` and the key map), `pause_menu.gd` and `pause_layout.gd` (C layout), `hud.gd` (pill or strip), `notifications.gd` (style only), `training_hud.gd` (subtitle or card), `options_page.gd` (new options), `flow_values.gd` (texts reused by the sentence).

Reused unchanged: `SetupChecks`, `WeightBalance`, `airport_search.gd`, `wind_dial.gd`, `day_strip.gd`, `stand_list.gd` data, `failures_logic.gd`, `saves_logic.gd`, `livery_*`, `route_*` logic.

Retired after the switch (with their tests moved or removed): `flow_rail.gd`, `flow_chips.gd`, `choice_card.gd`, `home_tile.gd`, `airport_diagram.gd` (its drawing moves into `setup_map_airport.gd`).

### 6.2 Rendering cost (rules 10, 24 to 27)

- **No live blur behind panels.** Godot has no cheap backdrop blur for a Control; a BackBufferCopy per panel costs a full-screen copy each frame. Panels use the flat `GLASS` fill instead. The only blur is the existing pause backdrop, which renders once over a frozen frame.
- **Pause blur on Low and Compatibility:** a plain dark tint, chosen by preset and renderer, never by vendor (rule 25). The shader keeps its `#if CURRENT_RENDERER` guard (rule 26).
- **Map:** `MapTiles` already streams on worker threads with 3 uploads a frame and a 220-texture cap (rule 3). The setup map shares the moving map's cache instead of a second one (rule 7). The map redraws only when the view, the hover or the selection changes, not every frame.
- **In flight:** the pill and subtitle update at 30 Hz through `core/tick_rate.gd` (rule 11) and only rewrite a label when its text changed.
- **Memory:** the condensed font adds about 480 KB. No other new assets.

### 6.3 Data and saves

- `Session.setup` keys do not change. The tab a value lives on is a UI matter only.
- `UserOptions` gains `flight_data_style` (default "pill"), `coaching_style` (default "subtitle"), `reduce_motion` (default off) and `seen_hud_tip`, each with a default, so old `user://` files load. If today's H-key state or bar layout is saved (`ScreenLayout`, `user://ui.cfg`), it maps to "strip" or "off" so nobody's choice is lost; check this in C7.
- `start_mode` (last home choice) keeps its values.

## 7. Phases

Each phase ends with the full suite (`tools/test_all.sh`), Low (Mobile), High (Forward+) and Compatibility screenshots reviewed by a person, the docs and handbook updated, and the screenshots deleted after review (rule 41).

| Phase | Work | Tests added or changed | Done when |
|---|---|---|---|
| C0 Theme and font | Fira Sans Condensed with licence steps; `scenic_theme.gd` tokens; `MenuTheme` forwards | `test_menu_theme` (tokens, contrast), `test_font_glyphs` (condensed face) | Old screens render unchanged with the new theme module |
| C1 Home | `scenic_home.gd`, `menu_word.gd`, Continue card, quiet links, two-line attribution footer | `test_home_shortcuts`, `test_focus_order` (home), `test_ui_scale` (home fits 1280x720 at 200 %) | Home matches C1 at 100, 150 and 200 % |
| C2 Map | `setup_map.gd`, `setup_map_airport.gd`; airport pick and close-zoom stand pick | `test_setup_map` (fit, pick, hit tests, shared tile cache), `test_airport_map` moved | Picking any of the region's airports and stands on the map works with mouse, keys and gamepad |
| C3 Tabs and Fly bar | Four tabs, readiness pill, `fly_sentence.gd`, narrow-screen layout | `test_flow_chrome` replaced by `test_setup_tabs`, `test_fly_sentence`, `test_flow_reasons`, `test_real_flight_start`, `test_menu` | Every setup from today's flow can be made; `last_flight.json` from today loads |
| C4 Training and Challenges | `lesson_map_page.gd` for both | `test_training_page`, `test_challenges_page` | Every lesson and challenge starts from the new page |
| C5 Sheets | Options, Controls, Saved flights, Credits in `sheet_frame.gd`; new options | `test_menu_tabs`, `test_saves_page`, `test_controls_filter`, options tests | All sheets fit 1280x720 at 150 % without sideways scrolling |
| C6 Pause and results | Pause layout, `result_card.gd`, dialogs | Pause page tests, `test_fly_confirm`, result card tests | Pause matches C4; restart and quit confirms work |
| C7 In flight | `data_pill.gd`, coaching subtitle and cues, notification and ATC style | HUD tests, a structure test that the subtitle sits above the panel for each aircraft and camera, tick-rate declaration | Lessons and challenges fly with subtitles; nothing covers the panel, day or night |
| C8 Polish | Motion and Reduce motion, README and handbook images, e2e `tools/e2e.sh <run> menu`, retire old files | Full suite, e2e menu sweep | All screens match the mock-ups; old chrome removed |

Estimate: about 3 to 4 weeks of focused work. C2 and C3 are the largest. Phases C5 to C7 can run in parallel once C0 lands.

## 8. Checks on every graphics form and chip (rule 24)

Run at least: Low (Mobile), High (Forward+), Compatibility; 100, 150 and 200 % UI scale at 1280x720 and 1920x1080; cockpit and outside cameras; day and night. What the plan relies on to hold elsewhere: no blur except the existing pause pass, flat panels, no vendor checks, no new shaders beyond the guarded backdrop. Expected not testable here: Windows and Linux font rendering, Direct3D 12, an integrated GPU, a 2 GB card; each will be listed in the phase notes.

## 9. Risks

| Risk | Mitigation |
|---|---|
| Large type does not fit at 200 % UI scale | Menu words scale with a cap; narrow layout in 4.2; `test_ui_scale` per screen |
| The map is slow on low-end machines | Shared tile cache, redraw on change only, coarse tiles preloaded; measure with `tests/debug_perf.tscn` before and after C2 |
| Text over photos becomes unreadable on bright backdrops | Scrims are part of every layout; contrast test against the brightest backdrop crop |
| New players miss the guided order | Tabs show status dots; the readiness pill names what is missing; defaults always fly |
| Subtitles cover the panel on some aircraft or cameras | Height comes from `panel.json` and `ScreenLayout`; structure test per aircraft and camera |
| Setup regressions break saved flights | Keys unchanged; keep the save guard test; load a `last_flight.json` from today in `test_real_flight_start` |
| Files grow past 300 lines | One job per file as listed in 6.1; split early |

## 10. Decisions (2026-12-06)

- **D1 Accent:** the lighter `#7CC8FF`, everywhere (3.1).
- **D2 Font:** add Fira Sans Condensed SemiBold for the large words, codes and big numbers (3.2).
- **D3 Attribution:** keep the full two-line data credit on every menu screen, restyled as a quiet footer with reserved space (3.3, 4.1, 4.2).
- **D4 Home backdrop:** a still image, the existing `menu_bg.jpg` (4.1).
- **D5 In-flight defaults:** left to the best UX: the pill and subtitle coaching by default, the full strip and card one key away, earlier choices kept (4.10).
