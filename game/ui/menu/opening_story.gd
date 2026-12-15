class_name OpeningStory
extends Control
## The opening story: three full-screen pictures with a title and a sentence or two, shown once, on the very first launch,
## before "Who's flying?" (welcome_flow.gd). Next (Enter, Space) goes on, Skip (Esc) ends it at any point. One picture is held
## at a time and the next is loaded on a worker thread while the player reads; all go with the node. The map data credit of
## the start screen stays on top of it (the pictures are the game's own, over the same imagery). `Reduce motion` keeps the
## pictures still.

signal done

const DIR := "res://ui/menu/story/"
## [picture, title, words, button]
const SCENES := [
	["coast.jpg", "Mumbai, from the sea", "A small Cessna follows the beach towards home. Not long ago, its pilot had never touched the controls.", "Next"],
	["seat.jpg", "Every pilot starts in this seat", "There are a lot of dials. You only need a few to begin, and you will meet them one at a time.", "Next"],
	["held.jpg", "Today it is your turn", "Your aircraft is waiting, held still in the sky until you are ready.", "Take the seat"],
]
const DRIFT_S := 14.0  # s of the slow pull back
const DRIFT := 1.06
const SHORT := 560.0  # UI units: a lower window takes smaller type

var at := -1
var title: Label
var words: Label
var next_btn: Button
var skip_btn: Button
var _view: Control  # the space above the text; the drifting picture is cut off at its edge
var _pic: TextureRect
var _dots: Label
var _panel: PanelContainer
var _over := false
var _ahead := ""  # the picture being loaded for the next scene


func _ready() -> void:
	name = "OpeningStory"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	var back := ColorRect.new()
	back.color = Color(0.02, 0.03, 0.05)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	_view = Control.new()
	_view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.clip_contents = true
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	_pic = TextureRect.new()
	_pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(_pic)
	_build_panel()
	skip_btn = HomeScrim.top_link("Skip")
	skip_btn.add_theme_stylebox_override("normal", ScenicTheme.glass(true, ScenicTheme.RADIUS_PILL, 16.0))
	skip_btn.add_theme_color_override("font_color", ScenicTheme.TEXT)
	skip_btn.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	skip_btn.grow_horizontal = GROW_DIRECTION_BEGIN
	skip_btn.offset_right = -24.0
	skip_btn.offset_top = 24.0
	skip_btn.pressed.connect(finish)
	add_child(skip_btn)
	ConfirmCard.trap_focus([next_btn, skip_btn])
	resized.connect(_fit)
	_panel.resized.connect(_fit_picture)
	_fit()
	show_scene(0)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.GLASS
	s.content_margin_top = 24.0
	s.content_margin_bottom = ScenicTheme.ATTRIBUTION_BAND + 16.0  # the credit line sits in this band
	_panel.add_theme_stylebox_override("panel", s)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	title = ResultCard.headline("", 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	words = Label.new()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(words, "regular", 20)
	v.add_child(words)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(130, 46)
	next_btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	next_btn.add_theme_font_size_override("font_size", 17)
	ScenicTheme.style_pill(next_btn, true)
	next_btn.pressed.connect(next)
	row.add_child(next_btn)
	_dots = Label.new()
	_dots.size_flags_vertical = SIZE_SHRINK_CENTER
	_dots.add_theme_color_override("font_color", ScenicTheme.DIM)
	row.add_child(_dots)


## Side margins of the text, and smaller type in a low window.
func _fit() -> void:
	var s := _panel.get_theme_stylebox("panel") as StyleBoxFlat
	var side := clampf(size.x * 0.07, 24.0, 96.0)
	s.content_margin_left = side
	s.content_margin_right = maxf(side, size.x - side - 760.0)  # lines no longer than 760 units
	var low := size.y > 1.0 and size.y < SHORT
	title.add_theme_font_size_override("font_size", 32 if low else 46)
	words.add_theme_font_size_override("font_size", 16 if low else 20)
	_fit_picture()


## The picture fills the space above the text, so the text never covers the aircraft.
func _fit_picture() -> void:
	_view.offset_bottom = -_panel.size.y
	_pic.pivot_offset = _view.size * 0.5


func show_scene(i: int) -> void:
	at = i
	var sc: Array = SCENES[i]
	_pic.texture = _load(DIR + sc[0])
	title.text = sc[1]
	words.text = sc[2]
	next_btn.text = sc[3]
	_dots.text = CoachSubtitle.step_dots(i, SCENES.size())
	_dots.tooltip_text = "Part %d of %d" % [i + 1, SCENES.size()]
	_ahead = DIR + SCENES[i + 1][0] if i + 1 < SCENES.size() else ""
	if _ahead != "":
		ResourceLoader.load_threaded_request(_ahead)
	_drift()
	next_btn.grab_focus.call_deferred()


static func _load(path: String) -> Texture2D:
	if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_IN_PROGRESS]:
		return ResourceLoader.load_threaded_get(path) as Texture2D
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The picture fades in and pulls back slowly.
func _drift() -> void:
	_pic.scale = Vector2.ONE
	if Motion.appear(_pic, false) == null:
		return
	_pic.scale = Vector2.ONE * DRIFT
	if _pic.has_meta("drift") and (_pic.get_meta("drift") as Tween).is_valid():
		(_pic.get_meta("drift") as Tween).kill()
	var t := _pic.create_tween()
	t.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(_pic, "scale", Vector2.ONE, DRIFT_S)
	_pic.set_meta("drift", t)


func next() -> void:
	if at + 1 < SCENES.size():
		show_scene(at + 1)
	else:
		finish()


## Ends once, by the last button, Skip or Esc.
func finish() -> void:
	if _over:
		return
	_over = true
	done.emit()


func _exit_tree() -> void:
	if _ahead != "":
		_load(_ahead)  # skipped: take the picture loaded ahead, or the loader keeps it
		_ahead = ""


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		finish()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()  # nothing behind it reacts
