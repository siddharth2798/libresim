class_name CoachSubtitle
extends Control
## Lesson coaching as subtitles (UI plan C, 4.6; the default since C7, UserOptions coaching_style): the current step's
## instruction as one line in a soft glass pill, with a dot per step under it (done, current, to come), placed under the
## flight data at the top in every view, so it covers neither the panel (2D pieces up there push it down) nor the
## aircraft in the outside views. On the left, up to MAX_CUES short side cues from the step's
## gauges ("Airspeed on", "Airspeed 6 kt low"): the colour and the words both carry the state. The full lesson card is
## F4 (training_hud.gd). Labels are rewritten only when their text changed.

const MAX_CUES := 3
const GAP := 16.0  # between the subtitle and the panel under it
const TOP := 64.0  # the subtitle's top when no 2D panel is shown: under the flight data pill
const WIDTH := 960.0  # the subtitle's widest (a long instruction on two lines, not three)

var line: Label
var dots: Label
var cues: VBoxContainer
var _box: PanelContainer
var _steps := 0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.GLASS_SOFT
	s.set_corner_radius_all(ScenicTheme.RADIUS_CARD)
	s.content_margin_left = 20.0
	s.content_margin_right = 20.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	_box.add_theme_stylebox_override("panel", s)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_box.add_child(vb)
	line = Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(320, 0)
	line.add_theme_font_size_override("font_size", 20)
	line.add_theme_color_override("font_color", ScenicTheme.TEXT)
	vb.add_child(line)
	dots = Label.new()
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_font_size_override("font_size", 12)
	dots.add_theme_color_override("font_color", ScenicTheme.DIM)
	vb.add_child(dots)
	cues = VBoxContainer.new()
	cues.add_theme_constant_override("separation", 6)
	cues.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cues)


## The step's instruction and the dots: ● done, ▶ current, ○ to come.
func show_step(idx: int, steps: Array) -> void:
	_steps = steps.size()
	put_text(line, str(steps[idx].text))
	put_text(dots, step_dots(idx, steps.size()))
	set_cues([])


static func step_dots(idx: int, n: int) -> String:
	var out := PackedStringArray()
	for i in n:
		out.append("●" if i < idx else ("▶" if i == idx else "○"))
	return " ".join(out)


## The side cues from [[gauge dict, value], ...] (at most MAX_CUES).
func set_cues(items: Array) -> void:
	var want := mini(items.size(), MAX_CUES)
	while cues.get_child_count() < want:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 4)
		cues.add_child(l)
	for i in cues.get_child_count():
		var l: Label = cues.get_child(i)
		l.visible = i < want
		if i < want:
			var c := cue(items[i][0], float(items[i][1]))
			put_text(l, c.text)
			l.add_theme_color_override("font_color", {"ok": ScenicTheme.OK, "warn": ScenicTheme.WARN}.get(c.level, ScenicTheme.BAD))


## A gauge as a few words: "Airspeed on" inside its tolerance, else how far and which way ("Airspeed 6 kt low"); level
## ok / warn (within 2.5 tolerances) / bad, the same bands as the card's gauges.
static func cue(g: Dictionary, v: float) -> Dictionary:
	var t := float(g.target)
	var tol := float(g.tol)
	var d := v - t
	var label := str(g.label)
	if absf(d) <= tol:
		return {"text": "%s on" % label, "level": "ok"}
	var unit := str(g.get("unit", ""))
	var amount := ("%.1f" % absf(d)) if absf(float(g.max) - float(g.min)) <= 12.0 else ("%d" % roundi(absf(d)))
	return {"text": "%s %s%s %s" % [label, amount, (" " + unit) if unit != "" else "", "high" if d > 0.0 else "low"],
		"level": "warn" if absf(d) <= tol * 2.5 else "bad"}


## Where the subtitle goes on a `vs` screen: centred at TOP, under the flight data, in every view (screenshot review:
## "just above the 2D panel" put it over the aircraft in the chase view); a 2D panel piece up there (a custom layout)
## pushes it down below the piece, GAP clear. Pure.
static func place_rect(vs: Vector2, panel: Array, box: Vector2) -> Vector2:
	var span := top_span(vs, panel, box.y)
	if span.y - span.x >= box.x:  # fits between the pieces beside the top centre (a mini map in a corner)
		return Vector2(clampf((vs.x - box.x) * 0.5, span.x, span.y - box.x), TOP)
	var at := Rect2(Vector2((vs.x - box.x) * 0.5, TOP), box)
	for _i in 4:  # a piece moved under may meet another
		var moved := false
		for r in panel:
			var rect: Rect2 = r
			if rect.size.x > 0.0 and rect.grow(GAP * 0.5).intersects(at):
				at.position.y = rect.end.y + GAP
				moved = true
		if not moved:
			break
	return at.position


## The free stretch [left, right] (x, GAP clear) at the top, between the 2D pieces left and right of the centre that
## reach into the band TOP .. TOP + h; empty ([0, 0]) when a piece sits across the centre. Pure.
static func top_span(vs: Vector2, panel: Array, h: float) -> Vector2:
	var left := 0.0
	var right := vs.x
	for r in panel:
		var rect: Rect2 = r
		if rect.size.x <= 0.0 or rect.position.y > TOP + h or rect.end.y < TOP:
			continue
		if rect.end.x <= vs.x * 0.5:
			left = maxf(left, rect.end.x)
		elif rect.position.x >= vs.x * 0.5:
			right = minf(right, rect.position.x)
		else:
			return Vector2.ZERO
	return Vector2(left + GAP, right - GAP)


## Lay out on a `vs` screen with the 2D panel's rectangles: as wide as WIDTH, or the free stretch at the top.
func place(vs: Vector2, panel: Array) -> void:
	var span := top_span(vs, panel, 140.0)
	var room := span.y - span.x if span.y > span.x else vs.x - 80.0
	line.custom_minimum_size.x = clampf(minf(WIDTH, room) - 40.0, 240.0, WIDTH)
	var b := _box.get_combined_minimum_size()
	_box.size = b
	_box.position = place_rect(vs, panel, b)
	cues.position = Vector2(24.0, vs.y * 0.38)


static func put_text(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t
