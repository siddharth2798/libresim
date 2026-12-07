extends RefCounted
## fdm/aero_extra.gd: post-stall (Viterna-Corrigan lift and drag, autorotative roll damping, flattened pitch), the propeller's
## spiral slipstream on the fin, and world/span_gust.gd (a thermal edge under one wing). The C172 data is
## aircraft/c172/aero_extra.json.

const KT := 0.514444


func _extra() -> AeroExtra:
	return AeroExtra.for_def(AircraftDef.load_def("c172"))


## Continuous at the match point, flat-plate-like at 90 deg, nothing inside the tables' range.
func test_viterna_post_stall_shape() -> String:
	var x := _extra()
	if x == null:
		return "c172 has no aero_extra.json"
	if x.coeff_delta(0.30) != Vector2.ZERO or x.coeff_delta(0.0) != Vector2.ZERO or x.coeff_delta(-0.05) != Vector2.ZERO:
		return "post-stall changed the tables inside their range"
	var just := x.coeff_delta(0.3601)
	if absf(just.x) > 0.01 or absf(just.y) > 0.01:
		return "step at the match point: %s" % just
	var v: Dictionary = x._hi
	var at45 := AeroExtra.viterna_at(v, deg_to_rad(45.0))
	var at90 := AeroExtra.viterna_at(v, deg_to_rad(89.9))
	if at45.x < 0.7 or at45.x > 1.3 or at45.y < 0.5 or at45.y > 1.0:
		return "CL / CD at 45 deg %s (flat-plate-like 0.7..1.3 / 0.5..1.0)" % at45
	if absf(at90.x) > 0.1 or absf(at90.y - float(v.cdmax)) > 0.05:
		return "CL / CD at 90 deg %s, want ~0 / CDmax %.2f" % [at90, v.cdmax]
	return ""


## The normal envelope is bit for bit the tables (stall tests reach about 0.31 rad).
func test_inside_the_envelope_nothing_changes() -> String:
	var f := FDM.new(AircraftDef.load_def("c172"))
	var s := {"vt": 40.0, "alpha": 0.2, "alphadot": 0.0, "beta": 0.02, "qbar": 980.0, "agl": 500.0, "rho": 1.225, "u": 39.0,
		"p": 0.3, "q": 0.05, "r": 0.1, "v_induced": 3.0, "elevator": -0.1, "aileron": 0.05, "rudder": 0.02, "flap_deg": 0.0}
	var with_x: Array = f.aero.evaluate(s)
	f.aero.aero_extra = null
	var plain: Array = f.aero.evaluate(s)
	return "" if with_x[0] == plain[0] and with_x[1] == plain[1] else "alpha 0.2 differs: %s vs %s" % [with_x, plain]


## Past the stall a roll rate drives itself (autorotation); before it, it is damped.
func test_roll_damping_turns_autorotative_past_the_stall() -> String:
	var f := FDM.new(AircraftDef.load_def("c172"))
	var out := []
	for alpha in [0.2, 0.45]:
		var base := {"vt": 30.0, "alpha": alpha, "alphadot": 0.0, "beta": 0.0, "qbar": 550.0, "agl": 500.0, "rho": 1.225,
			"u": 28.0, "q": 0.0, "r": 0.0, "v_induced": 0.0, "elevator": 0.0, "aileron": 0.0, "rudder": 0.0, "flap_deg": 0.0}
		var a := base.duplicate()
		a["p"] = 0.0
		var b := base.duplicate()
		b["p"] = 0.5
		out.append(float(f.aero.evaluate(b)[1].x) - float(f.aero.evaluate(a)[1].x))  # roll moment from p alone
	if out[0] >= 0.0:
		return "roll rate not damped at alpha 0.2 (%.0f lbf ft)" % out[0]
	if out[1] <= 0.0:
		return "no autorotation at alpha 0.45 (%.0f lbf ft)" % out[1]
	return ""


