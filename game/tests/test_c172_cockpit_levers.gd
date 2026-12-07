extends Node
## The C172 3D cockpit controls (aircraft.json cockpit.levers, models/interior.glb pivots from
## tools/blender/c172_interior_pivots.py): yokes, throttle and mixture move with the property tree; switches, key, fuel
## selector, shutoff, flaps, trim wheel, parking brake and alternate static work with a click through CockpitPick.

const SWITCHES := {"battery": "controls/electrical/master_bat", "alternator": "controls/electrical/master_alt",
	"avionics": "controls/electrical/avionics", "taxi_light": "controls/lights/taxi", "landing_light": "controls/lights/landing",
	"pitot_heat": "controls/electrical/pitot_heat", "nav_lights": "controls/lights/nav", "beacon": "controls/lights/beacon",
	"strobes": "controls/lights/strobe", "parking_brake": "controls/parking_brake", "alt_static": "systems/alternate_static",
	"fuel_shutoff": "controls/fuel/shutoff"}

var _saved := {}


func teardown() -> void:
	for p in _saved:
		if _saved[p] == null:
			Props._p.erase(p)
		else:
			Props.set_v(p, _saved[p])
	_saved.clear()
	CockpitPickStep.release()


func _keep(paths: Array) -> void:
	for p in paths:
		if not _saved.has(p):
			_saved[p] = Props.get_v(p, null)


func _levers() -> Dictionary:
	return AircraftDef.load_def("c172").section("cockpit").get("levers", {})


## The interior glb in the tree at the origin (glb frame = global frame) with its levers built. Caller frees [0].
func _rig() -> Array:
	var glb: Node3D = (load("res://aircraft/c172/models/interior.glb") as PackedScene).instantiate()
	add_child(glb)
	var lv := CockpitLevers.new()
	glb.add_child(lv)
	lv.build(glb, _levers())
	return [glb, lv]


func _item(lv: CockpitLevers, id: String) -> Dictionary:
	for it in lv._items:
		if str((it.node as Node).name) == "pivot_" + id:
			return it
	return {}


## Snap every lever to the current props (the first cockpit frame).
func _pose(lv: CockpitLevers) -> void:
	_keep(["view/mode"])
	Props.set_v("view/mode", "Cockpit")
	lv._active = false
	lv._process(0.0)


func test_c172_every_lever_has_its_pivot() -> String:
	var spec := _levers()
	var r := _rig()
	var glb: Node = r[0]
	var built: int = (r[1] as CockpitLevers)._items.size()
	var err := ""
	var n := 0
	for k in spec:
		var s = spec[k]
		if not s is Dictionary:
			continue
		n += 1
		var pv := glb.find_child("pivot_" + k, true, false)
		if pv == null or pv.get_class() != "Node3D":
			err = "pivot_%s missing or not a plain Node3D (%s)" % [k, pv.get_class() if pv else "none"]
		elif not s.has("at") and pv.get_child_count() == 0:
			err = "pivot_%s holds no mesh" % k
		for i in range(1, (s.get("map", []) as Array).size()):
			if s.map[i][0] <= s.map[i - 1][0]:
				err = "%s: map not ascending" % k
		if err != "":
			break
	for gone in ["FuelSelectorLeft", "FuelSelectorRight", "FuelSelectorOff"]:  # one selector handle, not a cross of four
		if err == "" and glb.find_child(gone, true, false) != null:
			err = "%s should be dropped" % gone
	glb.free()
	if err != "":
		return err
	return "" if n >= 20 and built == n else "built %d of %d levers" % [built, n]


