class_name BusyOverlay
extends Control
## A dim veil and a spinner for a wait the pilot would otherwise sit through.
## show_busy blocks clicks; hide_busy lets them through. cover() puts one over the whole window
## (it survives a scene change until dismiss()). A child overlay just covers its parent.


const GROUP := &"busy_overlay"
const _FRAMES := "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
const _Credits := preload("res://ui/credits_screen.gd")
const DOWNLOADS := ["downloading", "held"]  # states of Scenery and Updates
const CREDIT_MIN_W := 480.0  # narrower (the first frames, a window still settling) the line wraps into a column at the left
const BACKDROP := Color(0.01, 0.02, 0.04, 1.0)

var _label: Label
var _mark: Label
var _place: Label
var _credit: Label
var _film: LoaderFilm
var _dim: ColorRect
var _back: ColorRect  # solid dark under the film: the window veil never lets the page or the flight show through
var _hold: LoaderHold  # the window veil keeps the flight scene's canvas layers hidden while it is up
var _scrim: TextureRect
var _center: CenterContainer
var _scenic := false
var _spin := 0.0
var briefing: LoaderBriefing  # a flight loading: the briefing card right of the film (UI plan C loading option 2)


func _ready() -> void:
	# Anchors AND offsets: a veil built in code under a CanvasLayer kept its 0 x 0 offsets and never drew.
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(GROUP)
	_back = ColorRect.new()
	_back.color = BACKDROP
	_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	_back.visible = false
	add_child(_back)
	_film = LoaderFilm.new()
	add_child(_film)
	_scrim = TextureRect.new()
	_scrim.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_scrim.offset_top = -280.0
	_scrim.mouse_filter = MOUSE_FILTER_IGNORE
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.texture = _gradient()
	_scrim.visible = false
	add_child(_scrim)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.05, 0.72)
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_dim)
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_center)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	_center.add_child(box)
	_place = Label.new()
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place.add_theme_font_override("font", MenuTheme.font("semibold"))
	_place.add_theme_font_size_override("font_size", 34)
	_place.add_theme_color_override("font_color", MenuTheme.TEXT)
	_place.visible = false
	box.add_child(_place)
	_mark = Label.new()
	_mark.text = _FRAMES[0]
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mark.add_theme_font_override("font", MenuTheme.font("semibold"))
	_mark.add_theme_font_size_override("font_size", 32)
	_mark.add_theme_color_override("font_color", MenuTheme.ACCENT)
	box.add_child(_mark)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", MenuTheme.font())
	_label.add_theme_font_size_override("font_size", MenuTheme.SIZE_TITLE)
	_label.add_theme_color_override("font_color", MenuTheme.TEXT)
	box.add_child(_label)
	_credit = Label.new()
	_credit.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_credit.offset_left = 24.0
	_credit.offset_right = -24.0
	_credit.offset_top = -36.0
	_credit.offset_bottom = -6.0
	_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_credit.add_theme_font_size_override("font_size", 10)
	_credit.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_credit.mouse_filter = MOUSE_FILTER_IGNORE
	_credit.visible = false
	add_child(_credit)


## `whole_window` (cover): a solid backdrop under everything, so before the film's first frame, or with no film, only
## the dark backdrop and the spinner show, never the page or the flight scene.
func show_busy(text: String, scenic: bool = false, aircraft: String = "", airport: String = "", start: String = "", whole_window: bool = false) -> void:
	if _label != null:
		_label.text = text
	_scenic = scenic and _film != null and LoaderFilm.available()
	if _back != null:
		_back.visible = whole_window or _scenic
	if _dim != null:
		_dim.visible = not _scenic and not whole_window
	if whole_window:
		_hold = LoaderHold.new()
	if _film != null:
		_film.visible = _scenic
		if _scenic:
			if aircraft != "" or airport != "":
				_film.restart_for(aircraft, airport, start)
			else:
				_film.restart()
	if _scrim != null:
		_scrim.visible = _scenic
	if _place != null:
		_place.visible = _scenic
	if _center != null:
		if _scenic:
			_center.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
			_center.offset_top = -176.0
			_center.offset_bottom = -44.0
		else:
			_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if _label != null:
		_label.add_theme_font_size_override("font_size", MenuTheme.SIZE_BODY if _scenic else MenuTheme.SIZE_TITLE)
		_label.add_theme_color_override("font_color", MenuTheme.DIM if _scenic else MenuTheme.TEXT)
	if _credit != null:
		_credit.visible = credit_shows()
		if _scenic:
			_credit.text = _Credits.attribution_line()
	_place_text()
	_brief(_scenic and aircraft != "")
	visible = true
	mouse_filter = MOUSE_FILTER_STOP


