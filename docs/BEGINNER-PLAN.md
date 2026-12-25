# Beginner plan: controls and lessons for someone who has never flown

Status: built in part. Current behaviour: USAGE "Training mode" and "Pilots".

- **Built:** opening story and tour (U0), the question on the pilot sheet (U1), "Start here" (U2), lessons 1 to 4, key names from the bindings (`training/key_text.gd`), trim keys for laptops. Full guidance has the reason line, the ringed and copied dial and the New idea cards that hold the flight (`training/idea_card.gd`, `lesson_guide.gd`).
- **Changed since:** lesson 1 has no check any more; it is a slim bar with Skip. Section 4.1 describes the first design.
- **Not built:** the Teach me level, the controls box, the glossary (U8), the Basics tab (U6), lessons 5 to 9 as planned. The files named for them in section 5 do not exist.

Goal: a person who does not know what a throttle is can go from a new pilot to a landing without leaving the game.
Today's coaching stays as it is for players who choose it.

## 1. What a new player met before this work

| # | Gap | Where |
|---|---|---|
| 1 | **The hint is never shown by default.** Each step has `text` (what) and `hint` (how). The default coaching, Subtitles, shows only `text`; the hint and gauges are on the card behind F4. The Training page still promises "Step card, hints, live gauges" for Full guidance | `coach_subtitle.gd show_step`, `training_hud.gd show_step`, `training_page.gd ASSISTS` |
| 2 | **No lesson teaches the controls.** Lesson 1 is a takeoff: full power, rudder, rotation and climb speed within about a minute | `lessons.json` |
| 3 | **Words are used before they are explained:** RPM, Vy, trim, flaps, glide path, PAPI, threshold, flare | `lessons.json` |
| 4 | **Nothing points at things.** "Hold 74 knots" does not say which dial shows knots | no highlight exists |
| 5 | **Key names are typed into the lesson text** ("PgUp"), so they are wrong after a rebind or with a joystick. Compact laptops have no PgUp, Home or End key; throttle has `=` / `−` as a second key, trim has only the number pad | `lessons.json`, `key_bindings.gd defaults` |
| 6 | **↓ raises the nose.** Correct for a yoke, the opposite of what a newcomer expects, and never explained | |
| 7 | **No time to read.** The aircraft keeps flying while the instruction is on screen | `training_session.gd` |
| 8 | **F1 and the Controls page list everything at the same weight:** 36 rows on F1 for the C172, pitch beside pitot heat | `control_help.gd`, `key_bindings_section.gd` |
| 9 | **A new pilot gets no direction.** Home focuses Free flight, and the Continue card is hidden until something has been flown | `user_options.gd start_mode`, `home_continue.gd` |
| 10 | **The C172 has no engine start, taxi or circuit lesson** (the Caravan has all three) | `lessons.json` |

## 2. The idea

1. **One new thing at a time, in the air first.** Start high and level, where a mistake costs nothing. Takeoff comes after
   the player can hold a speed and a heading.
2. **Every step answers four questions:** what to do, which key, where to look, why.
3. **The game waits.** At the new help level the flight holds while a new idea is explained.
4. **Show, then fade.** Help is heavy in lesson 1 and lighter by the circuit.

## 3. Proposed UI changes

### U0. First launch: a short story, then a tour of the start screen
**Built 2026-12-15** (docs/USAGE.md "Pilots").

