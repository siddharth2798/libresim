extends HBoxContainer
## Start screen page (and the pause screen's Options): options in tabs (ui/menu/menu_tabs.gd), a rail at the left.
##   Sound            audio volume + mute per bus (core/audio_settings.gd)
##   Graphics         preset, renderer, post effects (options_graphics.gd; the Graphics autoload, same as F10)
##   Display & units  UI size (UiScale), reduce motion (ui/motion.gd), units (core/user_options.gd)
##   Screen layout    the HUD switch, and what shows where in outside views (screen_layout_tab.gd)
##   Flight controls  yoke keys, input smoothing, auto-coordination
##   Radio / ATC      call sign, radio assist, ATC voice (atc/atc_options_box.gd)
##   Training aids    callouts and their voice, lesson coaching (subtitles or the card)
##   Scenery          the regions of a packaged game: download, remove (scenery_tab.gd)
##   Internet         the internet switch, new versions, Check now (internet_tab.gd)
## Everything is saved as soon as it changes. Every tab is built at once and only hidden.

signal changed

const PRESET_NOTES := OptionsGraphics.PRESET_NOTES
const TABS := [["sound", "Sound"], ["graphics", "Graphics"], ["display", "Display & units"], ["screen", "Screen layout"],
	["controls", "Flight controls"], ["radio", "Radio / ATC"], ["aids", "Training aids"], ["scenery", "Scenery"], ["internet", "Internet"]]
const UNIT_ROWS := [["Altitude", "alt_unit"], ["Speed", "speed_unit"], ["Pressure", "pressure_unit"]]

var tabs: MenuTabs
var _restart_note: Label  # the Graphics tab's "restart to apply" line


func _ready() -> void:
	AudioSettings.apply()
	tabs = MenuTabs.new().setup(true, true)
	add_child(tabs)
	var gfx := OptionsGraphics.new()
	gfx.changed.connect(func(): changed.emit())
	for t in TABS:
		var body: Control
		match t[0]:
			"sound": body = _sound()
			"graphics": body = gfx
			"display": body = _display()
			"screen": body = _screen()
			"controls": body = _flight_controls()
			"radio": body = _radio()
			"aids": body = _aids()
			"internet":
				body = InternetTab.new()
				body.changed.connect(func(): changed.emit())
			"scenery":
				body = SceneryTab.new()
				body.changed.connect(func(): changed.emit())
		tabs.add_tab(t[0], t[1], body)
	_restart_note = gfx.restart_note


func _sound() -> Control:
	var v := OptionRows.tab_body("Sound", "Volumes are saved and apply at once. In flight the paused aircraft plays for a moment after a change, so you can hear it. Radio / ATC and Cockpit also set the voices. Muting Master silences everything.")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for b in AudioSettings.BUSES:
		_bus_row(grid, b)
	return v


func _display() -> Control:
	var v := OptionRows.tab_body("Display", "Auto sizes text and panels to the window (4K, ultrawide, small windows). A percentage is fixed, relative to your system scale.")
	v.add_child(OptionRows.choice("UI size", "ui_scale", func(_x):
		UiScale.apply()
		changed.emit()))
	v.add_child(OptionRows.switch("Reduce motion (menus appear at once, no fades or slides)", "reduce_motion", func(_on): changed.emit()))
	v.add_child(MenuTheme.heading("Units"))
	for u in UNIT_ROWS:
		v.add_child(OptionRows.choice(u[0], u[1], func(_x): changed.emit()))
	v.add_child(MenuTheme.note("Stored for later: instruments and the HUD still read ft, kt and inHg, like the real C172 panel."))
	return v


func _screen() -> Control:
	var t := ScreenLayoutTab.new()
	t.changed.connect(func(): changed.emit())
	return t


