class_name LogbookTracker
extends RefCounted
## What the logbook learns about one flight (one attempt: F5 / Try again start a new one), from a look at the aircraft a few times a
## second (core/logbook_recorder.gd feeds observe()). Pure numbers, no nodes; it does not depend on the flight log (the logbook
## must work with that switched off). Rules (docs/USAGE.md "Logbook"):
##   a LANDING is a touchdown after at least MIN_AIR_S seconds in the air that reached MIN_PEAK_M above the ground (a bounce, a
##   hop, a spawn on the ground and a loaded saved flight are not); a touchdown that crashes the aircraft is not a landing;
##   the clock (total_s) and the air time (air_s) stop while paused, in a replay and once the aircraft has crashed;
##   a session is TINY (not logged) when it lasted under TINY_S, never took off, never taxied, never landed and did not crash.
## observe(h, o): h = seconds since the last look, o = {wow, agl (m), gs (m/s), vs (m/s, up positive), crashed, td (the damage
## model's last touchdown record, {} if none), pos (Vector3, ENU m)}.

const MIN_AIR_S := 5.0
const MIN_PEAK_M := 15.0  # 50 ft
const JUMP_M := 400.0  # a bigger step between two looks is a load or a teleport, not flying
const MOVE_MPS := 2.5  # on the ground faster than this = taxiing (a pushback is slower)
const TD_WINDOW_S := 3.0  # a crash this soon after a touchdown was that touchdown
const TINY_S := 60.0

var total_s := 0.0
var air_s := 0.0
var landings := 0
var sinks: Array[int] = []  # fpm of each counted landing
var crashed := false
var took_off := false  # left the ground (an airborne start does not count)
var taxied := false
var on_ground := true  # as of the last look
var looks := 0
var landing_pos := Vector3.ZERO  # where the last landing was
var end_pos := Vector3.ZERO
var _air_run := 0.0
var _peak := 0.0
var _was_air := false
var _prev_wow := true
var _prev_vs := 0.0
var _last_landing_t := -1.0e9
var _td_mark := ""
var _pos := Vector3.ZERO


func observe(h: float, o: Dictionary) -> void:
	if crashed:
		return
	var pos: Vector3 = o.get("pos", Vector3.ZERO)
	if looks > 0 and Vector2(pos.x - _pos.x, pos.y - _pos.y).length() > JUMP_M:
		_air_run = 0.0
		_peak = 0.0
		_was_air = false
	_pos = pos
	end_pos = pos
	var wow: bool = o.get("wow", true)
	var td: Dictionary = o.get("td", {})
	var key := "%s,%s" % [td.get("n", 0), td.get("e", 0)] if not td.is_empty() else ""
	var fresh := key != "" and key != _td_mark
	if key != "":
		_td_mark = key
	total_s += h
	if not wow:
		air_s += h
		_air_run += h
		_peak = maxf(_peak, float(o.get("agl", 0.0)))
		if looks > 0 and _prev_wow:
			took_off = true
	else:
		if _was_air:
			_touch(float(td.get("sink_fpm", 0.0)) if fresh else maxf(-_prev_vs, 0.0) * 196.85, pos)
		if float(o.get("gs", 0.0)) > MOVE_MPS:
			taxied = true
		_air_run = 0.0
		_peak = 0.0
	_was_air = not wow
	_prev_wow = wow
	_prev_vs = float(o.get("vs", 0.0))
	on_ground = wow
	looks += 1
	if o.get("crashed", false):
		_crash()


func _touch(sink_fpm: float, pos: Vector3) -> void:
	if _air_run >= MIN_AIR_S and _peak >= MIN_PEAK_M:
		landings += 1
		sinks.append(int(round(sink_fpm)))
		landing_pos = pos
		_last_landing_t = total_s


func _crash() -> void:
	crashed = true
	if landings > 0 and total_s - _last_landing_t < TD_WINDOW_S:  # the crash was the touchdown
		landings -= 1
		sinks.pop_back()


## Opened and closed with nothing worth a line (docs/USAGE.md "Logbook": not logged).
func is_tiny() -> bool:
	return total_s < TINY_S and not crashed and landings == 0 and not took_off and not taxied


## The one word of the flight. `complete`: a lesson or challenge was finished (and the aircraft did not crash).
func outcome(complete := false) -> String:
	if crashed:
		return "Crashed"
	if (landings > 0 and on_ground) or complete:
		return "Landed"
	return "Abandoned"
