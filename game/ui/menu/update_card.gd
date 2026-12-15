class_name UpdateCard
extends Control
## The card behind the home screen's update pill: what is new, then the download, then "Restart and update". One card that is
## rebuilt when the updater (autoload Updates) moves on; while it downloads only the bar and the two numbers change. Where
## the game cannot replace itself (a source folder, a Flatpak, no write access) it says what to do instead.
## Esc is always the quiet answer (Later, or keep going in the background).

signal closed

const COMMANDS := "git pull\n./run.sh"

var buttons: Array[Button] = []
var view := ""
var _bar: ProgressBar
var _size_l: Label
var _left_l: Label
var _t0 := 0
var _from := -1


func _ready() -> void:
	name = "UpdateCard"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Updates.changed.connect(_sync)
	Updates.progressed.connect(_on_progress)
	_build()
	Motion.appear(self, false)


## Which card fits (pure, tested). `auto`: the game can replace this install by itself.
static func view_for(state: String, kind: String, auto: bool, rolled_back: String) -> String:
	if rolled_back != "":
		return "rolled_back"
	if kind in ["source", "flatpak"]:
		return kind
	if state in ["downloading", "held", "unpacking", "ready", "failed"]:
		return state
	return "news" if auto else "by_hand"


func _sync() -> void:
	if Updates.release.is_empty() and Updates.rolled_back == "":
		closed.emit()
	elif _now() != view:
		_build()


func _now() -> String:
	return view_for(Updates.state, str(Updates.install.get("kind", "")), Updates.automatic(), Updates.rolled_back)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	buttons.clear()
	_bar = null
	view = _now()
	var v := ConfirmCard.frame(self, 460.0)
	var ver := Updates.version()
	match view:
		"news": _news(v, ver)
		"source": _source(v, ver)
		"flatpak":
			_head(v, "download", "libresim %s is out" % ver, "This copy is a Flatpak. Update it with your software centre, or with: flatpak update org.freesim.FreeSim")
			_add(v, "What's new", true, _open_page)
			_add(v, "Later", false, _close, true)
		"by_hand":
			_head(v, "download", "libresim %s is out" % ver, _why_by_hand())
			_notes(v)
			_add(v, "Open the download page", true, _open_page)
			_add(v, "Later", false, _close, true)
		"downloading", "held": _progress(v, ver)
		"unpacking":
			_head(v, "download", "Getting %s ready" % ver, "Unpacking the download. This takes a moment.")
			_add(v, "Keep going in the background", false, _close, true)
		"ready":
			_head(v, "check", "%s is ready" % ver, "Downloaded and checked. libresim closes, updates and opens again. Pilots, saved flights and settings are kept.", ScenicTheme.OK)
			_add(v, "Restart and update", true, func(): Updates.install_now())
			_add(v, "When I quit", false, func():
				Updates.install_on_quit()
				_close(), true)
		"failed":
			_head(v, "warn", "The update stopped", Updates.error + " Your version has not changed.", ScenicTheme.WARN)
			_add(v, "Try again", true, func(): Updates.download())
			_add(v, "Later", false, _close, true)
		"rolled_back":
			_head(v, "warn", "%s did not start" % Updates.rolled_back, "The version you had is back in place, with everything in it. This update is skipped; the next one is offered as usual.", ScenicTheme.WARN)
			_add(v, "OK", true, _close, true)
	ConfirmCard.trap_focus(buttons)
	buttons[0].grab_focus.call_deferred()


func _news(v: VBoxContainer, ver: String) -> void:
	var same: bool = Updates.plan.scenery == "keep" and Updates.install.kind != "appimage"
	_head(v, "download", "libresim %s" % ver, "You have %s. Download: %s.%s" % [AppVersion.current(), UpdateFeed.size_text(int(Updates.plan.bytes)),
		" The scenery has not changed, so it is kept." if same else ""])
	_notes(v)
	_add(v, "Download update", true, func(): Updates.download())
	_add(v, "Later", false, _close, true)
	_add(v, "Skip this version", false, func():
		Updates.skip()
		_close())
	_add_link(v)


