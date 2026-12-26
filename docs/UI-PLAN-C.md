# UI redesign, version C: Scenic map

Status: C0 to C8 are built. Current behaviour: USAGE "Start screen" and "Start screen code". Since 2026-12-16 the Free-flight tabs are numbered steps with Back and Next. Not done: README and handbook pictures of the new screens. The planned files `scenic_home.gd`, `tab_*.gd` and `coach_cues.gd` were not used.

The rest of this section is the build log, with what was checked and where.

Plan approved with decisions D1 to D5 (section 10, 2026-12-06). **C0 done** (theme module and condensed font). **C1 built** (home screen) and **C2 built** (setup map control, not on screen until C3), both checked in windowed screenshots on Mobile, Forward+ and Compatibility (1280x720 and 1920x1080). **C3 done** (C3a to C3e: Free flight is the map with four tabs; the step-by-step setup is retired). **C4 built** (Training and Challenges on the map). **C5 built** (sheets). **C6 built** (pause, confirms and result cards). C4 to C6 checked in windowed screenshots (`tests/debug_ui_walk.tscn`, now with challenges, the Credits sheet, the pause question and the result cards) on Mobile, Forward+ and Compatibility at 1280x720 and 1920x1080, UI scale 100 %; the layout audit found nothing. Fixed after review, each with a test that fails on the old layout: the start bar of Training and Challenges was an empty box running off the bottom (a wrapping label measured at no width), a runway start showed only half the runway (the map now ends at the panel, and a runway start frames the whole runway), choosing an item left the old card lit, the pause menu scrolled at 720 and hid Quit game, and the sheets ran a few units under the attribution line. Seen and left: the Credits sheet shows CREDITS.md as plain text with its Markdown marks (as the F12 overlay does); imagery shows coarse for a moment after a lesson is chosen while finer tiles load. **C7 and C8 built** (below). **Dialog round (2026-12-08)**, from the design canvas: results option C "Lower third" (`ui/result_band.gd`), loading option 2 "Briefing card" (`ui/loader_briefing.gd`) and controls option A "Quiet rows" (`ui/menu/control_style.gd`) are built; the question dialogs are built in option B "Badge header" (`ui/dialog_icon.gd`, `ui/confirm_card.gd`: badge, centred title, stacked buttons with the Esc hint; the user chose B "for now", C and D stay on the canvas); the touchdown note is not chosen yet.

- **Scenery by region (built 2026-12-16, packaged games only; docs/USAGE.md "Scenery in a package"):** a wider card in the confirm-card style for the first start (`scenery_first_card.gd`: rows with ticks, `coast_map.gd`), the download symbol with its size at the right of an airport in the drop-down, its list and on the map (`region_mark.gd`), "Get Kerala" in place of Fly, "Needs …" as a challenge's chip, a card before a flight (`scenery_gate.gd`, `scenery_get_card.gd`) and Options > Scenery (`scenery_tab.gd`). `ConfirmCard.extra_text` gives a confirm card a second action. Checked on Mobile, Forward+ and Compatibility.

