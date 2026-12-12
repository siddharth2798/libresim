extends RefCounted
## A320 touchdown load. An oil-orifice strut absorbs a touchdown with (n - 1) growing as the sink speed squared
## (n - 1 = v^2 / (2 g eta stroke)); the upstream linear damper made it grow with the sink speed itself: about 2.1 g at
## 300 fpm and 3.2 g at 540 fpm, where the project's anchor is about 2.6 g at 600 fpm (docs/A320-STATUS.md). The main legs
## now have a small linear term plus c2 v|v| (gear_ground.gd normal_force; tools/06_jsbsim_to_json.py gear_extra).

const KT := 0.514444
const DT := 1.0 / 240.0


## Wings level at 5 deg, 137 kt, CONF FULL, 63 t, direct control holding the pitch, 1 m above the main wheels with the
## given sink speed (m/s). Returns {sink_fpm (the wheel's own, at first contact), n (peak total load factor)}.
func _drop(sink: float) -> Dictionary:
	var f := FDM.new(AircraftDef.load_def("a320"))
	f.fcs.law = null
	var tank: Dictionary = f.mb.tanks[2]
	tank.contents_kg = clampf(tank.contents_kg + 63000.0 - f.mb.mass, 0.0, tank.capacity_kg)
	f.mb.update()
	f.fcs.flap_cmd = 5
	f.fcs.flap_deg = 35.0
	f.fcs.slat_deg = 27.0
	f.fcs.gear_cmd = 1
	f.gear.gear_pos = 1.0
	var pitch := deg_to_rad(5.0)
	var alt := f.gear.wheel_depth(f.mb, Basis(FDM.euler_to_quat(0.0, pitch, 0.0))) + 1.0
	var tas := 137.0 * KT
	f.atmo.update(alt)
	f.set_airborne(0.0, 0.0, alt, 0.0, tas, pitch)
	for u in f.units:
		u.warm_start(true)
	f.fcs.settle()
	f.trim_level(tas)
	f.set_throttle(0.0)
	f.set_airborne(0.0, 0.0, alt, 0.0, tas, pitch)
	f.v_b = Basis(f.q).transposed() * Vector3(tas, 0.0, sink)
	f._alpha_prev = atan2(f.v_b.z, f.v_b.x)
	var integ := 0.0
	var t0 := -1.0
	var peak := 0.0
	for i in int(6.0 / DT):
		var e := f.euler()
		integ = clampf(integ + (pitch - e.y) * DT, -1.0, 1.0)
		f.fcs.pitch = clampf(1.5 * (pitch - e.y) + 0.5 * integ - 0.5 * f.w_b.y, -1.0, 1.0)
		f.fcs.roll = clampf(-2.0 * e.x - 0.5 * f.w_b.x, -1.0, 1.0)
		f.step(DT)
		if f.gear.wow and t0 < 0.0:
			t0 = f.time
		if t0 >= 0.0:
			peak = maxf(peak, f.load_factor)
			if f.time - t0 > 1.5:
				break
	return {"sink_fpm": f.damage.last_touchdown.get("sink_fpm", 0.0), "n": peak}


func test_a320_touchdown_load_grows_with_sink_squared() -> String:
	var soft := _drop(1.55)
	var hard := _drop(3.05)
	print("    A320 touchdown: %.0f fpm %.2f g, %.0f fpm %.2f g" % [soft.sink_fpm, soft.n, hard.sink_fpm, hard.n])
	if soft.n > 1.8:
		return "a %.0f fpm touchdown peaks at %.2f g (a strut absorbing it gives about 1.4 to 1.7)" % [soft.sink_fpm, soft.n]
	if hard.n < 2.2 or hard.n > 3.0:
		return "a %.0f fpm touchdown peaks at %.2f g, the anchor is about 2.6 g at 600 fpm" % [hard.sink_fpm, hard.n]
	# (n - 1) over the sink speed: linear damping makes the ratio equal the sink ratio (about 2), squared damping makes it about the square.
	var ratio: float = (float(hard.n) - 1.0) / maxf(float(soft.n) - 1.0, 0.01)
	var sink_ratio: float = float(hard.sink_fpm) / float(soft.sink_fpm)
	if ratio < 1.35 * sink_ratio:
		return "(n - 1) grows %.2fx for a %.2fx sink speed: still linear, not squared" % [ratio, sink_ratio]
	return ""


func test_normal_force_quadratic_damper() -> String:
	var base := GearGround.normal_force(true, 80000.0, 0.0, 0.12, 0.0, 50000.0)
	var one := GearGround.normal_force(true, 80000.0, 0.0, 0.12, 1.0, 50000.0) - base
	var two := GearGround.normal_force(true, 80000.0, 0.0, 0.12, 2.0, 50000.0) - base
	if absf(one - 50000.0) > 1.0 or absf(two - 200000.0) > 1.0:
		return "damper at 1 and 2 m/s is %.0f and %.0f N, want 50000 and 200000" % [one, two]
	if GearGround.normal_force(true, 80000.0, 4000.0, 0.12, 1.2) != GearGround.normal_force(true, 80000.0, 4000.0, 0.12, 1.2, 0.0):
		return "cq 0 must leave the linear damper alone"
	return ""


func test_a320_main_legs_keep_their_static_deflection() -> String:
	var f := FDM.new(AircraftDef.load_def("a320"))
	f.fcs.law = null
	f.set_on_ground(0.0, 0.0, 0.0)
	for i in 240 * 3:
		f.step(DT)
	for n in ["LEFT_MLG", "RIGHT_MLG"]:
		var c: float = f.gear.compression.get(n, 0.0)
		if absf(c - 0.28) > 0.03:
			return "%s sits %.3f m compressed at rest (the spring is unchanged: about 0.28 m)" % [n, c]
	for c in f.gear.contacts:
		if c.name.ends_with("MLG") and c.cq <= 0.0:
			return "%s has no quadratic damping" % c.name
	return ""