func test_c172_throttle_and_mixture_slide_in() -> String:
	_keep(["controls/throttle", "controls/mixture"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var thr := _item(lv, "throttle")
	var mix := _item(lv, "mixture")
	Props.set_v("controls/throttle", 0.0)
	Props.set_v("controls/mixture", 0.0)
	_pose(lv)
	var t0: Vector3 = (thr.node as Node3D).position
	var m0: Vector3 = (mix.node as Node3D).position
	Props.set_v("controls/throttle", 1.0)
	Props.set_v("controls/mixture", 1.0)
	_pose(lv)
	var dt: Vector3 = (thr.node as Node3D).position - t0
	var dm: Vector3 = (mix.node as Node3D).position - m0
	r[0].free()
	# glb frame x = FlightGear x (aft): full throttle / full rich pushes the plunger 7 cm forward, along the shaft
	if absf(dt.x + 0.07) > 1e-4 or absf(dt.y) + absf(dt.z) > 1e-4:
		return "throttle moved %s, want 7 cm forward" % [dt]
	return "" if absf(dm.x + 0.07) < 1e-4 else "mixture moved %s" % [dm]


func test_c172_both_yokes_follow_pitch_and_roll() -> String:
	_keep(["controls/pitch", "controls/roll"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	Props.set_v("controls/pitch", 0.0)
	Props.set_v("controls/roll", 0.0)
	_pose(lv)
	var err := ""
	var horns := {}
	for side in ["L", "R"]:
		var wheel: Node3D = _item(lv, "yoke_" + side).node
		horns[side] = wheel.global_transform.affine_inverse() * (wheel.global_position + Vector3(0, 0, -0.1))  # 10 cm right
	var rest := {}
	for side in ["L", "R"]:
		rest[side] = (_item(lv, "yoke_%s_pitch" % side).node as Node3D).position
	Props.set_v("controls/pitch", 1.0)  # pull
	Props.set_v("controls/roll", 1.0)  # right
	_pose(lv)
	for side in ["L", "R"]:
		var moved: Vector3 = (_item(lv, "yoke_%s_pitch" % side).node as Node3D).position - rest[side]
		var wheel: Node3D = _item(lv, "yoke_" + side).node
		var horn: Vector3 = wheel.global_transform * (horns[side] as Vector3)
		if absf(moved.x - 0.1) > 1e-4:
			err = "yoke %s column moved %s on a full pull, want 10 cm aft" % [side, moved]
		elif horn.y > wheel.global_position.y - 0.09:  # turned 90 deg right: the right horn points down
			err = "yoke %s right horn at %.3f m vs hub %.3f: not turned right" % [side, horn.y, wheel.global_position.y]
	r[0].free()
	return err


## A ray from 30 cm aft of each control straight forward picks that control; a click toggles its prop and back.
func test_c172_click_toggles_each_switch() -> String:
	_keep(SWITCHES.values())
	var r := _rig()
	var lv: CockpitLevers = r[1]
	_pose(lv)
	var err := ""
	for id in SWITCHES:
		var p: String = SWITCHES[id]
		var it := _aim(lv, id)
		if it.is_empty() or (it.node as Node).name != "pivot_" + id:
			err = "a click on %s picked %s" % [id, "nothing" if it.is_empty() else str((it.node as Node).name)]
			break
		Props._p.erase(p)  # never set yet: must still toggle on, not slide
		CockpitPick.commit(it)
		var on: Variant = Props.get_v(p)
		CockpitPick.commit(it)
		if on != true or Props.get_v(p) != false:
			err = "%s: click gave %s then %s, want true then false" % [id, on, Props.get_v(p)]
			break
	var yoke := _aim(lv, "yoke_L")
	if err == "" and not yoke.is_empty() and str((yoke.node as Node).name).begins_with("pivot_yoke"):
		err = "the yoke is shown moving only: it must not take a click"
	r[0].free()
	return err


func _aim(lv: CockpitLevers, id: String) -> Dictionary:
	var it := _item(lv, id)
	var at: Vector3 = (it.node as Node3D).global_position
	var n := it.node as Node3D
	for ch in n.get_children():
		if ch is MeshInstance3D:
			at = (ch as MeshInstance3D).global_transform * (ch as MeshInstance3D).get_aabb().get_center()
	return CockpitPick.pick(lv._items, at + Vector3(0.3, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))


func test_c172_fuel_selector_turns_left_both_right() -> String:
	_keep(["controls/fuel/selector"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var sel := _item(lv, "fuel_selector")
	var seen := []
	Props.set_v("controls/fuel/selector", 1)  # LEFT
	for i in 3:
		CockpitPick.commit(sel)
		seen.append(Props.get_v("controls/fuel/selector"))
	CockpitPick.commit(sel, 0.0, true)  # Shift+click: back from LEFT round to RIGHT
	seen.append(Props.get_v("controls/fuel/selector"))
	Props.set_v("controls/fuel/selector", 1)
	_pose(lv)
	var handle := (sel.node as Node3D).get_child(0) as MeshInstance3D
	var tip := handle.global_transform * handle.get_aabb().get_center()
	var hub := (sel.node as Node3D).global_position
	r[0].free()
	if seen != [3, 2, 1, 2]:
		return "clicks from LEFT gave %s, want BOTH RIGHT LEFT then back to RIGHT [3, 2, 1, 2]" % [seen]
	return "" if tip.z - hub.z > 0.01 else "at LEFT the handle should point left (glb +z), offset %s" % [tip - hub]


func test_c172_magneto_key_order_and_start_springs_back() -> String:
	_keep(["controls/magnetos", "controls/starter", "input/axis_owner/starter"])
	var key: Dictionary = _levers().magnetos
	Props.set_v("controls/magnetos", 0)
	Props.set_v("controls/starter", false)
	var seen := []
	for i in 3:
		CockpitPick.commit(key)
		seen.append(Props.get_v("controls/magnetos"))
	if seen != [2, 1, 3]:
		return "clicks from OFF gave %s, want R L BOTH [2, 1, 3]" % [seen]
	CockpitPick.commit(key)  # at BOTH: press and hold = START
	var cranking := Props.get_b("controls/starter")
	var kb := KeyboardControls.new()
	kb._put("starter", false)  # the keyboard's every-frame write must not stop the crank while the key is held
	kb.free()
	var held := Props.get_b("controls/starter")
	CockpitPick.release({}, false)
	if not cranking or not held or Props.get_v("controls/magnetos") != 3:
		return "START: cranking %s, held through the keyboard %s, mags %s" % [cranking, held, Props.get_v("controls/magnetos")]
	if Props.get_b("controls/starter") or str(Props.get_v("input/axis_owner/starter", "")) != "":
		return "the key should spring back from START on release"
	CockpitPick.commit(key, 0.0, true)
	return "" if Props.get_v("controls/magnetos") == 1 else "Shift+click from BOTH gave %s, want L (1)" % Props.get_v("controls/magnetos")


## START held by a click, then the button comes up somewhere CockpitPick.release never hears it (outside view, pause
## screen, another window, a restart): the per-frame check springs the key back and hands the starter back to the
## keyboard. A pad's starter button, pressed and let go meanwhile, neither stops the crank nor frees the control.
## Before, the starter cranked on and the S key was locked out.
func test_c172_start_hold_springs_back_when_the_button_is_up_elsewhere() -> String:
	_keep(["controls/magnetos", "controls/starter", "input/axis_owner/starter"])
	var key: Dictionary = _levers().magnetos
	Props.set_v("controls/magnetos", 3)
	Props.set_v("controls/starter", false)
	CockpitPick.commit(key)  # at BOTH: START
	CockpitPickStep.release_if_up(true)  # still pressed: keeps cranking
	var pad := JoystickControls.new()
	pad._write("starter", true)  # pad button pressed ...
	pad._write("starter", null)  # ... and let go while the click still holds
	var pad_owner := str(Props.get_v("input/axis_owner/starter", ""))
	var pad_starter := Props.get_b("controls/starter")
	pad.free()
	var still := Props.get_b("controls/starter")
	CockpitPickStep.release_if_up(false)  # the button is up, no release event reached the cockpit
	var after := Props.get_b("controls/starter")
	var owner := str(Props.get_v("input/axis_owner/starter", ""))
	if pad_owner != CockpitPickStep.OWNER or not pad_starter:
		return "a pad button pressed and let go during the hold: owner %s, starter %s (want cockpit, true)" % [pad_owner, pad_starter]
	if not still:
		return "the hold should keep cranking while the button is down"
	if after or owner != "" or CockpitPickStep.held() != "":
		return "button up elsewhere: starter %s, owner '%s', held '%s' (want false, '', '')" % [after, owner, CockpitPickStep.held()]
	return ""


func test_c172_flap_lever_detents() -> String:
	_keep(["controls/flaps"])
	var lever: Dictionary = _levers().flaps_lever
	Props.set_v("controls/flaps", 0)
	var seen := []
	for i in 4:
		CockpitPick.commit(lever)
		seen.append(Props.get_v("controls/flaps"))
	CockpitPick.commit(lever, 0.0, true)
	seen.append(Props.get_v("controls/flaps"))
	return "" if seen == [1, 2, 3, 3, 2] and Props.get_v("controls/flaps") is int else "flap clicks gave %s" % [seen]


func test_c172_trim_wheel_follows_and_drags() -> String:
	_keep(["controls/pitch_trim", "controls/throttle"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var wheel := _item(lv, "pitch_trim")
	Props.set_v("controls/pitch_trim", 0.5)
	var turned := CockpitLevers.target(wheel)
	Props.set_v("controls/pitch_trim", 0.0)
	CockpitPick.apply_motion(wheel, lv._items, Vector2(0.0, 14.0))  # pointer down: the top of the wheel toward you
	var trim := Props.get_f("controls/pitch_trim")
	Props.set_v("controls/throttle", 0.0)
	CockpitPick.apply_motion(_item(lv, "throttle"), lv._items, Vector2(0.0, -70.0))  # pointer up: push it in
	var thr := Props.get_f("controls/throttle")
	r[0].free()
	if absf(turned - 360.0) > 1e-3:
		return "trim 0.5 turns the wheel %.1f deg, want 360" % turned
	if absf(trim - 0.2) > 1e-3:
		return "a 14 px drag down gave trim %.3f, want +0.2 (nose up)" % trim
	return "" if absf(thr - 0.5) < 1e-3 else "a 70 px drag up gave throttle %.3f, want 0.5" % thr


## Rule 17: the cockpit stays opaque and depth-writing after the Blender round trip.
func test_c172_lever_meshes_stay_opaque() -> String:
	var r := _rig()
	var err := ""
	for mi in (r[0] as Node).find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s) as BaseMaterial3D
			if mat != null and (mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED):
				err = "%s: material %s is transparent or skips depth" % [mi.name, mat.resource_name]
	r[0].free()
	return err
