class_name AfVertical
extends RefCounted
## Vertical modes of the autoflight (pure logic, no Props). Every mode produces a flight path angle command gamma_cmd; nz()
## turns it into the load-factor demand for the control law (`ap/cmd/nz_g`: g INCREMENT over the 1 g path hold; 0 = keep
## the path, + = pull).
##   SRS      takeoff / go-around: pitch holds V2 + 10 (AfSpeeds.srs_target), thrust manual
##   V/S      selected vertical speed (FCU)
##   OP CLB   open climb to the FCU altitude: thrust CLB, pitch holds the speed (selected or managed)
##   OP DES   open descent: thrust idle, pitch holds the speed
##   CLB/DES  managed climb / descent: same pitch laws. The FMS moves the FCU altitude at top of descent.
##   ALT*     capture of the FCU altitude: constant deceleration profile (A_CAP) ending in a linear approach
##   ALT      altitude hold of the altitude memorised at engagement (hold_m; the FCU window may be turned meanwhile);
##            "ALT CRZ" on the FMA when reached in a managed climb (the cruise level); plain ALT after a descent
##   ALT CST*, ALT CST  (cst) a managed CLB / DES levelling at a SID at-or-below / STAR at-or-above limit nearer than the FCU
##            altitude (target_m); the climb or descent goes on by itself once the FMS drops the limit (the fix is passed)
##   G/S*, G/S  glide slope capture and track (-3 deg path through the glide slope antenna)
## Armed: "ALT" (level-off ahead), "G/S" (APPR pressed).
## Speed-on-pitch laws are a PI: gamma = KP x (speed - target) + integral (bumpless at mode entry).

const G := AfInputs.G
const A_CAP := 1.0  # m/s2 vertical deceleration of the altitude capture
const K_ALT := 0.15  # 1/s: vertical speed per metre of altitude error in the final approach to the altitude
const TAU_G := 3.0  # s, flight path loop
const NZ_MAX := 0.3
const NZ_MIN := -0.2
const KP_SPD := 0.012  # rad per m/s of speed error
const KI_SPD := 0.0015
const K_GS := 0.002  # rad per m above the glide path
const GS_MAX := deg_to_rad(3.0)
const GS_CAPTURE_ABOVE := deg_to_rad(0.35)  # capture window above the path: 1 dot
const SPEED_MODES := ["SRS", "OP CLB", "OP DES", "CLB", "DES"]

var mode := ""
var armed: Array = []
var crz := false  # the ALT came from a managed CLB
var cst := false  # the ALT* / ALT is at a SID / STAR constraint (FMA ALT CST*, ALT CST), not at the FCU altitude
var cst_m := 0.0  # that constraint altitude
var cst_dir := 0.0  # +1 levelled in a managed climb, -1 in a managed descent
var gamma_cmd := 0.0
var land := false  # glide slope below 400 ft: the FMA says LAND
var _i_spd := 0.0
var hold_m := 0.0  # the altitude ALT holds: memorised when ALT engages, so a turn of the FCU altitude does not move the aircraft
var _prev_mode := ""
var _fresh := true  # first tick of a speed-on-pitch mode: initialise the integral


func reset() -> void:
	mode = ""
	armed = []
	crz = false
	cst = false
	gamma_cmd = 0.0
	land = false
	_prev_mode = ""
	_fresh = true


func set_mode(m: String) -> void:
	if m != mode:
		mode = m
		_fresh = true
		if m != "ALT":
			crz = false
		if m != "ALT" and m != "ALT*":
			cst = false


func is_speed_mode() -> bool:
	return mode in SPEED_MODES


