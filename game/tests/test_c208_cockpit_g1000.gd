extends Node
## The C208 G1000 bezel controls and the moving parts added with the cockpit rework (aircraft.json cockpit.levers,
## tools/blender/c208_bezel.py, c208_yoke.py, c208_controls.py): on the PFD the NAV and COM dual knobs tune the standby
## frequency, outer whole MHz and inner kHz, each wrapping on its own (CockpitKnob digit); the transfer key swaps active
## and standby (kind swap); BARO turns the altimeter setting and a click sets 29.92; CRS turns the course; RANGE steps the
## map range; the toe brakes tip the pedal plates and the trim pointer follows the trim. Each is picked by a click on it.

const PROPS := ["controls/nav1/freq_mhz", "controls/nav1/standby_mhz", "controls/com1/freq_mhz",
	"controls/com1/standby_mhz", "instruments/altimeter/kollsman_inhg", "controls/afcs/crs_turn",
	"controls/g1000/map_range_nm", "controls/brake_left", "controls/brake_right", "controls/pitch_trim", "view/mode"]

var _saved := {}


func teardown() -> void:
	for p in _saved:
		if _saved[p] == null:
			Props._p.erase(p)
		else:
			Props.set_v(p, _saved[p])
	_saved.clear()


func _keep() -> void:
	for p in PROPS:
		if not _saved.has(p):
			_saved[p] = Props.get_v(p, null)


func _rig() -> Array:
	var glb: Node3D = (load("res://aircraft/c208/models/interior.glb") as PackedScene).instantiate()
	add_child(glb)
	var lv := CockpitLevers.new()
	glb.add_child(lv)
	lv.build(glb, AircraftDef.load_def("c208").section("cockpit").get("levers", {}))
	return [glb, lv]


func _item(lv: CockpitLevers, id: String) -> Dictionary:
	for it in lv._items:
		if str((it.node as Node).name) == "pivot_" + id:
			return it
	return {}


## A ray along the knob's own axis (pivot +X points into the panel) at its centre, or `up` metres above it on the panel
## face (an outer ring around an inner knob).
func _aim(lv: CockpitLevers, id: String, up := 0.0) -> String:
	var it := _item(lv, id)
	if it.is_empty():
		return "no pivot_" + id
	var node := it.node as Node3D
	var axis := node.global_basis.x.normalized()
	var side := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()
	var hit := CockpitPick.pick(lv._items, node.global_position + side * up - axis * 0.3, axis)
	return "nothing" if hit.is_empty() else str((hit.node as Node).name).trim_prefix("pivot_")


func _step(lv: CockpitLevers, id: String, n: int) -> void:
	CockpitWheel.step(_item(lv, id), n)


func _near(p: String, want: float) -> bool:
	return absf(Props.get_f(p) - want) < 0.0005


func test_c208_g1000_knobs_are_picked_by_a_click() -> String:
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	for sn in ["L"]:  # one PFD (left of centre) and the MFD, as in the two-display G1000 Caravan
		for k in ["nav_inner", "nav_swap", "com_inner", "com_swap", "crs", "range"]:
			var id := "g1000_%s_%s" % [k, sn]
			if err == "" and _aim(lv, id) != id:
				err = "a click on %s picked %s" % [id, _aim(lv, id)]
		for k in ["nav_outer", "com_outer", "baro"]:  # the ring around the inner knob
			var id := "g1000_%s_%s" % [k, sn]
			if err == "" and _aim(lv, id, 0.0097) != id:
				err = "a click on the ring %s picked %s" % [id, _aim(lv, id, 0.0097)]
	if err == "" and _aim(lv, "g1000_range_mfd") != "g1000_range_mfd":
		err = "a click on the MFD RANGE knob picked %s" % _aim(lv, "g1000_range_mfd")
	r[0].free()
	return err


