class_name LoaderBriefing
extends PanelContainer
## The loading screen's briefing card (UI plan C, loading option 2 "Briefing card", chosen 2026-12-08): on the right of
## the scenic film while a flight loads (BusyOverlay.show_busy with an aircraft), a glass card with what you are about to
## fly, read from the setup: the airport in condensed type with its city beside it and where you start, then aircraft, call sign, time, wind, sky
## and fuel, one tip, and the three loading stages with a thin progress line. The stages follow the real work: the flight
## scene and the aircraft load first (no percentage: ScenePreload), then the ground and the airport (the flight scene's
## airfield wait calls set_progress). Built once per veil; labels are rewritten only when their text changes.

const W := 400.0
const MARGIN := 48.0
const STAGES := ["Flight and aircraft", "Ground", "Airport and stands"]
const TIPS := [  # two lines at most: with three the card reaches the top bar in a 720-high window
	"H cycles the flight data: a small pill, the full strip, or nothing.",
	"F1 shows every key the aircraft offers.",
	"Esc pauses the flight. Weather, saves, failures and the route are all there.",
	"N opens the moving map. Click an airport on it for a direct-to.",
	"F2 opens the checklists. They tick off as you go.",
	"R replays the last minute from any camera.",
	"F11 saves the flight as it is; Shift+F11 brings it back.",
	"K turns the training callouts on or off.",
]

const FIRST := "Preparing graphics for the first flight"
const FIRST_NOTE := "Up to a few minutes, only this once. The picture may stand still."
const PAUSED_NOTE := "Downloads wait."

