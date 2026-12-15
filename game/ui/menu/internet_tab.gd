class_name InternetTab
extends VBoxContainer
## Options > Internet: the master switch, the daily look for a new version, what live weather does, and the version with
## Check now. Shown on the start screen and on the pause screen.

signal changed

var net: SwitchRow
var daily: SwitchRow
var check_btn: Button
var news_btn: Button
var _line: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(MenuTheme.heading("Internet"))
	add_child(MenuTheme.note("libresim works fully offline. Nothing is sent unless you turn it on."))
	net = SwitchRow.new().setup("Allow internet access", "Off blocks everything below, live weather included.", Internet.allowed())
	net.toggled.connect(_on_net)
	add_child(net)
	daily = SwitchRow.new().setup("Tell me about new versions", "Asks github.com once a day, at start. GitHub sees your IP address.", bool(UserOptions.get_v("update_check")))
	daily.toggled.connect(func(on):
		UserOptions.set_v("update_check", on)
		changed.emit())
	add_child(daily)
	add_child(MenuTheme.note("Live weather is turned on for a flight, on the Conditions page. It asks first and names the sites it uses."))
	add_child(MenuTheme.heading("Version"))
	_line = MenuTheme.note("")
	news_btn = _pill("What's new", _news)
	check_btn = _pill("Check now", func(): Updates.check(true))
	_row("libresim " + AppVersion.current(), _line, [news_btn, check_btn])
	var need := SceneryStore.need()
	if not need.is_empty():  # a packaged game: its scenery lies outside the app, so deleting the app leaves it
		add_child(MenuTheme.heading("Scenery"))
		_row("Mumbai to Kochi, " + UpdateFeed.size_text(int(need.get("bytes", 0))), MenuTheme.note("Kept apart from the game, so updates stay small. Deleting the game does not delete it."),
			[_pill("Show folder", func(): OS.shell_show_in_file_manager(SceneryStore.folder(str(need.id))))])
	add_child(MenuTheme.note("Installed as: %s." % UpdateInstall.label(str(Updates.install.get("kind", "")))))
	Updates.changed.connect(_sync)
	visibility_changed.connect(_sync)
	_sync()


## A faint box: a title with a line under it, and buttons at the right.
func _row(title: String, line_: Label, buttons: Array) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", MenuTheme.box(Color(1, 1, 1, 0.05), 12, Color(0, 0, 0, 0), 14.0))
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var v := Label.new()
	v.text = title
	v.add_theme_font_override("font", MenuTheme.font("medium"))
	col.add_child(v)
	col.add_child(line_)
	for b in buttons:
		row.add_child(b)


func _pill(text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(what)
	ScenicTheme.style_pill(b, false)
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


func _on_net(on: bool) -> void:
	Internet.answer(on)
	if not on:
		Session.setup.live_weather = false  # "off" blocks it: the switch on the Conditions page must not say otherwise
	Updates.internet_changed()
	_sync()
	changed.emit()


func _sync() -> void:
	net.set_on(Internet.allowed())
	daily.set_disabled(not Internet.allowed())
	check_btn.disabled = not Internet.allowed() or not Updates.enabled() or Updates.state in ["checking", "downloading", "held", "unpacking", "ready"]
	check_btn.focus_mode = FOCUS_NONE if check_btn.disabled else FOCUS_ALL  # Tab must not land on a dead button
	_line.text = line(Updates.enabled(), Internet.allowed(), Updates.state, Updates.version(), Updates.note)


## The line under the version (pure, tested).
static func line(enabled: bool, allowed: bool, state: String, version: String, note: String) -> String:
	if not enabled:
		return "This build cannot look for updates."
	if not allowed:
		return "Internet is off: new versions are not looked for."
	match state:
		"checking": return "Asking GitHub…"
		"downloading", "held", "unpacking": return "Downloading %s." % version
		"ready": return "%s is ready: restart to update." % version
	return note if note != "" else "Not checked yet today."


## The card of a new version where it can open (the start screen), else the releases page.
func _news() -> void:
	var n: Node = self
	while n != null and not "update_ui" in n:
		n = n.get_parent()
	if n != null and not Updates.release.is_empty():
		n.update_ui.open_card()
	else:
		OS.shell_open(UpdateFeed.REPO + "/releases")
