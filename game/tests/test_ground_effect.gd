extends RefCounted
## Ground effect and the wheels' friction. Ground effect depends on the height of the wing over its span (the aero reference
## point, McCormick; JSBSim's h_b-mac), not on the CG's: the C172's wing is 0.55 m above its CG, the C208's 1.17 m. The effect
## on lift fades with height (kCLge falls monotonically from 1.2 at the ground to 1 at about one span) and the drag factor kCDge
## rises with it. A tyre grips most when it starts to slide and less once it slides: static >= dynamic, and rubber on dry
## concrete does not reach 1 (the A320 data had 0.4 / 0.6 on the mains and 1.4 on the nose wheel).

const AIRCRAFT := ["c172", "c208", "a320"]


func _flying(id: String, cg_height: float, pitch_deg := 0.0) -> FDM:
	var f := FDM.new(AircraftDef.load_def(id))
	f.set_airborne(0.0, 0.0, cg_height, 0.0, 60.0, deg_to_rad(pitch_deg))
	f.step(1.0 / 240.0)
	return f


func test_ground_effect_height_is_the_wings_not_the_cgs() -> String:
	var c172 := _flying("c172", 3.0)
	if absf(c172.h_ref - (c172.agl + 0.55)) > 0.06:
		return "C172 wing reference %.2f m with the CG at %.2f m: the wing is 0.55 m above the CG" % [c172.h_ref, c172.agl]
	var c208 := _flying("c208", 3.0)
	if c208.h_ref < c208.agl + 1.0:
		return "C208 (high wing) reference %.2f m with the CG at %.2f m" % [c208.h_ref, c208.agl]
	var a320 := _flying("a320", 5.0)
	if a320.h_ref >= a320.agl:
		return "A320 aero reference %.2f m is not below its CG %.2f m" % [a320.h_ref, a320.agl]
	# the attitude moves the reference point about the CG: height = CG height - the down component of its body offset
	var pitched := _flying("c172", 3.0, 12.0)
	var off: Vector3 = pitched.mb.body_of(pitched._aero_rp)
	var expect: float = pitched.agl - (Basis(pitched.q) * off).z
	if absf(pitched.h_ref - expect) > 0.005 or absf(pitched.h_ref - (pitched.agl - off.z)) < 0.005:
		return "pitched 12 deg: wing height %.3f m, offset by the attitude %.3f m (unrotated %.3f m)" % [pitched.h_ref, expect, pitched.agl - off.z]
	return ""


func test_the_aero_function_sees_the_wing_height() -> String:
	var f := _flying("c172", 3.0)
	var b: float = 10.91184
	var expect: float = f.h_ref / b
	var got := _h_over_b(f)
	if absf(got - expect) > 1e-3:
		return "h/b seen by the table %.4f, wing height over span %.4f (CG height over span %.4f)" % [got, expect, f.agl / b]
	return ""


func _h_over_b(f: FDM) -> float:
	return float(f.aero.ctx["aero/h_b-mac-ft"])  # height over span: both in the same unit, a ratio


func test_ground_effect_tables_are_monotonic() -> String:
	for id in AIRCRAFT:
		var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/%s/aero.json" % id))
		for fn in a.functions:
			var n: String = fn.get("name", "")
			if n != "aero/function/kCLge" and n != "aero/function/kCDge":
				continue
			var d: Array = fn.f.table.data
			for i in range(1, d.size()):
				var step: float = float(d[i][0]) - float(d[i - 1][0])
				if n.ends_with("kCLge") and step > 1e-9:
					return "%s %s rises %.3f -> %.3f between rows %d and %d: lift's ground effect only fades with height" % [id, n, d[i - 1][0], d[i][0], i - 1, i]
				if n.ends_with("kCDge") and step < -1e-9:
					return "%s %s falls %.3f -> %.3f between rows %d and %d" % [id, n, d[i - 1][0], d[i][0], i - 1, i]
	return ""


func test_wheel_friction_is_a_tyre_on_concrete() -> String:
	for id in AIRCRAFT:
		var f := FDM.new(AircraftDef.load_def(id))
		for c in f.gear.contacts:
			if not c.wheel:
				continue
			if c.mu_s < c.mu_d or c.mu_s > 1.0 or c.mu_d < 0.3:
				return "%s %s: static %.2f dynamic %.2f (a tyre grips most when it starts to slide: static >= dynamic, at most 1)" % [id, c.name, c.mu_s, c.mu_d]
	return ""
