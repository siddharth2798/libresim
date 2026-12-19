extends "res://tests/probe_a320_pilot.gd"
## The A320 crew of the challenges (lesson_pilots_a320.gd): probe_a320_pilot.gd's loops (thrust holds Vapp, the sidestick holds the
## flight path angle, flare, roll-out) started from the challenge's own air start instead of the level intercept of the landing check,
## plus what a crosswind and an ILS need: de-crab with rudder at the flare, the ILS flown on the raw needles to the decision height
## (loc / gs in dots from avionics/nav1), configuration by lesson_pilots_a320.next_lever. Test-only.

const Pilots := preload("res://tests/lesson_pilots_a320.gd")
const OffsetLeg := preload("res://tests/offset_leg.gd")
const DOT_GS_DEG := 0.35  # one glideslope dot (nav_radios.gd: 0.7 deg full scale, 2 dots)
const DOT_LOC_DEG := 1.0  # one localizer dot: full scale is 1.5 to 3 degrees (nav_radios.gd), two dots
const DH_FT := 200.0  # decision height above the threshold: the lights are in sight, the crew flies the picture
const SETTLE_S := 3.0  # the start settles for this long, the FBW holds the attitude

var vbias := 0.0  # kt on top of Vapp (set by lesson_pilots_a320.tick)
var full_ra_ft := 1900.0
var path_low_ft := 0.0  # the short pilot flies this much below the path
var aim_shift_ft := 0.0  # the path to a nearer aim point is this much lower (--aim=m)
var ils := false
var offset := {}  # setup.air_offset: the start is off the extended centreline (tests/offset_leg.gd)
var visual := false
var _yaw_i := 0.0


## The flare starts at the same time to touch as on a level runway: an uphill runway (Leh 07 climbs about 3 %) rises to meet the
## wheels as well as the aircraft sinking, so the flare height grows by (sink + rise) / sink (1 on level ground, at most 1.8).
## rise_fpm: the ground ahead rising at the ground speed (tests/probe_a320_state.gd), vs ft/min.
static func closure_factor(rise_fpm: float, vs: float) -> float:
	if vs > -100.0 or rise_fpm <= 0.0:
		return 1.0
	return clampf((-vs + rise_fpm) / -vs, 1.0, 1.8)


func setup(state: Object, o: Dictionary, setup: Dictionary) -> void:
	rwy_hdg = state.hdg
	vbias = o.vbias
	full_ra_ft = o.full_ra_ft
	path_low_ft = o.path_low_ft
	autobrake = o.autobrake
	P.flare_ra = o.flare_ra_ft
	P.merge({"f_ff": 0.15, "f_kp": 0.32, "f_slew": 4.0, "f_ki": 0.02, "dec_ra": 80.0, "dec_kp": 0.2, "dec_kd": 0.06, "dec_ki": 0.04, "drift_k": 3.0, "off_k": 0.5, "bank_lim": 7.0, "cross_i_k": 0.002, "line_k": 0.05, "bank_k": 2.0, "rud_cross": 0.03}, true)  # de-crab in the flare (FCTM)
	for k in o.gains:
		P[k] = o.gains[k]
	ils = setup.get("radios", {}).has("nav1")
	offset = setup.get("air_offset", {})
	reverse = o.reverse
	aim_shift_ft = (State.AIM_M - o.aim_m) * tan(deg_to_rad(State.PATH_DEG)) / State.FT


func _needles() -> Vector2:  # loc, gs in dots (+ = fly right / up), (0, 0) without a signal
	if not Props.get_b("avionics/nav1/valid"):
		return Vector2.ZERO
	var gs := Props.get_b("avionics/nav1/gs_valid")
	return Vector2(Props.get_f("avionics/nav1/cdi_raw") * 2.0, Props.get_f("avionics/nav1/gs_raw") * 2.0 if gs else 0.0)


