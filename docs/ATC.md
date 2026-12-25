# ATC

The controller answers by text (and, if you switch it on, in the system voice). It knows where you are in a flight, replies only to calls that make sense, speaks up by itself at the right moments, and gives short non-blocking notes when you skip a clearance. Code: `game/atc/` (logic, no nodes), `game/ui/atc_panel.gd` (keys and wiring), `atc_box.gd` (the bar and the open list), `atc_card.gd` (message card), `atc_transcript.gd` (history). Phrases: `game/atc/phraseology.json`.

## The radio on screen

| Look | What it shows |
|---|---|
| **Bar** (always, free flight) | Top-left, level with the flight-data bar: `COM1 118.100 · Pune Tower` (green when a unit answers on that frequency, amber `no facility`, grey when there is nothing to call, red when COM1 is off or failed), the suggested call (`Next: ask Ground for taxi`, assist on), and for 20 s the latest controller message. Click it or press `` ` `` to open. |
| **Message card** | Every transmission you hear arrives as one calm card in the notification stack (top-centre, same style as the other cards): who is speaking and what they said at 16 px, your own call and read-back as small muted lines. It fades 6-8 s after its last line (longer text stays longer). `atc/atc_card_logic.gd` is the logic (tested), `ui/atc_card.gd` draws it. |
| **Taxi instruction** | "Taxi to the apron via P" after landing, "Taxi to runway 27 via A, B - hold short" (T or the Ground call), "Hold short - contact Tower" near the end of a runway route, pushback notes. One compact green-edged card in the notification stack (top-centre), shown 8-12 s (12 s the first time after landing, 6 s for a plain note). **Backspace** dismisses it. It also goes when a standing aircraft starts taxiing (after 4 s and 2 s of movement), when the route ends (stand reached, T clears it) or when a newer instruction replaces it. A tiny green line stays under the bar (`Taxi to the apron via P  ·  2177 m`, `Pushback in progress  ·  P to stop`) and a note in the History (`Taxi: ...`, italic). `atc/taxi_banner_logic.gd` is the logic (tested), `ui/taxi_banner.gd` draws it (owned by `GroundOps`), Props `ops/taxi_hint` and `ops/taxi_msg` feed the bar and the History. |
| **Open** | A list of at most 4 plain calls, the suggested one first and highlighted (`Ask Ground for taxi`, `Report ready for departure`, `Report final`, `Report going around`...). **Up/Down** move, **Enter** or **1-4** call, **Esc** or `` ` `` close; a click on a row calls it; the list closes by itself after a call. Small row: **Emergency** (E: the page with MAYDAY, PAN PAN and the transponder codes, E again goes back), **Say again** (A), **History** (H), **Voice** on/off (V). With assist on a note says when the call will retune COM1 (`COM1 will tune to 121.900 (Pune Ground)`). |
| **History** | H (or the History button) replaces the list with the last 30 transmissions, scrollable (wheel or Up/Down), your own lines muted; H again goes back. |

While the radio is open it takes its keys first: Esc does not open the pause menu, H does not toggle the flight-data bar, 1-4 do not change the camera, arrow keys do not pitch the aircraft (`Props ui/radio_open`, read by `input/keyboard_controls.gd`). No new letter is bound while it is closed. Shift/Ctrl combinations (Shift+V avionics, Ctrl+H pitot heat) are left alone.

Placement (`atc/atc_layout.gd`): in free flight the left column beside the flight-data bar is free of other UI, so the bar sits at (8, 10) with width `clamp(room left of the flight-data bar, 300, 440)` (350 px at 1280x720, 440 px at 1920x1080). The open radio grows downwards (about 270 px, history 300 px). If something is open under it (checklist, training card, map) it moves to the first free spot (`place()`).

## Radio assist (Options, default on)

`UserOptions radio_assist` (Options page, Radio / ATC block; `AtcSession.assist_on()`, set on the controller as `assist` every tick). Logic: `atc/atc_assist.gd` (pure, tested in `tests/test_atc_assist.gd`).

| | Assist on | Assist off (realistic) |
|---|---|---|
| A call needs another unit | COM1 is tuned to it first: the card says `COM1 tuned to 118.100 Pune Tower.` (hook `tune`, the old frequency goes to standby) | the call is redirected or gets no reply, as before; the list offers `Tune COM1 to Pune Delivery 121.850` first |
| Suggestion | `controller.recommended(w)` heads the list, `next_hint(w)` feeds the bar | none (a dead radio is still explained) |
| Tune hints | the monitor's "tune COM1 to ..." reminders are not given (the next call does it) | given after a handover, as before |

