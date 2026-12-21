extends RefCounted
## Stopping and standing on the ground, every aircraft: an aircraft that has stopped stays stopped at idle below the
## wheels' rolling breakout (its ground speed reads a steady 0 kt), the A320 autobrake brakes to a full stop, full reverse
## does not drive an aircraft backwards, and the parking brake brakes the wheels without moving the toe brakes.
## Physics: fdm/gear_ground.gd (static hold, set_brakes), gear_retractable.gd (autobrake), powerplant.gd (reverse_share).

const A320 := preload("res://tests/test_fdm_a320.gd")
const DT := 1.0 / 120.0
const KT := 0.514444


func _a320() -> FDM:
	var f := FDM.new(AircraftDef.make("a320", A320.DATA, "res://aircraft/a320"))
	f.set_on_ground(0.0, 0.0, 0.0)
	for u in f.units:
		u.warm_start(false)  # idle
		u.engine.master = true
	f.step(DT)
	return f


func _c208() -> FDM:
	var r := C208Rig.new()
	r.ground()
	r.f.engine.throttle = 0.0
	return r.f


func _c172() -> FDM:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.set_on_ground(0.0, 0.0, 0.0)
	for u in f.units:
		u.warm_start(false)
	f.engine.throttle = 0.0
	return f


func _fdm(name: String) -> FDM:
	match name:
		"a320": return _a320()
		"c208": return _c208()
	return _c172()


func _gs(f: FDM) -> float:
	var v := f.velocity_ned()
	return Vector2(v.x, v.y).length()


func _run(f: FDM, secs: float) -> void:
	for i in int(secs / DT):
		f.step(DT)


## Highest ground speed over `secs` (m/s).
func _max_gs(f: FDM, secs: float) -> float:
	var hi := 0.0
	for i in int(secs / DT):
		f.step(DT)
		hi = maxf(hi, _gs(f))
	return hi


## Braked to a stop from 30 kt, then brakes off at idle thrust, calm air. Idle thrust is a little under the wheels'
## rolling resistance, and the friction ramp below 0.25 m/s balanced it at a creep: the A320 rolled on at 0.24 m/s, the
## C172 at 0.2, the C208 at 0.12, and the shown ground speed flickered between 0 and 1 kt for minutes.
func test_standstill_idle_does_not_creep() -> String:
	for name in ["a320", "c208", "c172"]:
		var f := _fdm(name)
		f.v_b = Vector3(15.0, 0.0, 0.0)
		f.gear.brake_left = 1.0
		f.gear.brake_right = 1.0
		var t := 0.0
		while _gs(f) > 0.05 and t < 60.0:
			f.step(DT)
			t += DT
		f.gear.brake_left = 0.0
		f.gear.brake_right = 0.0
		_run(f, 10.0)
		var hi := _max_gs(f, 10.0)
		print("    %s: stopped in %.1f s; brakes off at idle, ground speed up to %.4f m/s" % [name, t, hi])
		if t >= 60.0:
			return "%s did not stop on full brakes" % name
		if hi > 0.03:
			return "%s creeps at idle with the brakes off: %.3f m/s (%.2f kt)" % [name, hi, hi / KT]
	return ""


## A landing on autobrake MED from 60 m/s, no pedals: the autobrake let go at 1 m/s and idle thrust kept the aircraft
## rolling at 0.24 m/s for good. Now it brakes to a full stop, and the aircraft stays there.
func test_a320_autobrake_stops_dead() -> String:
	var f := _a320()
	f.v_b = Vector3(60.0, 0.0, 0.0)
	(f.gear as RetractableGear).autobrake_mode = 2
	var t := 0.0
	while _gs(f) > 0.05 and t < 90.0:
		f.step(DT)
		t += DT
	_run(f, 5.0)
	var hi := _max_gs(f, 20.0)
	print("    autobrake MED from 60 m/s: below 0.05 m/s after %.1f s, then up to %.4f m/s" % [t, hi])
	if t >= 90.0:
		return "autobrake MED never brought the aircraft to a stop (%.2f m/s after 90 s)" % _gs(f)
	return "" if hi < 0.01 else "after the autobrake stop the aircraft moves on at %.3f m/s" % hi


## Full reverse held from a standstill and from a rollout: the A320 used to back up past 140 kt and the C208 past 100 kt.
## The reversed flow is re-ingested (jet) or feeds the propeller from behind (turboprop) as the aircraft slows, so at most
## a powerback of about 2 kt is left; moving backwards it gives none.
func test_full_reverse_does_not_drive_backwards() -> String:
	for name in ["a320", "c208"]:
		for start in [0.0, 30.0]:
			var f := _fdm(name)
			f.v_b = Vector3(start, 0.0, 0.0)
			for u in f.units:
				u.engine.reverse = 1.0
			var low := 0.0
			for i in int(60.0 / DT):
				f.step(DT)
				low = minf(low, f.v_b.x)
			print("    %s full reverse from %.0f m/s for 60 s: fastest backwards %.2f m/s (%.1f kt)" % [name, start, -low, -low / KT])
			if low < -2.0 * KT:
				return "%s full reverse drove it backwards at %.1f kt" % [name, -low / KT]
	return ""


## The parking brake brakes the wheels (the FDM's park input) but is not the pedals: controls/brake_left and right, which
## the pedal animation, the control lesson and the flight log read, stay at 0 with it set. A failed brake fails both.
func test_parking_brake_is_not_the_toe_brakes() -> String:
	var keep: Dictionary = Props._p.duplicate(true)
	var k := KeyboardControls.new()
	Props.set_v("controls/parking_brake", true)
	k._process(0.1)
	var pedals := [Props.get_f("controls/brake_left"), Props.get_f("controls/brake_right")]
	k.free()
	Props._p = keep
	if pedals != [0.0, 0.0]:
		return "parking brake set: the toe brakes read %s, not 0" % [pedals]
	var f := _c172()
	var g := f.gear
	g.set_brakes(0.0, 0.0, 1.0)
	if g.brake_left != 0.0 or g.brake_right != 0.0 or g.brake_demand() != 1.0:
		return "park only: pedals %.1f/%.1f (want 0), brake demand %.1f (want 1)" % [g.brake_left, g.brake_right, g.brake_demand()]
	g.set_brakes(0.4, 0.0, 1.0, true, false)
	if g._brake_input(1) != 0.0 or g._brake_input(2) != 1.0:
		return "left brake failed: inputs %.1f / %.1f, want 0 / 1" % [g._brake_input(1), g._brake_input(2)]
	# set on the ramp (settled 3 s), then half throttle for 4 s: the wheels hold as they did on the pedals
	g.set_brakes(0.0, 0.0, 1.0)
	_run(f, 3.0)
	f.engine.throttle = 0.5
	var start := Vector2(f.pos_n, f.pos_e)
	_run(f, 4.0)
	var moved := Vector2(f.pos_n, f.pos_e).distance_to(start)
	return "" if moved < 0.05 else "parking brake set, half throttle: the C172 moved %.2f m" % moved