func _source(v: VBoxContainer, ver: String) -> void:
	_head(v, "code", "libresim %s is out" % ver, "You run libresim from its source folder. Update it there:")
	var l := ConfirmCard.body(v, COMMANDS)
	l.add_theme_color_override("font_color", ScenicTheme.TEXT)
	_add(v, "Copy the commands", true, func():
		DisplayServer.clipboard_set(COMMANDS)
		buttons[0].text = "Copied")
	_add(v, "Later", false, _close, true)
	_add_link(v)


func _why_by_hand() -> String:
	if bool(Updates.install.get("moved", false)):
		return "libresim can't update itself from here. Move it to your Applications folder, open it from there, and it can."
	if Updates.plan.is_empty():
		return "This release has no update for your system that the game can install by itself."
	return "libresim can't update itself here: its folder is read-only. Download the new version and put it in the place of the old one."


func _progress(v: VBoxContainer, ver: String) -> void:
	var held := view == "held"
	_head(v, "download", "Downloading %s" % ver, "Paused while you fly." if held else "")
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 8)
	for k in [["background", Color(1, 1, 1, 0.14)], ["fill", ScenicTheme.ACCENT]]:
		var s := StyleBoxFlat.new()
		s.bg_color = k[1]
		s.set_corner_radius_all(4)
		_bar.add_theme_stylebox_override(k[0], s)
	v.add_child(_bar)
	var row := HBoxContainer.new()
	v.add_child(row)
	_size_l = ConfirmCard.body(row, "")
	_left_l = ConfirmCard.body(row, "")
	for l in [_size_l, _left_l]:
		l.custom_minimum_size.x = 0
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 14)
	_size_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_left_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_from = -1
	_on_progress(Updates.done, int(Updates.plan.get("bytes", 1)))
	_add(v, "Keep downloading in the background", false, _close, true)
	_add(v, "Cancel download", false, func():
		Updates.cancel()
		_close())


func _on_progress(done: int, total: int) -> void:
	if _bar == null:
		return
	if _from < 0:
		_from = done
		_t0 = Time.get_ticks_msec()
	_bar.value = 100.0 * done / maxf(total, 1.0)
	_size_l.text = "%d of %s" % [roundi(done / 1e6), UpdateFeed.size_text(total)]
	_left_l.text = left_text(done - _from, total - done, (Time.get_ticks_msec() - _t0) / 1000.0)


## "about 3 min left" from the bytes of the last `s` seconds; "" before there is anything to go by (pure, tested).
static func left_text(got: int, rest: int, s: float) -> String:
	if got <= 0 or s < 1.0:
		return ""
	var t := rest / (got / s)
	return "less than a minute left" if t < 60.0 else "about %d min left" % roundi(t / 60.0)


func _head(v: VBoxContainer, icon: String, title: String, text: String, tone := ScenicTheme.ACCENT) -> void:
	v.add_child(DialogIcon.new(icon, tone))
	ConfirmCard.heading(v, title)
	if text != "":
		ConfirmCard.body(v, text).custom_minimum_size.x = 400.0


func _notes(v: VBoxContainer) -> void:
	var lines: Array = Updates.release.get("notes", [])
	if lines.is_empty():
		return
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", MenuTheme.box(Color(1, 1, 1, 0.05), 10))
	v.add_child(box)
	var l := ConfirmCard.body(box, "\n".join(lines.map(func(n): return "•  " + n)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)


func _add(v: VBoxContainer, text: String, primary: bool, what: Callable, esc := false) -> void:
	var b := ConfirmCard.stack_button(v, text, primary, ScenicTheme.ACCENT, "Esc" if esc else "")
	b.pressed.connect(what)
	buttons.append(b)


func _add_link(v: VBoxContainer) -> void:
	var b := HomeScrim.top_link("Full notes on GitHub")
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	b.pressed.connect(_open_page)
	v.add_child(b)
	buttons.append(b)


func _open_page() -> void:
	OS.shell_open(str(Updates.release.get("page", UpdateFeed.REPO + "/releases")))


func _close() -> void:
	Updates.rolled_back = ""
	Updates.changed.emit()
	closed.emit()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_close()


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()
