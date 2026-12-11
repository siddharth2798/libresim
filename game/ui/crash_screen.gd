class_name CrashScreen
extends Control
## Crash card on the result band along the bottom (ResultBand, UI plan C results "Lower third"): a light red tint over
## the scene, "Crashed" with what happened and the damage on the left, the impact numbers as tiles in the middle, and
## Restart (filled), Watch replay and New flight on the right.
## Non-fatal damage, landing debriefs and failures go to the Notifications stack
## (ui/notifications.gd), created here as a child so the scene needs no extra node.

var airports: AirportBuilder:
	set(v):
		airports = v
		if _notes:
			_notes.airports = v
var _notes: Notifications
var _dim: ColorRect
var band: ResultBand
var _title: Label
var _reason: Label
var _details: Label
var _shown := false
var buttons: Array[Button] = []  # Restart (filled), Watch replay, New flight


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_notes = Notifications.new()
	_notes.airports = airports
	add_child(_notes)
	_dim = ColorRect.new()
	_dim.color = Color(0.16, 0.03, 0.02, 0.22)
	_dim.set_anchors_preset(PRESET_FULL_RECT)
	_dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(_dim)
	band = ResultBand.new(ScenicTheme.BAD)
	add_child(band)
	band.eyebrow("▲ Flight ended")
	_title = band.headline("Crashed", 72, ScenicTheme.BAD)
	_reason = ResultBand.line(band.left, "", 17)
	_details = ResultBand.line(band.left, "", 14, ScenicTheme.WARN)
	buttons = band.set_actions([["Restart  F5", _restart], ["Watch replay  R", _replay], ["New flight", _new_flight, "link"]], 0)
	_set_shown(false)


func _set_shown(on: bool) -> void:
	_shown = on
	_dim.visible = on
	band.visible = on
	if on:
		band.layout_for(get_viewport_rect().size)
		Motion.appear(band, false)


func _process(_dt: float) -> void:
	var crashed := Props.get_b("damage/crashed") and not Props.get_b("replay/active")
	if crashed and not _shown:
		_fill()
	if crashed != _shown:
		_set_shown(crashed)


func _fill() -> void:
	var reason := str(Props.get_v("damage/reason", "")).strip_edges()
	_reason.text = reason.substr(0, 1).to_upper() + reason.substr(1) if reason != "" else "The aircraft was destroyed."
	var seen := {}
	var lines := []
	for e in Props.get_v("damage/events", []):
		var s := str(e)
		if s.begins_with("CRASH") or seen.has(s):
			continue
		seen[s] = true
		lines.append(s)
	_details.text = " · ".join(lines.slice(maxi(lines.size() - 4, 0)))
	_details.visible = not lines.is_empty()
	for c in band.middle.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	band.middle.add_child(row)
	var sink := -Units.mps_to_fpm(Props.get_f("fdm/vs_mps"))
	row.add_child(ResultBand.tile("Sink rate", AirportData.thousands(roundi(sink)), "fpm at impact", ScenicTheme.BAD))
	row.add_child(ResultBand.tile("Airspeed", "%d" % roundi(Units.mps_to_kt(Props.get_f("fdm/cas_mps"))), "KIAS", ScenicTheme.FAINT))
	row.add_child(ResultBand.tile("Load", "%.1f g" % Props.get_f("fdm/load_factor"), "at impact", ScenicTheme.BAD))
	band.layout_for(get_viewport_rect().size)


func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	Input.parse_input_event(e)


func _restart() -> void:
	_press(KEY_F5)


func _replay() -> void:
	var r := Services.find(get_tree(), Services.REPLAY) as Replay
	if r:
		r.start_replay(30.0)


func _new_flight() -> void:
	Session.skip_menu = false
	BusyOverlay.load_scene(get_tree(), "res://ui/menu/start_screen.tscn", "Loading the menu…")


static func grade(fpm: float, g: float) -> String:
	if fpm < 120.0 and g < 1.3:
		return "BUTTER"
	if fpm < 300.0:
		return "SMOOTH"
	if fpm < 600.0:
		return "FIRM"
	if fpm < 900.0:
		return "HARD — gear inspection"
	return "DAMAGED"


## [distance from centreline m, along-track from threshold m, airport, ident, width] or [].
static func runway_offsets(ab: AirportBuilder, n: float, e: float) -> Array:
	if ab == null or ab.data == null:
		return []
	var best := []
	var bd := INF
	for r in ab.data.runways:
		var a := Vector2(r.ends[0].x, r.ends[0].y)
		var b := Vector2(r.ends[1].x, r.ends[1].y)
		var u := (b - a).normalized()
		var p := Vector2(e, n)
		var along := (p - a).dot(u)
		if along < -100.0 or along > a.distance_to(b) + 100.0:
			continue
		var cross := absf((p - a).cross(u))
		if cross < bd:
			bd = cross
			best = [cross, along, r.airport, r.ends[0].ident, float(r.width)]
	return best
