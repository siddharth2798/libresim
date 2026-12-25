extends PanelContainer
## F10: in-flight settings — graphics, weather and time of day. Every control
## edits a Props path directly, so changes apply immediately. The cloud base is shown as the height above the
## departure aerodrome, like the start screen's; weather/cloud_base_ft itself is AMSL.

const CLOUD_BASE := "weather/cloud_base_ft"
const SLIDERS := [
	# [label, prop, min, max, step, unit]
	["Time of day (IST)", "weather/time_h", 0.0, 24.0, 0.25, "h"],
	["Time rate", "weather/time_rate", 0.0, 60.0, 1.0, "x"],
	["Wind from", "weather/wind_dir_deg", 0.0, 360.0, 10.0, "°"],
	["Wind (surface)", "weather/wind_kt", 0.0, 40.0, 1.0, "kt"],
	["Gusts to", "weather/gust_kt", 0.0, 50.0, 1.0, "kt"],
	["Wind aloft from", "weather/aloft_dir_deg", 0.0, 360.0, 10.0, "°"],
	["Wind aloft", "weather/aloft_kt", 0.0, 60.0, 1.0, "kt"],
	["Turbulence", "weather/turbulence", 0.0, 1.0, 0.05, ""],
	["Thermals", "weather/convection", 0.0, 1.0, 0.05, ""],
	["Storm cells", "weather/storms", 0.0, 1.0, 0.05, ""],
	["Visibility", "weather/visibility_m", 500.0, 40000.0, 500.0, "m"],
	["Cloud base (above departure field)", CLOUD_BASE, 800.0, 12000.0, 100.0, "ft"],  # as on the start screen (menu/weather_choices.gd)
	["Cloud cover", "weather/cloud_cover", 0.0, 1.0, 0.05, ""],
	["Rain", "weather/precip", 0.0, 1.0, 0.05, ""],
	["Icing (supercooled water)", "weather/icing", 0.0, 1.0, 0.05, ""],
	["QNH", "weather/qnh_hpa", 980.0, 1040.0, 1.0, "hPa"],
	["Temperature (sea level)", "weather/temp_c", -5.0, 45.0, 1.0, "°C"],
]

## Set before add_child: the content as a page of the pause screen (ui/pause_menu.gd): no frame,
## no title, always shown, no F10 hotkey. refresh() re-reads the values when the page opens.
var embedded := false
var _labels := {}
var _sliders := {}


func _ready() -> void:
	if embedded:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		visible = false
		set_anchors_preset(PRESET_CENTER)
		custom_minimum_size = Vector2(560, 0)
	var vb := VBoxContainer.new()
	add_child(vb)
	if not embedded:
		var title := Label.new()
		title.text = "Settings  (F10 to close)"
		title.add_theme_font_size_override("font_size", 20)
		vb.add_child(title)
	var gl := Label.new()
	gl.text = "Graphics preset"
	vb.add_child(gl)
	var gh := HBoxContainer.new()
	vb.add_child(gh)
	var rend := Button.new()
	var restart := Label.new()  # "restart to apply" when the next start uses the other renderer
	restart.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	for p in Graphics.ORDER:
		var b := Button.new()
		b.text = p.capitalize()
		b.toggle_mode = true
		b.button_pressed = p == Graphics.preset
		b.pressed.connect(func():
			Graphics.set_preset(p)
			_refresh_renderer(rend, restart)
			for c in gh.get_children():
				if c is Button and c.has_meta("preset"):
					c.button_pressed = c.get_meta("preset") == p)
		b.set_meta("preset", p)
		gh.add_child(b)
	rend.pressed.connect(func():
		Graphics.set_renderer("mobile" if Graphics.next_renderer() == "forward_plus" else "forward_plus", true)
		_refresh_renderer(rend, restart))
	gh.add_child(rend)
	vb.add_child(restart)
	var advice := Label.new()  # the preset is designed for the other renderer (Graphics.renderer_note)
	advice.name = "RendererAdvice"
	advice.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vb.add_child(advice)
	_refresh_renderer(rend, restart)
	var pl := Label.new()
	pl.text = "Post effects"
	vb.add_child(pl)
	vb.add_child(PostFxToggles.new())
	vb.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	vb.add_child(grid)
	for s in SLIDERS:
		var l := Label.new()
		l.text = s[0]
		grid.add_child(l)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = s[4]
		sl.custom_minimum_size = Vector2(260, 20)
		sl.value_changed.connect(func(v): Props.set_v(s[1], v + datum(s[1])))
		grid.add_child(sl)
		var vl := Label.new()
		vl.custom_minimum_size = Vector2(90, 0)
		grid.add_child(vl)
		_sliders[s[1]] = sl
		_labels[s[1]] = [vl, s[5]]
	if embedded:
		return
	var fl := Label.new()
	fl.text = "Failures: F9.  Back to the start screen (airport, aircraft, weather, failures): Esc."
	fl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vb.add_child(fl)


## The toggle names the renderer the next start will use; the note says when that needs a restart
## (a preset on the other renderer, or the toggle itself; core/graphics_settings.gd).
func _refresh_renderer(rend: Button, note: Label) -> void:
	var fp := Graphics.next_renderer() == "forward_plus"
	rend.text = "Renderer: Forward+ (switch to Mobile)" if fp else "Renderer: Mobile (switch to Forward+)"
	note.text = "Restart libresim to apply the %s renderer." % ("Forward+" if fp else "Mobile") if Graphics.restart_needed() else ""
	note.visible = Graphics.restart_needed()
	var advice := note.get_parent().get_node_or_null("RendererAdvice") as Label
	if advice:
		advice.text = Graphics.renderer_note(Graphics.preset, Graphics.next_renderer())
		advice.visible = advice.text != ""


func _unhandled_key_input(e: InputEvent) -> void:
	if not embedded and e.pressed and not e.echo and e.keycode == KEY_F10:
		visible = not visible
		if visible:
			refresh()


## What the property has on top of the slider's value: the departure aerodrome's elevation (ft) for the cloud base, else 0.
static func datum(p: String) -> float:
	return FieldElev.ft(str(Session.setup.get("airport", ""))) if p == CLOUD_BASE else 0.0


func refresh() -> void:
	for p in _sliders:
		(_sliders[p] as HSlider).set_value_no_signal(Props.get_f(p) - datum(p))


func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	for p in _labels:
		var v := Props.get_f(p) - datum(p)
		var unit: String = _labels[p][1]
		if p == "weather/time_h":
			_labels[p][0].text = "%02d:%02d" % [int(v), int(fmod(v, 1.0) * 60.0)]
		elif p == "weather/turbulence":  # a MIL-F-8785C level
			_labels[p][0].text = "%s %.2f" % [Turbulence.level_name(v), v]
		else:
			_labels[p][0].text = ("%.2f" if v < 2.0 and v != 0.0 else "%.0f") % v + " " + unit
