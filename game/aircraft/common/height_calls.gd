class_name HeightCalls
extends RefCounted
## The A320 flight warning computer's automatic calls on the approach: radio heights, HUNDRED ABOVE, MINIMUM and RETARD.
## Pure: no Props, no nodes (gpws_player.gd feeds it). Feet, ft/min, seconds.
## Rules (A320 FCOM automatic call outs, as quoted by pilots and modelled by the FlyByWire A32NX):
##   - each height is called a little early (400 at 410, 50 at 53, 20 at 22) so that the word ends at the height;
##   - when the aircraft stays between two heights for more than 11 s (above 50 ft) or 4 s (below), the present height is
##     repeated every 4 s;
##   - RETARD: with 20 ft on a manual landing, with 10 ft when A/THR is active and an autopilot is in LAND; then again and again
##     until the levers are at idle, over the lower heights. Not with the levers at TOGA (go-around);
##   - HUNDRED ABOVE and MINIMUM: 100 ft above and at the minimum, a barometric altitude here.
##
## step(i, dt) -> Array of keys to call now: "h2500" ... "h5", "hundred_above", "minimum", "retard".
## i: ra, vs, wow, idle (bool, every lever at idle or in reverse), toga, takeoff (bool, Egpws.takeoff), autoland (bool, A/THR
##   active and an autopilot in LAND), kt (ground speed), alt (ft, on the pilot's altimeter), minimum (ft on it, NAN = none set)

const HEIGHTS := [2500, 1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10, 5]
const WORDS := {2500: "Two thousand five hundred", 2000: "Two thousand", 1000: "One thousand", 500: "Five hundred", 400: "Four hundred",
	300: "Three hundred", 200: "Two hundred", 100: "One hundred", 50: "Fifty", 40: "Forty", 30: "Thirty", 20: "Twenty", 10: "Ten", 5: "Five"}
const REARM := 1.25  # climbing this much above a height arms it again
const REPEAT_S := 4.0
const RETARD_S := 1.1  # RETARD to RETARD
const ROLL_KT := 40.0  # the roll-out is over: no more RETARD

var heights: Array = HEIGHTS
var _prev := NAN
var _done := {}
var _gap := 0.0  # s since the last height call
var _calling := false  # one of the heights has been called on this approach
var _retard_t := INF
var _retard := false
var _abm := NAN  # ft above the minimum, last step


## The radio height (ft) at which height `h` is called.
static func trigger(h: int) -> float:
	if h >= 100:
		return h + 10.0
	return h + (3.0 if h >= 50 else (2.0 if h >= 10 else 1.0))


func step(i: Dictionary, dt: float) -> Array:
	var out: Array = []
	var ra: float = i.ra
	var prev := ra if is_nan(_prev) else _prev
	_prev = ra
	_gap += dt
	_arm(ra, i.wow, i.takeoff)
	_minimum(i, out)
	var down: bool = not i.wow and not i.takeoff and float(i.vs) < -30.0
	if down:
		for h: int in heights:
			var at := trigger(h)
			if prev > at and ra <= at and not _done.has(h):
				_done[h] = true
				_calling = true
				_gap = 0.0
				out.append("h%d" % h)
	_retard_step(i, dt, out)
	if _retard:
		out = out.filter(func(k): return k != "h10" and k != "h5")
	elif down and _calling and ra > 5.0 and ra < 400.0 and _gap > (11.0 if ra > 50.0 else 4.0):
		_gap -= REPEAT_S
		out.append("h%d" % present(ra))
	return out


## The height said when the aircraft hangs between two calls: tens above 50 ft, whole feet below.
static func present(ra: float) -> int:
	return int(snappedf(ra, 10.0)) if ra > 50.0 else maxi(roundi(ra), 1)


## Text of a call key.
static func words(key: String) -> String:
	match key:
		"hundred_above": return "Hundred above"
		"minimum": return "Minimum"
		"retard": return "Retard"
	var h := int(key.trim_prefix("h"))
	return str(WORDS.get(h, str(h)))


func _arm(ra: float, wow: bool, takeoff: bool) -> void:
	if wow or takeoff:
		_done.clear()
		_calling = false
	for h in _done.keys():
		if ra > maxf(float(h) * REARM, float(h) + 20.0):
			_done.erase(h)


func _minimum(i: Dictionary, out: Array) -> void:
	var above := float(i.alt) - float(i.minimum)  # NAN with no minimum: no comparison below is true
	if not is_nan(_abm) and not i.wow and not i.takeoff and float(i.vs) < 0.0:
		for c in [[105.0, "hundred_above"], [5.0, "minimum"]]:
			if _abm > float(c[0]) and above <= float(c[0]):
				out.append(c[1])
	_abm = above


func _retard_step(i: Dictionary, dt: float, out: Array) -> void:
	var limit := trigger(10 if i.autoland else 20)
	var landing: bool = not i.takeoff and not i.toga and float(i.ra) <= limit and (float(i.kt) > ROLL_KT or not i.wow)
	var first: bool = out.has("h10") if i.autoland else out.has("h20")
	_retard = landing and (not i.idle or first) and (not i.wow or _retard)
	if not _retard:
		_retard_t = INF
		return
	_retard_t += dt
	if first or _retard_t >= RETARD_S:
		_retard_t = 0.0
		out.append("retard")
