extends Node
## The C208 3D cockpit controls (aircraft.json cockpit.levers, models/interior.glb from tools/blender/c208_interior.py and
## c208_afcs.py): every lever has its pivot; every GFC 700 key of the 2D strip (ui/gauges/g1000_afcs_keys.gd) is a 3D
## momentary key that a click picks and that bumps its counter by one, as the strip does; the HDG / CRS / ALT SEL knobs
## turn the same props as the strip's knobs (drag or wheel) and a click on HDG syncs the bug; AP DISC, GA and the PANEL
## dimmer work; the hover note names them.

var _saved := {}


func teardown() -> void:
	for p in _saved:
		if _saved[p] == null:
			Props._p.erase(p)
		else:
			Props.set_v(p, _saved[p])
	_saved.clear()


func _keep(paths: Array) -> void:
	for p in paths:
		if not _saved.has(p):
			_saved[p] = Props.get_v(p, null)


func _levers() -> Dictionary:
	return AircraftDef.load_def("c208").section("cockpit").get("levers", {})


## The interior glb at the origin (glb frame = global frame) with its levers built. Caller frees [0].
func _rig() -> Array:
	var glb: Node3D = (load("res://aircraft/c208/models/interior.glb") as PackedScene).instantiate()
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


## A ray from 30 cm aft of the control's mesh straight forward.
func _aim(lv: CockpitLevers, id: String) -> Dictionary:
	var it := _item(lv, id)
	if it.is_empty():
		return {}
	var at: Vector3 = (it.node as Node3D).global_position
	for ch in (it.node as Node3D).get_children():
		if ch is MeshInstance3D:
			at = (ch as MeshInstance3D).global_transform * (ch as MeshInstance3D).get_aabb().get_center()
	return CockpitPick.pick(lv._items, at + Vector3(0.3, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))


func _picked(it: Dictionary) -> String:
	return "nothing" if it.is_empty() else str((it.node as Node).name).trim_prefix("pivot_")


func test_c208_every_lever_has_its_pivot() -> String:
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
		if pv == null:
			err = "pivot_%s missing from interior.glb" % k
		elif not s.has("at") and pv.find_children("*", "MeshInstance3D", true, false).is_empty():
			err = "pivot_%s holds no mesh" % k
		if err != "":
			break
	glb.free()
	if err != "":
		return err
	return "" if built == n else "built %d of %d levers" % [built, n]


