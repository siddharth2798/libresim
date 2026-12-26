class_name FlightLogEvents
extends RefCounted
## Everything of the flight log that is an event, polled at the logger's 30 Hz from the property tree and the FDM node (nothing
## hooks into force code): configuration changes (the static columns left out of the csv rows), the damage model's events, failures,
## wheel touches with their numbers, bounces, the landing touchdown record, pause / replay edges, frame-rate slow-downs.
## Each is handed to `emit` as (type, fields); the logger timestamps it and queues a small dictionary (formatting is the writer's job).
## Polling does no allocation in the quiet case: scalars are compared with the value seen last.

const SLOW_FPS := 15.0  # docs/PERFORMANCE-RULES.md rule 28
const RESLOW_FPS := 20.0
const HIGH_M := 60.0  # above this height (about 200 ft) the contacts are not looked at
const SLOW_POLL_S := 0.19  # config, damage events and failures are looked at every sixth 30 Hz poll (5 Hz)
const WATCH := [  # [name, property, quantum (0 = integer / text), minimum seconds between two changes]
	["flaps", "controls/flaps", 0.0, 0.0], ["gear", "controls/gear", 0.0, 0.0], ["speedbrake", "controls/speedbrake", 0.25, 0.0], ["spoilers_armed", "controls/spoilers_armed", 0.0, 0.0],
	["autobrake", "controls/autobrake", 0.0, 0.0], ["reverse1", "controls/reverse_1", 0.5, 0.0], ["reverse2", "controls/reverse_2", 0.5, 0.0],
	["parking_brake", "controls/parking_brake", 0.0, 0.0], ["ap1", "ap/ap1", 0.0, 0.0], ["ap2", "ap/ap2", 0.0, 0.0],
	["athr", "ap/athr_active", 0.0, 0.0], ["fma_lat", "ap/fma/lateral", 0.0, 0.0], ["fma_vert", "ap/fma/vertical", 0.0, 0.0],
	["fcu_alt", "controls/fcu/alt_ft", 100.0, 1.0], ["fcu_spd", "controls/fcu/spd_kt", 1.0, 1.0], ["fcu_hdg", "controls/fcu/hdg_deg", 1.0, 1.0],
	["fcu_vs", "controls/fcu/vs_fpm", 100.0, 1.0], ["magnetos", "controls/magnetos", 0.0, 0.0], ["starter", "controls/starter", 0.0, 0.0],
	["mixture", "controls/mixture", 0.25, 0.5], ["sim_rate", "sim/rate", 0.0, 0.0]]
const EMPTY: Array = []

var emit: Callable  # (type: String, fields: Dictionary)
var fdm_node: FdmNode
var sampler: FlightLogSampler
var td_age := 1.0e9  # s since a landing touchdown (the sampler's rate)
var landed_n := 0  # landing touchdowns seen
var _last := {}
var _gap := {}  # watch name -> logger time of its last change
var _ids: Array = []
var _fail_keys: Array = []
var _active: Array = []  # the WATCH entries whose property exists (set by baseline())
var _fail := {}
var _events_seen := 0
var _td_n := -1.0
var _air_s := 0.0  # s with no wheel on the ground
var _touching := {}  # contact name -> bool
var _off_s := {}  # contact name -> s off the ground
var _landing_s := 1.0e9  # s since the first wheel of a landing touched
var _touches := 0
var _landing_air_s := 0.0  # s in the air before the latest landing
var _landing_td_done := true  # the touchdown record of the latest landing was written
var _bounce_s := 0.0  # s with no wheel on the ground after a landing touch
var _peak_agl := 0.0
var _fresh: Array = []
var _crashed := false
var _paused := false
var _replaying := false
var _pause_s := 0.0
var _slow := false
var _slow_s := 0.0
var _slow_min := 999.0
var _slow_t := 0.0
var _fail_n := 0
var _stopped := true
var _moved_fast := false


func setup(f: FdmNode, s: FlightLogSampler, emit_to: Callable) -> void:
	fdm_node = f
	sampler = s
	emit = emit_to
	_ids = FailureCatalog.all_ids()
	_fail_keys = _ids.map(func(id): return "failures/" + id)  # built once: no string work in the poll


## The configuration now, as the "start" event's fields; the watch list then reports only changes.
func baseline() -> Dictionary:
	var out := {}
	_active.clear()
	for w in WATCH:
		var v = _value(w)
		if v != null:
			out[w[0]] = v
			_last[w[0]] = v
			_active.append(w)  # only what this aircraft has is looked at afterwards
	return out


