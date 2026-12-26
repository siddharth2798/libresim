class_name SimRateGuard
extends RefCounted
## When fast time must end (core/sim_rate_control.gd asks every frame while it runs). blocked(): it cannot run at all.
## event(): something needs the pilot now, reported once when it starts, so the pilot can speed up again at once.
## too_much(): the computer does not reach the rate, so the shown number would be untrue, or it reaches it but fast time has
## pulled the picture below MIN_FPS (not when it was below that before, or when a slower rate does not help).

const LOW_FT := 1000.0  # height above the ground
const REARM_FT := 1300.0  # above this the low call is armed again (no repeat over rough ground)
const TOD_NM := 2.0  # to the FMS top of descent
const TOD_REARM_NM := 5.0  # farther than this it is armed again: just below the path the FMS puts it a little ahead once more
const WINDOW_S := 2.5  # the achieved rate is judged over this long, twice in a row
const MIN_SHARE := 0.8
const MIN_FPS := 30.0
const HITCH_S := 0.5  # one frame this long is a load or a dragged window, not the computer's speed

var _stall := false
var _ap_off := false
var _low := false
var _tod := false  # called already, or none ahead
var _damage := 0
var _failed := 0
var _fail_paths := PackedStringArray()  # the failures the pilot is told about, as the cards are (ui/notifications.gd)
var _tx := ""
var _stamp := ""
var _sim := 0.0
var _wall := 0.0
var _frames := 0
var _late := 0  # windows in a row that missed the rate
var _rough := 0  # windows in a row below MIN_FPS
var _before := 0.0  # frame rate at the last step down for the picture
var base_fps := 0.0  # frame rate at 1x, when fast time began; 0 = do not judge the picture


## Why fast time cannot run now, "" when it can; "-" = end it without a message.
static func blocked() -> String:
	if Props.get_b("damage/crashed") or Props.get_b("replay/active"):
		return "-"  # the crash card and the replay bar say it
	if Session.training != "":
		return "Lessons and challenges run at normal speed"
	if Props.get_b("fdm/wow"):
		return "Fast time works in the air"
	return ""


## Take everything as it is now: only what starts after this counts.
func rebase() -> void:
	_stall = Props.get_b("fdm/stall_warning")
	_ap_off = Props.get_b("ap/disconnect_warning")
	_low = Props.get_f("fdm/agl_m") < Units.ft_to_m(LOW_FT)  # started just above it, the call still comes
	_tod = _to_tod() < TOD_NM
	_damage = (Props.get_v("damage/events", []) as Array).size()
	_fail_paths.clear()
	var tell := bool(Session.setup.get("notify", true))
	for id in FailureCatalog.all_ids():
		if tell or id == "chip_detector":  # its cockpit light is announced even when failures are silent
			_fail_paths.append("failures/" + id)
	_failed = _count_failed()
	_stamp = str(Props.get_v("atc/stamp", ""))
	_tx = str(Props.get_v("atc/last_tx", ""))
	base_fps = Engine.get_frames_per_second()
	_before = 0.0
	reset_window()


## What has just started that needs normal speed, "" when nothing did.
func event() -> String:
	var out := ""
	var stall := Props.get_b("fdm/stall_warning")
	if stall and not _stall:
		out = "Stall warning"
	_stall = stall
	var n := (Props.get_v("damage/events", []) as Array).size()
	if n > _damage:
		out = "Aircraft damage"
	_damage = n
	var nf := _count_failed()
	if nf > _failed:
		out = "System failure"
	_failed = nf
	var off := Props.get_b("ap/disconnect_warning")
	if off and not _ap_off:
		out = "Autopilot off"
	_ap_off = off
	var agl := Units.m_to_ft(Props.get_f("fdm/agl_m"))
	if agl < LOW_FT and not _low:
		_low = true
		out = "Below 1,000 ft above the ground"
	elif agl > REARM_FT:
		_low = false
	var tod := _to_tod()
	if tod >= 0.0 and tod < TOD_NM and not _tod:
		_tod = true
		out = "Near the top of descent"
	elif tod > TOD_REARM_NM:
		_tod = false
	if _atc_called():
		out = "Air traffic control is calling"
	return out


func _count_failed() -> int:
	var n := 0
	for p in _fail_paths:
		n += int(Props.get_b(p))
	return n


## Distance to the top of descent ahead, -1 = none (tod_nm is counted from the destination: not this one).
static func _to_tod() -> float:
	return Props.get_f("avionics/fms/to_tod_nm", -1.0)


## A new transmission from a controller (not the pilot's own call, a radio note or an advisory).
func _atc_called() -> bool:
	var stamp := str(Props.get_v("atc/stamp", ""))
	if stamp == _stamp:
		return false
	_stamp = stamp
	var tx := str(Props.get_v("atc/last_tx", ""))
	if tx == _tx:
		return false
	_tx = tx
	var log: Array = Props.get_v("atc/log", [])
	return not log.is_empty() and str(log.back()[0]) == "atc"


func reset_window() -> void:
	_sim = 0.0
	_wall = 0.0
	_frames = 0
	_late = 0
	_rough = 0


## Feed one frame: `sim_s` the engine advanced and `wall_s` that passed. Why the rate has to go one step down, "" = it can stay.
func too_much(sim_s: float, wall_s: float, rate: int) -> String:
	if wall_s > HITCH_S:
		return ""
	_sim += sim_s
	_wall += wall_s
	_frames += 1
	if _wall < WINDOW_S:
		return ""
	var fps := _frames / _wall
	_late = _late + 1 if _sim < _wall * float(rate) * MIN_SHARE else 0
	_rough = _rough + 1 if base_fps >= MIN_FPS and fps < minf(MIN_FPS, base_fps * 0.9) else 0
	_sim = 0.0
	_wall = 0.0
	_frames = 0
	if _late >= 2:
		return "This computer cannot hold %d× here" % rate
	if _rough < 2:
		return ""
	if _before > 0.0 and fps < _before * 1.1:
		base_fps = 0.0  # the last step down did not help: something else is slow, so leave the rate alone
		return ""
	_before = fps
	return "%d× made the picture jerky (%d frames a second)" % [rate, roundi(fps)]
