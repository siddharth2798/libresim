# libresim: project status

What is done, what is open and what is next. How things work is in [USAGE.md](USAGE.md); each plan is in `docs/`. Add a line here when a milestone lands, and move an item out of "Open" when it is settled.

State on 2026-12-26: the latest public release is 0.4.1 (2026-12-20). The next is 0.5.0; 0.4.2 was prepared but never released, and its changes are part of 0.5.0. The notes ([releases/0.5.0.md](releases/0.5.0.md)) and the five scenery packs are ready; the release is not drafted yet. The packs were made again on 2026-12-25 from maps rebuilt after pull request 64, so they hold the AIP obstacles with their red lights (`obstacles.json`), the Leh building heights and the landing Ts.

## Done

### Aircraft
- **Cessna 172S:** JSBSim aerodynamics in our own 6-DOF model, clickable cockpit, systems, failures, damage. Compared with JSBSim in [FDM-VS-FLIGHTGEAR.md](FDM-VS-FLIGHTGEAR.md) and with the book in [knowledge/aircraft/FINDINGS.md](knowledge/aircraft/FINDINGS.md).
  - December 2026 corrections: drag and propeller thrust (Vx / Vy 62 / 74 KIAS, top speed 126.4 KTAS), sea-level climb 742 ft/min (book 730), 8,000 ft climb 411 ft/min (book 405), power at altitude 76 % (book 77 %), glide 9.1 with the propeller windmilling, cruise fuel flow within about 5 %, airspeed calibration per flap setting, empty weight 1,663 lb, 12.75 Ah battery, stepped tachometer green arc.
  - 2026-12-25: the outside model was rebuilt in finer detail from Cessna's published dimensions (45,493 to 125,968 triangles). A second audit ([FINDINGS_c172_2.md](knowledge/aircraft/FINDINGS_c172_2.md)) added warning lights, a second vacuum pump, starter limits and emergency checklists, and corrected electrical loads, wheel track and checklists.
  - 2026-12-26: the model is turned 5.2° to stand level on the flight model, its span is the published 11.00 m, and at rest the propeller clears the ground by the book's 0.29 m on longer gear legs. The panel follows the manual: engine dials and clock on the left, tachometer below the vertical speed indicator, compass on the glareshield. The 16 printed circuit breakers can be clicked, cut their circuits, and trip on a short circuit or an overvoltage, with Cessna's published ratings; a replay shows them as they were. The wing has the 172's incidence and washout (+1.5° inboard, 3°37′ of washout to the tip, Cessna's repair manual; drawn 3.7 to 4.4° all the way out before).
  - Kept on purpose: 2,778 RPM at full throttle in level flight at sea level (red line 2,700), and idle at 592 RPM.