## A flight loading over the film: the briefing card (what you are about to fly, the loading stages) takes the place of
## the caption, spinner and status line in the middle.
func _brief(on: bool) -> void:
	if on and briefing == null and _center != null:
		briefing = LoaderBriefing.new()
		add_child(briefing)
		resized.connect(func(): briefing.place(size))
	if briefing != null:
		briefing.visible = on
		if on:
			briefing.show_setup(Session.setup)
			briefing.tell(ShaderWarm.first_time(), Scenery.state in DOWNLOADS or Updates.state in DOWNLOADS)
			briefing.place(size)
	if _center != null:
		_center.visible = not on


## Change the line under the film without starting the clip again.
func set_status(text: String) -> void:
	if _label != null:
		_label.text = text


## The flight scene is still loading (0..1). With no shaders kept yet the card says that this takes long, and why.
func set_preparing(p: float) -> void:
	if briefing != null and briefing.visible:
		briefing.set_preparing(p)


## The flight scene is in and the airfield is loading: the briefing's stages (ground and airport, 0..1 each).
func set_progress(ground: float, airport: float) -> void:
	if briefing != null and briefing.visible:
		briefing.set_progress(true, ground, airport)


func hide_busy() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE


## The new scene is in: hide its layers before the first frame is drawn (the veil's _process runs after this frame's scene change).
func _on_scene_changed() -> void:
	if _hold != null and is_inside_tree():
		_hold.sweep(get_tree().current_scene, LoaderHold.RESCAN_S)


func _exit_tree() -> void:
	if _hold != null:
		_hold.release()  # the flight's layers come back as the veil goes


func _process(dt: float) -> void:
	if not visible or _mark == null:
		return
	if _hold != null:
		_hold.sweep(get_tree().current_scene, dt)
	if _credit != null:
		_credit.visible = credit_shows()
	_spin += dt * 12.0
	_mark.text = _FRAMES[int(_spin) % _FRAMES.length()]
	_place_text()


## The attribution line under a scenic film, once the veil is wide enough to show it on one or two centred lines.
func credit_shows() -> bool:
	return _scenic and size.x >= CREDIT_MIN_W


func _place_text() -> void:
	if _place == null or _film == null:
		return
	_place.text = _film.caption if _scenic else ""


func _gradient() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.01, 0.02, 0.04, 0.88))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	return t


static var _muting := false  # cover() holds the game's sound; dismiss() gives it back


## One veil on the window root. A later cover replaces it.
## Empty aircraft and airport: the film picks a clip (a menu load). A flight passes both.
static func cover(tree: SceneTree, text: String, aircraft: String = "", airport: String = "", start: String = "") -> void:
	dismiss(tree)
	var layer := CanvasLayer.new()
	layer.layer = 80
	layer.name = "BusyLayer"
	var veil := BusyOverlay.new()
	layer.add_child(veil)
	tree.root.add_child(layer)
	_muting = true
	AudioSettings.hold_game(true)  # no engine or wind behind the film until the game begins
	MenuMusic.play_in(tree)
	veil.show_busy(text, true, aircraft, airport, start, true)
	tree.scene_changed.connect(veil._on_scene_changed)


## The veil on the window root, or null. A child veil (a page, the turntable) is not this one.
static func root_veil(tree: SceneTree) -> BusyOverlay:
	if tree == null:
		return null
	for n in tree.get_nodes_in_group(GROUP):
		if n is BusyOverlay:
			var layer := n.get_parent()
			if layer is CanvasLayer and layer.get_parent() == tree.root:
				return n
	return null


## Drops a root veil. Child veils (a page, the turntable) are left to their owner.
static func dismiss(tree: SceneTree) -> void:
	if tree == null:
		return
	for n in tree.get_nodes_in_group(GROUP):
		var layer := n.get_parent()
		if layer is CanvasLayer and layer.get_parent() == tree.root:
			layer.queue_free()
	if _muting:
		_muting = false
		AudioSettings.hold_game(false)


## Paints the veil for two frames, then changes scene (SceneGate). Deferred: a command-line flight calls this from the
## start screen's _ready, while the window root is still setting up its children and refuses add_child.
static func load_scene(tree: SceneTree, path: String, text: String) -> void:
	if tree == null:
		return
	SceneGate.open.call_deferred(tree, path, text)