## Clockwise propeller (sense +1): nose left, strongest at full power and low speed, small in cruise.
func test_slipstream_yaws_left_at_full_power() -> String:
	var x := _extra()
	var static_full := x.slipstream_yaw(470.0, 1.0, 17.0, 0.0, 1.225, 1.905)
	var climb := x.slipstream_yaw(470.0, 1.0, 4.1, 38.0, 1.225, 1.905)
	var cruise := x.slipstream_yaw(265.0, 1.0, 2.4, 51.0, 1.225, 1.905)
	if static_full >= 0.0 or climb >= 0.0 or cruise >= 0.0:
		return "slipstream should yaw nose left: %.0f %.0f %.0f N m" % [static_full, climb, cruise]
	if absf(cruise) >= absf(static_full):
		return "cruise yaw %.0f not below full-power static %.0f" % [cruise, static_full]
	if x.slipstream_yaw(470.0, -1.0, 17.0, 0.0, 1.225, 1.905) <= 0.0:
		return "a counter-clockwise propeller must yaw right"
	if x.slipstream_yaw(0.0, 1.0, 0.0, 30.0, 1.225, 1.905) != 0.0:
		return "a stopped propeller has no swirl"
	return ""


## Pro-spin controls give a sustained spin that the standard recovery stops; the tables alone (old behaviour) do not
## autorotate (they clamp at the stall).
func test_c172_spins_and_recovers() -> String:
	var spin := FdmSpinRig.fly(true)
	var old := FdmSpinRig.fly(false)
	print("    spin: %.0f deg/s at alpha %.0f deg, after recovery %.0f deg/s, %.0f m lost; tables alone %.0f deg/s at %.0f deg" % [
		spin.spin_r_dps, rad_to_deg(spin.spin_alpha), spin.recovered_r_dps, spin.alt_lost_m, old.spin_r_dps, rad_to_deg(old.spin_alpha)])
	if spin.crashed:
		return "crashed in the spin"
	if spin.spin_r_dps > -60.0 or spin.spin_alpha < 0.35:
		return "no developed left spin: %.0f deg/s, alpha %.2f rad" % [spin.spin_r_dps, spin.spin_alpha]
	if absf(spin.recovered_r_dps) > 20.0:
		return "did not recover: %.0f deg/s after the recovery inputs" % spin.recovered_r_dps
	if absf(old.spin_r_dps) >= absf(spin.spin_r_dps) * 0.8:
		return "the tables alone spin as fast (%.0f vs %.0f deg/s): the test does not see the change" % [old.spin_r_dps, spin.spin_r_dps]
	return ""


## Stronger updraft under the right wing: a roll gust that rolls left (p_g < 0 is p_aero > 0, damped by Clp to the left).
func test_thermal_edge_under_one_wing_rolls_away() -> String:
	var field := _Field.new()
	var p := SpanGust.roll_rate(field, Vector3.ZERO, 300.0, 0.0, 0.0, 11.0)  # heading north: right tip is east
	if p >= 0.0:
		return "updraft stronger on the right should give p_g < 0, got %.3f" % p
	if not is_equal_approx(p, -field.k):
		return "p_g %.4f, want -dw/span = %.4f" % [p, -field.k]
	var south := SpanGust.roll_rate(field, Vector3.ZERO, 300.0, 0.0, PI, 11.0)  # heading south: right tip is west
	if south <= 0.0:
		return "heading south the stronger lift is under the left wing: p_g should be > 0, got %.3f" % south
	if SpanGust.roll_rate(field, Vector3.ZERO, 300.0, 0.0, 0.0, 0.0) != 0.0:
		return "no span, no gust"
	return ""


## An updraft that grows eastward by k m/s per metre.
class _Field:
	var k := 0.05

	func up_at(p: Vector3, _agl: float, _dens: float) -> float:
		return 1.0 + k * p.x
