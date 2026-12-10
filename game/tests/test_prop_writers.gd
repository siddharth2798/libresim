extends RefCounted
## Properties that were read but had no writer (found by tests/test_props_paths.gd) and now have one:
##  - engines/<n>/n1_cmd and instruments/engines/<n>/n1_cmd_pct: the N1 the FADEC commands, for the EWD's cyan mark
##    (it read ap/n1_target, which nothing ever published);
##  - ground/gpu_connected: true while the ramp crew stands with a GPU vehicle at the aircraft (external power).

const E := preload("res://tests/test_fdm_a320_engine.gd")
const R := preload("res://tests/test_ramp_service.gd")


func teardown() -> void:
	ObstacleRegistry.remove_group(R.GROUP)
	GroundVehicles.release()


func test_n1_command_is_the_fadec_target_and_zero_when_off() -> String:
	var t := E.new()
	var e: EngineTurbineFadec = t._engine()
	e.fuel_ok = true
	if e.n1_target_pct() != 0.0:
		return "engine off: the command is %.1f, want 0" % e.n1_target_pct()
	e.warm_start(0.0)
	e.throttle = 0.0
	t._spin(e, 2.0)
	var idle := e.n1_target_pct()
	e.throttle = 1.0
	t._spin(e, 40.0)
	var full := e.n1_target_pct()
	var n1 := e.n1 * 100.0
	var err := ""
	if idle < 5.0 or idle > 40.0 or full < 85.0 or full < idle + 40.0:
		err = "N1 command at idle %.1f, at TOGA %.1f %%" % [idle, full]
	elif absf(n1 - full) > 1.0:
		err = "after 40 s at TOGA the N1 (%.1f) has not reached its command (%.1f)" % [n1, full]
	e.master = false
	t._spin(e, 1.0)
	if err == "" and e.n1_target_pct() != 0.0:
		err = "engine shut down: the command stays %.1f" % e.n1_target_pct()
	return err


func test_n1_command_reaches_the_ewd_props() -> String:
	var snap: Dictionary = Props._p.duplicate(true)
	var t := E.new()
	var f: FDM = t._fdm()
	var e: EngineTurbineFadec = f.units[0].engine
	e.fuel_ok = true
	e.warm_start(0.0)
	e.throttle = 1.0
	t._spin(e, 5.0)
	FdmAirlinerProps.publish(f)
	var cmd := Props.get_f("engines/1/n1_cmd")
	var node := AirlinerEngines.new()
	node.publish(0.1)
	var shown := Props.get_f("instruments/engines/1/n1_cmd_pct")
	node.free()
	Props._p = snap
	if cmd < 85.0 or absf(cmd - e.n1_target_pct()) > 1e-6:
		return "engines/1/n1_cmd is %.1f, the engine commands %.1f" % [cmd, e.n1_target_pct()]
	if absf(shown - cmd) > 1e-6:
		return "the instrument passes %.1f on, the FDM published %.1f" % [shown, cmd]
	return ""


func test_gpu_connected_follows_the_ramp_crew() -> String:
	var had_aircraft: Variant = Session.setup.get("aircraft", null)
	var keep := {}
	var keys := ["fdm/wow", "fdm/groundspeed_mps", "controls/parking_brake", "fdm/position_enu", "fdm/heading_rad", "engine/running",
		"engine/count", "engines/1/running", "ground/gpu_connected", "ops/ramp_crew"]
	for k in keys:
		keep[k] = Props.get_v(k, null)
	var err := ""
	for ac in ["a320", "c172"]:
		Session.setup["aircraft"] = ac
		var r := _park_and_serve()
		var want: bool = r.placed.any(func(v): return v.kind == "gpu")
		if ac == "a320" and not want:
			err = "the A320 stand layout has no GPU vehicle (nothing to test)"
		elif Props.get_b("ground/gpu_connected") != want:
			err = "%s parked on its stand: gpu_connected %s, GPU vehicle placed %s" % [ac, Props.get_b("ground/gpu_connected"), want]
		else:
			Props.set_v("engines/1/running", true)  # an engine start: the crew, and with it the GPU, goes
			r.crew._process(1.0)
			if Props.get_b("ground/gpu_connected"):
				err = "%s: an engine started and the GPU is still connected" % ac
		r.crew.clear()
		r.crew.free()
		r.ops._built.RTEST.free()
		r.ops.free()
		if err != "":
			break
	for k in keep:
		if keep[k] != null:
			Props.set_v(k, keep[k])
		else:
			Props.erase(k)
	if had_aircraft != null:
		Session.setup["aircraft"] = had_aircraft
	else:
		Session.setup.erase("aircraft")
	return err


## An aircraft parked on a remote stand, brake set, engines off, the crew called: {crew, ops, placed}.
func _park_and_serve() -> Dictionary:
	var ops := AirportOps.new()
	var st: Dictionary = R._stands()[1]
	ops.data = {"RTEST": {"stands": [st], "taxi": {"nodes": {}, "edges": []}}}
	ops._built = {"RTEST": Node3D.new()}
	var crew := RampCrew.new()
	crew.setup(ops)
	var cg := GroundParams.cg_at_stand(st)
	Props.set_v("fdm/wow", true)
	Props.set_v("fdm/groundspeed_mps", 0.0)
	Props.set_v("controls/parking_brake", true)
	Props.set_v("engine/count", 1)
	Props.set_v("engines/1/running", false)
	Props.set_v("engine/running", false)
	Props.set_v("fdm/position_enu", Vector3(cg.x, cg.y, 0.0))
	Props.set_v("fdm/heading_rad", deg_to_rad(float(st.heading_deg)))
	crew._process(1.0)
	return {"crew": crew, "ops": ops, "placed": crew.placed}