func _value(w: Array):
	if not Props.has(w[1]):
		return null
	var v = Props.get_v(w[1])
	if v is bool:
		return 1 if v else 0
	if v is float and float(w[2]) > 0.0:
		return snappedf(v, float(w[2]))
	if v is float:
		return int(v)
	if v is String:
		return (v as String).get_slice("\n", 0)  # the active mode; armed ones follow on the next lines
	return v


## One poll: `dt` since the last (logger time, not counting a pause), `t` logger time.
func poll(dt: float, t: float) -> void:
	_wheels(dt)  # every poll: the touch numbers are read within a tick of the contact
	td_age += dt
	_slow_t += dt
	if _slow_t < SLOW_POLL_S:  # the rest changes slowly: 10 Hz
		return
	_slow_t = 0.0
	_watch(t)
	_damage()
	_stop_check()
	_fail_n += 1
	if _fail_n >= 2:  # failures at 2.5 Hz
		_fail_n = 0
		_failures()


func _watch(t: float) -> void:
	for w in _active:
		var v = _value(w)
		if v == null:
			continue
		var old = _last.get(w[0])
		if v == old or (old != null and t - float(_gap.get(w[0], -99.0)) < float(w[3])):
			continue
		_last[w[0]] = v
		_gap[w[0]] = t
		emit.call("config", {"name": w[0], "from": old, "to": v})


func _damage() -> void:
	var ev: Array = Props.get_v("damage/events", EMPTY)
	if ev.size() < _events_seen:
		_events_seen = 0
	for i in range(_events_seen, ev.size()):
		var e := str(ev[i])
		if e.begins_with("CRASH"):
			continue  # the crash event carries it
		emit.call("damage", {"msg": e})
	_events_seen = ev.size()
	var c := Props.get_b("damage/crashed")
	if c and not _crashed:
		emit.call("crash", {"reason": str(Props.get_v("damage/reason", ""))})
	_crashed = c


func _failures() -> void:
	for i in _ids.size():
		var id: String = _ids[i]
		var on := Props.get_b(_fail_keys[i])
		if on != bool(_fail.get(id, false)):
			_fail[id] = on
			emit.call("failure", {"id": id, "on": 1 if on else 0})


## Contacts: first touches (with the numbers), the landing touchdown record, bounces.
func _wheels(dt: float) -> void:
	if _air_s > 1.0 and _landing_s > 20.0 and Props.get_f("fdm/agl_m") > HIGH_M:  # high in the air: no wheel can touch, no contact loop
		_air_s += dt
		_landing_s += dt
		return
	var gear = fdm_node.fdm.gear
	var any := false
	var fresh := _fresh
	fresh.clear()
	for c in gear.contacts:
		var inf = gear.info.get(c.name)
		var on: bool = inf != null and float(inf.get("depth", 0.0)) > 0.0
		any = any or on
		if on and not _touching.get(c.name, false) and float(_off_s.get(c.name, 99.0)) >= 0.5:
			fresh.append([c.name, inf])
		_off_s[c.name] = 0.0 if on else float(_off_s.get(c.name, 99.0)) + dt
		_touching[c.name] = on
	_landing_s += dt
	if any:
		if not fresh.is_empty() and _air_s >= 1.0:  # a landing: the first wheel after at least a second in the air
			_landing_s = 0.0
			_touches = 0
			_landing_air_s = _air_s
			_landing_td_done = false
		if _bounce_s > 0.3 and _landing_s < 15.0 and not fresh.is_empty():
			emit.call("bounce", {"air_s": snappedf(_bounce_s, 0.1), "peak_ft": int(_peak_agl)})
		_air_s = 0.0
		_bounce_s = 0.0
		_peak_agl = 0.0
	else:
		_air_s += dt
		if _landing_s < 15.0:
			_bounce_s += dt
			_peak_agl = maxf(_peak_agl, Units.m_to_ft(Props.get_f("fdm/agl_m")))
	if _landing_s < 15.0:
		for f in fresh:
			_touches += 1
			emit.call("wheel", wheel_fields(f[0], f[1], _touches))
	_touchdown(gear)


func wheel_fields(name: String, inf: Dictionary, n: int) -> Dictionary:
	var vlat := float(inf.get("vlat", 0.0))
	var vlong := float(inf.get("vlong", 0.0))
	var rel := sampler.rel(fdm_node.position_enu())
	return {"wheel": name, "n": n, "sink_fpm": int(Units.mps_to_fpm(float(inf.get("vz", 0.0)))), "vlat_ms": snappedf(vlat, 0.01), "vlong_ms": snappedf(vlong, 0.1),
		"slip_deg": snappedf(Damage.slip_deg(vlat, vlong), 0.1), "ias_kt": snappedf(Units.mps_to_kt(Props.get_f("fdm/cas_mps")), 0.1),
		"pitch_deg": snappedf(rad_to_deg(Props.get_f("fdm/pitch_rad")), 0.1), "bank_deg": snappedf(rad_to_deg(Props.get_f("fdm/roll_rad")), 0.1),
		"along_m": int(rel.along), "cross_m": snappedf(rel.cross, 0.1)}


