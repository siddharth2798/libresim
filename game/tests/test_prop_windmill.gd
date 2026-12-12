extends RefCounted
## The C172's fixed-pitch propeller windmills. JSBSim's prop_75in2f tables mirror their lower half about J = 1.2, so the power
## coefficient stayed positive at every advance ratio and a propeller the engine no longer drove (dead engine, idle power in a
## dive) slowed to a stop at any airspeed. A real one is turned by the airstream past the zero-thrust advance ratio: the shaft
## then drives the engine against its friction and pumping losses at a speed set by the airspeed, it stops when the air is too
## slow to beat them, and a stopped one starts again only in a fast airstream (tools/prop_windmill.py, fdm/propeller.gd).

const DT := 1.0 / 240.0


func _unit() -> PowerUnit:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.atmo.update(600.0)
	return f.units[0]


## Dead engine (magnetos off), throttle closed, propeller at rpm0 in an airstream of v m/s along the shaft, for secs.
func _run(rpm0: float, v: float, secs: float, throttle := 0.0) -> PowerUnit:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.atmo.update(600.0)
	var u: PowerUnit = f.units[0]
	u.engine.magnetos = 0
	u.engine.throttle = throttle
	u.thruster.rpm = rpm0
	for i in int(secs / DT):
		u.update(DT, f.atmo, v, v)
	return u


func test_c172_prop_tables_have_a_windmilling_branch() -> String:
	var p: Propeller = _unit().thruster
	var j0 := -1.0
	var prev: float = Table.eval2(p._cp, 0.0)
	for i in range(1, 281):
		var j := i * 0.01
		var cp: float = Table.eval2(p._cp, j)
		if prev > 0.0 and cp <= 0.0 and j0 < 0.0:
			j0 = j
		prev = cp
	if j0 < 1.15 or j0 > 1.35:
		return "zero-torque advance ratio %.2f, a fixed-pitch propeller of this pitch turns over at about 1.2 to 1.3" % j0
	var jt := -1.0
	prev = Table.eval2(p._ct, 0.0)
	for i in range(1, 281):
		var c: float = Table.eval2(p._ct, i * 0.01)
		if prev > 0.0 and c <= 0.0 and jt < 0.0:
			jt = i * 0.01
		prev = c
	if jt < 1.1 or jt > j0 + 0.001:
		return "zero thrust at J %.2f must come at or before the zero torque (%.2f)" % [jt, j0]
	for j in [1.4, 1.6, 1.8, 2.0, 2.4]:
		var cp: float = Table.eval2(p._cp, j)
		var ct: float = Table.eval2(p._ct, j)
		if cp >= 0.0 or ct >= 0.0:
			return "J %.1f: Cp %.4f Ct %.4f, both must be negative (windmilling)" % [j, cp, ct]
		# a windmill takes at most the work of its own drag: shaft power -Cp <= -Ct J (efficiency below 1)
		if cp < ct * j - 1e-4:
			return "J %.1f: Cp %.4f below Ct J = %.4f, more power out than the drag does work" % [j, cp, ct * j]
	return ""


func test_dead_engine_prop_windmills_faster_with_airspeed() -> String:
	var slow := _run(1500.0, 40.0, 25.0)  # 78 kt
	var mid := _run(1500.0, 51.4, 25.0)  # 100 kt
	var fast := _run(1500.0, 72.0, 25.0)  # 140 kt
	print("    windmilling rpm: %.0f at 78 kt, %.0f at 100 kt, %.0f at 140 kt (dead engine, throttle closed)" % [slow.thruster.rpm, mid.thruster.rpm, fast.thruster.rpm])
	if mid.thruster.rpm < 800.0 or mid.thruster.rpm > 1600.0:
		return "dead engine at 100 kt turns at %.0f rpm (about 1,000 to 1,300 expected, was 0)" % mid.thruster.rpm
	if not (slow.thruster.rpm < mid.thruster.rpm and mid.thruster.rpm < 0.85 * fast.thruster.rpm):
		return "rpm does not rise with airspeed: %.0f %.0f %.0f" % [slow.thruster.rpm, mid.thruster.rpm, fast.thruster.rpm]
	if mid.thruster.thrust >= 0.0 or mid.engine.torque >= 0.0:
		return "windmilling must be drag (%.0f N) driving the engine against its friction (%.1f N.m)" % [mid.thruster.thrust, mid.engine.torque]
	# an open throttle pumps less, so the same airspeed turns it faster
	var open := _run(1500.0, 51.4, 25.0, 1.0)
	if open.thruster.rpm <= mid.thruster.rpm:
		return "open throttle %.0f rpm should windmill faster than closed %.0f (less pumping loss)" % [open.thruster.rpm, mid.thruster.rpm]
	return ""


func test_slow_prop_stops_and_a_stopped_one_restarts_only_in_a_fast_airstream() -> String:
	var stalls := _run(800.0, 20.0, 40.0)  # 39 kt: the air cannot beat the engine's friction
	if stalls.thruster.rpm > 1.0:
		return "at 39 kt the dead engine's propeller still turns at %.0f rpm" % stalls.thruster.rpm
	var gale := _run(0.0, 28.0, 20.0)  # parked in a 54 kt wind: no creep, no flicker
	if gale.thruster.rpm != 0.0:
		return "a parked propeller in a 54 kt headwind turns at %.1f rpm" % gale.thruster.rpm
	var dive := _run(0.0, 55.0, 25.0)  # 107 kt
	if dive.thruster.rpm < 500.0:
		return "a stopped propeller at 107 kt should windmill up, rpm %.0f" % dive.thruster.rpm
	return ""
