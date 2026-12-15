class_name ControlMotion
extends RefCounted
## Which control did the pilot just move, and which way? Reads HeldAircraft.wanted() (the controls/* values), so a key, a stick,
## a gamepad and a cockpit click all count the same. A control that springs back (pitch, roll, yaw, brake) counts by how far it
## is held; one that stays put (power, flaps, trim) by how far it moved since it was last at rest. After reset() nothing counts
## until everything is let go and still, so a key held over from the last question is not an answer; a control that stays put and
## has been still for SETTLE steps counts from there again. Pure, no nodes.

const SPRUNG := {"pitch": 0.5, "roll": 0.5, "yaw": 0.5, "brake": 0.5}
const STAYS := {"power": 0.1, "flaps": 0.5, "trim": 0.03}
const QUIET := 0.25  # a sprung control counts as let go below this share of full travel
const STILL := 1e-4  # change per step of a control that stays put
const SETTLE := 12

var _base := {}
var _last := {}
var _armed := false
var _quiet := {}  # axis -> steps it has been still


func reset() -> void:
	_base = {}
	_last = {}
	_armed = false


## Count from `v` at once (the pilot's hand came onto a control while the lesson was showing it).
func arm(v: Dictionary) -> void:
	_base = v.duplicate()
	_last = v.duplicate()
	_armed = true


## Feed the values now. Returns [axis, -1 | 1] when a control has been moved far enough, else [].
func step(v: Dictionary) -> Array:
	if not _armed:
		_armed = _at_rest(v)
		_base = v.duplicate()
		_last = v.duplicate()
		return []
	var best := []
	var most := 1.0
	for a in SPRUNG:
		var share := absf(float(v[a])) / float(SPRUNG[a])
		if share >= most:
			most = share
			best = [a, 1 if float(v[a]) > 0.0 else -1]
	for a in STAYS:
		var d := float(v[a]) - float(_base[a])
		if absf(d) / float(STAYS[a]) >= most:
			most = absf(d) / float(STAYS[a])
			best = [a, 1 if d > 0.0 else -1]
		_quiet[a] = int(_quiet.get(a, 0)) + 1 if absf(float(v[a]) - float(_last[a])) <= STILL else 0
		if _quiet[a] >= SETTLE:
			_base[a] = v[a]
	_last = v.duplicate()
	return best


func _at_rest(v: Dictionary) -> bool:
	if _last.is_empty():
		return false
	for a in SPRUNG:
		if absf(float(v[a])) > QUIET:
			return false
	for a in STAYS:
		if absf(float(v[a]) - float(_last[a])) > STILL:
			return false
	return true
