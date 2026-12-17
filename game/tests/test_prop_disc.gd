extends Node
## Propeller discs (aircraft/common/prop_disc.gd): above idle the C172 and C208 propellers show a faint disc that fades in
## with rpm, so the turning blades no longer read as frozen dark spokes (night captures: a black four-blade cross on the
## C208). The disc is sized from the blade meshes, casts no shadow, sits on the exterior's light layer and draws before
## the canopy glass; the A320's fans keep FanBlur and get none.

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func test_prop_disc_alpha() -> String:
	if PropDisc.disc_alpha(0.0) != 0.0 or PropDisc.disc_alpha(PropDisc.RPM_CLEAR) != 0.0:
		return "no disc on a stopped or slowly windmilling prop"
	if not is_equal_approx(PropDisc.disc_alpha(2400.0), PropDisc.PEAK) or PropDisc.PEAK > 0.7:
		return "full power: a faint disc (PEAK), never solid"
	var idle := PropDisc.disc_alpha(700.0)
	if idle <= 0.02 or idle >= PropDisc.PEAK:
		return "idle (700 rpm): a fainter disc than at full power, %.2f" % idle
	if PropDisc.disc_alpha(-1800.0) != PropDisc.disc_alpha(1800.0):
		return "a reversed sign of rpm draws the same disc"
	return ""


## AircraftModel of `id` built on a settled FDM (engine at `rpm`).
func _model(id: String) -> AircraftModel:
	var f := FDM.new(AircraftDef.load_def(id))
	f.ground_height = func(_n, _e): return 0.0
	f.set_on_ground(0.0, 0.0, 0.0)
	var node := FdmNode.new()
	node.fdm = f
	_nodes.append(node)
	var m := AircraftModel.new()
	add_child(m)
	_nodes.append(m)
	m.build(node)
	return m


func test_prop_discs_on_the_propellers() -> String:
	var prev = Session.setup.get("aircraft")
	var err := ""
	for row in [["c172", 0.85, 1.0, 2], ["c208", 1.22, 1.30, 4]]:  # tip radius window (m), blades
		Session.setup["aircraft"] = row[0]
		var m := _model(row[0])
		var disc := m.get_node_or_null("PropDisc") as PropDisc
		var mi := m.find_child("prop_disc", true, false) as MeshInstance3D
		if disc == null or mi == null or disc._discs.size() != 1:
			err = "%s: one prop disc under pivot_prop" % row[0]
			break
		if mi.get_parent().name != "pivot_prop":
			err = "%s: the disc turns with the propeller pivot" % row[0]
			break
		var r := (mi.mesh as QuadMesh).size.x * 0.5
		if r < row[1] or r > row[2]:
			err = "%s: disc radius %.2f m from the blades, expected %.2f..%.2f" % [row[0], r, row[1], row[2]]
			break
		var mat := mi.material_override as ShaderMaterial
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or mat == null:
			err = "%s: the disc casts no shadow (the blades do)" % row[0]
			break
		if mat.render_priority >= AircraftModel.PRIO_GLASS:
			err = "%s: the disc draws before the canopy glass (render_priority %d)" % [row[0], mat.render_priority]
			break
		if mi.layers != LightLogic.AIRCRAFT_LAYER:
			err = "%s: the disc is on the exterior's layer, lit by its own lamps" % row[0]
			break
		if int(mat.get_shader_parameter("blades")) != row[3]:
			err = "%s: %d blades in the disc data" % [row[0], row[3]]
			break
		var hub := float(mat.get_shader_parameter("hub"))
		if hub < 0.1 or hub > 0.3:
			err = "%s: the disc starts at the spinner, hub %.2f of the tip radius" % [row[0], hub]
			break
		m.fdm_node.fdm.units[0].thruster.rpm = 2000.0
		disc._apply()
		if not is_equal_approx(float(mat.get_shader_parameter("alpha")), PropDisc.disc_alpha(2000.0)):
			err = "%s: the disc follows the propeller rpm" % row[0]
			break
	if err == "":
		Session.setup["aircraft"] = "a320"
		if _model("a320").get_node_or_null("PropDisc") != null:
			err = "the A320's fans keep FanBlur: no prop disc"
	if prev == null:
		Session.setup.erase("aircraft")
	else:
		Session.setup["aircraft"] = prev
	return err
