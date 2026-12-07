extends Node
## The reasons behind the readiness pill of the Free-flight setup (ui/menu/ready_pill.gd, UI plan C; it replaced the rail's
## reasons list and the footer chips in C3e): hidden when ready, problems first then notes, the SetupChecks texts, a word
## and a shape as well as a colour, and each reason opens the tab that fixes it. Headless, through nodes and signals.

const Pill := preload("res://ui/menu/ready_pill.gd")

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _pill() -> VBoxContainer:
	var p: VBoxContainer = Pill.new()
	add_child(p)
	_nodes.append(p)
	return p


func _item(step: String, level: String, text: String) -> Dictionary:
	return {"step": step, "level": level, "id": text, "text": text}


func test_ready_setup_shows_no_reasons() -> String:
	var p := _pill()
	p.refresh([])
	if p.level() != "ok" or not p.head.text.contains("Ready to fly") or not p.rows.is_empty():
		return "a ready setup: '%s', %d reasons" % [p.head.text, p.rows.size()]
	p.head.pressed.emit()
	return "" if not p.list_open() else "nothing to list: clicking the pill opens nothing"


func test_reasons_list_problems_first_then_notes() -> String:
	var p := _pill()
	p.refresh([_item("weather", "warn", "Visibility under 1.6 km"), _item("aircraft", "bad", "Over maximum takeoff weight by 1200 kg"),
		_item("weather", "bad", "Crosswind 25 kt, above 15 kt")])
	var got: Array = p.rows.map(func(b): return b.text)
	if got != ["▲  Over maximum takeoff weight by 1200 kg", "▲  Crosswind 25 kt, above 15 kt", "▲  Note: Visibility under 1.6 km"]:
		return "order / texts %s" % [got]
	if p.rows[0].get_theme_color("font_color") != ScenicTheme.BAD or p.rows[2].get_theme_color("font_color") != ScenicTheme.WARN:
		return "problems are red, notes amber"
	if p.level() != "bad" or not p.head.text.begins_with("▲"):
		return "the pill itself shows the worst with a triangle: '%s'" % p.head.text
	return ""


func test_reasons_use_the_setup_checks_texts_and_open_their_tab() -> String:
	var s := Session.DEFAULT.duplicate(true)
	s.merge({"aircraft": "a320", "fuel_gal": 19400.0, "cabin_kg": 14000.0, "cargo_kg": 5000.0, "wind_dir_deg": 360.0, "wind_kt": 40.0, "visibility_m": 1000.0}, true)
	var list := SetupChecks.checks(s, {"ident": "27", "length_m": 3000.0, "heading_deg": 270.0})
	var p := _pill()
	p.refresh(list)
	if p.rows.size() != list.size() or list.size() < 3:
		return "%d rows for %d checks" % [p.rows.size(), list.size()]
	for c in list:
		if not p.rows.any(func(b): return b.text.ends_with(str(c.text))):
			return "no row for '%s'" % c.text
	var jumped := []
	p.jump.connect(func(t): jumped.append(t))
	p.head.pressed.emit()
	for b in p.rows:
		b.pressed.emit()
	if not ("aircraft" in jumped and "conditions" in jumped):
		return "weight opens Aircraft, wind and visibility Conditions: %s" % [jumped]
	return "" if not p.list_open() else "picking a reason closes the list"


func test_every_setup_checks_step_has_a_tab() -> String:
	for step in ["aircraft", "airport", "weather", "route"]:
		if not Pill.TAB_OF_STEP.has(step):
			return "no tab for SetupChecks step '%s'" % step
	return "" if Pill.TAB_OF_STEP.route == "where" else "route problems are fixed in Where (the route is edited there)"