- **After review (before C7):** the Credits sheet draws CREDITS.md's Markdown (`markdown_bbcode.gd`: headings, bold, code, links, bullets; brackets escaped) instead of printing the marks. The Training and Challenges screen asks the shared imagery cache for every item's framing as it opens (`MapTiles.prefetch`, `SetupMap.prefetch`, `LessonMapPage.prefetch_all`; the chosen item first, at most 40 new tiles each, on worker threads), so choosing another item shows sharp imagery at once instead of the coarse fallback.
- **C7 (built):** in flight, `ui/data_pill.gd` is the default flight data (UserOptions `flight_data_style` Pill / Strip / Off; H cycles them and keeps the choice; a player who had "bar at start" off gets Off; the Screen layout tab's switch became the Flight data choice). `hud.gd` updates at 30 Hz through TickRate and rewrites a label only when its text changed (before: every frame). Lessons coach with subtitles by default (`training/coach_subtitle.gd`, UserOptions `coaching_style` Subtitles / Card in Training aids): one line at the top under the flight data in every view (the plan's "above the instrument panel" covered the aircraft in the chase view in the screenshot review; a 2D panel piece up there pushes it below), step dots, and up to three side cues from the step's gauges in colour and words. F4 (now reserved) shows the full card in a lesson; F3 stays the performance overlay. A challenge shows neither. The first flight says once that the data is now a pill (`seen_hud_tip`). Notifications take the menu glass and add ▲ to cautions and warnings. Not done here: the challenge goal stays a toast (it already fades), and the ATC radio bar and card wait for ATC A2 (docs/ATC.md "The radio on screen"). The fade to 60 % of a held step was left out: the subtitle only changes with the step, so it does not flicker. Tests `test_coaching.gd`.
- **C8 (built):** `ui/motion.gd`: screens, Free-flight tabs, pause pages, confirm cards and result cards fade in over 0.15 s (rising 8 units when not in a container); Options > Display > Reduce motion shows them at once (Godot does not report the system's own setting). `page_frame.gd` retired (`SheetFrame.make_page` builds the setup pages). E2e menu sweep (`tools/e2e.sh <run> menu`, windowed) run on 2026-12-16: 40 of 40 checks pass; it found an empty gap under the Live weather switches (empty note lines kept their height) and, in the candidate shots, a full-height loading card over the top bar at 1080; both fixed with tests. `tests/debug_ui_walk.tscn` now flies a scratch pilot, so the player's name never shows in a shot. Not done: README and handbook pictures of the new screens (candidates taken; they need a person to pick).

- **C6 (built):** the pause screen is "Paused" and its context line, a large text menu (Resume as a 44-unit condensed word; This flight, Game and Leave in 20-unit text with faint hotkeys and an accent bar on the focused item; `pause_layout.gd`, `pause_pages.gd ITEMS` with `{"group"}` entries) and the flight's numbers on the right in condensed type, flight time and fuel left first (`pause_summary.gd`; fuel in the aircraft's `payload.fuel_unit`). A page opens as a sheet over the backdrop with "◀ Back"; moving the focus down the menu no longer opens pages. Distance flown is not shown: nothing measures it yet. One confirmation card, `ui/confirm_card.gd` (`ConfirmCard.ask`): title in condensed type, one sentence, Go back focused, the action filled in the card's tone; `FlyConfirm` now extends it, and the pause screen's Restart flight, Main menu and Quit game ask with it instead of "click again". Saved-flight Delete keeps its inline "Yes, delete / Keep it" for now. Result cards share `ui/result_card.gd`: the lesson result and "not completed" card, the challenge report (through the lesson HUD's card, title and buttons) and the crash card, each with exactly one filled button (Next lesson when there is one, else Try again; Restart on a crash). Results are dimmed, not blurred: the flight keeps running behind them (Keep flying), so a blur would cost a screen copy every frame. Tests: `test_result_card.gd` (new), `test_pause_screen.gd` (groups, sheets, confirm, fuel).

- **C5 (built):** `sheet_frame.gd` (`SheetFrame`) holds Saved flights, Controls, Options and the new Credits sheet (`credits_page.gd`, opened by the top bar's Credits link; F12 stays the overlay): the dimmed home backdrop, "◀ Main menu" top left (last in the Tab ring), title and one line, the page in a centred glass column of at most 1,100 units (Options' 190-unit rail plus about 880 of content) that scrolls only up and down. `page_frame.gd` frames no screen now (its `make_page` still builds the setup pages). Done-when checked structurally: every sheet and every Options and Controls tab needs no more than the column gives at 1280x720 and 150 % (`test_sheet_frame.gd`). Left for later, on purpose: the three new options (flight data style, coaching style, reduce motion) come with the features they switch in C7 and C8, so no option is shown that does nothing; the saved-flight map thumbnail needs a saved position, which saves do not record yet (the screenshot thumbnail stays). The pages' own controls keep today's style; restyling them is C8 polish.

- **C4 (built):** `lesson_map_page.gd` hosts either page on the region map: a numbered amber pin per airport (`SetupMap.pins`, `SetupMapDraw.draw_pins`; hidden at close zoom), the page as one narrow column in the right panel (`training_page.gd` and `challenges_page.gd` now extend VBoxContainer: list, then the chosen item; the small `AirportDiagram` is gone from both), the start bar bottom left with Start lesson / Start challenge, "◀ Main menu" top left. Choosing an item frames its start in the part of the map the panel leaves free (`LessonMap.view_of`: close in for a runway start, kept under `SetupMapAirport.CLOSE_NM` so the runway idents draw; start, dashed track and threshold with 2 nm to spare for an air start), which fixes the air starts drawn off the edge of the small diagram. Changing the help level keeps the pilot's pan. A click on a pinned airport chooses its first item; a focused card is the chosen one (Up / Down walk the list), Enter on it or Ctrl+Enter starts. Below 1,100 units the panel takes the width and the map is hidden (no Map toggle yet, unlike Free flight). `LessonMap.apply` (diagram) was replaced by `view_of`, `pins`, `first_at`. `airport_diagram.gd` now serves only the airport page's wide layout. Tests: `test_lesson_map_page.gd` (new), `test_training_page.gd` (framing and pins instead of the diagram), `test_challenges_page.gd`, `test_menu`, `test_focus_order` (Challenges added to the single-page rings), `e2e_menu.gd`.

C3 slices (the stepper stayed the default until C3e, so its tests kept passing while the new setup grew beside it):
- **C3a (done):** `scenic_flow.gd` (map + panel + pill + Fly bar), `setup_panel.gd` (four tabs with marks), `ready_pill.gd`, `fly_bar.gd`, `fly_sentence.gd`; Where is the airport page in map mode (`airport_page.gd map_mode`, `map_state()`), so map and panel picks end in the same calls. The other tabs show today's wide pages in a wider panel for now. Narrow screens: the panel takes the width, Map shows the map, Esc brings the panel back. Tests: `test_fly_sentence.gd`, `test_scenic_flow.gd`. Screenshots: `tests/debug_scenic_flow.tscn`.
- **C3b (done):** Aircraft tab narrow: `aircraft_page.gd narrow` stacks the fuel-and-payload column under the aircraft (chips, picture, key figures, Full specification, registration), with shorter slider labels and a fixed-height W&B chart; the livery editor is `livery_sheet.gd`, a sheet over the dimmed setup opened by the tab's "Livery  Factory  [Paint]" row and closed by Done or Esc (tab keys wait while it is open). The panel is 500 units wide (two aircraft chips side by side). Checked on Mobile, Forward+ and Compatibility at 1280x720 and 1920x1080; nothing to fix. The first windowed launch of a batch (Mobile both times) stalled behind other windows until the timeout; on its own it ran normally.
- **C3c (done):** Conditions tab narrow: `conditions_page.gd narrow` stacks Weather, Time of day and Wind, and the Sky / Air / More columns behind "More weather" (its long label is cut, the tooltip has it whole). Checked on Mobile, Forward+ and Compatibility at 1280x720 and 1920x1080; nothing to fix. Left as is: the live-weather block keeps an empty status line until live weather is on. Windowed screenshot batches stalled again for several launches (not only the first); each one run on its own was normal.
- **C3d (done):** Extras tab narrow (`failures_page.gd` and `recording_page.gd` `narrow`: their columns stack, each scroll area with a height of its own). The route moved to the Where tab: `route_row.gd` ("Route  No route  [Plan a route]" under the airport) swaps the airport page for the route page (`route_page.gd narrow` with an `external_map`; `route_controls.gd` rows wrap) and puts the screen's own RouteMap in the setup map's place, ending above the Fly bar; the pill and Main menu step aside while it is open, Esc or Back to start closes it. The setup map draws the planned route in magenta (`SetupMap.route_legs`). Route problems mark the Where tab and the pill sends them there. One imagery cache for both start-screen maps (`MapTiles.acquire()` / `release()`), and `MapTiles.process()` uploads once per frame however many maps call it (`process(true)` forces, for wait_all); the in-flight moving map and mini map, which already shared one cache, now upload at most MAX_UPLOADS per frame between them instead of twice that. Tests: `test_scenic_flow.gd` (Extras narrow, route editing), `test_map_tiles_shared.gd`. Screenshot review: fixed the route map's scale bar under the Fly bar and the departure under the pill. Found on the way: the single-process test runner skips a suite that fails to compile and still reports "all passed" (the parallel runner lists it as unloadable); not changed here.
- **C3e (done):** the map-and-tabs setup is the only Free-flight setup (`--scenic-setup` is gone). Retired `start_flow.gd`, `flow_rail.gd`, `flow_chips.gd`, `status_dot.gd` and `test_flow_chrome.gd`. `airport_diagram.gd` stays: Training and Challenges still draw "Where you start" with it (until C4), and the airport page keeps its wide layout for its own tests. Moved to the tabs: `test_menu` (four tabs, keys, Fly everywhere, page tests by key), `test_menu_order` (tab order, the airport page follows the Aircraft tab), `test_flow_reasons` (now the pill's reasons), `test_route_page` (route planned from Where), `test_fly_confirm`, `test_focus_order` (a complete ring per tab, tabs before page before Fly; route editing), `e2e_menu.gd`, and the debug scenes (`show_page(key)` and `fly_btn` on `scenic_flow.gd` stand in for the stepper's `show_step(i)` and `fly_btn`). The start screen takes a share of the imagery cache on Home (`start_screen.gd map_tiles`): half a second after opening Free flight the map shows as much imagery as three seconds later (before, it was still filling in at three seconds). Still to check: at 1280x720 parts of the map around VABB stay plain sea colour in both shots; likely no imagery there at that zoom, not loading. Full suite 1745/1745 (fewer than C3a's 1754: the rail and chip tests went with their files).

C3a screenshot review (Apple M5 Max only): fixed the Fly bar (its wrapped sentence measured itself before it had a width and filled half the screen; it now has a fixed height), the pill's reasons opening under "Main menu" (Main menu now sits above the pill), the scale bar under the Fly bar, and the map's airport codes showing through the panel (panels over the map are solid, `ScenicTheme.GLASS_MAP`). Windowed runs that sit behind other windows sometimes draw nothing until a timeout (seen twice, on Mobile and Compatibility); reruns were normal.

Screenshot review (2026-12-06, Apple M5 Max only): Home and the map look the same on all three renderers. Fixed after the review: the key hint ran into the credit line (it now sits under the links), and the selected airport's ring covered a neighbour's code (codes now move aside). The first Compatibility map run hung with no frame; the rerun finished normally, so it was probably the window stalling behind other windows, not confirmed. Not run: UI scale above 100 %, Windows, Linux, a non-Apple GPU.

C2 notes: the map is `setup_map.gd` with `setup_map_airport.gd` (close zoom) and `setup_map_draw.gd` (drawing). It still makes its own `MapTiles`, as the Route step's map does; when C3 puts the route editor on this map, the two should share one tile cache (rule 7). Gamepad axes are handled in `_gui_input`; whether Godot routes joypad motion to the focused control on every platform is not verified yet (check in C3 with a pad).

C1 notes: the home screen kept its file name (`home_screen.gd`, not `scenic_home.gd`) so the start screen and the tests keep one path; `menu_word.gd`, `home_continue.gd` and `home_scrim.gd` are new, and `choice_card.gd`, `home_tile.gd` and `menu_glyphs.gd` are retired. The lesson star row moved off Home (the Training page shows the stars). The home shade is darker than the mock-up (85 % at the left, 70 % at the middle) so the word's line stays at least 4.5:1 over a white sky. The other pages still use `MenuTheme` and the old accent until their phases.

C0 notes: two tokens moved from the mock-up so the contrast rules hold with a white sky behind a panel: `FAINT` is `#8F9BAB` (was `#8995A4`, 4.48:1) and `GLASS_SOFT` is 65 % opaque (was 55 %, about 4:1 for pill text). Values live in `ui/menu/scenic_theme.gd`; `tests/test_scenic_theme.gd` checks them.
Mock-ups: `docs/ui-rework/v2/index.html` (local, gitignored), section "C · Scenic map", screens C1 to C4.
Standing rules: CLAUDE.md (performance rules 1 to 42) and [UI-IMPLEMENTATION-PLAN.md](UI-IMPLEMENTATION-PLAN.md) (the start screen this replaced).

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
| `FAINT` | `#8F9BAB` | Labels, hints (at least 4.5:1 on `GLASS`, even over a white sky) |
| `GLASS` | `rgba(10,14,20,.86)` | Side panel, Fly bar, cards. Flat fill, no live blur (see 6.2) |
| `GLASS_SOFT` | `rgba(10,14,20,.65)` | Small floating pills over the scene (pill text at least 4.5:1 over a white sky) |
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

- **Menu words:** Free flight, Training, Challenges. The selected one is full white with a 6 px accent bar to its left and a one-line description beside it ("Pick an airport, an aircraft and the weather", "2 of 3 lessons · next: Landing", "Best 742 of 1000"). The others are 45 % white.
- **Buttons under the words:** Saved flights, Controls, Options, in a row under the menu words. Since 2026-12-18 they are outlined pills (as "Next lesson") and, with the key hint, start where the words' text starts; as plain text links they did not look clickable.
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

"Fly anyway?", restart, quit and delete confirmations share one centred card: a title, one sentence of reason, Go back (focused) and the action. Since 2026-12-08 (dialogs option B) the card has an icon badge on top and the buttons stacked full width, the action first.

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
