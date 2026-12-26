extends Control
## F12: credits & licences (CREDITS.md + the Godot engine's own licence notices),
## plus the always-visible map data attribution line required by the data licences.

## Keep it short: on a small screen a longer line gets letters too small to read and lifts the panel's middle pieces into the
## view (test_text_over_panels.gd, test_panel_layouts.gd). The providers' names and licences have to stay.
const ATTRIBUTION := "Imagery: EOxCloudless (Sentinel-2) cloudless.eox.at by EOX IT Services GmbH (Contains modified Copernicus Sentinel data 2024) CC BY-NC-SA  ·  Copernicus DEM © DLR/Airbus  ·  ESA WorldCover 2021 CC BY 4.0  ·  Map data © OpenStreetMap contributors, Google Open Buildings (ODbL)  ·  F12 credits"
const WEATHER_CREDIT := "  ·  Weather: aviationweather.gov, Open-Meteo.com"


## The bottom line. The weather credit is added only while live weather is on.
static func attribution_line() -> String:
	var live := bool(Session.setup.get("live_weather", false)) and str(Session.training) == ""
	return ATTRIBUTION + (WEATHER_CREDIT if live else "")

## Fira Sans (and Fira Sans Condensed) are the UI fonts and ship inside the game: their licence (OFL 1.1) asks for this credit.
const FONT_CREDIT := "Fira Sans and Fira Sans Condensed, Copyright The Mozilla Foundation and Telefonica S.A., SIL Open Font License 1.1 (https://github.com/mozilla/Fira); shipped unmodified.\nSymbols (arrows, stars, check marks): libresim Symbols, a 12-glyph subset of DejaVu Sans renamed as its licence asks, Copyright Bitstream, Inc. 2003 and Tavmjong Bah 2006, DejaVu changes public domain (https://dejavu-fonts.github.io/)."

## The attribution line's height changed (UI units, with a little air): a screen that must not run into it (the start
## screen) keeps its bottom margin above it.
signal attribution_resized(height: float)

const FONT_PX := 10
const FONT_MIN := 6  # only where the screen is small in UI units (a large UI scale), so the letters stay as large as at 100 %
const TALLEST := 0.09  # part of the screen height it may take before its letters shrink

var _attr: Label
var _tick := TickRate.new(10.0)
var _was := []  # [screen, neighbours] of the last layout
var _panel: PanelContainer
var _text: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)  # offsets too: a zero-size control put the line off-screen
	mouse_filter = MOUSE_FILTER_IGNORE
	var attr := Label.new()
	attr.text = attribution_line()
	attr.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	attr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	attr.add_theme_constant_override("outline_size", 3)
	BottomText.wrap(attr)
	BottomText.join(attr, "credits")
	attr.mouse_filter = MOUSE_FILTER_IGNORE
	attr.add_to_group(MapStrip.BOTTOM_GROUP)  # the open N map ends above it
	add_child(attr)
	_attr = attr
	attr.resized.connect(_emit_attribution_height)
	_layout()
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(PRESET_FULL_RECT)
	_panel.offset_left = 60
	_panel.offset_right = -60
	_panel.offset_top = 40
	_panel.offset_bottom = -40
	_panel.visible = false
	add_child(_panel)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = false
	_text.scroll_active = true
	_text.selection_enabled = true
	_panel.add_child(_text)


## Where the line goes on a vs screen beside the 2D panel's pieces, and the size of its letters: {rect, px}. Pure.
static func fit(vs: Vector2, pieces: Array, font: Font, text: String) -> Dictionary:
	var at := Rect2()
	var px := FONT_PX
	while true:
		at = BottomText.place(vs, pieces, BottomText.text_size(font, text, px).x + 2.0, 200.0,
			func(w: float) -> float: return BottomText.text_size(font, text, px, w).y)
		if px <= FONT_MIN or at.size.y <= vs.y * TALLEST:
			break
		px -= 1
	return {"rect": at, "px": px}


func _process(dt: float) -> void:
	if is_instance_valid(_attr) and _tick.step(dt) > 0.0:
		_layout()


## Beside the panel's pieces; the open N map (ui/map_open) covers them, so the line then has the whole width under it.
func _layout() -> void:
	var now := [get_viewport_rect().size, [] if Props.get_b("ui/map_open") else BottomText.obstacles(get_tree(), "credits")]
	if now == _was:
		return
	_was = now
	var f := fit(now[0], now[1], _attr.get_theme_font("font"), _attr.text)
	_attr.add_theme_font_size_override("font_size", f.px)
	_attr.position = f.rect.position
	_attr.size = f.rect.size


func _emit_attribution_height() -> void:
	if is_instance_valid(_attr):
		attribution_resized.emit(_attr.size.y + 4.0)


## The credits and licence texts; `header` is the first line (the start screen's Credits sheet has its own title).
static func load_text(header := "libresim — Credits & licences   (F12 / Esc to close)\n\n") -> String:
	var path := Paths.docs_dir().path_join("CREDITS.md")
	var t := header
	var f := FileAccess.open(path, FileAccess.READ)
	t += f.get_as_text() if f else "CREDITS.md not found next to the game.\n"
	t += "\n\n==== UI font ====\n\n" + FONT_CREDIT + "\nThe licence texts are in licenses/fira-sans-OFL.txt and licenses/dejavu-symbols-LICENSE.txt (and game/ui/fonts/OFL.txt, third_party/).\n"
	t += "\n\n==== Godot Engine licence ====\n\n" + Engine.get_license_text()
	t += "\n\n==== Third-party components inside Godot ====\n"
	for c in Engine.get_copyright_info():
		t += "\n" + str(c.name)
		for p in c.parts:
			t += "\n  " + ", ".join(p.copyright) + "  [" + str(p.license) + "]"
	return t


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if e.keycode == KEY_F12 or (e.keycode == KEY_ESCAPE and _panel.visible):
		_panel.visible = not _panel.visible
		if _panel.visible and _text.text.is_empty():
			_text.text = load_text()
		get_viewport().set_input_as_handled()
