class_name CalloutFeed
extends RefCounted
## Reads the property tree for the A320 callouts and runs their rules (egpws.gd, height_calls.gd, windshear.gd,
## terrain_ahead.gd, altitude_alert.gd, voice_arbiter.gd). gpws_player.gd turns the answer into sound.
## step(dt) -> {say: key or "", cricket, cavalry, click (bool, one-shot), chord (AltitudeAlert.*)}.
## Publishes gpws/alert (the EGPWS key on now, ""), gpws/windshear ("", "WINDSHEAR", "W/S AHEAD": the PFD; gpws/windshear_red: not a mere caution), gpws/said (last key
## spoken), gpws/count (how many).
## Reads fdm/{agl_m, wheel_depth_m, vs_mps, cas_mps, groundspeed_mps, track_rad, roll_rad, pitch_rad, alpha_rad, wow, gear_pos, flap_lever,
##   position_enu, stall_warning}, fcs/{stall_warning, alpha_prot_deg, alpha_floor}, controls/throttle[_n], engines/<n>/reverser,
##   ap/{ap1, ap2, athr_active, disconnect_warning, fma/vertical, fma/approach}, controls/fcu/alt_ft, controls/ewd/master_ack,
##   avionics/nav<n>/{kind, valid, gs_valid, gs_raw, cdi_raw, threshold_m}, instruments/pfd/alt_ft, failures/adr_*, environment/wind_ned.

const IDLE_LEVER := 0.03
const TOGA_LEVER := 0.95
const TAKEOFF_LEVER := 0.7
# fdm/flap_lever is the detent: 0 = UP, 1, 2 = 1+F, 3 = CONF 2, 4 = CONF 3, 5 = FULL
const LANDING_LEVER := 4  # CONF 3 or FULL: there is no GPWS LDG FLAP 3 switch, so both count as landing flaps
const SPEED_LEVER := 3  # CONF 2 or more
const CAT1_FT := 200.0  # MINIMUM: the category 1 decision altitude of the tuned ILS
const SPEED_LEAD_S := 2.0
const PITCH_DEG := 10.0  # PITCH PITCH: the tail strikes at 11.7 deg with the struts compressed
const CAPABILITY := {"": 0, "CAT1": 1, "CAT3 DUAL": 2}

var height_fn := Callable()  # terrain height func(e, n) -> m; invalid = no look-ahead
var fields := PackedVector3Array()  # aerodromes (x, y, elevation)
var egpws := Egpws.new()
var heights := HeightCalls.new()
var shear := Windshear.new()
var altitude := AltitudeAlert.new()
var arbiter := VoiceArbiter.new()

var _slow := 0.0
var _alt_ft := 0.0  # last good indicated altitude
var _ahead := TerrainAhead.CLEAR
var _radar := Windshear.CLEAR
var _field_nm := INF
var _alpha := NAN
var _pitch := NAN
var _alpha_rate := 0.0
var _pitch_rate := 0.0
var _capability := 0
var _count := 0


func step(dt: float) -> Dictionary:
	var i := _inputs()
	_rates(dt)
	var on := egpws.step(i, dt)
	i.takeoff = egpws.takeoff  # as of this step: at lift-off the old value let RETARD through with the levers at FLX
	_slow -= dt
	if _slow <= 0.0:  # once a second: the terrain and the storm cells ahead
		_slow = 1.0
		_look(i)
	if _ahead != TerrainAhead.CLEAR and not i.wow and float(i.ra) > 30.0:
		on["terrain_pull_up" if _ahead == TerrainAhead.WARNING else "terrain_ahead"] = 0
		if _ahead == TerrainAhead.WARNING:
			on["pull_up"] = 0
	Props.set_v("gpws/alert", "" if on.is_empty() else str(on.keys()[0]))
	var clear := on.is_empty()
	var stall := Props.get_b("fcs/stall_warning") or Props.get_b("fdm/stall_warning")
	if stall and not i.wow:
		on["stall"] = 0
	_windshear(i, on, dt)
	if clear and _low_energy(i):
		on["speed"] = 0
	if _tail_low(i):
		on["pitch"] = 0
	var calls := heights.step(i, dt)
	var say := arbiter.step(on, calls, dt)
	if say != "":
		_count += 1
		Props.set_v("gpws/said", say)
		Props.set_v("gpws/count", _count)
	var gear_or_gs: bool = i.wow or i.gear or str(Props.get_v("ap/fma/vertical", "")).begins_with("G/S") or i.autoland
	return {"say": say, "cricket": on.has("stall"), "cavalry": Props.get_b("ap/disconnect_warning"), "click": _downgraded(i),
		"chord": altitude.step(i.alt, Props.get_f("controls/fcu/alt_ft", NAN), i.ap, gear_or_gs, Props.get_b("controls/ewd/master_ack"), dt)}


