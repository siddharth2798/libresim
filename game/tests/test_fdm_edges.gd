extends RefCounted
## The C172 flight model at the edges of its data: flow from behind (parked tail into wind: fdm/aero_extra.gd, the
## d_cm rows of aircraft/c172/aero_extra.json, fdm/fdm.gd alpha rate), the castoring nose wheel in a pivot turn
## (fdm/gear_ground.gd), the flaps-down load limits (fdm/damage.gd, aircraft.json limits) and the P-factor thrust point
## (fdm/propeller.gd).

const DT := 1.0 / 120.0
const KT := 0.514444
const PSF := 47.880259


func _def() -> AircraftDef:
	return AircraftDef.load_def("c172")


## Aerodynamic coefficients [CL, CD, Cl, Cm] of the C172 at alpha (no rates, no controls, out of ground effect).
func _coeffs(f: FDM, alpha: float, p := 0.0) -> Array:
	var s := {"vt": 40.0, "alpha": alpha, "alphadot": 0.0, "beta": 0.0, "qbar": 980.0, "agl": 500.0, "rho": 1.225,
		"u": 40.0 * cos(alpha), "p": p, "q": 0.0, "r": 0.0, "v_induced": 0.0, "elevator": 0.0, "aileron": 0.0, "rudder": 0.0,
		"flap_deg": 0.0}
	var res: Array = f.aero.evaluate(s)
	var q_s := 980.0 / PSF * float(f.aero.ctx["metrics/Sw-sqft"])
	var fw: Vector3 = res[0]
	var m: Vector3 = res[1]
	return [fw.z / q_s, fw.x / q_s, m.x / (q_s * float(f.aero.ctx["metrics/bw-ft"])),
		m.y / (q_s * float(f.aero.ctx["metrics/cbarw-ft"]))]


## Parked, brakes on, 15 kt straight from behind for 20 s: the attitude stays where it sits in calm air and nothing is
## damaged. (Before: Cm 0.1 - 1.8 alpha reached +5.5 at -180 deg and alpha's +-180 deg wrap read as a huge alpha rate,
## so the tail sat down: a tail strike at 10 kt, a crash at 15.)
func test_parked_tail_into_wind_stays_put() -> String:
	var calm := FDM.new(_def())
	calm.set_on_ground(0.0, 0.0, 0.0)
	for i in 240:
		calm.step(DT)
	var p_calm := calm.euler().y
	for kt in [10.0, 15.0]:
		var f := FDM.new(_def())
		f.set_on_ground(0.0, 0.0, 0.0)
		f.wind_ned = Vector3(kt * KT, 0.0, 0.0)  # from the south, heading north
		var worst := 0.0
		for i in 2400:
			f.gear.brake_left = 1.0
			f.gear.brake_right = 1.0
			f.step(DT)
			if i >= 120:
				worst = maxf(worst, absf(f.euler().y - p_calm))
		if not f.damage.events.is_empty() or f.damage.crashed:
			return "%d kt tailwind: %s" % [kt, f.damage.events]
		if rad_to_deg(worst) > 1.0:
			return "%d kt tailwind moved the pitch %.1f deg from its calm attitude" % [kt, rad_to_deg(worst)]
	return ""


## Static pitching moment: bounded at every alpha, continuous through +-180 deg, small there; the JSBSim range and the
## existing post-stall rows unchanged.
func test_pitch_moment_bounded_and_continuous_through_180() -> String:
	var f := FDM.new(_def())
	var prev: float = _coeffs(f, -PI)[3]
	var biggest := absf(prev)
	for i in range(1, 3142):
		var a := -PI + i * 0.002
		var cm: float = _coeffs(f, a)[3]
		biggest = maxf(biggest, absf(cm))
		if absf(cm - prev) > 0.01:
			return "Cm steps %.3f at alpha %.3f" % [cm - prev, a]
		prev = cm
	var at_pi: float = _coeffs(f, PI)[3]
	var at_minus_pi: float = _coeffs(f, -PI)[3]
	if biggest > 1.2 or absf(at_pi) > 0.2 or absf(at_pi - at_minus_pi) > 0.01:
		return "Cm max %.2f, at +180 %.3f, at -180 %.3f (want <= 1.2, small and equal)" % [biggest, at_pi, at_minus_pi]
	for a in [-0.4, -0.09, 0.0, 0.1, 0.25]:  # the linear 0.1 - 1.8 alpha of the tables
		if absf(float(_coeffs(f, a)[3]) - (0.1 - 1.8 * a)) > 1e-6:
			return "Cm at %.2f rad changed: %.4f" % [a, _coeffs(f, a)[3]]
	if absf(float(_coeffs(f, 1.05)[3]) - (0.1 - 1.8 * 1.05 + 1.04)) > 1e-6:
		return "the post-stall Cm at 60 deg changed"
	return ""