`recommended()` follows the flight: parked -> ATIS (only when the airport has an ATIS unit and you have not heard it) -> clearance -> taxi; taxi near a runway / hold short -> ready for departure; lined up -> ask for takeoff clearance; en route within 25 nm -> ask for landing; inbound within 6.5 nm (or once the controller asked) -> report final; vacated -> taxi to parking. In the other states (taxiing far from the runway, rolling, climbing, on final) there is no call and `next_hint()` says what to do instead (`Next: taxi to runway 27, report ready`).

## State machine (`/atc/state`)

```
 ground    parked -> clearance -> taxi -> hold_short -> lined_up -> takeoff
 air                                                              departed -> enroute -> inbound -> final
 landing   landed -> vacated -> (taxi ->) parked
```

| Event | What happens |
|---|---|
| Pilot call (list) | the pilot's line, the reply 0.6-1.5 s later, the readback; the state changes when the reply is heard |
| Aircraft moves on its own | `atc_monitor.gd` follows it: parked -> taxi (moving), hold_short (stopped near a runway / holding position), lined_up (on the runway, aligned, stopped), takeoff (rolling above 30 kt), departed (airborne 1.5 s), enroute (15 km out), landed (touchdown), vacated (off the runway), parked (stopped at a stand after landing) |
| Jump of more than 400 m (F5, loaded flight) | state is rebuilt from the world (a loaded flight restores its own `/atc/*` first) |

Pilot calls (`atc_state.gd`, `INTENTS`): `atis`, `clearance`, `pushback`, `taxi`, `ready`, `inbound`, `final`, `goaround`, `taxi_stand`, plus `say_again` and `tune`. `AtcController.menu()` lists those allowed by `AtcState.available()` for the current state (at most six, with `Tune COM1` when assist is off and `Say again`); the screen shows `AtcController.actions()`: at most four calls, the suggested one first, no `Say again` (it has its own button).

Unprompted (monitor): "contact Tower" when you stop at the holding point on another unit, "cleared for takeoff" 3 s after you line up if "line up and wait" was given (or as you roll), "contact Approach" or "frequency change approved" above 500 ft, "report final" at 5.5 nm, "cleared to land" when a busy runway frees up, "vacate runway, contact Ground" after touchdown, a reminder if COM1 is still on the old unit 25 s after a handover, a note when COM1 fails.

Notes (advisories): no takeoff clearance, no landing clearance below ~200 ft on the approach (a go-around is advised), entering a runway without a clearance. Calm wording, one note per kind per flight (armed again after parking), never blocking.

## Emergencies (`atc_emergency.gd`, `atc_squawk.gd`, `atc_trouble.gd`)

`/atc/emergency`: `""`, `mayday`, `pan` (declared by radio), `7700`, `7600`, `7500` (seen on the transponder). Facts and wording: `docs/knowledge/cpl/radiotelephony.md`, `sar_interception_signals.md`, `airspace_ats_india.md`.

**When it is offered.** `AtcTrouble.sense()` reads the aircraft: engine fire, every engine stopped in the air, fuel below the final reserve and structural damage are distress; a partial engine failure, one engine of several, a fuel leak or a gear failure are urgency. Then `Declare MAYDAY: engine failure` heads the four calls and the bar says so. Otherwise the list is the normal one, and **E** opens the emergency page (at most four rows, MAYDAY and PAN PAN always among them). Once declared, `Cancel MAYDAY` is the last row.

| Event | What happens |
|---|---|
| MAYDAY | "MAYDAY" three times, unit, call sign, type, nature, intention, position, altitude, heading, persons on board and endurance. The reply acknowledges, says where the field is, offers the runway, wind and QNH, gives priority and keeps you on the frequency; then "all stations, stop transmitting, MAYDAY". Within 9 km of the threshold you are cleared to land unasked. With assist on the transponder goes to 7700. |
| PAN PAN | The same form, priority and a runway, but no silence: urgency does not impose it. |
| Cancel | "Cancel MAYDAY", the transponder goes back to your code, "distress traffic ended". The same failure is not offered again while it lasts. |
| Squawk 7700 without a call | Acknowledged once after 5 s on the code (dialling through it does not count). |
| Squawk 7600 | "If you read, acknowledge." With a dead COM1 the tower uses light signals, shown as a note: steady green = cleared to land, steady red = keep circling. |
| Squawk 7500 | One neutral "confirm squawk 7500". Nothing else is said and the screen shows no hint of it. |
| Nobody on the frequency | A note says so and names 121.5, which the nearest tower answers. |

In a lesson all of it is silent. While an emergency is declared the circuit traffic leaves (next section).