func test_c208_g1000_frequency_knobs_wrap_each_digit() -> String:
	_keep()
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	Props.set_v("controls/com1/standby_mhz", 118.975)
	_step(lv, "g1000_com_inner_L", 1)  # kHz wraps without carrying into the MHz
	if not _near("controls/com1/standby_mhz", 118.0):
		err = "COM inner up from 118.975 gave %s, want 118.000" % Props.get_f("controls/com1/standby_mhz")
	Props.set_v("controls/com1/standby_mhz", 136.250)
	_step(lv, "g1000_com_outer_L", 1)  # MHz wraps 136 -> 118 and keeps the kHz
	if err == "" and not _near("controls/com1/standby_mhz", 118.25):
		err = "COM outer up from 136.250 gave %s, want 118.250" % Props.get_f("controls/com1/standby_mhz")
	Props.set_v("controls/nav1/standby_mhz", 108.0)
	_step(lv, "g1000_nav_inner_L", -1)
	if err == "" and not _near("controls/nav1/standby_mhz", 108.95):
		err = "NAV inner down from 108.00 gave %s, want 108.95" % Props.get_f("controls/nav1/standby_mhz")
	_step(lv, "g1000_nav_outer_L", -1)
	if err == "" and not _near("controls/nav1/standby_mhz", 117.95):
		err = "NAV outer down from 108.95 gave %s, want 117.95" % Props.get_f("controls/nav1/standby_mhz")
	Props.set_v("controls/nav1/freq_mhz", 116.6)
	CockpitPick.commit(_item(lv, "g1000_nav_swap_L"))
	if err == "" and not (_near("controls/nav1/freq_mhz", 117.95) and _near("controls/nav1/standby_mhz", 116.6)):
		err = "NAV swap gave active %s standby %s" % [Props.get_f("controls/nav1/freq_mhz"), Props.get_f("controls/nav1/standby_mhz")]
	r[0].free()
	return err


func test_c208_g1000_baro_crs_and_range() -> String:
	_keep()
	var r := _rig()
	var lv: CockpitLevers = r[1]
	var err := ""
	Props.set_v("instruments/altimeter/kollsman_inhg", 29.92)
	_step(lv, "g1000_baro_L", 3)
	if not _near("instruments/altimeter/kollsman_inhg", 29.95):
		err = "BARO three detents up from 29.92 gave %s" % Props.get_f("instruments/altimeter/kollsman_inhg")
	CockpitPick.pick(lv._items, Vector3(100, 100, 100), Vector3.UP)  # a fresh grab, no pointer travel: a click
	CockpitPick.release(_item(lv, "g1000_baro_L"), false)
	if err == "" and not _near("instruments/altimeter/kollsman_inhg", 29.92):
		err = "a click on BARO gave %s, want 29.92 (STD)" % Props.get_f("instruments/altimeter/kollsman_inhg")
	Props.set_v("controls/afcs/crs_turn", 0.0)
	_step(lv, "g1000_crs_L", 2)
	if err == "" and not is_equal_approx(Props.get_f("controls/afcs/crs_turn"), 2.0):
		err = "CRS two detents gave crs_turn %s, want 2" % Props.get_f("controls/afcs/crs_turn")
	Props.set_v("controls/g1000/map_range_nm", 10.0)
	_step(lv, "g1000_range_L", 1)
	if err == "" and not is_equal_approx(Props.get_f("controls/g1000/map_range_nm"), 20.0):
		err = "RANGE up from 10 nm gave %s, want 20" % Props.get_f("controls/g1000/map_range_nm")
	_step(lv, "g1000_range_mfd", -2)
	if err == "" and not is_equal_approx(Props.get_f("controls/g1000/map_range_nm"), 5.0):
		err = "MFD RANGE two down from 20 nm gave %s, want 5" % Props.get_f("controls/g1000/map_range_nm")
	r[0].free()
	return err


func test_c208_toe_brakes_and_trim_pointer_move() -> String:
	_keep()
	var r := _rig()
	var lv: CockpitLevers = r[1]
	Props.set_v("view/mode", "Cockpit")
	Props.set_v("controls/brake_left", 0.0)
	Props.set_v("controls/brake_right", 0.0)
	Props.set_v("controls/pitch_trim", 0.0)
	for i in 20:
		lv._process(0.1)
	var parts := ["pedal_L_l_brake", "pedal_R_r_brake", "trim_pos"]
	var rest := {}
	for id in parts:
		rest[id] = (_item(lv, id).node as Node3D).transform
	Props.set_v("controls/brake_left", 1.0)
	Props.set_v("controls/brake_right", 1.0)
	Props.set_v("controls/pitch_trim", 1.0)
	for i in 20:
		lv._process(0.1)
	var err := ""
	for id in parts:
		var now: Transform3D = (_item(lv, id).node as Node3D).transform
		if err == "" and now.is_equal_approx(rest[id]):
			err = "%s did not move" % id
	r[0].free()
	return err


func test_c208_g1000_hover_notes() -> String:
	_keep()
	Props.set_v("controls/com1/standby_mhz", 121.9)
	var b := KeyBindings.defaults()
	var com := CockpitTipText.card("g1000_com_inner_L", "controls/com1/standby_mhz", 121.9, b)
	var baro := CockpitTipText.card("g1000_baro_L", "instruments/altimeter/kollsman_inhg", 29.92, b)
	if not com.contains("COM") or not com.contains("121.900"):
		return "COM inner note: %s" % com
	if not baro.contains("29.92") or not baro.contains("STD"):
		return "BARO note: %s" % baro
	return ""