## Reversed flow (past +-90 deg): the post-stall lift change stays bounded, lift and drag are continuous at +-90 and
## +-180 deg, and a roll rate there gives no runaway rolling moment. (Before: the Viterna A2 cos^2/sin term at the mirror
## angle gave dCL -210 at 179.9 deg, and the half-wing strip inherited it.)
func test_reversed_flow_lift_bounded_and_continuous() -> String:
	var x := AeroExtra.for_def(_def())
	for i in range(-3141, 3142):
		var d := x.coeff_delta(i * 0.001)
		if absf(d.x) >= 2.0 or absf(d.y) >= 2.0:
			return "post-stall change %s at alpha %.3f" % [d, i * 0.001]
	var f := FDM.new(_def())
	for side in [1.0, -1.0]:
		var prev: Array = _coeffs(f, side * 0.6)
		for i in range(1, 1271):
			var a: float = side * (0.6 + i * 0.002)
			var c: Array = _coeffs(f, a)
			if absf(c[0] - prev[0]) > 0.03 or absf(c[1] - prev[1]) > 0.03:
				return "CL / CD step at alpha %.3f: %.3f / %.3f" % [a, c[0] - prev[0], c[1] - prev[1]]
			if absf(c[0]) > 2.0:
				return "CL %.2f at alpha %.3f" % [c[0], a]
			prev = c
	var hi: Array = _coeffs(f, PI - 1e-4)
	var lo: Array = _coeffs(f, -PI + 1e-4)
	if absf(hi[0] - lo[0]) > 0.02 or absf(hi[1] - lo[1]) > 0.02:
		return "CL / CD jump through 180 deg: %.3f / %.3f vs %.3f / %.3f" % [hi[0], hi[1], lo[0], lo[1]]
	for a in [2.0, 2.8, 3.1]:
		var roll := float(_coeffs(f, a, 0.5)[2]) - float(_coeffs(f, a)[2])
		if absf(roll) > 0.5:
			return "roll coefficient %.2f from p at alpha %.1f (strip terms in reversed flow)" % [roll, a]
	return ""