1. **Opening story**, once per computer: three scenes (Mumbai from the sea, the pilot's seat, the aircraft waiting in the sky),
   one sentence or two each, then the New pilot sheet. Skip and Esc always work.
2. **Welcome tour**, once per new pilot: the start screen with one thing lit at a time. Free flight (where you are headed),
   Challenges (leave until you can land), the links (where help is), then **Training** (start here). It opens Training,
   lights lesson 1 and ends with **Start lesson 1** or **Look round first**.
3. The story ends there. It does not return in later lessons. Options > Training aids can replay it.

Existing pilots never see either. Other one-time questions on the home screen (the internet question in `internet_offer.gd`, the
Captain Pack offer) wait until the tour has ended or been skipped, so two first-launch dialogs never meet.
In a packaged game the choice of scenery ("Where do you want to fly?", `scenery_first_card.gd`) comes before all of this: the
start screen needs the Mumbai–Pune region, which holds every lesson.

A clickable prototype of everything in this section: https://claude.ai/artifact/Xs3qG4P9aBiKjNnDcLbBus (private to its owner).

### U1. New pilot sheet: one question
**Built 2026-12-15** (docs/USAGE.md "Pilots"): New to flying and Other simulators open lessons on Full guidance, Real aircraft on Hints only.

Under Colour: **"Have you flown before?"** `New to flying` · `Other simulators` · `Real aircraft`. Stored with the pilot and
editable later. It only sets defaults: the help level, and which word Home focuses. Existing pilots are treated as
"Other simulators", so nothing changes for them.

### U2. Home: "Start here"
**Built 2026-12-15.**

For a pilot who is new to flying and has no stars, the Continue card shows **Start here: Lesson 1, The controls · 5 min** as
its filled button, and Training has the focus.

### U3. Training page: a course, not a list
Lessons sit under three headings (Learn to fly, Take off and land, On your own) with "3 of 9 done" and a **Next** tag on the
recommended one. Nothing is locked. The help row gains a first choice:

| Help level | What you get |
|---|---|
| **Teach me** (new) | The flight holds for each new idea; keys, highlights, reasons and gauges |
| Full guidance | As today, plus the hint line |
| Hints only, Minimal | As today |

A **Words** link opens the glossary (U8).

### U4. In flight: the coach panel
Replaces the one-line subtitle at Teach me. Same place (top centre, under the flight data), same glass.

```
┌──────────────────────────────────────────────────────────┐
│  3 of 6   Raise the nose                                 │
│  Hold  [ ↓ ]  until the nose is just above the horizon.  │
│  ↓ pulls the yoke back, so the nose goes up.             │
│  Look at: attitude indicator (outlined)      ● ● ▶ ○ ○ ○ │
└──────────────────────────────────────────────────────────┘
```

- **Keycaps** show the player's own binding and light up while pressed. With a joystick bound they name it ("Pull the stick back").
- **Highlight**: an outline round the dial or lever in question, on the 2D panel in outside views and in the 3D cockpit.
- **Controls box** (bottom left): a small square with a dot for pitch and roll, a bar for rudder, a bar for throttle. Keyboard
  players cannot feel where the yoke is. Also an option in free flight.
- At Full guidance the subtitle gains the hint as a second, dimmer line. That alone fixes gap 1.

### U5. "New idea" card
At Teach me, a step that introduces something holds the flight and shows a centred card: a title, two sentences, a small drawing,
and **Got it (Enter)**. At most two a lesson after lesson 1. Every term on it is in the glossary.

### U6. Controls page: a Basics tab, first
- A drawn keyboard with the eight flying controls coloured by job (nose, bank, rudder, power, trim, flaps, brakes, view).
- Beside it, each control in plain words: "**Throttle** · engine power · more: PgUp or = · less: PgDn or −". Hovering a row lights its keys.
- **Try it:** press any key and the page says what it does. Nothing is rebound here.
- The Keyboard tab keeps every row but under headings (Flying, Engine, Lights and electrics, Autopilot, Ground) instead of one long list.

### U7. F1 card: basics first
F1 shows the same eight controls plus views, map and pause. F1 again shows today's full list; a third press closes it.

### U8. Glossary ("Words")
About 40 terms, one or two sentences each, in one data file: shown from the Training page, the pause menu and the New idea cards.

### U9. Result band: one thing to try
Add a line from the weakest grade: "Next time: start the flare a little earlier, about 15 ft up."

## 4. The C172 course

| # | Lesson | Teaches | State |
|---|---|---|---|
| 1 | The controls | The aircraft held still in the sky (4.1): seven controls, one at a time, each with its own short check | new |
| 2 | The dials | Speed, height, heading, attitude, climb rate: make each one move, then find them | `dials`, built |
| 3 | Straight and level | Hold height, cruise power, trim | `level`, built |
| 4 | Turns, climbs and descents | 90° turn, up 500 ft, down 500 ft, 90° back | `turns`, built |
| 5 | Takeoff | As today, with the words explained | `takeoff` |
| 6 | The approach | Glide path, flaps and speed, ending in a go-around, so no landing yet | new |
| 7 | Landing | As today | `landing` |
| 8 | Start and taxi | Cold start, taxi to the runway | new |
| 9 | Your first circuit | All of it, with light help | new (the Caravan's `c208_circuit` is the model) |

### 4.1 Lesson 1: the aircraft held still in the sky

The aircraft hangs in place. Moving a control moves the real part on the model and tilts the aircraft where it is. It cannot
stall, drift or crash. For each control the player sees:

- the part that moves, coloured and named, with the camera moved to the best seat for it (drag to look round);
- the air bending over it, and an arrow for the push that results;
- the chain, lighting up in order: key, cockpit control, part, air, aircraft;
- a small view of the cockpit control that moved;
- two short notes, **What it does** and **What it is for**, and one tip;
- **Show me**, which works the control by itself. It also plays when a control is first chosen.

Controls: nose, bank, rudder, power, flaps, trim, brakes. Each is ticked once tried both ways.

**One check per control, one part per action.** When a control has been tried both ways, "Check the nose" becomes the main button.
The check has a part for each action (nose up, then nose down; brakes have one), 13 parts in all:

- a reason first ("You want to climb"), then the request ("Make the nose go up"), with no key shown and a reminder on request;
- a right key plays the action on the aircraft and ticks the part; a wrong key says what that key does, and whether it was the right
  control the other way round; nose and trim, the easiest to confuse, have their own explanation;
- after the last part: repeat this check, check the next control, or practise the next control (the main button).

Checks can be done in any order and repeated alone. The result lists every control by action (first try, number of tries, with a
reminder, not done) and opens just the check that needs work. Stars count actions right first time, with no reminder: 80 % three
stars, 50 % two (the lesson bands in `TrainingLogic.grade`). No stars until all seven are done.

Kept true to real flight, so nothing has to be unlearned: the bank stays when the key is released (press the other way to level; in flight that is true from about
20° of bank, and a smaller one fades within a second or two, `roll_stability` in the C172's config.json),
nose and rudder return, power and trim stay where they are left.

`takeoff`, `cruise` and `landing` keep their ids, stars and command-line names. `cruise` becomes a "Cruise practice" lesson after 4.

## 5. How it is built

**Lesson data.** New optional step keys; a lesson without them behaves as today:

```json
{"title": "Raise the nose", "text": "Hold {pitch_up} until the nose is just above the horizon.",
 "why": "↓ pulls the yoke back, so the nose goes up.",
 "look": "ai", "idea": "pitch", "done": [["d_pitch", ">=", 5]], "hold": 2}
```

- `{action}` becomes the current key or joystick control. A test fails on a typed-in key name or an unknown action.
- `look` is an id that already exists: a gauge in `panel.json` and `cockpit.spots`, or a lever in `cockpit.levers`.
- `idea` is a glossary id.

| Piece | File | Note |
|---|---|---|
| Key names in text | `training/key_text.gd` (new) | `KeyBindings.describe`, `InputBindings.describe`; prefers a key compact keyboards have |
| Coach panel, keycaps | `training/coach_panel.gd`, `ui/key_cap.gd` (new) | `training_hud.gd` is at 282 lines, so it only picks which coach to show |
| Highlight | `training/look_marker.gd` (new) | 2D outline; 3D spots by `Camera3D.unproject_position` at 30 Hz. No shader, so the same on every renderer |
| Holding the flight | `training/lesson_hold.gd` (new) | `fdm_node.paused`, as the pause menu does; step timers already stop with it |
| Controls box | `ui/controls_box.gd` (new) | Reads Props, redraws only on change |
| Aircraft held still | `fdm/fdm_node.gd` (a `display_hold` flag), `training/control_pose.gd` (new) | `paused` will not do: it also stops the surfaces. Held means reading the controls and running `fcs.update(dt)`, but not `fdm.step()`. The tilt is a small spring toward an angle per control, in lesson data, not the flight model, which would drift and change speed. It must hand back a clean state when the lesson ends |
| Air, arrows, part colour | `training/control_fx.gd` (new) | One MultiMesh of about 150 streaks and three arrows, only in this lesson. Plain unshaded materials, so the same on every renderer; fewer streaks on Low. The coloured part is a material override on the `pivot_*` meshes, removed on exit |
| Opening story | `ui/menu/opening_story.gd` (new) | Three compressed pictures of the game (about 250 KB each or less), one held at a time, loaded only on a first launch and freed after |
| Welcome tour | `ui/menu/welcome_tour.gd` (new) | Steps as data (screen, control to light, title, words). Finds controls by role, so a layout change fails a test instead of lighting the wrong spot |
| Seen flags | `core/pilot_store.gd`, `user_options.gd` | Tour per pilot, story per computer |
| Glossary | `ui/glossary.json`, `ui/menu/glossary_page.gd` (new) | Read once, when first opened |
| Basics tab | `ui/menu/controls_basics.gd`, `keyboard_map.gd` (new) | `controls_page.gd` is at 299 lines: split first |
| New metrics | `training_snapshot.gd` | Roll, rudder and trim input, magnetos, mixture |
| Trim for laptops | `key_bindings.gd` | Proposed second default, Shift+↑ / Shift+↓; needs a file version bump and a clash check |

Rules that matter most here (CLAUDE.md): new per-frame work goes through `TickRate` at 30 Hz, nothing is written unless it changed (10, 11),
text is at least 4.5:1 on glass, colour is never the only sign, everything fits 1280x720 at 150 % UI scale, and Low, High and
the Compatibility fallback are each checked.

## 6. Order of work

| Phase | Contents | Why in this order |
|---|---|---|
| **B1** Fix what exists | Hint line in the subtitle, `{action}` key names, plain-word rewrite of the three lessons, corrected help-level notes, laptop trim keys | Small, helps every player at once |
| **B2** Coach | Teach me, coach panel, keycaps, highlight, holding the flight, New idea card, controls box | The core; lessons 1 and 2 need it |
| **B3** First lessons | Lesson 1 with the held aircraft and the check, then lessons 2 to 4, glossary | Tests the idea on real beginners before more is written |
| **B4** Finding it | Opening story, welcome tour, pilot question, Start here, course layout, Basics tab, F1 | Points people at lessons that now exist |
| **B5** Finish the course | Lessons 5 to 9, "Next time" line | Uses what B3 taught us |

Each phase ships alone with tests, `docs/USAGE.md` and the handbook. Each new lesson gets a scripted pilot that completes it
(`tests/lesson_pilots.gd`) and a hands-off run that must not leave the player stuck.

**The real check** is after B3: two or three people who have never used a flight sim fly lessons 1 to 4 with no help from us.
Pass: they finish, and can say which key raises the nose and which dial shows speed. The flight log already records where each
step was completed or ended.

Not in this plan: a "Show me" demonstration flown by the game (the scripted pilots make it possible; decide after B3),
beginner lessons for the A320 and the Caravan, recorded voice.

## 7. Decisions

| | Question | Recommendation |
|---|---|---|
| D1 | First lesson in the air, or on the runway as now? | **Decided 2026-12-15:** in the air, with the aircraft held still |
| D5 | Opening story and tour on first launch? | **Decided 2026-12-15:** yes, ending at the training lessons |
| D2 | May the flight hold while an idea is explained? | Yes, at Teach me only |
| D3 | Ask about experience on the New pilot sheet? | Yes: one question, three answers, editable later |
| D4 | Lock later lessons until earlier ones are done? | No, only tag the next one |