## Traffic (`world/traffic/`, `atc_traffic.gd`)

One to four light aircraft (the Caravan's exterior) fly the left-hand circuit and taxi at the nearest medium or small airport within 12 km. Option `ai_traffic` (Options, Radio / ATC block), **on by default**: one aircraft on Low, two on Medium, three on High, four on Ultra and Max.

| Part | Job |
|---|---|
| `CircuitPath` | the circuit as a line in the runway's frame: 1000 ft above the field, downwind 1400 m abeam, 4.3 degree approach |
| `TrafficAgent` | one aircraft: parked, taxi, hold, line up, take-off, circuit, touch and go or roll-out, back to the stand; join from 6 km out; leave |
| `TrafficField` | the rules between them and the player |
| `TrafficPlan`, `TrafficSite` | where there is traffic, the taxi lines (worker thread), the ground under the circuit (one point a tick) |
| `CircuitTraffic` | the node, 30 Hz: the player in, `/atc/rwy_busy` and `/traffic/list` out, spawning out of sight |
| `TrafficModel` | mesh, propeller, beacon, strobes, position lights at night |

**No traffic** in lessons and challenges, at large airports and heliports, on one-way runways (Leh) and runways under 700 m, where high ground lies under the left-hand circuit, with a ceiling under 1500 ft, visibility under 5 km, wind over 25 kt or 15 kt across, and from 22:00 to 05:00. Nothing is drawn in a replay, all of it stops with the pause, and it is not saved: after a load or a reset it starts afresh.

**The player comes first.** Nobody enters or lands while the player is on the runway, holds a line-up or take-off clearance, or is within 90 s of landing: one on final goes around on the dead side, one on downwind extends, and one already lining up goes back to the holding point after 8 s. On the ground they stop for the player or move over; in the air they pass 130 m above or below. In an emergency (not 7500) they leave and the taxiing ones stop. They are not solid: the crash check does not know them.

**Cost** (2026-12-25, measured on an Apple M5 Max only, 1280x720, all the traffic parked 45 m in front of the camera, shown and hidden in turns): GPU 3.45 against 3.41 ms on Low (one aircraft), 5.81 against 5.76 ms on Medium (two), no difference above the noise on High (three). The logic takes 32 to 40 microseconds a tick. Each aircraft has 46 surfaces and added about 60 draw calls on Medium and 110 on High (it casts no shadows). Draw calls count for more on an integrated GPU, and that is not measured. The Compatibility fallback draws it too (seen, no GPU times there).

**What the tower does with it** (`w.traffic`, `w.rwy_free`):

| Situation | Call |
|---|---|
| Ready, one within 60 s of landing or lining up | "hold short of runway 26, traffic, Cessna on final", then "line up and wait" when it is past |
| Lined up, runway occupied | "hold position, traffic, Cessna departing"; the take-off clearance comes when it is free |
| Inbound behind others | "join left-hand downwind runway 26, number 2, traffic, Cessna on downwind" |
| Final behind another | "continue approach runway 26, number 2, traffic, Cessna on final", cleared when it is your turn |
| Runway still occupied at 200 ft | "go around, I say again, go around" |
| One within 3 km and 300 m of height | "traffic, 2 o'clock, 1 mile, Cessna on downwind", once per aircraft in two minutes |

## Which unit answers (`atc_facilities.gd`, `facilities.json`)

Frequencies come from the airport data (ATIS, CLD/DEL, GND, TWR, APP; only 118-137 MHz units). Services are covered by the next unit when one is missing: clearance DEL > GND > TWR, ground GND > TWR, approach APP > TWR, no ATIS = the tower gives airport information (Pune has only a tower, which does everything).

| Mode | When | Behaviour |
|---|---|---|
| published | the airport has frequencies | the right unit must be tuned (assist on: the call tunes it); wrong unit of the same airport redirects ("contact Tower 118.1"); no unit on the frequency = no reply and a hint; with assist off the list offers *Tune COM1 to ...* |
| any | large/medium airport without frequencies, or listed in `controlled_unpublished` (VAJJ) | answered as "<name> Tower" on any frequency |
| uncontrolled | small fields and heliports without frequencies | only blind calls, logged; nobody answers; no clearances, no notes |
| none | no airport within 8 km (ground) / 80 km (air) | no calls |

A dead COM1 (failure `com1`) says so (squawk 7600 text). An unpowered one says to switch on the master and avionics (only when you try to call).

## Training lessons

When a lesson is active (`Session.training != ""`) ATC is silent: the monitor sets `silent`, which suppresses every unprompted call and note, and clearances count as given (`/atc/cleared_takeoff`, `cleared_land` true). The state still follows the flight. The radio bar stays hidden in a lesson (` still opens the list; the reply to a call you make is a card as usual). Lessons never read `/atc/*`.

## Properties

`/atc/state`, `airport`, `runway`, `squawk` (stable per flight), `callsign`, `info` (ATIS letter), `cleared`, `cleared_takeoff`, `cleared_land`, `lineup_ok`, `handoff`, `pushed`, `arrived`, `flags`, `last_tx`, `last_instr`, `facility` (the unit COM1 is tuned to), `log` (last 30 transmissions), `stamp`. Saved flights include `atc/` (`core/situation.gd`); a restored copy is told apart by `stamp` and adopted. `/atc/emergency` is described above. `/atc/rwy_busy` belongs to the circuit traffic, which writes it four times a second in free flight (a value set by hand lasts only where there is no traffic node). `/traffic/list` = `[{id, type, leg, eta, pos, up, rwy, apt}]`, next to land first, is not saved.

## Phrase file (`phraseology.json`)

`section -> key -> unit role (ATIS DEL GND TWR APP or *) -> template | [variants]`. Sections: `pilot` (your calls; `blind_*` for uncontrolled fields), `readback`, `controller`, `advisory`, `system`. Slots (airline profile adds `{dest} {alt_init} {alt_next} {fl} {stand} {appr}`): `{callsign} {fac} {fac2} {apt} {rwy} {wind} {qnh} {squawk} {info} {vis} {temp} {clouds} {alt} {alt_limit} {freq} {freq2} {pos} {where} {join} {opt_via} {opt_info} {opt_route} {opt_wx}`; `opt_*` may be empty. The transcript uses the written form (`09`, `1012`, `118.1`); the voice uses the spoken form from `atc_speech.gd`: ICAO digits (zero one two tree four fife six seven eight niner, "decimal"), runway 09 = "zero niner", frequency 118.1 = "one one eight decimal one", QNH and squawk digit by digit, call sign phonetic; round hundreds and thousands in plain words (2500 ft = "two thousand five hundred").

Add a phrase: add a key in the right section (a role-specific entry beats `*`), use only known slots (`AtcPhraseology.SAMPLE`; the test `test_atc_every_phrase_fills_cleanly` fills every template written and spoken), then call it from `atc_replies.gd` (reply to a pilot call) or `atc_monitor.gd` (unprompted). Add a slot: fill it in `AtcController.slots()`, give it a sample value in `AtcPhraseology.SAMPLE`, and a format in `AtcPhraseology._slot()` if it is not plain text.

Add a facility or fix a name: `facilities.json` (`names`, `controlled_unpublished`, `departure_routes` = optional VFR departure text per airport, empty = generic clearance). Frequencies belong to the airport data (`tools/05_airports_navaids.py`).

## Settings

Call sign: `UserOptions` `callsign` (default VT-FSM; `Session.setup.callsign` overrides when present), validated by `AtcSpeech.normalize_callsign()`. Voice: `UserOptions` `atc_voice` (off by default), also V in the open radio. Radio assist: `UserOptions` `radio_assist` (on by default, see above). The Options page block is `atc/atc_options_box.gd` (`AtcOptionsBox`: call sign field with validation, the assist checkbox and the voice checkbox), added by `ui/menu/options_page.gd`.

## Tests and debug

- `tests/test_atc.gd`: formatters, phrases, facility rules, geometry, panel placement.
- `tests/test_atc_flow.gd`: full departure and arrival with a fake world (`atc_fixture.gd`).
- `tests/test_atc_rules.gd`: advisories once, lessons silent, wrong frequency, uncontrolled fields, COM1 failure, ATIS letter, say again.
- `tests/test_atc_session.gd`: save/load, the menu in every state, the session publishing `/atc/*`.
- `tests/test_atc_assist.gd`: suggested call and hint, assist on/off tuning, the short list.
- `tests/test_atc_airline.gd`: airline profile (call sign forms, fallback, strings, ILS or visual, destination).
- `tests/test_atc_radio_ui.gd`: card lifetime and text, bar placement, the keys of the open radio, lessons, arrow keys not pitching, the option.
- `tests/test_atc_emergency.gd`: MAYDAY, PAN PAN, cancelling, 7700 / 7600 / 7500, light signals, when the calls are offered.
- `tests/test_traffic.gd`: the circuit, stand to stand, two hours without a conflict, room for the player, where there is none, the node and the option. `tests/test_atc_traffic.gd`: what the tower says with it.
- `tests/debug_traffic.tscn` (headless): which airports get traffic, a fast run at `--airport=` with checks, the cost of a tick.
- `tests/debug_atc.tscn` plays a departure or arrival in the real scene and saves screenshots at 1280x720 and 1920x1080 (see `debug_atc.gd`). The `panels` e2e scenario opens and closes the radio.

## Airline profile

`aircraft.json` `atc` section: `{"profile": "ga" | "airline", "wake": "L|M|H|J", "telephony": "Skyline", "flight_no": "123", "callsign_style": "airline"}` (`atc/atc_profile.gd`; the C172 says `{"profile": "ga", "wake": "L"}`, no section = GA). The monitor, the states and the menu ids are the same machine for both; the profile changes the wording (`phraseology.json` -> `"profiles"` -> `airline` -> section -> key -> role -> template, a missing key falls back to the base GA phrase, `AtcPhraseology.template(..., profile)`), the menu labels (`AtcState.AIRLINE_LABELS`) and two small branches (`atc_airline.gd`).

| Step | What is said (written form) |
|---|---|
| Call sign | `AtcSession.radio_callsign()`: "Skyline 123" (+ " heavy" for wake H, " super" for J); spoken "Skyline one two tree". `AtcSession.callsign()` stays the registration (tail paint). An airline-form call sign in `Session.setup.callsign` wins over the aircraft's flight number. Fictional telephony names only, never a real airline |
| Clearance | "cleared to Delhi via flight planned route, runway 27 departure, initial climb 5000 feet, squawk 4521, QNH 1012" (destination = the nearest large airport in the data at least 100 km away, else "the filed destination") |
| Pushback | "push back approved, start-up at your discretion, report ready to taxi"; pilot "ready for pushback, request start-up" |
| Taxi | "taxi via A, B to holding point runway 27, hold short, QNH 1012" |
| Departure | "runway 27, line up and wait", "runway 27, wind 270 degrees 8 knots, cleared for takeoff", then "contact Approach 127.9" and, once on Approach, "radar contact, climb flight level 100" (with a tower only: "radar contact, climb flight level 100, leaving frequency approved") |
| Arrival | pilot "request ILS approach runway 27" (visual when the runway has no ILS in `ils.json`); "descend 3000 feet, QNH 1012, cleared ILS approach runway 27, contact Tower"; tower "continue approach runway 27, report established"; pilot "established ILS runway 27"; "wind ..., runway 27, cleared to land" |
| Go-around | "climb straight ahead 3000 feet, expect vectors for another approach" (state back to inbound, no circuit) |
| After landing | "vacate runway 27 when able, contact Ground", "taxi via B to stand 3" (the stand comes from the taxi-to-stand hook, "(stand 3)") |

Not modelled: a real SID or STAR, FMS or flight plan, speed instructions, wake separation, airliner traffic. ATIS gives the observation time (UTC, rounded down to :00 / :30) and the transition level: the lowest 500 ft step at least 1000 ft above the TA on the reported QNH (`AtcAerodrome.transition_level_fl`, slots `{obs}` `{tl}`). Squawks are discrete codes, never 2000; after a VFR departure you keep your code ("frequency change approved", no "squawk VFR"). The "final" call is suggested within 4 NM of touchdown (beyond that it is long final). The altitudes follow the aerodrome (`atc/atc_aerodrome.gd`, numbers above are Mumbai's): initial climb the 1000 ft step above field + 4500 ft but never above the transition altitude, approach and go-around the 500 ft step above field + 2500 ft, climb FL100 or the first level 2000 ft above the TA (FL130 at Kochi, FL260 at Leh). The GA VFR "not above" is the 500 ft step above field + 1500 ft (2000 at Mumbai, 3500 at Pune). TA per aerodrome: `facilities.json` `transition_altitude_ft` (AIP ENR 1.7 §7; others 6000 ft or field + 4000). ATIS and tower: field temperature (sea-level `weather/temp_c` less 6.5 K/km), cloud height above the field rounded down to 100 ft, visibility and QNH rounded down, calm below 1 kt, gusts from 10 kt over the mean. One-way runways: `facilities.json` `runway_rules` (Leh: land 07, take off 25; `w.rwy` is the take-off runway, `w.rwy_land` the landing one). Tests: `tests/test_atc_field.gd`. The new slots `{dest} {alt_init} {alt_next} {fl} {stand} {appr}` are filled by `AtcSlots`; tests: `tests/test_atc_airline.gd` (synthetic airline `AircraftDef`).

## Next stages

- **A3 voice and radio sound:** recorded or neural voices (Piper) and real radio recordings (squelch, static). A1 has the OS text-to-speech only, no synthesized radio effects (project rule: real recordings only).