## Full right pedal and full right brake at about 1500 RPM: the nose wheel castors past its 10 deg pedal range and the
## aircraft pivots, the left wingtip on a circle of about 8-10 m (C172S POH: 27 ft 5 in, the nose wheel on its 30 deg
## stop). (Before: the nose wheel was held at 10 deg with full side friction and the aircraft crept at 4 deg/s.)
func test_pivot_turn_on_the_castoring_nose_wheel() -> String:
	var f := FDM.new(_def())
	f.set_on_ground(0.0, 0.0, 0.0)
	f.engine.mixture = 1.0
	f.engine.warm_start(0.33)
	f.prop.rpm = 1500.0
	f.set_throttle(0.33)
	f.fcs.yaw = 1.0
	var tip := f.mb.body_of(Vector3(1.09728, -5.45592, 1.50876))  # LEFT_TIP
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var nose_max := 0.0
	for i in 4800:
		f.gear.brake_right = 1.0
		f.step(DT)
		if i >= 2400:
			var p := Basis(f.q) * tip
			lo = Vector2(minf(lo.x, f.pos_n + p.x), minf(lo.y, f.pos_e + p.y))
			hi = Vector2(maxf(hi.x, f.pos_n + p.x), maxf(hi.y, f.pos_e + p.y))
			nose_max = maxf(nose_max, float(f.gear.info.NOSE.get("steer", 0.0)))
	var size := hi - lo
	var radius := 0.25 * (size.x + size.y)
	print("    pivot turn: %.0f RPM, left tip radius %.1f m, yaw %.0f deg/s, nose wheel up to %.0f deg" % [
		f.prop.rpm, radius, rad_to_deg(f.w_b.z), rad_to_deg(nose_max)])
	if f.prop.rpm < 1350.0 or f.prop.rpm > 1650.0:
		return "engine at %.0f RPM, want about 1500" % f.prop.rpm
	if not f.damage.events.is_empty():
		return "events in the turn: %s" % [f.damage.events]
	if rad_to_deg(f.w_b.z) < 15.0 or absf(size.x - size.y) > 2.0:
		return "no steady pivot: yaw %.1f deg/s, tip track %.1f x %.1f m" % [rad_to_deg(f.w_b.z), size.x, size.y]
	if radius < 7.5 or radius > 10.5:
		return "left wingtip turn radius %.1f m, want about 8-10 (POH 8.4)" % radius
	if rad_to_deg(nose_max) < 12.0 or rad_to_deg(nose_max) > 30.01:
		return "nose wheel at most %.1f deg: should castor past the 10 deg pedal range, to 30 at most" % rad_to_deg(nose_max)
	return ""


## Rolling in a steady pedal turn the nose wheel stays at the pedal angle (the castor only takes over past breakout).
func test_nose_wheel_follows_the_pedals_in_a_gentle_turn() -> String:
	var g := GearGround.new(_def().config())
	var nose: Dictionary = g.contacts[0]
	var ang := deg_to_rad(10.0)
	var steady := g._castor_angle(nose, ang, Vector3(3.0, 3.0 * tan(ang) + 0.01, 0.0), 2700.0)
	if steady != ang:
		return "steady 10 deg turn: wheel at %.1f deg" % rad_to_deg(steady)
	if g._castor_angle(nose, ang, Vector3(-1.0, 0.5, 0.0), 2700.0) != ang:
		return "rolling backwards the wheel should stay at the pedal angle"
	var swung := g._castor_angle(nose, ang, Vector3(1.0, 1.0, 0.0), 2700.0)
	if swung <= ang or swung > deg_to_rad(30.0) + 1e-6:
		return "a 45 deg sideways travel should swing the wheel past 10 deg up to 30, got %.1f" % rad_to_deg(swung)
	return ""


## Flaps out, in the air: the C172S limits are +3.0 / 0 g (POH section 2), not the clean +3.8 / -1.52.
func test_flaps_down_load_limits() -> String:
	var cases := [[30.0, 3.4, true], [0.0, 3.4, false], [30.0, 2.9, false], [30.0, -0.2, true], [0.0, -0.2, false]]
	for c in cases:
		var f := FDM.new(_def())
		f.set_airborne(0.0, 0.0, 1000.0, 0.0, 35.0)
		f.fcs.flap_deg = c[0]
		f.flight_load_factor = c[1]
		f.damage._check_air_limits(f, DT)
		if f.damage.structure_damaged != c[2] or f.damage.crashed:
			return "flaps %d deg at %.1f g: damaged %s, want %s (%s)" % [c[0], c[1], f.damage.structure_damaged, c[2],
				f.damage.events]
	return ""


## P-factor (JSBSim FGPropeller): a clockwise propeller in a right sideslip (v > 0) moves the thrust point up, which is
## body z < 0; positive alpha (w > 0) moves it right (body y > 0).
func test_p_factor_thrust_point_sign() -> String:
	var prop := FDM.new(_def()).prop
	var side := prop.p_factor_offset(30.0, 5.0, 0.0)
	var up := prop.p_factor_offset(30.0, 0.0, 5.0)
	if side.y >= 0.0 or absf(side.x) > 1e-9:
		return "right sideslip: offset (body y, z) %s, want z < 0 (up)" % side
	if up.x <= 0.0 or absf(up.y) > 1e-9:
		return "positive alpha: offset %s, want y > 0" % up
	return ""
