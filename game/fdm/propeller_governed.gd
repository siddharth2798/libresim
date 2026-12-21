class_name PropellerGoverned
extends Thruster
## Constant-speed, full-feathering, reversible propeller with its governor (McCauley 4-blade on a PT6A, C208B).
## Thrust and power from 2-D tables C_THRUST(J, blade angle) and C_POWER(J, blade angle) at the 0.75 R blade angle,
## made by tools/33_c208_fdm_data.py (blade-element / momentum model, documented there), times a helical tip-Mach factor.
## Blade angle (deg at 0.75 R):
##   governor (prop lever 0.1..1 = 1,600..1,900 rpm): the blade moves at a rate PD-controlled on the rpm error, between the
##     low-pitch stop (flight idle) and feather; with too little power it rests on the low-pitch stop (underspeed);
##   beta / reverse (the engine's reverse 0..1): the beta valve sets the blade directly, low pitch -> beta zero at 0.5 ->
##     full reverse at 1 (the engine's fuel-topping governor keeps the rpm down); on the ground the reverse thrust fades as
##     the aircraft slows (engine config reverse_speed_table, Powerplant.reverse_share): no reversing at speed;
##   feather (prop lever < 0.05), or no governor oil (propeller below gov_min_rpm: the governor pump is driven by the
##     propeller): the feathering spring and counterweights take the blade to feather.
## Failures (engine.faults, fdm/turboprop_faults.gd): oil gone or governor failed coarse drive the blades toward feather;
## governor failed fine: the overspeed governor holds overspeed_rpm.
## A propeller turning slower than N_MIN rev/s is handled as stopped blades (drag, a little windmilling torque).
## Owns the propeller rpm: I * domega/dt = Q_engine - Q_prop.

const N_MIN := 2.0  # rev/s below which the blades count as stopped
const J_MAX := 5.0

var inertia: float
var p_factor: float
var engine: EngineTurboprop
var blade_deg := 88.0
var low_pitch_deg: float
var beta_zero_deg: float
var reverse_deg: float
var feather_deg: float
var pitch_rate: float  # deg/s, governor and beta valve
var feather_rate: float  # deg/s, spring to feather
var gov_kp: float  # deg/s per rpm of error
var gov_kd: float  # deg/s per rpm/s
var gov_min_rpm: float
var rpm_min: float
var rpm_max: float
var overspeed_rpm: float  # the overspeed governor's setting (holds the propeller when the primary governor fails fine)
var blade_area: float  # m^2, all blades (stopped-blade drag)
var _ct: Dictionary
var _cp: Dictionary
var _ct_mach: Dictionary
var _cp_mach: Dictionary
var _ct_factor := 1.0
var _ct_vs_j: Dictionary = {"rows": [0.0], "cols": null, "data": [[1.0]]}  # losses the strip model leaves out at low J
var _cp_factor := 1.0
var _rev_speed: Dictionary  # engine config reverse_speed_table (Powerplant.reverse_share), {} = none
var _rpm_prev := 0.0
var _rpm_dot := 0.0


func _init(cfg: Dictionary, engine_cfg: Dictionary, eng: EngineTurboprop) -> void:
	engine = eng
	diameter = cfg.diameter_m
	inertia = cfg.ixx_kgm2
	sense = engine_cfg.get("sense", 1.0)
	p_factor = engine_cfg.get("p_factor", 0.0)
	_rev_speed = engine_cfg.get("reverse_speed_table", {})
	var b: Dictionary = cfg.blade_deg
	low_pitch_deg = b.low_pitch
	beta_zero_deg = b.beta_zero
	reverse_deg = b.reverse
	feather_deg = b.feather
	blade_deg = feather_deg
	pitch_rate = cfg.get("pitch_rate_deg_s", 12.0)
	feather_rate = cfg.get("feather_rate_deg_s", 10.0)
	var g: Dictionary = cfg.get("governor", {})
	gov_kp = g.get("kp", 0.1)
	gov_kd = g.get("kd", 0.03)
	gov_min_rpm = g.get("min_rpm", 150.0)
	rpm_min = g.get("rpm_min", 1600.0)
	rpm_max = g.get("rpm_max", 1900.0)
	overspeed_rpm = g.get("overspeed_rpm", rpm_max * 1.04)
	blade_area = cfg.get("blade_area_m2", 0.8)
	_ct = cfg.C_THRUST
	_cp = cfg.C_POWER
	_ct_mach = cfg.CT_MACH
	_cp_mach = cfg.CP_MACH
	_ct_factor = cfg.get("ct_factor", 1.0)
	_ct_vs_j = cfg.get("ct_factor_vs_j", _ct_vs_j)
	_cp_factor = cfg.get("cp_factor", 1.0)


## rpm the governor holds at this prop lever (0 FEATHER, 0.1 MIN .. 1 MAX).
func governed_rpm(lever: float) -> float:
	return lerpf(rpm_min, rpm_max, clampf((lever - 0.1) / 0.9, 0.0, 1.0))


## Blade angle the beta valve sets for reverse 0..1 (0 = the low-pitch stop).
func beta_blade(rev: float) -> float:
	if rev <= 0.5:
		return lerpf(low_pitch_deg, beta_zero_deg, rev / 0.5)
	return lerpf(beta_zero_deg, reverse_deg, (rev - 0.5) / 0.5)


func in_beta() -> bool:
	return engine.reverse > 0.0