- **Cessna 208B Grand Caravan EX:** own model and cockpit, G1000 panel, GFC 700 autopilot, turboprop engine, alerts, failures, checklists, six lessons. Flaps UP / 15° / 30°, VFE 150 / 125 KIAS. [C208-DATA.md](C208-DATA.md), [C208-AUTOPILOT.md](C208-AUTOPILOT.md).
  - 2026-12-25: the outside model was rebuilt from Textron's published dimensions (about 56,000 to 139,927 triangles; wheelbase, tail and propeller sizes, single exhaust, doors and windows). A second audit ([FINDINGS_c208_2.md](knowledge/aircraft/FINDINGS_c208_2.md)) corrected the glide (13.0 : 1), oil temperature, separator loss, fuel reservoir, false FUEL SELECT OFF alarm, air start, weak-battery start and standby alternator, and added rudder trim and emergency checklists.
  - 2026-12-26: aileron trim, cabin bleed heat (costs 65 to 80 ft-lb; a start with it on is hot; its knob slides out of the panel), the starter dropping out at 46 % Ng, and idle fuel flow of 130 / 140 lb/h (LOW / HIGH IDLE; estimates between the book's start and climb figures).
- **A320:** fly-by-wire laws, autoflight and autoland, displays, MCDU route, overhead with working electrical and light switches, cockpit callouts (on a Mac in American Reed's voice, each call with its own pitch, speed and loudness) and warning tones. State and limits: [A320-STATUS.md](A320-STATUS.md), [A320-CALLOUTS.md](A320-CALLOUTS.md), [A320-FCU-REFERENCE.md](A320-FCU-REFERENCE.md). Development is paused.
  - 2026-12-25: a ram air turbine and emergency generator take over when both main AC buses die above 100 kt (`tests/test_airliner_rat.gd`). Clean Vls is 204 kt at 68.6 t, as recorded on a real A320 (was 198), with clean CLmax and alpha protection retuned.
  - 2026-12-25: hydraulic failures armed in F9 change the control law (green with blue or yellow: alternate; blue with yellow: still normal; all three: direct), and the autopilot disconnects with any two lost (`tests/test_fbw_a320_systems.gd`). Air data failures now work (`tests/test_air_data_failures.gd`), and the PFD and E/WD show the active law (`tests/test_law_display.gd`).
  - 2026-12-25: high-detail exterior (640.4k triangles, real cabin windows and door gaps, window shades, gear lines and brakes, sharp signs, rivets, wear in four strengths, 8K paint on Ultra and Max, setting "Aircraft textures"; USAGE "High-detail A320 exterior" and "A320 paint"). Engines and thrust line at the published spacing. Still open: the bulk cargo door is not modelled; pipe routes, placard places and the cargo hinge covers are estimates.
- **Ground handling, all aircraft (2026-12-12 to 12-20):** sticking friction at standstill, a separate parking brake input, reverse that fades with speed, struts that work on sloping runways, ground effect from the wing's height, A320 main-leg damping (touchdown peak 1.56 g at 274 ft/min).
- **Liveries:** region colours, pictures up to a whole side or fin, twelve ready-made designs, registration from the call sign (USAGE "Aircraft data: livery").
- **Sound:** all aircraft sounds are data in `aircraft.json`, with distance and Doppler; airport vehicles, jetways, thunder, menu and loading music (USAGE "Model, cockpit, lights and audio").

### World
- **Scenery:** six downloads by state, each state in one only: Maharashtra (the starter), Goa, Karnataka, Kerala and Lakshadweep (with Kanyakumari in Tamil Nadu), and the add-ons Ladakh (Leh) and Gujarat with Daman and Diu.
  - 2026-12-26: Gujarat with Daman and Diu (12 airports), Thiruvananthapuram and Agatti are phase 1 of the India maps ([WORLD-PLAN.md](WORLD-PLAN.md)): AIP runways, lights and obstacles, 71 more landmarks, 13 airports' terminals, Google Open Buildings outlines where OSM is thin, magnetic variation from WMM2025. Nobody has flown at them in the running game yet except round Agatti, and the Gujarat pack is held back (Known gaps, VARK): 0.5.0 goes out without it, as the owner decided on 2026-12-26. The other five packs are on GitHub since 2026-12-26 (`packaging/scenery.json`); players get them with the next version. Generated parking no longer stands beyond a runway's end (14 spots at Belagavi did). All 14 have their rule sheet and their wall. Agatti has its coconut palms up to the runway's surroundings as AAI surveyed them, low island houses and six jetties. Research for all 105 planned airports is in [research/india](research/india/FORMAT.md). Built by `./run.sh`, which redoes a step only when the content it was made from changed ([RUN-SH.md](RUN-SH.md)).
  - 2026-12-29: inland Karnataka is built and joins the Karnataka pack: Bengaluru (Kempegowda, HAL, Yelahanka, Jakkur), Mysuru, Hubballi and Kalaburagi, with the sights at Hampi, Badami, Pattadakal and Vijayapura. AIP runways, lights and obstacles, 33 more landmarks (most heights are estimates), six terminals, walls from photos, two new building looks, and Google Open Buildings where OSM is thin. Central Bengaluru's tiles are drawn in cells (BUILDINGS-PLAN "Very dense tiles"). Not in yet: Vijayapura's new airport (built, not open: the DGCA inspects it on 5 and 6 January 2027), of which only the pavement is there; Bengaluru's coded SIDs and STARs, Hubballi's new terminal (not in OSM), and Bidar and Vidyanagar, which have an AIP page. Nobody has flown there in the running game yet, and frame rates over Bengaluru are counted, not timed. The Karnataka and Maharashtra packs are on GitHub (2026-12-29); players get them with the next version.
- **One ground (2026-12-17):** field relief is in the height tiles, so the flight model and the picture use the same surface.
- **Buildings:** classes, roofs and massing from OSM, with thirteen regional looks ([BUILDINGS-PLAN.md](BUILDINGS-PLAN.md)). Islands in lakes and backwaters are land (2026-12-16).
- **Airports:** stands, taxi routes, follow-me, pushback, ramp crew, jetways, terminals ([TERMINALS.md](TERMINALS.md)). Runways, declared distances, one-way use, lights, PAPI, landing Ts and windsocks follow the eAIP; its AD 2.10 obstacles are in the building tiles. Findings: [knowledge/airports/](knowledge/airports/).
- **Airport rules (2026-12-26):** one rule book for every Indian aerodrome, strip and helipad ([india_all_aerodromes.md](knowledge/airports/india_all_aerodromes.md)), the AIP's facts for 136 aerodromes, and a sheet for each of the 43 built ones (Rajkot's old airport has none yet), checked by `tools/airport_rules.py`. The sheets show what is missing: no patrol roads, perimeter lights or fire stations, and generated buildings beside IN- strips have no height cap.
- **Perimeter walls (2026-12-26, seven more in inland Karnataka 2026-12-29):** 40 airports have their wall, or at Hadapsar and Agatti a fence, along the mapped boundary, with gaps at roads. They are solid. 37 have their own look from pictures (dated, except Mopa's; Mumbai's stone, Kannur's red with white piers, red and white panels in turn at Ahmedabad, Hirasar, Kandla, Keshod and Porbandar); Karad and Kolhapur have the law's wall, and Agatti a plain fence, as an estimate, for want of a picture. Parts with no surveyed point or mapped barrier behind them are estimates; the sheets give the metres. The walls are closed: no holes beside aprons, none inside a building, a gate at every road (fixed after the first look at Kannur in the game). Two runway ends at NDA Khadakwasla stay open, because no wall is visible there. The other airports have not been seen on screen yet.
- **Weather:** volumetric cloud with cumulonimbus towers, icing, turbulence, snow line, opt-in live weather ([LIVE-WEATHER-PLAN.md](LIVE-WEATHER-PLAN.md)). Cloud base is a height above the departure airport. The altimeter has temperature error.
- **Navigation:** VOR, ILS, DME, ADF, GPS, routes, SIDs and STARs. Directions shown or spoken are magnetic at the aircraft or station (USAGE "North references").
- **Graphics:** plan steps G0 to G9, apart from the parts each step lists as not done ([GRAPHICS-PLAN.md](GRAPHICS-PLAN.md)). Shaders compile while the menu is open. Motion blur tells the aircraft from the ground by position (2026-12-25).

### ATC
- **A1 and A2 ([ATC.md](ATC.md)):** ground, tower and ATIS with Indian phraseology, an airline profile, MAYDAY / PAN PAN and squawks 7500 / 7600 / 7700, and one to four light aircraft in the circuit at smaller airports, which the tower sequences with the player.

### Learning and scoring
- **Lessons:** seven for the C172 and six for the Caravan. Lessons 1 to 4 teach the controls, the dials, level flight and turns from zero ([BEGINNER-PLAN.md](BEGINNER-PLAN.md)). An opening story and a start-screen tour lead to lesson 1.
- **Challenges:** six, scored out of 1,000. A broken rule costs marks; only a crash or a gear failure gives no score (USAGE "Challenges").
- **Pilots:** profiles, logbook, leaderboard and a flight log per flight (`tools/flightlog.py`).

### App
- **Start screen:** home, then a map with four numbered steps (Where, Aircraft, Conditions, Extras) and Back / Next ([UI-PLAN-C.md](UI-PLAN-C.md), USAGE "Start screen").
- **Flight tools:** saved flights, replay, session recording, joystick and Captain Pack support, key rebinding, UI scale 100 to 200 %.
- **Fast time (2026-12-26):** 1×, 2×, 3×, 5× in the air with an unchanged physics step; back to 1× by itself when the pilot is needed (USAGE "Fast time").
- **Scenery by region:** the first start needs Maharashtra only (1.1 GB); the rest is downloaded when wanted or brought as files (USAGE "Scenery in a package").
- **Updates:** asked once, signed release list, swap with roll back on macOS and Linux (USAGE "Updates").
- **Releases:** GitHub tests, builds and drafts for Linux and macOS; the owner signs and publishes (USAGE "Making a release").
- **Fedora (2026-12-26):** a package of its own (`.rpm`) is made with every release and updated with one `dnf` command that the update card shows; `run.sh`, `launch.sh` and the voice note know Fedora's packages and terminals (USAGE "Making a release", "Fedora package"). First published with 0.5.0 (2026-12-26); GitHub built it, installed it in a clean Fedora container and started it there.
- **Security audit (2026-12-20):** USAGE "Where your files are", `tests/test_security.gd`.

### Tests
- 2026-12-26, shorter test runs: `tools/test_all.sh --changed` before a commit, the full suite once before a merge. The full run took 144 to 170 s instead of 282 s (measured on Apple M4 only), because the four logged flights run side by side; runs in several checkouts queue, and code that already passed is not run again (USAGE "Automated tests"). It passed 2,720 of 2,720.
- The full suite passed 2,479 of 2,479 on 2026-12-25 (commit 69acd76). CI runs it on Linux x86_64 without the tests that need `data/`.
- On 2026-12-26 GitHub's test steps passed in a clean checkout of 3e1c9f8 without `data/`: 33 of 33 Python test files and 2,396 of 2,396 game tests. Run on a Mac, not on Linux.
- Known failure where `data/` was built before the west coast merge (905e632): `test_every_airport_is_in_the_region_a_player_expects` says "VASU is in ''", because that data has no Gujarat airports. Seen on 2026-12-26 (2,591 of 2,592 passed with `--changed`); a rebuild of `data/` should settle it.
- End-to-end re-run on 2026-12-25 (`tools/e2e.sh`): 1,442 of 1,470 checks passed. One was a fault in the game, an air start inside the mountain at Leh, now fixed. The rest were outdated checks, since corrected, and a broken `ffprobe` on the test machine.

## Open

Not tried:
- An update of a real package on a Linux PC, and on a Mac that downloaded it.
- The Fedora package on a real PC with a screen. In a clean Fedora 45 container it installed, started without a window, updated over HTTP and was removed (2026-12-26, the 0.4.1 files).
- The first flight's shader compile on Windows, Linux, other graphics cards and in a packaged app. On High it still stops for up to about 20 s behind the loading film.
- Lessons 1 to 4 with real beginners.

Known gaps:
- **Rajkot's old airport (VARK):** since the Rajkot circle in `tools/regions/gujarat.json` grew to 34 km (2026-12-25), a rebuild also makes VARK an airport. It has no rule sheet, and its runway is 1,647 m long instead of AAI's 1,843 m, so `tools/airport_rules.py --audit` reports one problem. Known, 2026-12-26. Either add it from its AD 2 page or shrink the circle before the Gujarat pack goes out; that pack waits for this.
- **Leh:** the taxi route still picks the into-wind runway, although the field is one-way. No simulated ILS.
- **Caravan:** the aileron and rudder trims have keys but no wheels in the cockpit. How much they hold, and the idle fuel flow, are estimates: no figure was found in a second search ([SOURCES_c208_2.md](knowledge/aircraft/SOURCES_c208_2.md)).
- **C172:** tightest ground turn 9.4 to 9.9 m (book 8.37), from the low-speed tyre model. The Caravan's braked pivot sticks or slides for the same reason.
- **Caravan:** the take-off roll is 16 % shorter than Textron's figure. The card's lift-off speed is not published, so it is not tuned.
- **A320:** no TCAS; more in [A320-STATUS.md](A320-STATUS.md) section 2.
- **A320 callouts** (from a review on 2026-12-25, by reading, not reproduced): WINDSHEAR may sound in a 30° turn in a strong steady wind; after a bounce the heights and RETARD stay silent; F5 or a save loaded in flight does not reset the callouts; outside the cockpit no heights are said; MASTER WARN does not always stop the altitude chord; a paused replay repeats a call.
- **ATC emergencies** (same review): F5 within 400 m keeps a declared emergency; a cancelled MAYDAY is offered again while the fault lasts (docs/ATC.md says not); only one unasked landing clearance per emergency.
- **Circuit traffic** makes no sound, does not count for the crash check and is absent at large airports. A lower preset in flight keeps the traffic already there.
- **Challenges:** the go-around thresholds (300 ft, 300 ft/min, 3 s) are first guesses.
- **Tree textures** are uncompressed in packages (22.5 MB on the graphics card); baking them offline would fix it.
- **Scenery management:** a region cannot be removed during a flight, and the folder cannot be changed once something is installed.
- **Repository:** git history still holds the 118 MB of old loader frames.
- **CI:** no Windows or macOS test runners.

## Next

1. Release 0.5.0: draft it, try the draft, then the owner signs.
2. ATC A3: phrases recorded with Piper and real radio sounds, with the same voice for the A320 callouts.
3. Beginner plan: the Teach me level, the controls box, the glossary and lessons 5 to 9.
4. Dawn mist: two tries failed ([GRAPHICS-PLAN.md](GRAPHICS-PLAN.md) G5).
5. All of India, state by state: the plan ([WORLD-PLAN.md](WORLD-PLAN.md)), the steps for each state ([ADDING-A-STATE.md](ADDING-A-STATE.md)) and the research on 105 airports are done. The west coast (phase 1) is out with 0.5.0, without Gujarat. Inland Karnataka is built; Tamil Nadu west is next.

Set aside: the rest of graphics G7 to G10, and the A320 ([A320-FINISH-PLAN.md](A320-FINISH-PLAN.md)).

## Standing requirements

[PLAN.md](../PLAN.md) §8b. Performance rules: [PERFORMANCE-RULES.md](PERFORMANCE-RULES.md), short form in CLAUDE.md.