func reset() -> void:
	egpws.reset()
	heights = HeightCalls.new()
	shear = Windshear.new()
	arbiter = VoiceArbiter.new()
	altitude = AltitudeAlert.new()
	_ahead = TerrainAhead.CLEAR
	_radar = Windshear.CLEAR
	_alpha = NAN
	_pitch = NAN


func _inputs() -> Dictionary:
	var gear: Variant = Props.get_v("fdm/gear_pos", 1.0)
	var ap := Props.get_b("ap/ap1") or Props.get_b("ap/ap2")
	var vert := str(Props.get_v("ap/fma/vertical", ""))
	var hi := 0.0
	var idle := true
	for n in maxi(int(Props.get_v("engine/count", 2)), 1):
		var own := "controls/throttle_%d" % (n + 1)
		var lever := Props.get_f(own if Props.has(own) else "controls/throttle")
		hi = maxf(hi, lever)
		idle = idle and (lever <= IDLE_LEVER or Props.get_f("engines/%d/reverser" % (n + 1)) > 0.05)
	if AirDataSource.ok():  # all three lost: the PFD altitude reads 0, which is no loss of height. Hold the last good one
		_alt_ft = Props.get_f("instruments/pfd/alt_ft", Altimetry.shown_ft())
	var i := {
		"ra": Units.m_to_ft(maxf(Props.get_f("fdm/agl_m") - Props.get_f("fdm/wheel_depth_m"), 0.0)),
		"alt": _alt_ft,
		"vs": Units.mps_to_fpm(Props.get_f("fdm/vs_mps")), "cas": Units.mps_to_kt(Props.get_f("fdm/cas_mps")),
		"kt": Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps")), "wow": Props.get_b("fdm/wow"),
		"gear": (gear.min() if gear is Array and not gear.is_empty() else float(gear)) > 0.98,
		"conf": roundi(Props.get_f("fdm/flap_lever")), "idle": idle, "lever": hi, "toga": hi >= TOGA_LEVER, "ap": ap,
		"autoland": ap and Props.get_b("ap/athr_active") and (vert == "LAND" or vert == "FLARE"),
		"gs_valid": false, "gs_dots": 0.0, "loc_dots": 0.0, "minimum": NAN, "takeoff": egpws.takeoff, "field_nm": _field_nm,
	}
	i.flaps = int(i.conf) >= LANDING_LEVER
	for n in [2, 1]:  # the PFD shows NAV2 first
		var b := "avionics/nav%d/" % n
		if str(Props.get_v(b + "kind", "")) == "ILS" and Props.get_b(b + "valid"):
			i.gs_valid = Props.get_b(b + "gs_valid")
			i.gs_dots = 2.0 * Props.get_f(b + "gs_raw")  # full scale is 2 dots
			i.loc_dots = 2.0 * Props.get_f(b + "cdi_raw")
			if i.gs_valid:
				i.minimum = Units.m_to_ft(Props.get_f(b + "threshold_m", NAN)) + CAT1_FT
			break
	return i


func _rates(dt: float) -> void:
	var a := Props.get_f("fdm/alpha_rad")
	var p := Props.get_f("fdm/pitch_rad")
	if not is_nan(_alpha) and dt > 0.0:
		var k := 1.0 - exp(-dt / 0.5)
		_alpha_rate = lerpf(_alpha_rate, (a - _alpha) / dt, k)
		_pitch_rate = lerpf(_pitch_rate, (p - _pitch) / dt, k)
	_alpha = a
	_pitch = p


