extends Node
## Render hygiene of the aircraft exterior (aircraft_model.gd, light_parts.gd, aircraft_lights.gd, landing_pool.gd):
## every see-through or additive material has an explicit, ordered render_priority (PERFORMANCE-RULES 17), steady
## lights write no material values (rule 10), and only the tyres, not a brake disc, get the night glow.

const PROPS := ["controls/lights/nav", "controls/lights/beacon", "controls/lights/strobe", "controls/lights/landing",
	"systems/electrical/powered", "debug/lights_steady", "environment/sun_elev_deg", "fdm/gear_pos", "fdm/agl_m"]


func test_transparent_priorities_are_set_and_ordered() -> String:
	# Ground ribbons 0 < pools 1 < halos and beams < canopy glass < rain on it < clouds.
	if not (0 < ApronFloodlights.POOL_PRIORITY and ApronFloodlights.POOL_PRIORITY < LightParts.PRIORITY
			and LightParts.PRIORITY < AircraftModel.PRIO_GLASS and AircraftModel.PRIO_GLASS < AircraftModel.PRIO_RAIN
			and AircraftModel.PRIO_RAIN < CloudLayer.PRIORITY):
		return "priority order broken: pools %d, halos %d, glass %d, rain %d, clouds %d" % [ApronFloodlights.POOL_PRIORITY,
			LightParts.PRIORITY, AircraftModel.PRIO_GLASS, AircraftModel.PRIO_RAIN, CloudLayer.PRIORITY]
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "glass"
	bm.material = mat
	mi.mesh = bm
	root.add_child(mi)
	AircraftModel.fix_glass(root, true)
	var glass := mi.get_surface_override_material(0) as ShaderMaterial
	var err := ""
	if glass == null or glass.render_priority != AircraftModel.PRIO_GLASS:
		err = "canopy glass priority %s, want %d" % [glass.render_priority if glass else "none", AircraftModel.PRIO_GLASS]
	elif glass.next_pass == null or glass.next_pass.render_priority != AircraftModel.PRIO_RAIN:
		err = "rain pass on the glass must have priority %d" % AircraftModel.PRIO_RAIN
	var pt := LightParts.point(root, Vector3.ZERO, Color.RED, 1.0, 2.0, Vector3.ZERO)
	if err == "" and (pt[1] as Material).render_priority != LightParts.PRIORITY:
		err = "light halo priority %d, want %d" % [(pt[1] as Material).render_priority, LightParts.PRIORITY]
	var lp := LightParts.lamp(root, Vector3.ZERO, Vector3.FORWARD, {"beam": 20.0})
	if err == "" and ((lp[1] as Material).render_priority != LightParts.PRIORITY
			or (lp[2] as Material).render_priority != LightParts.PRIORITY):
		err = "lamp halo / beam priority must be %d" % LightParts.PRIORITY
	if err == "" and (lp[5] as LandingPool).material_override.render_priority != ApronFloodlights.POOL_PRIORITY:
		err = "landing-light pool must draw with the apron pools (priority %d)" % ApronFloodlights.POOL_PRIORITY
	root.free()
	return err


func test_steady_lights_write_nothing() -> String:
	var keep := {}
	for k in PROPS:
		keep[k] = Props.get_v(k, null)
	for k in ["controls/lights/nav", "controls/lights/beacon", "controls/lights/strobe", "controls/lights/landing",
			"systems/electrical/powered", "debug/lights_steady"]:
		Props.set_v(k, true)
	Props.set_v("environment/sun_elev_deg", -20.0)
	Props.set_v("fdm/gear_pos", 1.0)
	Props.set_v("fdm/agl_m", 1.0)
	var lights := AircraftLights.new()
	add_child(lights)
	var s := func(p: Vector3) -> Vector3: return Vector3(p.y, p.z, p.x)
	lights.build(s, {"nav": [{"pos": [0, -5, 0], "side": "left", "color": "red"}], "beacon": [{"pos": [5, 0, 1]}],
		"strobe": [{"pos": [0, 5, 0]}], "lamps": [{"pos": [-2, 0, 0], "beam": 20}]})
	var err := ""
	lights._process(0.01)
	var first := lights.writes
	var nav_bulb: StandardMaterial3D = lights._lights[0].parts[0].material_override
	if first == 0:
		err = "the first frame must write the light values"
	elif not is_equal_approx(nav_bulb.emission_energy_multiplier, 4.0):
		err = "nav bulb emission %.2f, want 4" % nav_bulb.emission_energy_multiplier
	lights._process(0.01)
	lights._process(0.01)
	if err == "" and lights.writes != first:
		err = "steady lights wrote %d values on later frames (want 0)" % (lights.writes - first)
	Props.set_v("controls/lights/nav", false)
	lights._process(0.01)
	if err == "" and (lights.writes == first or nav_bulb.emission_energy_multiplier != 0.0):
		err = "switching the nav lights off must write the bulb to exactly 0"
	for k in keep:
		if keep[k] == null:
			Props._p.erase(k)
		else:
			Props.set_v(k, keep[k])
	remove_child(lights)
	lights.free()
	return err


func test_only_tyres_glow_not_brakes() -> String:
	var path := AircraftDef.load_def("c172").path("exterior")
	if not ResourceLoader.exists(path):
		return "no c172 exterior model"
	var root: Node = (load(path) as PackedScene).instantiate()
	AircraftModel.lift_tyres(root)
	var glow := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var o := m.get_surface_override_material(i) as BaseMaterial3D
			if o != null and o.emission_enabled:
				glow[String(m.name)] = true
	root.free()
	for n in glow:
		if n.to_lower().contains("brake"):
			return "%s glows like a tyre (only the tyres should)" % n
	for n in ["LeftWheel", "RightWheel", "NoseWheel"]:
		if not glow.has(n):
			return "%s should get the night tyre glow, glowing: %s" % [n, glow.keys()]
	return ""