var title: Label
var city: Label
var where: Label
var values := {}  # caption -> Label
var stage_labels: Array[Label] = []
var bar: ProgressBar
var status: Label
var tip_label: Label
var tip_tag: Label
var _first := false  # no shaders kept yet: the load is long


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PANEL, 24.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	_small(v, "BRIEFING")
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	v.add_child(head)
	title = Label.new()
	title.add_theme_font_override("font", ScenicTheme.condensed())
	title.add_theme_font_size_override("font_size", 40)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	head.add_child(name_row)
	name_row.add_child(title)
	city = Label.new()  # one line, cut with an ellipsis: a second line would push the card into the top bar at 720
	city.add_theme_font_override("font", ScenicTheme.condensed())
	city.add_theme_font_size_override("font_size", 24)
	city.size_flags_horizontal = SIZE_EXPAND_FILL
	city.size_flags_vertical = SIZE_FILL
	city.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var lift := StyleBoxEmpty.new()
	lift.content_margin_bottom = 3.0  # on the code's baseline
	city.add_theme_stylebox_override("normal", lift)
	city.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_row.add_child(city)
	where = _text(head, "", ScenicTheme.SIZE_BODY - 1, ScenicTheme.DIM)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	for cap in ["AIRCRAFT", "CALL SIGN", "TIME", "WIND", "SKY", "FUEL"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		_small(cell, cap)
		values[cap] = _text(cell, "", ScenicTheme.SIZE_BODY, ScenicTheme.TEXT)
		grid.add_child(cell)
	var tip := HBoxContainer.new()
	tip.add_theme_constant_override("separation", 10)
	v.add_child(tip)
	var tag := Label.new()
	tag.text = "TIP"
	ScenicTheme.use_font(tag, "semibold", ScenicTheme.SIZE_LABEL)
	tag.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	tag.size_flags_vertical = SIZE_SHRINK_BEGIN
	tip.add_child(tag)
	tip_tag = tag
	tip_label = _text(tip, TIPS[randi() % TIPS.size()], ScenicTheme.SIZE_HINT + 1, ScenicTheme.DIM)
	tip_label.size_flags_horizontal = SIZE_EXPAND_FILL
	tip_label.custom_minimum_size.x = W - 48.0 - 40.0  # measured at its real width: at 120 it wrapped into a tall column
	var gap := Control.new()
	gap.custom_minimum_size.y = 12.0
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(gap)
	for s in STAGES:
		stage_labels.append(_text(v, "", ScenicTheme.SIZE_HINT + 1, ScenicTheme.FAINT))
	status = _text(v, "", ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	for l in stage_labels + [status, where]:  # measured at the card's width: at 120 they wrapped and the card grew
		l.custom_minimum_size.x = W - 48.0
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size = Vector2(0, 3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.16)
	var fg := StyleBoxFlat.new()
	fg.bg_color = ScenicTheme.ACCENT
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	v.add_child(bar)
	set_progress(false, 0.0, 0.0)


## Fill the card from a setup (Session.setup).
func show_setup(s: Dictionary) -> void:
	var full := FlySentence.where_text(s)
	var icao := str(s.get("airport", ""))
	title.text = icao
	city.text = AirportData.place_of(icao)
	var rest := full.trim_prefix(icao).trim_prefix(",").strip_edges()
	where.text = rest.substr(0, 1).to_upper() + rest.substr(1) if rest != "" else ""
	where.visible = rest != ""
	var ac := AircraftDef.load_def(str(s.get("aircraft", AircraftDef.DEFAULT_ID)))
	values.AIRCRAFT.text = FlySentence.aircraft_text(s)
	values["CALL SIGN"].text = str(s.get("callsign", "")) if str(s.get("callsign", "")) != "" else (Callsign.effective(ac) if ac != null else "")
	values.TIME.text = FlySentence.time_text(s) + " IST"
	var wx := FlySentence.weather_text(s)
	var sky := wx.get_slice(", ", 0)
	values.SKY.text = sky.substr(0, 1).to_upper() + sky.substr(1)
	var wind := wx.trim_prefix(sky).trim_prefix(", ").trim_prefix("wind ")
	values.WIND.text = wind.substr(0, 1).to_upper() + wind.substr(1)
	if ac != null:
		var kg := WeightBalance.fuel_in_kg(ac.data)
		values.FUEL.text = "%s %s" % [AirportData.thousands(roundi(WeightBalance.fuel_total(ac.data, s))), "kg" if kg else "gal"]


## The stages: the flight scene and aircraft (`scene_in`), then the ground and the airport (0..1 each); the line is the
## mean of the last two once the scene is in.
func set_progress(scene_in: bool, ground: float, airport: float) -> void:
	var states := [1.0 if scene_in else 0.0, clampf(ground, 0.0, 1.0), clampf(airport, 0.0, 1.0)]
	var current := 0 if not scene_in else (1 if states[1] < 1.0 else 2)
	for i in STAGES.size():
		var done: bool = states[i] >= 1.0
		var mark := "✓  " if done else ("▶  " if i == current else "○  ")
		CoachSubtitle.put_text(stage_labels[i], mark + STAGES[i])
		stage_labels[i].add_theme_color_override("font_color", ScenicTheme.OK if done else (ScenicTheme.TEXT if i == current else ScenicTheme.FAINT))
	var pct: float = 0.5 * (states[1] + states[2]) if scene_in else 0.0
	bar.value = pct
	CoachSubtitle.put_text(status, "Loading %s…" % STAGES[current].to_lower() + ("  %d %%" % roundi(pct * 100.0) if scene_in else ""))


## Before the scene is in: `p` 0..1 of the shaders and the files. Only a first flight shows it; others take a second or two.
func set_preparing(p: float) -> void:
	if not _first:
		return
	bar.value = clampf(p, 0.0, 1.0)
	CoachSubtitle.put_text(status, "%s  %d %%" % [FIRST, floori(p * 100.0)] if p < 1.0 else FIRST + "…")  # then the driver works unseen


## What the pilot should know about this load, in the place of the tip (the card keeps its height): `first`, no shaders
## are kept yet (ShaderWarm.first_time); `paused`, a download has stopped for the flight.
func tell(first: bool, paused: bool) -> void:
	_first = first
	var notes := ([FIRST_NOTE] if first else []) + ([PAUSED_NOTE] if paused else [])
	if notes.is_empty():
		return
	tip_tag.text = "NOTE"
	tip_label.text = " ".join(notes)


## Right of the film, the full height less the margins (and the attribution line under it).
## As tall as its content, bottom right above the attribution line, so it clears the top bar wherever the window has
## the room; a full-height card left a tall empty gap at 1080 and covered the top bar's links.
func place(vs: Vector2) -> void:
	var w := minf(W, vs.x - 2.0 * MARGIN)
	size = Vector2(w, 0.0)
	var bottom := vs.y - MARGIN - 24.0
	var h := minf(get_combined_minimum_size().y, bottom - MARGIN)
	size = Vector2(w, h)
	position = Vector2(vs.x - w - MARGIN, maxf(bottom - h, MARGIN))


static func _small(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	ScenicTheme.use_font(l, "semibold", ScenicTheme.SIZE_LABEL)
	l.add_theme_color_override("font_color", ScenicTheme.FAINT)
	parent.add_child(l)


static func _text(parent: Control, text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(120, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