## SPEED, SPEED, SPEED: CONF 2 or more, 100 to 2,000 ft, thrust not at TOGA, and the angle of attack about to reach the protection.
func _low_energy(i: Dictionary) -> bool:
	if i.wow or int(i.conf) < SPEED_LEVER or float(i.ra) < 100.0 or float(i.ra) > 2000.0 or i.toga or Props.get_b("fcs/alpha_floor"):
		return false
	return rad_to_deg(_alpha + maxf(_alpha_rate, 0.0) * SPEED_LEAD_S) > Props.get_f("fcs/alpha_prot_deg", INF)


## PITCH, PITCH: in the flare and on the runway after it, the nose about to rise to where the tail touches.
func _tail_low(i: Dictionary) -> bool:
	if i.takeoff or float(i.ra) > 50.0 or float(i.kt) < 60.0 or float(i.lever) >= TAKEOFF_LEVER:
		return false
	return rad_to_deg(_pitch + maxf(_pitch_rate, 0.0)) > PITCH_DEG


func _windshear(i: Dictionary, on: Dictionary, dt: float) -> void:
	var now := shear.step(i.ra, i.wow, i.takeoff, i.conf, Props.get_v("environment/wind_ned", Vector3.ZERO),
		Props.get_f("fdm/track_rad"), Props.get_f("fdm/groundspeed_mps"), dt)
	if now:
		on["windshear"] = 0
	elif _radar == Windshear.WARNING:
		on["windshear_takeoff" if i.takeoff or i.wow else "windshear_go"] = 0
	elif _radar == Windshear.CAUTION:
		on["windshear_monitor"] = 0
	Props.set_v("gpws/windshear_red", now or _radar == Windshear.WARNING)
	Props.set_v("gpws/windshear", "WINDSHEAR" if now else ("W/S AHEAD" if _radar != Windshear.CLEAR else ""))


## The radar looks below 1,500 ft; silent from 100 kt on the take-off roll to 50 ft and below 50 ft on the landing.
func _look(i: Dictionary) -> void:
	var p: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var here := Vector2(p.x, p.y)
	var gs := Props.get_f("fdm/groundspeed_mps")
	var trk := Props.get_f("fdm/track_rad")
	var field := TerrainAhead.nearest(fields, here)
	_field_nm = INF if is_nan(field.x) else here.distance_to(Vector2(field.x, field.y)) / TerrainAhead.NM
	_ahead = TerrainAhead.CLEAR
	if not i.wow and height_fn.is_valid() and float(i.cas) > 90.0:
		var turn := 9.81 * tan(clampf(Props.get_f("fdm/roll_rad"), -1.0, 1.0)) / maxf(gs, 40.0)
		_ahead = TerrainAhead.look(p, gs, trk, turn, Props.get_f("fdm/vs_mps"), height_fn, field)
	_radar = Windshear.CLEAR
	var rolling: bool = i.wow and float(i.lever) >= TAKEOFF_LEVER and float(i.kt) < 100.0
	if Props.get_f("weather/storms") > 0.0 and (rolling or (not i.wow and float(i.ra) > 50.0 and float(i.ra) < 1500.0)):
		var c := CloudPhysics.conditions()
		if str(c.kind) == CloudField.CUMULONIMBUS:
			var t := Props.get_f("environment/storm_clock_s")
			var agl := maxf(Props.get_f("fdm/agl_m"), 60.0)
			_radar = Windshear.ahead(here, trk if not i.wow else Props.get_f("fdm/heading_rad"), gs, i.wow or i.takeoff,
				func(q: Vector2) -> Vector3: return CloudStorm.sample(Vector3(q.x, q.y, p.z), agl, t, c.wind_en, float(c.storms), float(c.base_m)).wind)


## Triple click: the approach capability on the PFD dropped in the air.
func _downgraded(i: Dictionary) -> bool:
	var now := int(CAPABILITY.get(str(Props.get_v("ap/fma/approach", "")), 0))
	var was := _capability
	_capability = now
	return now < was and not i.wow
