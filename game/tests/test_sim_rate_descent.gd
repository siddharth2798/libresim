extends Node
## Fast time and the top of descent (core/sim_rate_guard.gd), with the real route computer (avionics/gps.gd) saying where it is.
## Hand-set values hid that the rule read tod_nm, which counts from the destination, so it never fired in a flight.

const Fx := preload("res://tests/route_fixture.gd")
const NM := 1852.0
const CRUISE_FT := 14000.0

var _saved := {}
var _gps: Gps


func teardown() -> void:
	if is_instance_valid(_gps):
		_gps.free()
	if not _saved.is_empty():
		Props._p.clear()
		Props.restore(_saved)
		_saved = {}


## In the cruise, `nm` from BBBB, on the managed profile.
func _cruise(nm: float) -> void:
	_saved = Props.dump("")
	_gps = Gps.new()
	_gps.db = Fx.db()
	for kv in [["controls/gps/target", "BBBB"], ["controls/gps/route_next", []], ["controls/gps/constraints", {}],
			["mcdu/init/cruise_fl", CRUISE_FT / 100.0], ["controls/fcu/vs_managed", true], ["controls/fcu/alt_ft", CRUISE_FT],
			["fdm/wow", false], ["fdm/agl_m", 4000.0], ["fdm/stall_warning", false], ["ap/disconnect_warning", false],
			["systems/electrical/avionics_powered", true], ["failures/gps", false], ["avionics/fms/phase", ""]]:
		Props.set_v(kv[0], kv[1])
	_at(nm, CRUISE_FT)


func _at(nm: float, alt_ft: float) -> void:
	var dest: Vector2 = _gps.db.position_of("BBBB")
	Props.set_v("fdm/position_enu", Vector3(dest.x, dest.y - nm * NM, Units.ft_to_m(alt_ft)))
	_gps.update()


## Fly from `from_nm` to 20 nm out, down at `ft_per_nm` once the FMS says so. [[nm flown past the top of descent, event], ...].
func _fly(g: SimRateGuard, from_nm: float, ft_per_nm: float) -> Array:
	var out := []
	var nm := from_nm
	var alt := CRUISE_FT
	var tod := -1.0
	while nm > 20.0:
		_at(nm, alt)
		if tod < 0.0 and str(Props.get_v("avionics/fms/phase")) == "DES":
			tod = nm
		var e := g.event()
		if e != "":
			out.append([nm, e])
		nm -= 0.05
		if tod >= 0.0:
			alt -= 0.05 * ft_per_nm
	for x in out:
		x[0] = tod - x[0]
	return out


func test_sim_rate_descent_is_called_once_just_before_it_starts() -> String:
	for slope in [300.0, 330.0, 270.0]:  # on the path, steeper (below it the FMS has the start ahead again) and shallower
		_cruise(120.0)
		var g := SimRateGuard.new()
		g.rebase()
		var got := _fly(g, 120.0, slope)
		if got.size() != 1 or got[0][1] != "Near the top of descent":
			return "%.0f ft per nm: want one call for the top of descent, got %s" % [slope, got]
		if got[0][0] > -1.8 or got[0][0] < -2.1:
			return "called %.2f nm before the descent, want 2" % -got[0][0]
		teardown()
	return ""


func test_sim_rate_descent_started_near_or_after_it() -> String:
	_cruise(120.0)
	var tod := 120.0 - Props.get_f("avionics/fms/to_tod_nm")
	for c in [[tod + 3.0, 1, "3 nm before"], [tod + 1.0, 0, "1 nm before, the pilot knows"]]:
		teardown()
		_cruise(c[0])
		var g := SimRateGuard.new()
		g.rebase()  # fast time chosen here
		var got := _fly(g, c[0], 330.0)
		if got.size() != c[1]:
			return "fast time chosen %s: want %d calls, got %s" % [c[2], c[1], got]
	return ""


func test_sim_rate_descent_distance_is_ahead_of_the_aircraft() -> String:
	var far := VerticalProfile.decide(CRUISE_FT, CRUISE_FT, 120.0, 0.0, "CRZ")
	if absf(float(far.to_tod_nm) - (120.0 - float(far.tod_nm))) > 0.01 or far.to_tod_nm < 40.0:
		return "120 nm out: %s" % far
	var down := VerticalProfile.decide(CRUISE_FT, 9000.0, 40.0, 0.0, "DES")
	return "" if down.to_tod_nm == -1.0 else "in the descent it is behind: %s" % down