func feathered() -> bool:
	return blade_deg >= feather_deg - 3.0


## Blade travel 0 (low-pitch stop or finer) .. 1 (full reverse) for the beta indication.
func beta_fraction() -> float:
	return clampf((low_pitch_deg - blade_deg) / (low_pitch_deg - reverse_deg), 0.0, 1.0)


func update(dt: float, engine_torque: float, v_axial: float, rho: float, sound_speed: float) -> void:
	_rpm_dot = lerpf(_rpm_dot, (rpm - _rpm_prev) / maxf(dt, 1e-6), clampf(dt * 40.0, 0.0, 1.0))
	_rpm_prev = rpm
	_move_blade(dt)
	var n := rpm / 60.0
	var d := diameter
	var v := maxf(v_axial, 0.0)
	if n > N_MIN:
		advance_ratio = minf(v / (n * d), J_MAX)
		var tip_mach := sqrt(pow(PI * d * n, 2.0) + v * v) / sound_speed
		var ct := Table.eval2(_ct, advance_ratio, blade_deg) * Table.eval2(_ct_mach, tip_mach) * _ct_factor \
			* Table.eval2(_ct_vs_j, advance_ratio)
		var cp := Table.eval2(_cp, advance_ratio, blade_deg) * Table.eval2(_cp_mach, tip_mach) * _cp_factor
		thrust = ct * rho * n * n * pow(d, 4.0)
		if thrust < 0.0 and in_beta():  # reverse fades as the aircraft slows (rolling back, J reads 0: full static thrust)
			thrust *= Powerplant.reverse_share(_rev_speed, engine.on_ground, engine.ground_v)
		torque = cp * rho * n * n * pow(d, 5.0) / TAU
	else:
		advance_ratio = J_MAX
		var q := 0.5 * rho * v * v
		var a := deg_to_rad(blade_deg)
		thrust = -q * blade_area * (0.03 + 1.1 * pow(cos(a), 2.0))
		torque = -q * blade_area * 0.35 * d * 0.5 * sin(a) * cos(a)  # flow on the stopped blades turns them
	var area := PI * d * d / 4.0
	v_induced = 0.5 * (-v + sqrt(maxf(v * v + 2.0 * maxf(thrust, 0.0) / (rho * area), 0.0)))
	var omega := rpm * TAU / 60.0
	omega = maxf(omega + (engine_torque - torque) / inertia * dt, 0.0)
	rpm = omega * 60.0 / TAU


func _move_blade(dt: float) -> void:
	var target := blade_deg
	var rate := pitch_rate
	var drift := engine.faults.blade_drift(engine.oil_press_pa, feather_deg)  # oil gone / governor failed coarse
	if rpm < gov_min_rpm or engine.prop_lever < 0.05:
		target = feather_deg  # no governor oil, or the lever in FEATHER: spring and counterweights
		rate = feather_rate
	elif not drift.is_empty():
		target = drift[0]
		rate = drift[1]
	elif in_beta():
		target = beta_blade(engine.reverse)
	else:
		# governor failed fine: the blades run fine until the overspeed governor takes over at its own setting
		var set_rpm := overspeed_rpm if engine.faults.gov_fine else governed_rpm(engine.prop_lever)
		var step := clampf(gov_kp * (rpm - set_rpm) + gov_kd * _rpm_dot, -pitch_rate, pitch_rate) * dt
		blade_deg = clampf(blade_deg + step, low_pitch_deg, feather_deg)
		return
	blade_deg = move_toward(blade_deg, target, rate * dt)


## Out of feather onto the low-pitch stop (a running engine at a start).
func unfeather() -> void:
	blade_deg = low_pitch_deg
	_rpm_dot = 0.0


## Feathered and still (cold and dark).
func feather_now() -> void:
	blade_deg = feather_deg
	rpm = 0.0
	_rpm_prev = 0.0
	_rpm_dot = 0.0


## Trim: the governed rpm and the blade angle that absorbs gas power `power_w` at true airspeed v (bisection on C_POWER).
func settle(power_w: float, v: float, rho: float, _eng: EngineTurboprop) -> void:
	if in_beta() or engine.prop_lever < 0.05:
		return
	var n := governed_rpm(engine.prop_lever) / 60.0
	var j := minf(maxf(v, 0.0) / (n * diameter), J_MAX)
	var want := power_w / (rho * pow(n, 3.0) * pow(diameter, 5.0))
	var lo := low_pitch_deg
	var hi := minf(feather_deg, 60.0)
	if Table.eval2(_cp, j, lo) * _cp_factor >= want:
		blade_deg = lo
	else:
		for i in 30:
			var mid := 0.5 * (lo + hi)
			if Table.eval2(_cp, j, mid) * _cp_factor < want:
				lo = mid
			else:
				hi = mid
		blade_deg = 0.5 * (lo + hi)
	rpm = n * 60.0
	_rpm_prev = rpm
	_rpm_dot = 0.0


func angular_momentum() -> float:
	return sense * inertia * rpm * TAU / 60.0


## Thrust-line offset (m) from P-factor, as (body y, body z): same law as Propeller.p_factor_offset.
func p_factor_offset(u: float, v: float, w: float) -> Vector2:
	var tv := sqrt(v * v + w * w)
	if p_factor < 1e-4 or tv < 1e-4:
		return Vector2.ZERO
	var f := sense * p_factor * atan2(tv, u) / tv * 0.0254
	return Vector2(f * w, -f * v)
