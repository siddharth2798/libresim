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


## Records the speed tape's band fills (the PFD draws through Display.fill).
class _Rec extends Display:
	var fills := []  # [Rect2, Color]

	func fill(r: Rect2, col: Color) -> void:
		fills.append([r, col])

	func bands(col: Color, below: bool) -> int:
		var n := 0
		for f in fills:
			var r: Rect2 = f[0]
			if f[1] == col and r.size.x <= 9.0 and r.position.x >= PfdTapes.SPD_R.end.x - 9.0 and (r.get_center().y > PfdTapes.CY) == below:
				n += 1
		return n


## The low-speed strips (VLS amber, the red alpha strip) are off on the ground and come back after lift-off (VLS 10 s
## later); before, they stayed on the tape after touchdown and while stopped. VMAX shows on the ground too.
func test_low_speed_strips_off_on_ground() -> String:
	var saved := Props.dump("")
	Props.set_v("fdm/mass_kg", 64000.0)
	Props.set_v("fdm/cas_mps", 0.0)
	var a := AirlinerAirData.new()
	var shown := func() -> String:
		return "vls %s alpha %s" % [Props.get_b("instruments/pfd/vls_shown"), Props.get_b("instruments/pfd/alpha_shown")]
	var run := func(wow: bool, secs: float) -> String:
		Props.set_v("fdm/wow", wow)
		for k in roundi(secs * 30.0):
			a.publish(1.0 / 30.0)
		return shown.call()
	var bad := []
	var steps := [[true, 2.0, "vls false alpha false", "parked"], [false, 0.5, "vls false alpha false", "0.5 s after lift-off"],
		[false, 2.0, "vls false alpha true", "2.5 s after lift-off"], [false, 10.0, "vls true alpha true", "12.5 s after lift-off"],
		[true, 0.5, "vls true alpha true", "a 0.5 s bounce"], [false, 1.0, "vls true alpha true", "after the bounce"],
		[true, 1.5, "vls false alpha false", "1.5 s after touchdown"], [true, 30.0, "vls false alpha false", "stopped"]]
	for s in steps:
		var got: String = run.call(s[0], s[1])
		if got != s[2]:
			bad.append("%s: %s (want %s)" % [s[3], got, s[2]])
	a.free()
	var air := AirlinerAirData.new()  # a flight that starts in the air shows them at once
	Props.set_v("fdm/wow", false)
	air.publish(1.0 / 30.0)
	if shown.call() != "vls true alpha true":
		bad.append("start in the air: %s" % shown.call())
	air.free()
	var keys := {"instruments/pfd/ias_kt": 140.0, "instruments/pfd/vls_kt": 130.0, "instruments/pfd/vsw_kt": 110.0, "instruments/pfd/vmax_kt": 170.0}
	for k in keys:
		Props.set_v(k, keys[k])
	for on in [false, true]:
		Props.set_v("instruments/pfd/vls_shown", on)
		Props.set_v("instruments/pfd/alpha_shown", on)
		var d := _Rec.new()
		d.font = ThemeDB.fallback_font
		d._dry = true  # the other drawing commands only count
		PfdTapes.speed(d)
		var amber := d.bands(Display.AMBER, true)
		var low_red := d.bands(Display.RED, true)
		var vmax := d.bands(Display.RED, false)
		d.free()
		if (amber > 0) != on or (low_red > 0) != on or vmax == 0:
			bad.append("drawn with the strips %s: VLS band %d, red low band %d, VMAX band %d" % ["on" if on else "off", amber, low_red, vmax])
	Props._p.clear()
	Props.restore(saved)
	return "" if bad.is_empty() else "\n".join(bad)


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
