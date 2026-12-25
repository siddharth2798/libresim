class_name CalloutVoice
extends RefCounted
## How the A320's callouts sound in the computer's own voice: which voice, and the pitch, speed and loudness of each call. Pure.
## The words shown and tested are VoiceArbiter.words(); this is only what the voice gets. docs/A320-CALLOUTS.md "The voice".
## Pronunciation: American English, so the r is sounded (ri-TARD, FOR-ty, WIND-sheer); a British voice drops it. "Glide slope" stays
## two words, "Glideslope" is read "glid-slope". The pitches follow measurements of modern Airbus callouts: heights and RETARD low
## and falling, STALL and SPEED low and short, SINK RATE, TOO LOW and WINDSHEAR high, PULL UP highest and level (no "!": it rises).

## Parts of a system voice id, the best first (SpeechService.pick). Without any of them: the first English voice.
const VOICES := ["en-us.reed", "reed", "daniel"]

const CALM := [0.97, 1.1, 1.0]  # [pitch, speed, loudness]: heights and everything not listed
const TOO_LOW := ["Too low", 1.32, 1.1, 1.3]
const PULL_UP := ["Pull up", 1.47, 0.9, 1.4]
const PARTS := {  # key: [[words, pitch, speed, loudness], ...], said one after the other
	"retard": [["Retard", 0.97, 0.95, 1.15]],
	"minimum": [["Minimum", 0.97, 1.05, 1.1]],
	"stall": [["Stall, stall", 1.0, 1.25, 1.4]],
	"speed": [["Speed, speed, speed", 1.0, 1.25, 1.25]],
	"pitch": [["Pitch, pitch", 1.0, 1.15, 1.25]],
	"windshear": [["Windshear, windshear, windshear", 1.33, 1.0, 1.4]],
	"windshear_go": [["Go around, windshear ahead", 1.33, 1.05, 1.4]],
	"windshear_takeoff": [["Windshear ahead, windshear ahead", 1.33, 1.05, 1.4]],
	"terrain_pull_up": [["Terrain ahead", 1.3, 1.1, 1.4], PULL_UP],
	"pull_up": [PULL_UP],
	"terrain": [["Terrain, terrain", 1.2, 1.1, 1.4]],
	"terrain_ahead": [["Terrain ahead, terrain ahead", 1.3, 1.1, 1.3]],
	"too_low_terrain": [TOO_LOW, ["terrain", 1.15, 1.1, 1.3]],
	"too_low_gear": [TOO_LOW, ["gear", 1.1, 1.1, 1.3]],
	"too_low_flaps": [TOO_LOW, ["flaps", 1.1, 1.1, 1.3]],
	"sink_rate": [["Sink rate, sink rate", 1.38, 1.15, 1.3]],
	"dont_sink": [["Don't sink, don't sink", 1.3, 1.15, 1.3]],
	"glideslope_hard": [["Glide slope, glide slope", 1.38, 1.15, 1.3]],
	"glideslope": [["Glide slope", 1.38, 1.15, 0.9]],
}


## [[words, pitch, speed, loudness], ...] of a call key ("h500", "pull_up" ...).
static func parts(key: String) -> Array:
	return PARTS[key] if PARTS.has(key) else [[VoiceArbiter.words(key)] + CALM]


## About how long a call takes, measured: 0.3 s to start each part, 0.08 s a letter and 0.25 s a comma.
static func seconds(key: String) -> float:
	var t := 0.0
	for p in parts(key):
		var said := str(p[0])
		t += 0.3 + (0.06 + 0.08 * said.replace(" ", "").replace(",", "").length() + 0.25 * said.count(",")) / float(p[2])
	return t


## Say a call. interrupt: cut off what is being said; the parts of one call never cut each other off.
static func say(key: String, interrupt: bool) -> void:
	for p in parts(key):
		SpeechService.speak(p[0], SpeechService.Kind.CALLOUT, interrupt, p[2], p[1], p[3], VOICES)
		interrupt = false