## The damage model's record of the first wheel of a touchdown (exact, at the FDM rate); with the wheel's slip from the contact.
func _touchdown(gear) -> void:
	var td: Dictionary = Props.get_v("damage/last_touchdown", {})
	if td.is_empty() or float(td.get("n", 0.0)) == _td_n:
		return
	_td_n = float(td.n)
	var inf: Dictionary = gear.info.get(td.first_wheel, {})
	var vlat := float(inf.get("vlat", 0.0))
	var vlong := float(inf.get("vlong", 0.0))
	var rel := sampler.rel(Vector3(td.e, td.n, 0.0), rad_to_deg(float(td.heading)), rad_to_deg(float(td.track)), Props.get_f("fdm/groundspeed_mps"))
	var landing := _landing_s < 2.0 and not _landing_td_done  # the damage model's record of this landing (its first wheel, or the next)
	if landing:
		_landing_td_done = true
		td_age = 0.0
		landed_n += 1
	emit.call("touchdown", {"wheel": str(td.first_wheel), "sink_fpm": int(td.sink_fpm), "vlat_ms": snappedf(vlat, 0.01), "vlong_ms": snappedf(vlong, 0.1),
		"slip_deg": snappedf(Damage.slip_deg(vlat, vlong), 0.1), "pitch_deg": snappedf(float(td.pitch_deg), 0.1), "bank_deg": snappedf(float(td.bank_deg), 0.1),
		"ias_kt": snappedf(float(td.kias), 0.1), "g": snappedf(float(td.g), 0.01), "along_m": int(rel.along), "cross_m": snappedf(rel.cross, 0.1),
		"crab_deg": snappedf(rel.crab, 0.1), "air_s": snappedf(_landing_air_s if landing else float(td.air_time), 0.1), "landing": 1 if landing else 0})


## "stopped": on the ground and standing still after moving fast, once per run.
func _stop_check() -> void:
	var gs := Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))
	var wow := Props.get_b("fdm/wow")
	if gs > 25.0:
		_moved_fast = true
		_stopped = false
	elif wow and gs < 0.5 and _moved_fast and not _stopped:
		_stopped = true
		var rel := sampler.rel(fdm_node.position_enu())
		emit.call("stopped", {"along_m": int(rel.along), "cross_m": snappedf(rel.cross, 0.1)})


## Pause and replay edges (the clock and the rows stand still meanwhile). Returns true while the logger must not sample.
func poll_pause(dt: float) -> bool:
	if fdm_node.paused != _paused:
		_paused = fdm_node.paused
		if _paused:
			_pause_s = 0.0
			emit.call("pause", {"on": 1})
		else:
			emit.call("pause", {"on": 0, "dur_s": snappedf(_pause_s, 0.1)})
	if _paused:
		_pause_s += dt
	if fdm_node.replaying != _replaying:
		_replaying = fdm_node.replaying
		emit.call("pause", {"on": 1 if _replaying else 0, "why": "replay"})
	return _paused or _replaying


## Frame-rate slow-down (below SLOW_FPS the 120 Hz sim runs in slow motion). Not on a headless run: its frame time means nothing.
func poll_slow(dt: float, headless: bool) -> void:
	if headless or Engine.time_scale != 1.0:
		return
	var fps := Engine.get_frames_per_second()
	if not _slow and fps < SLOW_FPS and fps > 0.0:
		_slow = true
		_slow_s = 0.0
		_slow_min = fps
		emit.call("slowdown", {"on": 1, "fps": int(fps)})
	elif _slow:
		_slow_s += dt
		_slow_min = minf(_slow_min, fps)
		if fps >= RESLOW_FPS:
			_slow = false
			emit.call("slowdown", {"on": 0, "dur_s": snappedf(_slow_s, 0.1), "min_fps": int(_slow_min)})


## New attempt: forget what was seen (the aircraft is somewhere else, damage and failures are cleared).
func restart() -> void:
	_events_seen = 0
	_td_n = -1.0
	_touching.clear()
	_off_s.clear()
	_air_s = 0.0
	_landing_s = 1.0e9
	_bounce_s = 0.0
	td_age = 1.0e9
	landed_n = 0
	_crashed = false
	_fail.clear()
	_stopped = true
	_moved_fast = false
	_last.clear()
