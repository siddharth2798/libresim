class_name ControlLessonUi
extends Control
## The controls lesson on screen (training/control_lesson.gd drives it): the list of controls at the left with what is done of
## each, the practise card along the bottom (control_card.gd) with the cockpit inset at the top right, or the check along the
## top (control_ask.gd), and the labels on the aircraft (the part, the push, the reference line). free_rect() is what the
## panels leave for the aircraft. The panels only take the mouse on themselves, so a drag elsewhere turns the camera.

signal picked(id: String)
signal finish

const SIDE := 16.0
const BOTTOM := ScenicTheme.ATTRIBUTION_BAND + 2.0  # the map data credit along the bottom edge stays readable
const LIST_W := [232.0, 212.0]  # normal, compact
const COMPACT := Vector2(1100, 640)  # UI units: smaller than this is compact (no tip, no inset, smaller text)

var checks: ControlChecks
var card := ControlCard.new()
var ask := ControlAsk.new()
var inset := ControlInset.new()
var banner := PanelContainer.new()
var list := PanelContainer.new()
var rows := {}  # control id -> [Button, mark Label]
var finish_btn: Button
var compact := false
var _head: Label
var _sub: Label
var _tags := {}
var _vs := Vector2.ZERO
var _checking := false


func setup(c: ControlChecks) -> void:
	checks = c
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for t in [["part", ControlFx.PART, ScenicTheme.ACCENT_INK], ["force", Color("0b4f9e"), Color.WHITE], ["level", Color(1, 1, 1, 0.72), Color("10263a")]]:
		_tags[t[0]] = _tag(t[1], t[2])
	_build_list()
	banner.add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PILL, 16.0))
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	var b := ControlCard._text(banner, ScenicTheme.SIZE_HINT + 1, ScenicTheme.TEXT)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.text = "Held still in the sky. Nothing can go wrong."
	for p in [banner, inset, card, ask]:
		add_child(p)
	card.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	card.grow_vertical = GROW_DIRECTION_BEGIN  # it grows upward to fit its wrapped text, never measured by hand
	ask.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	show_mode(false)


func _tag(bg: Color, ink: Color) -> Label:
	var l := Label.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.content_margin_left = 9.0
	s.content_margin_right = 9.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 2.0
	l.add_theme_stylebox_override("normal", s)
	l.add_theme_color_override("font_color", ink)
	ScenicTheme.use_font(l, "medium", ScenicTheme.SIZE_HINT + 1)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.visible = false
	add_child(l)
	return l


func _build_list() -> void:
	list.add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_CARD, 10.0))
	add_child(list)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	list.add_child(v)
	_head = ResultCard.headline("", 22)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_head)
	_sub = ControlCard._text(v, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	for c in checks.controls:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.text = c.name
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.pressed.connect(func(): picked.emit(c.id))
		var m := Label.new()
		m.mouse_filter = MOUSE_FILTER_IGNORE
		m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		m.offset_right = -10.0
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(m)
		v.add_child(b)
		rows[c.id] = [b, m]
	finish_btn = ControlCard.pill("Finish lesson")
	finish_btn.pressed.connect(func(): finish.emit())
	v.add_child(finish_btn)


## Practise (card and inset) or check (the question along the top).
func show_mode(checking: bool) -> void:
	_checking = checking
	card.visible = not checking
	inset.visible = not checking and not compact
	banner.visible = not checking and not compact
	ask.visible = checking
	_head.text = "Checks" if checking else "The controls"
	_sub.text = "One for each control." if checking else "Try each one both ways."


## The marks of the list: ✓ when its check is done, else a dot per direction tried (or answered, while checking).
func refresh(current: String) -> void:
	for c in checks.controls:
		var b: Button = rows[c.id][0]
		var m: Label = rows[c.id][1]
		var on: bool = c.id == current
		var done := checks.is_checked(c.id)
		var dots := ""
		for p in ControlCard.by_dir(c.parts):
			var hit: bool = checks.results.get(c.id, {}).get(int(p.dir), {}).get("ok", false) if _checking else checks.tried.get(c.id, {}).has(int(p.dir))
			dots += ("●" if hit else "○") + " "
		m.text = "✓" if done else dots.strip_edges()
		m.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK if on else (ScenicTheme.OK if done else ScenicTheme.DIM))
		for st in [["normal", 1.0 if on else 0.0], ["hover", 1.0 if on else 0.1], ["pressed", 1.0 if on else 0.2]]:
			var s := StyleBoxFlat.new()
			s.bg_color = ScenicTheme.ACCENT if on else Color(1, 1, 1, st[1])
			s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
			s.content_margin_left = 10.0
			s.content_margin_right = 46.0
			b.add_theme_stylebox_override(st[0], s)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, ScenicTheme.ACCENT_INK if on else ScenicTheme.TEXT)
		ScenicTheme.use_font(b, "medium", ScenicTheme.SIZE_HINT + (0 if compact else 2))
	ScenicTheme.style_pill(finish_btn, checks.all_checked())
	var c := checks.control(current)
	if not _checking and not c.is_empty():
		card.set_ready(checks.is_tried(current), checks.is_checked(current))


