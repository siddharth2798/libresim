# A320 cockpit callouts and warning tones

What the A320 says by itself in the cockpit view, when, and where each rule comes from. Code: `game/aircraft/common/`
(`callout_feed.gd` reads the property tree and runs the rules, `gpws_player.gd` makes the sound, `callout_voice.gd` sets the voice). Tests: `test_gpws.gd` and `test_windshear.gd` (the rules),
`test_callout_feed.gd` (property tree to call). To hear or list the calls of a whole flight: `tests/debug_callouts.gd`.

## What is said

| Call | When | File |
|---|---|---|
| Twenty five hundred, one thousand, five hundred, four, three, two, one hundred, fifty, forty, thirty, twenty, ten, five | radio height on the way down, each a little early (410 for 400, 53 for 50, 22 for 20). Hanging between two heights repeats the present height every 4 s | `height_calls.gd` |
| Hundred above, Minimum | 100 ft above and at threshold elevation + 200 ft on the altimeter, with an ILS tuned | `height_calls.gd` |
| Retard | with 20 ft (by hand) or 10 ft (autoland with A/THR), again and again until the levers are at idle; not at TOGA | `height_calls.gd` |
| Sink rate / Pull up | mode 1: descending too fast for the height | `egpws.gd` |
| Terrain, terrain / Pull up | mode 2: the ground comes up too fast | `egpws.gd` |
| Don't sink | mode 3: height lost after take-off or a go-around | `egpws.gd` |
| Too low, gear / flaps / terrain | mode 4: near the ground and not set up to land; also a floor under the aircraft away from any runway | `egpws.gd` |
| Glide slope | mode 5: more than 1.3 dots below the beam; repeated below 300 ft beyond 2 dots | `egpws.gd` |
| Terrain ahead / Terrain ahead, pull up | ground on the path within about 60 s / 30 s | `terrain_ahead.gd` |
| Stall, stall, with the cricket | stall warning | `callout_feed.gd` |
| Windshear (three times), red WINDSHEAR on the PFD | flying through shear, 1,300 to 50 ft, CONF 1 or more | `windshear.gd` |
| Go around, windshear ahead / Windshear ahead / Monitor radar display, W/S AHEAD on the PFD | a storm cell's shear ahead, below 1,500 ft | `windshear.gd` |
| Speed, speed, speed | low energy: CONF 2 or more, 100 to 2,000 ft, below TOGA, close to alpha protection | `callout_feed.gd` |
| Pitch, pitch | nose too high in the flare or on the roll-out | `callout_feed.gd` |

Tones: cavalry charge (autopilot off), cricket (stall), triple click (approach capability drops), altitude chord (`altitude_alert.gd`: 750 ft
before the FCU altitude by hand, or leaving it by more than 200 ft; MASTER WARN stops it). Made by `tools/a320_tones.py`: the pattern of
the real sounds, not copies of them. The master warning chime and the single chime were there before (`audio.layers`).

One voice speaks at a time (`voice_arbiter.gd`): stall, then windshear, then the EGPWS order. A higher message cuts off a lower one; heights
and minimums are said in the order they came and dropped when more than a second late.

## The voice

In this order: `sounds/voice/<key>.wav` if the aircraft has one (none ships yet), the computer's own voice, a short beep. The switch is
Options, Training aids, "A320 cockpit callouts" (`cockpit_voice`, on by default). Only in the cockpit view, on the Cockpit volume. The
training callouts (K) still show their text on the A320, but do not speak the heights and the sink rate a second time.

The computer's voice is set in `callout_voice.gd`: Reed in American English on a Mac, else Reed or Daniel in any English, else the first
English voice (so Linux keeps its own). The words and stresses follow an A320 pronunciation guide the user supplied: ri-TARD with the r
sounded, ter-RAYN, WIND-sheer, GLYD-slope, "Twenty five hundred". A British voice drops the r. Each call has its own pitch, speed and
loudness, after measurements of two compilations of modern Airbus callouts: heights and RETARD low and falling, PULL UP highest (about
210 Hz) and level. How long a call takes (`CalloutVoice.seconds`) is measured too, so the next one does not cut it off. The radio and the
training callouts keep the first English voice. Recorded phrases would sound closer, but need a voice whose licence allows shipping them;
the system voices' does not.

## Sources

- Ground proximity: Honeywell MK V / MK VII EGPWS Pilot's Guide 060-4241-000 rev D (envelopes, repeats, message priority).
- Curve figures where the guide only draws them, height triggers, altitude alert bands, triple click: read from the FlyByWire A32NX
  (GPL-3.0). Facts only; no code was copied.
- Windshear bands, three times, 15 s on the PFD: Airbus safety articles and pilots quoting the FCOM.
- SPEED: `docs/knowledge/aircraft/a320_fbw.md`.

## libresim's own choices (not published, or not confirmed)

- Windshear trigger: F-factor 0.13 over 1 km. Airbus does not publish its own.
- Windshear ahead: 1,500 ft, 3 NM, warning inside 1.5 NM on the approach, and the wordings.
- PITCH: predicted pitch above 10 degrees (the tail touches at 11.7). SPEED: alpha protection within 2 s.
- MINIMUM is always the category 1 figure: the sim has no page to enter another.
- CONF 3 and FULL both count as landing flaps: there is no GPWS LDG FLAP 3 switch.

## Left out

- TRAFFIC, CLIMB, DESCEND (TCAS): needs a traffic computer.
- DUAL INPUT, PRIORITY LEFT / RIGHT: there is one side stick.
- BANK ANGLE, V1, runway overrun calls, OBSTACLE AHEAD: options on the real aircraft.
- The GPWS / PULL UP lights and the GPWS switches on the overhead panel.
