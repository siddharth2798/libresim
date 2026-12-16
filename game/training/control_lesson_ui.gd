class_name ControlLessonUi
extends Control
## The controls lesson on screen (training/control_lesson.gd drives it): the list of controls at the left (control_list.gd), the
## practise card along the bottom (control_card.gd), "On your <device>" at the top right (control_device_picture.gd), the
## banner or the "<device> found" notice along the top (control_notice.gd), and the labels on the aircraft (the part, the push,
## the reference line). free_rect() is what the panels leave for the aircraft. The panels only take the mouse on themselves,
## so a drag elsewhere turns the camera.

signal picked(id: String)
signal finish

const SIDE := 16.0
const BOTTOM := ScenicTheme.ATTRIBUTION_BAND + 2.0  # the map data credit along the bottom edge stays readable
const LIST_W := [232.0, 212.0]  # normal, compact
const COMPACT := Vector2(1100, 640)  # UI units: smaller than this is compact (no tip, no picture, smaller text)

var checks: ControlChecks
var card := ControlCard.new()
var pad := ControlDevicePicture.new()
var notice := ControlNotice.new()
var banner := PanelContainer.new()
var list := ControlList.new()
var compact := false
var _tags := {}
var _vs := Vector2.ZERO


func setup(c: ControlChecks) -> void:
	checks = c
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for t in [["part", ControlFx.PART, ScenicTheme.ACCENT_INK], ["force", Color("0b4f9e"), Color.WHITE], ["level", Color(1, 1, 1, 0.72), Color("10263a")]]:
		_tags[t[0]] = _tag(t[1], t[2])
	list.build(c)
	add_child(list)
	list.picked.connect(func(id): picked.emit(id))
	list.finish.connect(func(): finish.emit())
	banner.add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PILL, 16.0))
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	var b := ControlCard._text(banner, ScenicTheme.SIZE_HINT + 1, ScenicTheme.TEXT)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.text = "Held still in the sky. Nothing can go wrong."
	for p in [banner, notice, pad, card]:
		add_child(p)
	card.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	card.grow_vertical = GROW_DIRECTION_BEGIN  # it grows upward to fit its wrapped text, never measured by hand
	_show_top()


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


## The list's marks and the card's Next button for the control `current`.
func refresh(current: String) -> void:
	list.refresh(checks, current, compact)
	if not checks.control(current).is_empty():
		card.set_done(checks.is_tried(current), checks.next_open(current) == "")


## The banner, or the notice while it is up (it takes the banner's place).
func _show_top() -> void:
	pad.visible = not compact
	banner.visible = not compact and not notice.visible


func tick(dt: float) -> void:
	var was := notice.visible
	notice.tick(dt)
	if was != notice.visible:
		_show_top()


func say_found(device_name: String) -> void:
	notice.say(device_name)
	_show_top()


func close_notice() -> void:
	notice.close()
	_show_top()


## Lay out on a `vs` screen (UI units); does nothing when the size is the same.
func place(vs: Vector2) -> void:
	if vs == _vs:
		_place_top()
		return
	_vs = vs
	var small := vs.x < COMPACT.x or vs.y < COMPACT.y
	compact = small
	card.set_compact(small)
	list.set_compact(small)
	_show_top()
	var w: float = LIST_W[int(small)]
	list.position = Vector2(SIDE, SIDE)
	list.custom_minimum_size.x = w
	list.reset_size()
	card.offset_left = SIDE + w + 14.0
	card.offset_right = -SIDE
	card.offset_bottom = -BOTTOM
	_place_top()


func _place_top() -> void:
	if list.size.y > list.get_combined_minimum_size().y + 0.5:  # a wrapped line measured before it had a width
		list.reset_size()
	for p: Control in [pad, notice]:
		if p.size != p.get_combined_minimum_size():
			p.reset_size()
	pad.position = Vector2(_vs.x - SIDE - pad.size.x, SIDE)
	var mid := free_rect().get_center().x
	banner.position = Vector2(mid - banner.size.x * 0.5, SIDE)
	notice.position = Vector2(clampf(mid - notice.size.x * 0.5, SIDE + float(LIST_W[int(compact)]) + 14.0, maxf(_vs.x - SIDE - notice.size.x, 0.0)), SIDE)


## The part of the screen between the panels: where the aircraft is framed (left of the device picture when it shows).
func free_rect() -> Rect2:
	var x := SIDE + float(LIST_W[int(compact)]) + 14.0
	var top := SIDE if compact else 56.0
	var right := _vs.x - SIDE
	if pad.visible:
		right = _vs.x - SIDE - pad.get_combined_minimum_size().x - 8.0
	var bottom := card.position.y - 8.0
	return Rect2(x, top, maxf(right - x, 80.0), maxf(bottom - top, 80.0))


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