## One tick. `spd_target` m/s (CAS) for the speed-on-pitch modes; `loc_ok` = the lateral localizer is captured.
func update(i: AfInputs, spd_target: float, loc_ok: bool) -> void:
	var alt_err: float = target_m(i) - i.alt_m
	land = false
	_follow_selection(i, alt_err)
	_gs_logic(i, loc_ok)
	if mode == "ALT" and _prev_mode != "ALT":
		hold_m = cst_m if cst else i.f.alt
	_prev_mode = mode
	match mode:
		"SRS": gamma_cmd = _speed_law(i, spd_target, 0.0, 0.2, 0.1)  # initial climb gradient as the starting integral
		"OP CLB", "CLB": gamma_cmd = _speed_law(i, spd_target, 0.0, 0.17)  # a climb mode never descends: it accelerates level at worst
		"OP DES", "DES": gamma_cmd = _speed_law(i, spd_target, -0.17, 0.0)  # a descent mode never climbs: it slows level at worst
		"V/S": gamma_cmd = _gamma_of(i, i.f.vs)
		"ALT*": gamma_cmd = _gamma_of(i, _capture_vs((cst_m - i.alt_m) if cst else alt_err))
		"ALT": gamma_cmd = _gamma_of(i, clampf(K_ALT * (hold_m - i.alt_m), -8.0, 8.0))
		"G/S*", "G/S":
			land = Units.m_to_ft(i.ra_m) < 400.0
			gamma_cmd = -i.ils.gs_rad - clampf(K_GS * i.gs_error_m(), -GS_MAX, GS_MAX)
		_: gamma_cmd = 0.0
	if i.wow:
		_fresh = true  # nothing to integrate on the ground
	_armed(i, alt_err)


## The altitude the vertical mode flies to: the FCU altitude, or in a managed climb / descent a nearer SID / STAR constraint
## (AfInputs.cstr_ceil_m / cstr_floor_m, avionics/fms_constraints.gd); once levelling at a constraint (ALT CST*, ALT CST), that one.
func target_m(i: AfInputs) -> float:
	if cst:
		return cst_m
	if mode == "CLB":
		return managed_target_m(i, 1.0)
	if mode == "DES":
		return managed_target_m(i, -1.0)
	return i.f.alt


## The managed target in direction `dir` (+1 climb, -1 descent): a constraint between the aircraft and the FCU altitude, else
## the FCU altitude. A constraint already behind the aircraft's altitude (missed) does not turn the climb into a descent.
func managed_target_m(i: AfInputs, dir: float) -> float:
	var t: float = i.f.alt
	if dir > 0.0 and i.cstr_ceil_m > 0.0 and i.cstr_ceil_m < t and i.cstr_ceil_m > i.alt_m - 15.0:
		return i.cstr_ceil_m
	if dir < 0.0 and i.cstr_floor_m > t and i.cstr_floor_m < i.alt_m + 15.0:
		return i.cstr_floor_m
	return t


func nz(i: AfInputs) -> float:
	var d := gamma_cmd - i.gamma()
	return clampf(maxf(i.tas, 20.0) / G * d / TAU_G, NZ_MIN, NZ_MAX)


func _gamma_of(i: AfInputs, vs: float) -> float:
	return asin(clampf(vs / maxf(i.tas, 20.0), -0.5, 0.5))


## Mode transitions that follow the altitude: capture, direction of OP / managed modes, ALT*, ALT.
func _follow_selection(i: AfInputs, alt_err: float) -> void:
	match mode:
		"OP CLB", "CLB", "OP DES", "DES", "V/S":
			if mode == "OP CLB" and alt_err < -30.0:
				set_mode("OP DES")
			elif mode == "OP DES" and alt_err > 30.0:
				set_mode("OP CLB")
			elif mode == "CLB" and alt_err < -30.0:
				set_mode("DES")
			elif mode == "DES" and alt_err > 30.0:
				set_mode("CLB")
			if _capture_due(i, alt_err):
				var managed := mode == "CLB"  # a managed climb levels at the cruise level; after a descent it is plain ALT
				var dir := 1.0 if mode == "CLB" else -1.0
				var at_cstr: bool = (mode == "CLB" or mode == "DES") and absf(target_m(i) - i.f.alt) > 1.0
				var t := target_m(i)
				set_mode("ALT*")  # clears crz (not ALT): set it after, or ALT CRZ never shows
				crz = managed and not at_cstr
				if at_cstr:
					cst = true
					cst_m = t
					cst_dir = dir
		"ALT*":
			if absf(alt_err) < 8.0 and absf(i.vs_mps) < 2.0:
				set_mode("ALT")
		"ALT":
			if cst and i.f.vs_mgd:  # the constraint fix is passed (or a lower / higher one is next): climb or descend on
				var nxt := managed_target_m(i, cst_dir)
				if (cst_dir > 0.0 and nxt > cst_m + 30.0) or (cst_dir < 0.0 and nxt < cst_m - 30.0):
					set_mode("CLB" if cst_dir > 0.0 else "DES")


