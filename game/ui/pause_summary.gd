extends VBoxContainer
## Home page of the pause screen (ui/pause_menu.gd): where the flight stands, as a row of stat
## cards, (the hotkeys are on the Controls & keys page). refresh(flight) re-reads the values each time it opens.
## The static helpers give the header's context line.

const CARDS := ["FLIGHT TIME", "FUEL LEFT", "ALTITUDE", "HEIGHT", "AIRSPEED", "HEADING", "WIND", "VISIBILITY", "LOCAL TIME"]

var _vals := {}


static func aircraft_name() -> String:
	return AircraftDef.current().display_name()


static func clock() -> String:
	var t := Props.get_f("weather/time_h")
	return "%02d:%02d IST" % [int(t) % 24, int(fmod(t, 1.0) * 60.0)]


## "Cessna 172S Skyhawk SP · Flight from VAJJ · 14:32 IST · Lesson: Landing · Replay"
static func context(flight: Node) -> String:
	var parts: Array[String] = [aircraft_name()]
	var apt = flight.get("_apt") if flight else null
	if apt != null and str(apt) != "":
		parts.append("Flight from %s" % apt)
	parts.append(clock())
	if Session.training != "":
		parts.append("%s: %s" % ["Challenge" if Session.mode == "challenge" else "Lesson", TrainingLogic.current().get("title", Session.training)])
	if flight and flight.fdm_node.replaying:
		parts.append("Replay")
	return "  ·  ".join(parts)


## Fuel on board in the aircraft's own unit (aircraft.json payload.fuel_unit, default US gal): "31 gal", "6,420 kg".
static func fuel_text(total_kg: float, payload: Dictionary) -> String:
	var unit := str(payload.get("fuel_unit", "gal"))
	var per := float(payload.get("fuel_kg_per_gal", 2.72)) if unit == "gal" else 1.0
	return "%s %s" % [AirportData.thousands(roundi(total_kg / maxf(per, 0.01))), unit]


## UI plan C 4.7: the numbers on the right of the pause menu, in condensed type on the backdrop (no boxes), two columns;
## flight time and fuel first.
func _ready() -> void:
	add_theme_constant_override("separation", 18)
	size_flags_horizontal = SIZE_SHRINK_END
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 16)
	add_child(grid)
	for c in CARDS:
		grid.add_child(_card(c))


func _card(caption: String) -> Control:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(170, 0)
	vb.add_theme_constant_override("separation", 0)
	var cap := Label.new()
	cap.text = caption
	ScenicTheme.use_font(cap, "semibold", ScenicTheme.SIZE_LABEL)
	cap.add_theme_color_override("font_color", ScenicTheme.FAINT)
	vb.add_child(cap)
	var v := Label.new()
	v.add_theme_font_override("font", ScenicTheme.condensed())
	v.add_theme_font_size_override("font_size", 30)
	v.add_theme_color_override("font_color", ScenicTheme.TEXT)
	vb.add_child(v)
	_vals[caption] = v
	return vb


func refresh(flight: Node) -> void:
	var agl := Units.m_to_ft(Props.get_f("fdm/agl_m"))
	_vals["ALTITUDE"].text = "%d ft" % (roundi(Units.m_to_ft(Props.get_f("fdm/alt_m")) / 10.0) * 10)
	_vals["HEIGHT"].text = "On the ground" if Props.get_b("fdm/wow") else "%d ft AGL" % (roundi(agl / 10.0) * 10)
	_vals["AIRSPEED"].text = "%d kt" % roundi(Units.mps_to_kt(Props.get_f("fdm/cas_mps")))
	_vals["HEADING"].text = "%03d°" % (roundi(rad_to_deg(Props.get_f("fdm/heading_rad")) + MagField.aircraft_offset() + 360.0) % 360)  # magnetic
	var kt := Props.get_f("weather/wind_kt")
	_vals["WIND"].text = "Calm" if kt < 1.0 else "%03d° / %d kt" % [roundi(Props.get_f("weather/wind_dir_deg")) % 360, roundi(kt)]
	_vals["VISIBILITY"].text = "%.0f km" % (Props.get_f("weather/visibility_m") / 1000.0)
	_vals["LOCAL TIME"].text = clock()
	var fm = Services.find(get_tree(), Services.FAILURES) if flight and is_inside_tree() else null
	var mins := int(fm.elapsed / 60.0) if fm else 0
	_vals["FLIGHT TIME"].text = "%d:%02d" % [mins / 60, mins % 60]
	_vals["FUEL LEFT"].text = fuel_text(Props.get_f("fuel/total_kg"), AircraftDef.current().section("payload"))
