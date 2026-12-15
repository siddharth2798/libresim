extends RefCounted
## Side load at touchdown (fdm/damage.gd): a main wheel's side load depends on its SLIP ANGLE, the sideways speed against the
## forward speed, not on a fixed sideways speed. The limits are the aircraft's damage.side_damage_deg / side_collapse_deg.
## Each case hands Damage.update one first contact of a main wheel (the contact info GearGround publishes: vlat, vlong).

const KT := 0.514444


## One fresh touchdown of the first main wheel with forward speed `v_long` and slip `deg`; returns the FDM to inspect.
func _touch(id: String, v_long: float, deg: float, vz := 0.5) -> FDM:
	var f := FDM.new(AircraftDef.load_def(id))
	f.time = 10.0
	var wheel: Dictionary = f.gear.main_wheels()[0]
	var info := {wheel.name: {"depth": 0.02, "vz": vz, "force": 0.0, "n": 0.0, "e": 0.0,
		"vlat": v_long * tan(deg_to_rad(deg)), "vlong": v_long}}
	f.damage.update(f, 1.0 / 120.0, info, func(_n, _e): return 0)
	return f


func _hurt(f: FDM) -> bool:
	return f.damage.structure_damaged


func _folded(f: FDM) -> bool:
	return not f.damage.gear_failed.is_empty()


func test_a320_crab_an_airliner_lands_with_is_not_damage() -> String:
	for deg in [1.0, 3.0, 4.5]:  # 4.5 degrees at 70 m/s is 5.5 m/s sideways: the old 4 m/s rule damaged the gear
		var f := _touch("a320", 70.0, deg)
		if _hurt(f) or _folded(f):
			return "A320 touching down at 70 m/s with %.1f degrees of crab must not damage the gear: %s" % [deg, f.damage.events]
	return ""


func test_a320_large_crab_damages_and_huge_crab_folds_the_gear() -> String:
	var f := _touch("a320", 70.0, 8.0)
	if not _hurt(f) or _folded(f):
		return "A320 at 8 degrees of crab: gear damaged, not folded: hurt %s folded %s %s" % [_hurt(f), _folded(f), f.damage.events]
	var g := _touch("a320", 70.0, 14.0)
	return "" if _folded(g) else "A320 at 14 degrees of crab should fold a main gear: %s" % [g.damage.events]


func test_c172_ten_degrees_of_drift_damages_the_gear() -> String:
	var f := _touch("c172", 28.0, 10.0)  # about 55 kt
	if not _hurt(f) and not _folded(f):
		return "C172 at 28 m/s with 10 degrees of drift (4.9 m/s sideways) caused no side load: %s" % [f.damage.events]
	var g := _touch("c172", 28.0, 3.0)
	return "" if not _hurt(g) and not _folded(g) else "C172 with 3 degrees of drift must be fine: %s" % [g.damage.events]


func test_c172_limits_in_degrees() -> String:
	# damage from 8 degrees (it was 6: the old 3 m/s at 55 kt), a fold from 10 (the old 5 m/s)
	var f := _touch("c172", 28.3, 7.0)
	if _hurt(f):
		return "C172 at 7 degrees of drift is under the damage limit: %s" % [f.damage.events]
	var g := _touch("c172", 28.3, 9.0)
	if not _hurt(g) or _folded(g):
		return "C172 at 9 degrees of drift is damage, not a fold: %s" % [g.damage.events]
	var h := _touch("c172", 28.3, 11.0)
	return "" if _folded(h) else "C172 at 11 degrees of drift should fold the gear: %s" % [h.damage.events]


func test_c208_limits_in_degrees() -> String:
	# the same as the C172's ("Damage model as the C172", c208 limits note), at the Caravan's touchdown speed of about 62 kt
	var d := AircraftDef.load_def("c208").section("damage")
	if not d.has("side_damage_deg") or not d.has("side_collapse_deg"):
		return "the Caravan states no slip-angle limits of its own (it flies on Damage.DEFAULTS)"
	var f := _touch("c208", 32.0, 7.0)
	if _hurt(f) or _folded(f):
		return "C208 at 7 degrees of drift is under the damage limit: %s" % [f.damage.events]
	var g := _touch("c208", 32.0, 9.0)
	if not _hurt(g) or _folded(g):
		return "C208 at 9 degrees of drift is damage, not a fold: %s" % [g.damage.events]
	var h := _touch("c208", 32.0, 11.0)
	return "" if _folded(h) else "C208 at 11 degrees of drift should fold the gear: %s" % [h.damage.events]


## A key the damage model does not know is ignored without a word: the Caravan kept the old side_damage_ms for a while.
func test_every_damage_key_is_read() -> String:
	var known: Array = Damage.DEFAULTS.keys() + ["prop_hubs_m"]  # prop_hubs_m: fdm/power_unit.gd
	for id in AircraftDef.list_ids():
		for k in AircraftDef.load_def(id).section("damage"):
			if not k in known and not str(k).begins_with("_"):
				return "%s aircraft.json damage.%s: nothing reads this key (known: %s)" % [id, k, ", ".join(known)]
	return ""


func test_the_angle_does_not_depend_on_the_speed() -> String:
	# the same slip at half the speed is the same verdict (the old rule judged 2.4 m/s against 3 m/s)
	for v in [20.0, 40.0, 70.0]:
		var f := _touch("a320", v, 3.0)
		if _hurt(f):
			return "3 degrees at %.0f m/s damaged the A320's gear" % v
		var g := _touch("a320", v, 9.0)
		if not _hurt(g):
			return "9 degrees at %.0f m/s should damage the A320's gear" % v
	return ""


func test_a_slow_wheel_does_not_make_a_huge_angle() -> String:
	# a wheel that is nearly stopped has almost no forward speed: the angle is taken against a floor speed
	if Damage.slip_deg(1.0, 0.2) > 6.0:
		return "1 m/s sideways at 0.2 m/s forward is not a 78-degree side-load landing: %.1f" % Damage.slip_deg(1.0, 0.2)
	var f := FDM.new(AircraftDef.load_def("a320"))
	f.time = 10.0
	var info := {f.gear.main_wheels()[0].name: {"depth": 0.02, "vz": 0.1, "force": 0.0, "n": 0.0, "e": 0.0, "vlat": 1.0, "vlong": 0.2}}
	f.damage.update(f, 1.0 / 120.0, info, func(_n, _e): return 0)
	return "" if not _hurt(f) else "a nearly stopped first contact sliding 1 m/s sideways damaged the gear"


func test_slip_deg_is_the_angle_of_the_tyre_velocity() -> String:
	if absf(Damage.slip_deg(1.0, 10.0) - rad_to_deg(atan(0.1))) > 0.01:
		return "slip of 1 m/s sideways at 10 m/s: %.3f" % Damage.slip_deg(1.0, 10.0)
	if absf(Damage.slip_deg(-1.0, -10.0) - Damage.slip_deg(1.0, 10.0)) > 1e-6:
		return "the slip angle is unsigned"
	return ""
