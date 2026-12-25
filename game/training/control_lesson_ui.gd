class_name ControlLessonUi
extends Control
## The controls lesson on screen (training/control_lesson.gd drives it), kept to what is needed now: the slim bar at the bottom
## centre (control_card.gd), the pill that unfolds the list of controls at the top left (control_list.gd), the drag hint at the
## top right (control_banner.gd), "On your joystick" there too when a pad is used (control_device_picture.gd), the "<device>
## found" notice (control_notice.gd), and the labels on the aircraft: the part always, the push and the reference line only while
## Why? is open. free_rect() is what the panels leave for the aircraft. The panels only take the mouse on themselves, so a drag
## elsewhere turns the camera.

signal picked(id: String)
signal finish

const SIDE := 16.0
const TOP := 68.0  # the pills along the top end above this
const BOTTOM := ScenicTheme.ATTRIBUTION_BAND + 2.0  # the map data credit along the bottom edge stays readable
const COMPACT := Vector2(1100, 640)  # UI units: smaller than this is compact (no picture, smaller rows)

var checks: ControlChecks
var card := ControlCard.new()
var pad := ControlDevicePicture.new()
var notice := ControlNotice.new()
var banner := ControlBanner.new()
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
	list.picked.connect(func(id): picked.emit(id))
	list.finish.connect(func(): finish.emit())
	for p in [banner, notice, pad, card, list]:  # the unfolded list over the rest
		add_child(p)
	card.set_anchors_preset(PRESET_CENTER_BOTTOM)  # as wide as what it says, growing upward from the bottom centre
	card.grow_horizontal = GROW_DIRECTION_BOTH
	card.grow_vertical = GROW_DIRECTION_BEGIN
	card.offset_left = 0.0  # the preset above kept the old place in the offsets
	card.offset_right = 0.0
	card.offset_top = -BOTTOM
	card.offset_bottom = -BOTTOM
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


## The list's marks and the bar's state for the control `current`.
func refresh(current: String) -> void:
	list.refresh(checks, current, compact)
	if not checks.control(current).is_empty():
		card.set_done(checks.is_tried(current), str(checks.control(checks.next_open(current)).get("short", "")))


## The moves of `device` for control `c` ({} before the first one).
func show_device(device: ControlDevice, c: Dictionary, keys: Dictionary) -> void:
	list.show_device(device)
	if not c.is_empty():
		card.show_control(c, keys, device)
		pad.show_control(device, c)
	_show_top()


## The picture only for a pad (the chips are the keys), the drag hint, or the notice while it is up (it takes its place).
func _show_top() -> void:
	pad.visible = not compact and pad.kind != ControlDevice.KEYBOARD
	banner.visible = banner.wanted() and not notice.visible


## The pilot turned the view by a drag of `px`: once found, the hint goes.
func dragged(px: float) -> void:
	if banner.dragged(px):
		_show_top()


## The lesson begins (again): the drag hint is back.
func restart() -> void:
	banner.restart()
	list.unfold(false)
	_show_top()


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


## Lay out on a `vs` screen (UI units); only the top row when the size is the same.
func place(vs: Vector2) -> void:
	if vs != _vs:
		_vs = vs
		compact = vs.x < COMPACT.x or vs.y < COMPACT.y
		card.set_room(vs.x - 2.0 * SIDE)
		list.set_compact(compact)
		_show_top()
	_place_top()


func _place_top() -> void:
	for p: Control in [list, pad, notice, banner]:  # they follow what they say, wider or narrower
		if p.size != p.get_combined_minimum_size():
			p.reset_size()
	list.position = Vector2(SIDE, SIDE)
	pad.position = Vector2(_vs.x - SIDE - pad.size.x, SIDE)
	var right := _pad_left()
	banner.position = Vector2(right - banner.size.x, SIDE)
	var left := SIDE + list.head.size.x + 24.0
	notice.position = Vector2(clampf(_vs.x * 0.5 - notice.size.x * 0.5, left, maxf(right - notice.size.x, left)), SIDE)


## Where the device picture begins, or the screen's margin without one.
func _pad_left() -> float:
	return _vs.x - SIDE - (pad.get_combined_minimum_size().x + 8.0 if pad.visible else 0.0)


## The part of the screen between the panels: where the aircraft is framed (left of the device picture when it shows).
func free_rect() -> Rect2:
	return Rect2(SIDE, TOP, maxf(_pad_left() - SIDE, 80.0), maxf(card.position.y - 8.0 - TOP, 80.0))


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


## The labels' texts that show now, by kind.
func tags_shown() -> Dictionary:
	var out := {}
	for k in _tags:
		if (_tags[k] as Label).visible:
			out[k] = (_tags[k] as Label).text
	return out


func hide_tags() -> void:
	for k in _tags:
		(_tags[k] as Label).visible = false
