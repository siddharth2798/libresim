extends RefCounted
## C208-2: the Caravan's tightest ground turn. With full pedal and differential brake the nose wheel castors up to
## 51.5 deg (208B Specification and Description; docs/knowledge/aircraft/c208_systems.md), and the book's minimum
## turning radius is 33 ft 8 in (10.3 m) to the outboard wingtip. The castor stop sets the geometric turn centre: on the
## main-axle line, wheelbase / tan(castor) from the centreline. At 30 deg (before) the wingtip circle was 14.3 m; at
## 51.5 deg it is about 10.9 m (a braked inner wheel pulls the centre in further, to about 9.7 m).
## The braked pivot itself is not flown here: the tyre model sticks or slides depending on power (the same open
## gear-model point as C172-5, docs/knowledge/aircraft/FINDINGS.md), so the geometry is what this test holds.


func _contact(def: AircraftDef, name: String) -> Dictionary:
	for c in def.config().get("gear", []):
		if c.get("name", "") == name:
			return c
	return {}


func test_c208_castor_turn_radius() -> String:
	var def := AircraftDef.load_def("c208")
	var nose := _contact(def, "NOSE")
	var main := _contact(def, "LEFT_MAIN")
	var tip := _contact(def, "LEFT_TIP")
	if nose.is_empty() or main.is_empty() or tip.is_empty():
		return "c208 config.json has no NOSE, LEFT_MAIN or LEFT_TIP contact"
	var castor := deg_to_rad(float(nose.get("castor_deg", 0.0)))
	var wheelbase: float = main.pos_m[0] - nose.pos_m[0]
	var centre_y := wheelbase / tan(maxf(castor, 0.01))  # right of the centreline, on the main-axle line
	var radius := Vector2(tip.pos_m[0] - main.pos_m[0], tip.pos_m[1] - centre_y).length()
	print("    C208 castor %.1f deg, wheelbase %.2f m: turn centre %.2f m off the centreline, left tip radius %.1f m" % [
		rad_to_deg(castor), wheelbase, centre_y, radius])
	if rad_to_deg(castor) < 51.0 or rad_to_deg(castor) > 52.0:
		return "nose wheel castors to %.1f deg, book 51.5" % rad_to_deg(castor)
	if radius > 11.3:
		return "geometric wingtip turn radius %.1f m, book 10.3 m (33 ft 8 in)" % radius
	return ""
