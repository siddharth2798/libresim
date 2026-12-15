extends HBoxContainer
## The start screen's top bar, on every page (UI plan C, 4.1): the small logo, the name and the region on the left;
## Handbook, Credits and Quit as quiet text links on the right. Quit asks for a second press: the first one turns the
## link into "Press again to quit" for QUIT_WINDOW_S seconds, the second emits quit_confirmed (start_screen.gd quits).

signal quit_confirmed
signal credits_pressed
signal pilots_pressed  # the pilot chip: back to "Who's flying?"
signal ring_changed  # the update pill came or went: the home screen links its Tab ring again
signal logbook_pressed  # the Logbook link beside it: the pilot's logbook sheet

const LOGO := "res://branding/logo.png"
const QUIT_WINDOW_S := 3.0
const QUIT_AGAIN := "Press again to quit"

var brand: HBoxContainer
var buttons: Array[Control] = []  # Handbook, Credits, Quit
var update_pill: UpdatePill  # "Version 0.2.0 is out": first of the links, home screen only, hidden when there is nothing to say
var pilot_chip: PilotChip  # before Handbook; shown on the home screen only (start_screen.gd)
var logbook_btn: Button  # right after the pilot chip, shown with it (set_home)
var ring: Array[Control] = []  # pilot chip, Logbook, Handbook, Credits, Quit: what the home screen's Tab ring continues into
var quit_armed := false


func _init() -> void:
	add_theme_constant_override("separation", 12)
	brand = HBoxContainer.new()
	brand.add_theme_constant_override("separation", 12)
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(brand)
	if ResourceLoader.exists(LOGO):
		var logo := TextureRect.new()
		logo.texture = load(LOGO)
		logo.custom_minimum_size = Vector2(48, 48)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand.add_child(logo)
	var title := Label.new()
	title.text = "libresim"
	title.add_theme_font_override("font", ScenicTheme.font("semibold"))
	title.add_theme_font_size_override("font_size", 30)
	brand.add_child(title)
	var sub := Label.new()
	sub.text = "Mumbai – Kochi · Western Ghats"
	sub.add_theme_color_override("font_color", ScenicTheme.DIM)
	sub.add_theme_font_size_override("font_size", 16)
	sub.size_flags_vertical = SIZE_SHRINK_END
	sub.size_flags_horizontal = SIZE_EXPAND_FILL
	sub.clip_text = true  # a narrow window shortens the line (ellipsis) before it pushes Handbook / Credits / Quit away
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	brand.add_child(sub)
	var gap := Control.new()  # keeps the links right when the brand is hidden
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.01
	add_child(gap)
	update_pill = UpdatePill.new()
	update_pill.visibility_changed.connect(_fill_ring)
	add_child(update_pill)
	pilot_chip = PilotChip.new()
	pilot_chip.pressed.connect(func(): pilots_pressed.emit())
	add_child(pilot_chip)
	logbook_btn = HomeScrim.top_link("Logbook")
	logbook_btn.pressed.connect(func(): logbook_pressed.emit())
	add_child(logbook_btn)
	for item in [["Handbook", _open_handbook], ["Credits", _open_credits], ["Quit", _quit_pressed]]:
		var b := HomeScrim.top_link(item[0])
		b.pressed.connect(item[1])
		add_child(b)
		buttons.append(b)
	_fill_ring()


## The Tab ring, changed in place (the home screen holds the same array): the update pill is in it only while it shows.
func _fill_ring() -> void:
	var now: Array[Control] = []
	if update_pill.visible:
		now.append(update_pill)
	now.append_array([pilot_chip, logbook_btn])
	now.append_array(buttons)
	if now == ring:
		return
	ring.assign(now)
	ring_changed.emit()


## The update pill, the pilot chip and the Logbook link belong to the home screen only.
func set_home(on: bool) -> void:
	update_pill.set_home(on)
	pilot_chip.visible = on
	logbook_btn.visible = on


func _quit_pressed() -> void:
	if quit_armed:
		quit_confirmed.emit()
		return
	quit_armed = true
	buttons[2].text = QUIT_AGAIN
	var t := Timer.new()  # a child, so it goes with the bar (a tree timer would call back into a freed screen)
	t.one_shot = true
	t.wait_time = QUIT_WINDOW_S
	t.timeout.connect(func():
		t.queue_free()
		disarm_quit())
	add_child(t)
	t.start()


func disarm_quit() -> void:
	quit_armed = false
	buttons[2].text = "Quit"


## Opens the HTML handbook (docs/site/index.html) in the system browser.
func _open_handbook() -> void:
	var path := Paths.docs_dir().path_join("docs/site/index.html")
	if FileAccess.file_exists(path):
		OS.shell_open("file://" + path)
	else:
		push_warning("Handbook not found: " + path)


## The start screen opens its Credits sheet (credits_page.gd); F12 stays the overlay, as in flight.
func _open_credits() -> void:
	credits_pressed.emit()