func _flight_controls() -> Control:
	var v := OptionRows.tab_body("Flight controls")
	v.add_child(OptionRows.choice("Yoke keys", "keyboard_mode", func(_x): changed.emit()))
	v.add_child(MenuTheme.note("Spring: arrow keys re-centre when released. Sticky: they stay where you leave them, like FlightGear (tap the opposite key to return to centre)."))
	v.add_child(OptionRows.choice("Input smoothing", "control_smoothing", func(_x): changed.emit()))
	v.add_child(OptionRows.switch("Auto-coordination (rudder follows aileron)", "auto_coordination", func(_on): changed.emit()))
	v.add_child(MenuTheme.note("Key and joystick bindings, deadzone and curve are on the Controls page (J in flight)."))
	v.add_child(MenuTheme.heading("Flight log"))
	v.add_child(OptionRows.switch("Write a flight log (for bug reports)", "flight_log", func(_on): changed.emit()))
	v.add_child(MenuTheme.note("A small file per flight in the flightlogs folder of the game's data folder: the last 10 flights, about 100 KB each at most. Send the .summary.md and .log.gz with a bug report."))
	return v


func _radio() -> Control:
	var atc := AtcOptionsBox.new()
	atc.size_flags_horizontal = SIZE_EXPAND_FILL
	atc.changed.connect(func(): changed.emit())
	return atc


func _aids() -> Control:
	var v := OptionRows.tab_body("Training callouts")
	v.add_child(OptionRows.switch("Training callouts (K toggles in flight)", "callouts", func(_on): changed.emit()))
	var cv_note := SpeechNote.new("callouts_voice")
	v.add_child(OptionRows.switch("Speak them (system voice)", "callouts_voice", func(_on):
		cv_note.refresh()
		changed.emit()))
	v.add_child(cv_note)
	v.add_child(MenuTheme.note("Airspeed alive, Rotate, Positive rate; 500 / 100 / 50 / 30 / 20 / 10 ft on the approach; sink rate, low airspeed and bank angle warnings. Off by default: a real C172 has none."))
	v.add_child(MenuTheme.heading("A320 cockpit callouts"))
	var a_note := SpeechNote.new("cockpit_voice")
	v.add_child(OptionRows.switch("Speak the A320 callouts (system voice)", "cockpit_voice", func(_on):
		a_note.refresh()
		changed.emit()))
	v.add_child(a_note)
	v.add_child(MenuTheme.note("The aircraft's own voice, in the cockpit view: heights, minimum, RETARD, stall, terrain, windshear. Off: a short tone instead of each."))
	v.add_child(MenuTheme.heading("Lesson coaching"))
	v.add_child(OptionRows.choice("Coaching", "coaching_style", func(_x): changed.emit()))
	v.add_child(MenuTheme.note("Subtitles: one instruction at a time above the panel, the step dots and short side cues. Card: the full lesson card. F4 shows the card in a lesson either way."))
	var welcome := get_tree().get_first_node_in_group(WelcomeFlow.GROUP) as WelcomeFlow
	if welcome != null:  # on the start screen only, not in a flight's pause screen
		v.add_child(MenuTheme.heading("First steps"))
		var b := Button.new()
		b.text = "Play the opening story and tour again"
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.pressed.connect(welcome.replay)
		v.add_child(b)
	return v


func _bus_row(grid: GridContainer, bus: String) -> void:
	var l := Label.new()
	l.text = AudioSettings.LABELS.get(bus, bus)
	l.custom_minimum_size = Vector2(130, 0)  # "Wind & environment" wraps rather than widening the tab
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.value = AudioSettings.volume(bus) * 100.0
	sl.size_flags_horizontal = SIZE_EXPAND_FILL
	sl.size_flags_vertical = SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(110, 0)
	grid.add_child(sl)
	var v := Label.new()
	v.custom_minimum_size = Vector2(56, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.text = "%d %%" % int(sl.value)
	grid.add_child(v)
	var m := SwitchRow.new().setup("Mute", "", AudioSettings.muted(bus)).compact()
	grid.add_child(m)
	sl.value_changed.connect(func(x):
		v.text = "%d %%" % int(x)
		AudioSettings.set_volume(bus, x / 100.0)
		changed.emit())
	m.toggled.connect(func(on: bool):
		AudioSettings.set_muted(bus, on)
		changed.emit())