## Each key of the 2D AFCS strip: a 3D key afcs_<key>, picked by a click on it, one press = one bump of
## controls/afcs/<key> (the counter systems/gfc700.gd reads), and pressed in for a moment, then out again.
func test_c208_every_afcs_key_is_a_3d_momentary_key() -> String:
	var keys := []
	for row in G1000AfcsKeys.ROWS:
		for k in row:
			keys.append(str(k[1]))
	var paths := keys.map(func(k): return "controls/afcs/" + k)
	_keep(paths + ["view/mode"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	Props.set_v("view/mode", "Cockpit")
	var err := ""
	for k in keys:
		var id := "afcs_" + str(k)
		var it := _aim(lv, id)
		if _picked(it) != id:
			err = "a click on the %s key picked %s" % [k, _picked(it)]
			break
		var p := "controls/afcs/" + str(k)
		lv._active = false
		lv._process(0.0)
		var rest: Vector3 = (it.node as Node3D).position
		Props.set_v(p, 3)
		CockpitPick.commit(it)
		if int(Props.get_v(p)) != 4:
			err = "%s key: counter %s after a press from 3, want 4" % [k, Props.get_v(p)]
			break
		lv._process(0.05)
		var pressed: Vector3 = (it.node as Node3D).position
		lv._process(1.0)
		lv._process(1.0)
		var back: Vector3 = (it.node as Node3D).position
		if pressed.distance_to(rest) < 0.001 or back.distance_to(rest) > 1.0e-4:
			err = "%s key: moved %.4f m on a press, %.4f m off rest after it" % [k, pressed.distance_to(rest), back.distance_to(rest)]
			break
		if (pressed - rest).x > 0.0:  # glb x = aft: a key goes in, forward
			err = "%s key moved toward the pilot" % k
			break
	r[0].free()
	return err


## The 3D knobs write what the 2D strip's knobs write: HDG wraps 359 -> 0 one degree a detent, ALT SEL 100 ft and stops
## at 0, CRS adds a degree to controls/afcs/crs_turn; a click on HDG bumps controls/afcs/hdg_sync and pushes the knob in.
func test_c208_afcs_knobs_match_the_strip() -> String:
	_keep(["controls/g1000/hdg_bug_deg", "controls/g1000/alt_sel_ft", "controls/afcs/crs_turn", "controls/afcs/hdg_sync",
		"view/mode", CockpitKnob.motion_path("afcs_hdg_knob", false)])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	var hdg := _item(lv, "afcs_hdg_knob")
	for id in ["afcs_hdg_knob", "afcs_crs_knob", "afcs_alt_knob", "panel_lights"]:
		if err == "" and _picked(_aim(lv, id)) != id:
			err = "a click on %s picked %s" % [id, _picked(_aim(lv, id))]
	Props.set_v("controls/g1000/hdg_bug_deg", 359.0)
	CockpitWheel.step(hdg, 1)
	if err == "" and not is_equal_approx(Props.get_f("controls/g1000/hdg_bug_deg"), 0.0):
		err = "HDG knob from 359 gave %s, want 0" % Props.get_f("controls/g1000/hdg_bug_deg")
	Props.set_v("controls/g1000/alt_sel_ft", 100.0)
	CockpitWheel.step(_item(lv, "afcs_alt_knob"), -2)
	if err == "" and not is_equal_approx(Props.get_f("controls/g1000/alt_sel_ft"), 0.0):
		err = "ALT SEL two detents down from 100 gave %s, want 0" % Props.get_f("controls/g1000/alt_sel_ft")
	CockpitWheel.step(_item(lv, "afcs_alt_knob"), 1)
	if err == "" and not is_equal_approx(Props.get_f("controls/g1000/alt_sel_ft"), 100.0):
		err = "ALT SEL a detent up gave %s, want 100" % Props.get_f("controls/g1000/alt_sel_ft")
	Props.set_v("controls/afcs/crs_turn", 5.0)
	CockpitPick.apply_motion(_item(lv, "afcs_crs_knob"), lv._items, Vector2(0.0, -4.0))  # one detent up
	if err == "" and not is_equal_approx(Props.get_f("controls/afcs/crs_turn"), 6.0):
		err = "CRS knob a detent up gave crs_turn %s, want 6" % Props.get_f("controls/afcs/crs_turn")
	Props.set_v("view/mode", "Cockpit")
	lv._active = false
	lv._process(0.0)
	var rest: Vector3 = (hdg.node as Node3D).position
	Props.set_v("controls/afcs/hdg_sync", 7)
	CockpitPick.pick(lv._items, Vector3(100, 100, 100), Vector3.UP)  # a fresh grab, no pointer travel: a click
	CockpitPick.release(hdg, false)
	lv._process(0.05)
	var pushed: Vector3 = (hdg.node as Node3D).position
	if err == "" and int(Props.get_v("controls/afcs/hdg_sync")) != 8:
		err = "a click on HDG gave hdg_sync %s, want 8" % Props.get_v("controls/afcs/hdg_sync")
	if err == "" and pushed.distance_to(rest) < 0.001:
		err = "the HDG knob did not push in on a click"
	r[0].free()
	return err


func test_c208_disc_ga_and_panel_dimmer() -> String:
	_keep(["controls/afcs/disc", "controls/afcs/ga", "controls/lights/panel"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	Props.set_v("controls/afcs/disc", 0)
	Props.set_v("controls/afcs/ga", 0)
	for id in ["afcs_disc_L", "afcs_disc_R", "afcs_ga"]:
		var it := _aim(lv, id)
		if _picked(it) != id:
			err = "a click on %s picked %s" % [id, _picked(it)]
			break
		CockpitPick.commit(it)
	if err == "" and (int(Props.get_v("controls/afcs/disc")) != 2 or int(Props.get_v("controls/afcs/ga")) != 1):
		err = "AP DISC x2 / GA x1 gave disc %s, ga %s" % [Props.get_v("controls/afcs/disc"), Props.get_v("controls/afcs/ga")]
	Props.set_v("controls/lights/panel", 0.5)
	CockpitWheel.step(_item(lv, "panel_lights"), 2)
	if err == "" and not is_equal_approx(Props.get_f("controls/lights/panel"), 0.6):
		err = "PANEL dimmer two detents up from 0.5 gave %s" % Props.get_f("controls/lights/panel")
	r[0].free()
	return err


## The switches sit on the overhead console above the windscreen (tools/blender/c208_overhead.py), as in the G1000
## Caravan, not in a row under the panel: each one is above the glareshield and a click from the pilot's eye picks it
## (the starter's two hotspots too), and a click toggles it. Before: one row at knee height under the PFD.
const OVERHEAD := ["starter_start", "starter_motor", "ignition", "battery", "generator", "standby_alt", "avionics",
	"beacon", "landing_light", "taxi_light", "nav_lights", "strobes", "pitot_heat", "panel_lights"]


func test_c208_switches_are_on_the_overhead_and_picked_from_the_seat() -> String:
	var e: Array = AircraftDef.load_def("c208").section("cockpit").eye
	var eye := Vector3(e[0], e[2], -e[1])  # model frame (x aft, y right, z up) -> glb frame (x aft, y up, z left)
	_keep(["controls/electrical/master_bat"])
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	for id in OVERHEAD:
		var it := _item(lv, id)
		if it.is_empty():
			err = "no pivot_" + id
			break
		var at: Vector3 = (it.node as Node3D).global_position
		for ch in (it.node as Node3D).get_children():
			if ch is MeshInstance3D:
				at = (ch as MeshInstance3D).global_transform * (ch as MeshInstance3D).get_aabb().get_center()
		if at.y < 2.4:  # the glareshield lip is at 2.1 m, the old switch row at 1.62 m
			err = "%s is at height %.2f m, not on the overhead" % [id, at.y]
			break
		var hit := CockpitPick.pick(lv._items, eye, (at - eye).normalized())
		if _picked(hit) != id:
			err = "a click from the seat on %s picked %s" % [id, _picked(hit)]
			break
	Props.set_v("controls/electrical/master_bat", false)
	if err == "":
		CockpitPick.commit(_item(lv, "battery"))
		if not bool(Props.get_v("controls/electrical/master_bat")):
			err = "a click on BATT left it at %s" % Props.get_v("controls/electrical/master_bat")
	r[0].free()
	return err


func test_c208_afcs_hover_notes() -> String:
	_keep(["controls/g1000/hdg_bug_deg"])
	Props.set_v("controls/g1000/hdg_bug_deg", 45.0)
	var b := KeyBindings.defaults()
	var ap := CockpitTipText.card("afcs_ap", "controls/afcs/ap", 2, b)
	var knob := CockpitTipText.card("afcs_hdg_knob", "controls/g1000/hdg_bug_deg", 45.0, b)
	if not ap.begins_with("Autopilot (AP)") or ap.ends_with("2"):
		return "AP key note: %s" % ap
	if not knob.begins_with("Heading bug") or not knob.contains("sync") or not knob.ends_with("045°"):
		return "HDG knob note: %s" % knob
	return ""


## Cabin bleed heat: the panel's CABIN HEAT knob, picked from the pilot's seat.
func test_c208_cabin_heat_knob_is_clickable() -> String:
	_keep(["controls/cabin_heat"])
	var e: Array = AircraftDef.load_def("c208").section("cockpit").eye
	var eye := Vector3(e[0], e[2], -e[1])
	Props.set_v("controls/cabin_heat", false)
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var it := _item(lv, "cabin_heat")
	if it.is_empty():
		r[0].free()
		return "no cabin heat control"
	var at := (it.node as Node3D).global_position
	var near := INF
	for m in (r[0] as Node).find_children("*", "MeshInstance3D", true, false):
		var box: AABB = m.global_transform * m.get_aabb()
		if box.grow(0.01).has_point(at):
			for v in m.mesh.get_faces():
				near = minf(near, (m.global_transform * v).distance_to(at))
	var hit := _picked(CockpitPick.pick(lv._items, eye, (at - eye).normalized()))
	CockpitPick.commit(it)
	var on := Props.get_b("controls/cabin_heat")
	r[0].free()
	if near > 0.013:
		return "the control is %.0f mm from any drawn part" % (near * 1000.0)
	if hit != "cabin_heat" or not on:
		return "a click from the seat picked %s, heat on: %s" % [hit, on]
	var card := CockpitTipText.card("cabin_heat", "controls/cabin_heat", true, KeyBindings.defaults())
	return "" if card.begins_with("Cabin bleed heat") and card.ends_with("On") else "hover note: %s" % card


## The CABIN HEAT knob's own mesh follows its property: 35 mm out of the panel (glb frame, x aft) with the heat on, then home.
func test_c208_cabin_heat_knob_moves_with_the_heat() -> String:
	_keep(["controls/cabin_heat"])
	var r := _rig()
	var it := _item(r[1], "cabin_heat")
	var meshes: Array = [] if it.is_empty() else (it.node as Node).find_children("*", "MeshInstance3D", true, false)
	var at := PackedVector3Array()
	for on in [false, true, false]:
		Props.set_v("controls/cabin_heat", on)
		for i in 60 if meshes else 0:
			it.value = CockpitLevers.step(it.value, CockpitLevers.target(it), it.lag, it.rate, 1.0 / 60.0)
			CockpitLevers.apply(it, it.value)
		at.append(meshes[0].global_position if meshes else Vector3.ZERO)
	r[0].free()
	var ok := absf(at[1].distance_to(at[0]) - 0.035) < 0.001 and at[1].x - at[0].x > 0.034 and at[2].distance_to(at[0]) < 0.0005
	return "" if ok else "the CABIN HEAT knob (%d meshes) stands at %s with the heat off, on, off" % [meshes.size(), at]