## Level-off starts when the remaining distance equals the deceleration distance (plus the loop lag).
func _capture_due(i: AfInputs, alt_err: float) -> bool:
	var vs: float = i.f.vs if mode == "V/S" else i.vs_mps
	if mode == "V/S" and alt_err * vs <= 0.0:
		return false  # climbing away from the selected altitude: no capture
	if absf(alt_err) < 15.0:
		return mode != "V/S" or alt_err * vs > 0.0
	if alt_err * vs <= 0.0:
		return false
	return absf(alt_err) <= vs * vs / (2.0 * A_CAP) + absf(vs) * TAU_G * 0.5 + 15.0


func _capture_vs(alt_err: float) -> float:
	var e := absf(alt_err)
	var v := K_ALT * e if e < 2.0 * A_CAP / (K_ALT * K_ALT) else sqrt(2.0 * A_CAP * e)
	return signf(alt_err) * v


## Glide slope arming and capture (needs the localizer captured, G/S valid and the aircraft near the path). The window is in angle,
## as the radio beam is: up to 1 dot (0.35 deg of the 0.7 deg full scale) above the path, at least 15 m, so an aircraft a little above
## the path at the platform captures from above (before, a fixed 15 m: 50 ft above the path and level was never captured and G/S*
## never appeared); below the path the lead is the closure rate times 6 s (at least 25 m).
func _gs_logic(i: AfInputs, loc_ok: bool) -> void:
	var on := mode == "G/S*" or mode == "G/S"
	var ok: bool = i.f.appr and loc_ok and not i.ils.is_empty() and i.ils.gs_valid
	if on and not ok:
		if i.ra_m <= AfLand.GS_LOST_RA_M and i.f.appr and loc_ok and not i.ils.is_empty():
			return  # below 100 ft a lost glide slope is ignored (the flare passes the antenna, whose beam points the other way)
		set_mode("V/S")  # lost: hold the current vertical speed
		return
	if on:
		if mode == "G/S*" and absf(i.gs_error_m()) < 8.0:
			set_mode("G/S")
		return
	if ok and mode != "SRS":
		var h := i.gs_error_m()
		var lead := maxf(25.0, 6.0 * maxf(i.gs_mps, 30.0) * sin(i.ils.gs_rad))
		var above := maxf(15.0, i.gs_dist_m() * tan(GS_CAPTURE_ABOVE))
		if h < above and h > -lead:
			set_mode("G/S*")


## PI: too fast -> climb (gamma up). Starts from the present flight path angle.
func _speed_law(i: AfInputs, target: float, lo: float, hi: float, init := NAN) -> float:
	var e := i.cas - target
	if _fresh:
		_i_spd = clampf(i.gamma() - KP_SPD * e if is_nan(init) else init, lo, hi)
		_fresh = false
	var g := KP_SPD * e + _i_spd
	if g >= lo and g <= hi:
		_i_spd = clampf(_i_spd + KI_SPD * e * i.dt, lo, hi)  # no windup while saturated
	return clampf(g, lo, hi)


func _armed(i: AfInputs, alt_err: float) -> void:
	armed = []
	var dir := 0.0
	match mode:
		"OP CLB", "CLB": dir = 1.0
		"OP DES", "DES": dir = -1.0
		"V/S": dir = signf(i.f.vs) if absf(i.f.vs) > 0.3 else 0.0  # the FCU selection, not this frame's path
	if dir != 0.0 and alt_err * dir > 0.0:
		armed.append("ALT")
	if i.f.appr and mode != "G/S*" and mode != "G/S":
		armed.append("G/S")


func save_state() -> Dictionary:
	return {"mode": mode, "crz": crz, "cst": cst, "cst_m": cst_m, "cst_dir": cst_dir}


func load_state(d: Dictionary) -> void:
	mode = str(d.get("mode", ""))
	crz = bool(d.get("crz", false))
	cst = bool(d.get("cst", false))
	cst_m = float(d.get("cst_m", 0.0))
	cst_dir = float(d.get("cst_dir", 0.0))
	_fresh = true  # the speed integral restarts from the present flight path (bumpless)