## Lay out on a `vs` screen (UI units); does nothing when the size is the same.
func place(vs: Vector2) -> void:
	if vs == _vs:
		_place_top()
		return
	_vs = vs
	var small := vs.x < COMPACT.x or vs.y < COMPACT.y
	compact = small
	card.set_compact(small)
	inset.visible = not _checking and not small
	banner.visible = not _checking and not small
	for id in rows:
		(rows[id][0] as Button).custom_minimum_size.y = 26.0 if small else 36.0
	finish_btn.custom_minimum_size.y = 30.0 if small else 40.0
	_sub.visible = not small
	var w: float = LIST_W[int(small)]
	list.position = Vector2(SIDE, SIDE)
	list.custom_minimum_size.x = w
	list.reset_size()
	var x := SIDE + w + 14.0
	card.offset_left = x
	card.offset_right = -SIDE
	card.offset_bottom = -BOTTOM
	ask.offset_left = x + maxf((vs.x - x - SIDE - 720.0) * 0.5, 0.0)
	ask.offset_right = -(SIDE + maxf((vs.x - x - SIDE - 720.0) * 0.5, 0.0))
	ask.offset_top = SIDE
	_place_top()


func _place_top() -> void:
	if list.size.y > list.get_combined_minimum_size().y + 0.5:  # a wrapped line measured before it had a width
		list.reset_size()
	inset.position = Vector2(_vs.x - SIDE - inset.size.x, SIDE)
	banner.position = Vector2(free_rect().get_center().x - banner.size.x * 0.5, SIDE)


## The part of the screen between the panels: where the aircraft is framed.
func free_rect() -> Rect2:
	var x := SIDE + float(LIST_W[int(compact)]) + 14.0
	var top := ask.position.y + ask.size.y + 8.0 if _checking else (SIDE if compact else 56.0)
	var bottom := _vs.y - BOTTOM if _checking else card.position.y - 8.0
	return Rect2(x, top, maxf(_vs.x - SIDE - x, 80.0), maxf(bottom - top, 80.0))


## Put the label `kind` ("part" | "force" | "level") at a screen point, inside the free part; "" hides it. The part's label
## steps below the push's when they would overlap.
func pin(kind: String, text: String, at: Vector2) -> void:
	var l: Label = _tags[kind]
	l.visible = text != ""
	if text == "":
		return
	if l.text != text:
		l.text = text
		l.reset_size()
	var f := free_rect()
	var half := l.size * 0.5
	var p := (at - half).clamp(f.position, (f.end - l.size).max(f.position))
	if kind == "part":
		var o: Label = _tags["force"]
		var mine := Rect2(p, l.size).grow(4.0)
		if o.visible and mine.intersects(Rect2(o.position, o.size)):
			p.y = o.position.y + o.size.y + 6.0
	l.position = p.round()


func hide_tags() -> void:
	for k in _tags:
		(_tags[k] as Label).visible = false
