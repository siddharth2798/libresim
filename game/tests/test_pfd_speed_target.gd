extends RefCounted
## The A320 PFD speed target (ui/displays/pfd_tapes.gd) and the FMA on the ground after a landing (systems/autoflight_logic.gd).
## Managed speed: the triangle marks the speed the autoflight flies (before, the last value dialled into the FCU, so a magenta 250
## stayed on the PFD down the final at 139 kt). After a landing with the flight directors on, SRS and RWY are not armed again on
## the roll out (they are armed before a takeoff only).

const KEEP := ["controls/fcu/spd_managed", "controls/fcu/spd_mach", "controls/fcu/spd_kt", "ap/spd_target_kt", "ap/spd_sel_kt"]

var _saved := {}


func teardown() -> void:
	for k in _saved:
		if _saved[k] == null:
			Props._p.erase(k)
		else:
			Props.set_v(k, _saved[k])
	_saved.clear()


func _keep() -> void:
	for k in KEEP:
		_saved[k] = Props.get_v(k) if Props.has(k) else null


func test_managed_speed_target_is_the_flown_speed() -> String:
	_keep()
	Props.set_v("controls/fcu/spd_kt", 250.0)  # pulled for the descent, then pushed: the window keeps the old value
	Props.set_v("ap/spd_target_kt", 139.0)
	Props.set_v("ap/spd_sel_kt", 250.0)
	Props.set_v("controls/fcu/spd_mach", false)
	Props.set_v("controls/fcu/spd_managed", true)
	var managed := PfdTapes.speed_target()
	Props.set_v("controls/fcu/spd_managed", false)
	var selected := PfdTapes.speed_target()
	Props.set_v("controls/fcu/spd_mach", true)
	Props.set_v("ap/spd_sel_kt", 270.0)  # a selected Mach as CAS
	var mach := PfdTapes.speed_target()
	if managed != 139.0 or selected != 250.0 or mach != 270.0:
		return "target managed %.0f (want 139), selected %.0f (want 250), selected Mach %.0f (want its CAS 270)" % [managed, selected, mach]
	return ""


func _ground(i: AfInputs, lever: float) -> void:
	i.wow = true
	i.ra_m = 0.0
	i.alt_m = 0.0
	i.lever = lever
	i.engine_lever = lever
	i.cas = 60.0
	i.tas = 60.0
	i.gs_mps = 30.0


func test_no_takeoff_modes_armed_after_a_landing() -> String:
	var logic := AfLogic.new({})
	var i := AfInputs.new()
	i.powered = true
	i.f.fd = true
	_ground(i, 0.0)
	logic.update(i)
	var before: Dictionary = logic.fma.duplicate()
	i.wow = false  # airborne, then on the runway again (a landing)
	i.ra_m = 300.0
	i.alt_m = 300.0
	i.cas = 70.0
	logic.update(i)
	_ground(i, 0.0)
	logic.update(i)
	var after: Dictionary = logic.fma.duplicate()
	var copy := AfLogic.new({})
	copy.load_state(logic.save_state())
	copy.update(i)
	_ground(i, 1.0)  # a new takeoff: the levers to TOGA
	logic.update(i)
	var bad := []
	if not str(before.vertical).contains("SRS") or not str(before.lateral).contains("RWY"):
		bad.append("before the first takeoff: vertical %s, lateral %s (want SRS, RWY armed)" % [before.vertical, before.lateral])
	if str(after.vertical).contains("SRS") or str(after.lateral).contains("RWY"):
		bad.append("after the landing: vertical %s, lateral %s (want no takeoff modes)" % [after.vertical, after.lateral])
	if str(copy.fma.vertical).contains("SRS"):
		bad.append("after the landing, restored from a save: vertical %s" % copy.fma.vertical)
	if not str(logic.fma.vertical).begins_with("SRS"):
		bad.append("the next takeoff: vertical %s (want SRS)" % logic.fma.vertical)
	return "" if bad.is_empty() else "\n".join(bad)
