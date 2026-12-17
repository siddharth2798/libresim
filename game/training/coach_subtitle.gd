class_name CoachSubtitle
extends Control
## Lesson coaching as subtitles (UI plan C, 4.6; the default since C7, UserOptions coaching_style): the current step's
## instruction as one line in a soft glass pill, with a dot per step under it (done, current, to come), placed under the
## flight data at the top in every view, so it covers neither the panel (2D pieces up there push it down) nor the
## aircraft in the outside views. On the left, up to MAX_CUES short side cues from the step's
## gauges ("Airspeed on", "Airspeed 6 kt low"): the colour and the words both carry the state. The full lesson card is
## F4 (training_hud.gd). A step with a "why" has it as a second line, and the dial it talks about is copied live on the left
## (dial_view.gd, "look"). The coach's calls ("Too much bank") and "✓ step" take the second line for a few seconds: the
## notifications would come up under this box. Labels are rewritten only when their text changed.

const MAX_CUES := 3
const GAP := 16.0  # between the subtitle and the panel under it
const TOP := 64.0  # the subtitle's top when no 2D panel is shown: under the flight data pill
const DIAL := 112.0  # the dial's copy, smaller in a low window
const WIDTH := 960.0  # the subtitle's widest (a long instruction on two lines, not three)

var line: Label
var why: Label
var dial: DialView
var dots: Label
var cues: VBoxContainer
var _box: PanelContainer
var _steps := 0
var _reason := ""  # what the second line says when nobody calls
var _said := 0.0  # s left of a call
var _row: HBoxContainer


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
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 16)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_child(_row)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_child(vb)
	line = Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(320, 0)
	line.add_theme_font_size_override("font_size", 20)
	line.add_theme_color_override("font_color", ScenicTheme.TEXT)
	vb.add_child(line)
	why = Label.new()
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.add_theme_font_size_override("font_size", 16)
	why.add_theme_color_override("font_color", ScenicTheme.DIM)
	why.visible = false
	vb.add_child(why)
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
func show_step(idx: int, steps: Array, reasons := true) -> void:
	_steps = steps.size()
	put_text(line, str(steps[idx].text))
	_reason = str(steps[idx].get("why", "")) if reasons else ""
	if _said <= 0.0:
		_show_reason()
	put_text(dots, step_dots(idx, steps.size()))
	set_cues([])


## The step takes a while: its hint instead of the reason (only on a step that has one).
func show_hint(hint: String) -> void:
	if _reason != "" and hint != "":
		_reason = hint
		if _said <= 0.0:
			_show_reason()


func _show_reason() -> void:
	put_text(why, _reason)
	why.visible = _reason != ""
	why.add_theme_color_override("font_color", ScenicTheme.DIM)


## The coach calls something: on the second line for `secs`, in its colour and with its sign.
func say(text: String, caution: bool, secs: float) -> void:
	_said = secs
	put_text(why, ("▲  " if caution else "") + text)
	why.visible = true
	why.add_theme_color_override("font_color", ScenicTheme.WARN if caution else ScenicTheme.OK)


## `dt` s later: a call goes when its time is up.
func pass_time(dt: float) -> void:
	if _said > 0.0:
		_said -= dt
		if _said <= 0.0:
			_show_reason()


func set_dial(d: DialView) -> void:
	dial = d
	dial.visible = false
	dial.size_flags_vertical = SIZE_SHRINK_CENTER
	_row.add_child(dial)
	_row.move_child(dial, 0)


func show_look(item: String) -> void:
	if dial != null:
		dial.show_items([item] if item != "" else [], DIAL)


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
## ok / warn (within 2.5 tolerances) / bad, the same bands as the card's gauges. "high" and "low" say nothing about a bank or a
## turn: a gauge may bring its own words ("above", "below": "Bank 15° more left").
static func cue(g: Dictionary, v: float) -> Dictionary:
	var t := float(g.target)
	var tol := float(g.tol)
	var d := v - t
	var label := str(g.label)
	if absf(d) <= tol:
		return {"text": "%s on" % label, "level": "ok"}
	var unit := str(g.get("unit", ""))
	var amount := ("%.1f" % absf(d)) if absf(float(g.max) - float(g.min)) <= 12.0 else ("%d" % roundi(absf(d)))
	var gap := "" if unit in ["", "°"] else " "
	return {"text": "%s %s%s %s" % [label, amount, gap + unit, g.get("above", "high") if d > 0.0 else g.get("below", "low")],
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
	var beside := 0.0
	if dial != null and dial.visible:
		dial.set_height(clampf(vs.y * 0.16, 76.0, DIAL))
		beside = dial.custom_minimum_size.x + 16.0
	line.custom_minimum_size.x = clampf(minf(WIDTH, room) - 46.0 - beside, 240.0, WIDTH if beside == 0.0 else 620.0)
	var b := _box.get_combined_minimum_size()
	_box.size = b
	_box.position = place_rect(vs, panel, b)
	cues.position = Vector2(24.0, vs.y * 0.38)


static func put_text(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t