func decide(s: Dictionary, dt: float) -> void:
	var t: float = s.t
	var prev := _ias_f
	_ias_f = lerpf(_ias_f, s.ias + rng.randfn(0.0, 0.4), 1.0 - exp(-dt / 0.6))
	_ias_dot = lerpf(_ias_dot, (_ias_f - prev) / maxf(dt, 1e-3), 1.0 - exp(-dt / 2.0))
	if phase == "hands_off":
		if t < SETTLE_S:
			return
		phase = "level" if ils else "glide"
		alt_hold_ft = s.hw
		v_tgt = 160.0
		_event(t, "pilot takes over: %.0f ft, %.0f kt, %s" % [s.hw, s.ias, "ILS" if ils else "visual"])
		Props.set_v("controls/autobrake", autobrake)
	if s.wow or _td_t >= 0.0:
		if _td_t < 0.0:  # the first touch: where, and the heading error to the track (what the gear's side load measures)
			_event(t, "TD along %.0f cross %.1f crab %.1f hdg-trk %.1f vs %.0f ias %.0f bank %.1f | Vapp %.1f Vls %.1f mass %.0f" % [s.along, s.cross, wrapf(s.hdg - rwy_hdg, -180.0, 180.0),
				wrapf(s.hdg - s.trk, -180.0, 180.0), s.vs, s.ias, s.bank, vapp, s.vls, s.mass])
		_ground(s, dt)
		return
	var nd := _needles()
	if phase == "level" and nd.y != 0.0 and absf(nd.y) < 0.25 and s.hw < alt_hold_ft + 80.0:  # G/S alive and centred: capture
		phase = "glide"
		_event(t, "G/S captured: %.0f ft, %.1f nm, loc %.2f gs %.2f dots" % [s.hw, -s.along / 1852.0, nd.x, nd.y])
	if ils and not visual and s.hw <= DH_FT and phase == "glide":
		visual = true  # the decision height: the lights are in sight, the picture takes over
		_event(t, "%.0f ft: lights in sight, continuing visually (loc %.2f gs %.2f dots)" % [s.hw, nd.x, nd.y])
	if phase == "glide" and s.ra < P.flare_ra * closure_factor(float(s.get("rise_fpm", 0.0)), s.vs):
		phase = "flare"
		_event(t, "flare: ra %.1f ft, pitch %.1f, vs %.0f fpm, crab %.1f" % [s.ra, s.pitch, s.vs, wrapf(s.hdg - rwy_hdg, -180.0, 180.0)])
	if phase == "glide" or phase == "flare":
		var lever_now := Pilots.next_lever(_flaps_sel, s.ra, _ias_f, true, full_ra_ft)
		if lever_now != _flaps_sel:
			_set_flaps(t, lever_now, s)
			if lever_now == Pilots.LEVER_FULL:
				_event(t, "Vapp %.1f kt (Vls %.1f, mass %.0f kg)" % [vapp, s.vls, s.mass])
		v_tgt = vapp if _flaps_sel == FLAP_FULL else 150.0
	var d := _view(s, nd)
	_thrust(d, dt)
	_pitch(d, dt)
	_lateral(d, dt)


## Over the runway's last feet (the flare, FCTM): the rudder lines the nose up with the runway (it must be aligned with the TRACK too: the
## gear's side load is the heading's difference to the track, damage above 4 m/s), the sidestick banks into the wind to hold the track:
## sideways ground speed and offset make the bank, at most `bank_lim` degrees (the engine pods: about 9).
func _lateral(s: Dictionary, dt: float) -> void:
	var leg := OffsetLeg.track(offset, rwy_hdg, s.along, s.cross, s.gs_mps) if phase != "flare" else NAN
	if not is_nan(leg):  # an offset start (the valley into Leh): the leg to the join point, then the turn onto the line
		var bank_tgt := clampf(P.bank_k * wrapf(leg - s.trk, -180.0, 180.0), -25.0, 25.0)
		Props.set_v("controls/roll", clampf(P.roll_kp * (bank_tgt - s.bank), -0.6, 0.6))
		Props.set_v("controls/yaw", 0.0)
		return
	if not (s.ra < P.dec_ra and (phase == "flare" or phase == "glide")):
		super(s, dt)
		return
	var hdg_err := wrapf(rwy_hdg - s.hdg, -180.0, 180.0)
	_yaw_i = clampf(_yaw_i + P.dec_ki * hdg_err * dt, -0.5, 0.5)
	Props.set_v("controls/yaw", clampf(P.dec_kp * hdg_err - P.dec_kd * s.r + _yaw_i, -0.9, 0.9))
	var drift: float = s.gs_mps * sin(deg_to_rad(wrapf(s.trk - rwy_hdg, -180.0, 180.0)))  # + = to the right
	var bank_tgt := clampf(-P.drift_k * drift - P.off_k * s.cross, -P.bank_lim, P.bank_lim)
	Props.set_v("controls/roll", clampf(P.roll_kp * (bank_tgt - s.bank), -0.6, 0.6))


## The state the loops see. On the ILS above the decision height the path error is the glide slope needle and the cross error the
## localizer's; else the picture (the 3 degree path to the 300 m aim point, the centreline).
func _view(s: Dictionary, nd: Vector2) -> Dictionary:
	var d := s.duplicate()
	d.dev_ft = s.dev_ft + path_low_ft + aim_shift_ft
	if ils and not visual and phase != "flare":
		var dist := maxf(-s.along + 300.0, 300.0)
		if nd.y != 0.0:
			d.dev_ft = -nd.y * deg_to_rad(DOT_GS_DEG) * dist / 0.3048 + path_low_ft  # ft above the beam (the needle is down when above)
		d.cross = -nd.x * tan(deg_to_rad(DOT_LOC_DEG)) * dist  # the needle is right when the aircraft is left of the course
	return d
