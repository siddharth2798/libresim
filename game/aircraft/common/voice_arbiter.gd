class_name VoiceArbiter
extends RefCounted
## One synthetic voice at a time in the A320 cockpit: which of the alerts and calls that are due is spoken now. Pure.
## Order: stall, then windshear, then the ground proximity warnings (Airbus), and inside those the message priority table of the
## Honeywell EGPWS Pilot Guide 060-4241-000 rev D (PULL UP, TERRAIN, MINIMUM, TOO LOW TERRAIN, heights, TOO LOW GEAR,
## TOO LOW FLAPS, SINK RATE, DON'T SINK, GLIDESLOPE). A higher message cuts off a lower one that is being spoken.
##
## step(alerts, calls, dt) -> key to say now, or "". alerts: key -> counter while the condition lasts (a new number speaks it again);
## calls: keys that are said once, now or within CALL_S (a late height is worse than none), in the order they came: TWENTY, then RETARD.

const ALERTS := {  # key: [words, seconds between repeats while it lasts (0 = once, and again when the counter moves)]
	"stall": ["Stall, stall", 1.6],
	"windshear": ["Windshear, windshear, windshear", 0.0],
	"windshear_go": ["Go around, windshear ahead", 0.0],
	"windshear_takeoff": ["Windshear ahead, windshear ahead", 0.0],
	"terrain_pull_up": ["Terrain ahead, pull up", 0.0],
	"pull_up": ["Pull up", 1.3],
	"terrain": ["Terrain, terrain", 0.0],
	"terrain_ahead": ["Terrain ahead, terrain ahead", 7.0],
	"minimum": ["Minimum", 0.0],
	"too_low_terrain": ["Too low, terrain", 0.0],
	"retard": ["Retard", 0.0],
	"hundred_above": ["Hundred above", 0.0],
	"height": ["", 0.0],
	"too_low_gear": ["Too low, gear", 0.0],
	"too_low_flaps": ["Too low, flaps", 0.0],
	"sink_rate": ["Sink rate, sink rate", 0.0],
	"dont_sink": ["Don't sink, don't sink", 0.0],
	"glideslope_hard": ["Glide slope, glide slope", 3.0],
	"glideslope": ["Glide slope", 0.0],
	"pitch": ["Pitch, pitch", 2.0],
	"speed": ["Speed, speed, speed", 5.0],
	"windshear_monitor": ["Monitor radar display", 0.0],
}
const CALL_S := 1.0

var _said := {}  # alert key -> [counter, seconds since it was said]
var _queue: Array = []  # [key, age]
var _busy := 0.0
var _rank := 999  # of the message being spoken
var _calling := false  # it is one of the calls


static func rank(key: String) -> int:
	return ALERTS.keys().find(key if ALERTS.has(key) else "height")


static func words(key: String) -> String:
	return str(ALERTS[key][0]) if ALERTS.has(key) else HeightCalls.words(key)


## About how long a message takes to say.
static func seconds(key: String) -> float:
	return 0.15 + 0.3 * words(key).split(" ").size()


func step(alerts: Dictionary, calls: Array, dt: float) -> String:
	_busy = maxf(_busy - dt, 0.0)
	if alerts.has("pull_up"):  # nothing lower between one PULL UP and the next
		alerts = _down_to(alerts, "pull_up")
		calls = []
		_queue.clear()
	for k in _said.keys():
		if alerts.has(k):
			_said[k][1] = float(_said[k][1]) + dt
		else:
			_said.erase(k)
	for q in _queue:
		q[1] = float(q[1]) + dt
	_queue = _queue.filter(func(q): return float(q[1]) <= CALL_S)
	for c in calls:
		_queue.append([c, 0.0])
	var best := ""
	for k in alerts:
		if _due(k, int(alerts[k])) and (best == "" or rank(k) < rank(best)):
			best = k
	var call: bool = not _queue.is_empty() and (best == "" or rank(_queue[0][0]) < rank(best))
	if call:
		best = _queue[0][0]
	if best == "" or (_busy > 0.0 and (rank(best) >= _rank or (call and _calling))):  # a call lets the call before it finish
		return ""
	_calling = call
	if call:
		_queue.pop_front()
	else:
		_said[best] = [int(alerts[best]), 0.0]
	_busy = seconds(best)
	_rank = rank(best)
	return best


static func _down_to(alerts: Dictionary, lowest: String) -> Dictionary:
	var out := {}
	for k in alerts:
		if rank(k) <= rank(lowest):
			out[k] = alerts[k]
	return out


func _due(k: String, counter: int) -> bool:
	if not _said.has(k):
		return true
	var gap: float = ALERTS[k][1]
	return counter != int(_said[k][0]) or (gap > 0.0 and float(_said[k][1]) >= gap)
