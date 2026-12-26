class_name UpdateCard
extends StepCard
## The card behind the home screen's update pill: what is new, then the download, then "Restart and update". One card that is
## rebuilt when the updater (autoload Updates) moves on; while it downloads only the bar and the two numbers change. Where
## the game cannot replace itself (a source folder, a Flatpak, a Fedora package, no write access) it says what to do instead.
## Esc is always the quiet answer (Later, or keep going in the background).

signal closed

const COMMANDS := "git pull\n./run.sh"

var view := ""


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
	if kind in ["source", "flatpak", "rpm"]:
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
	view = _now()
	var v := begin()
	var ver := Updates.version()
	match view:
		"news": _news(v, ver)
		"source": _commands(v, ver, "You run libresim from its source folder. Update it there:", COMMANDS)
		"rpm" when not Updates.plan.get("files", []).is_empty():
			_commands(v, ver, "This copy is a Fedora package. Close libresim and update it in a terminal:", rpm_command(ver, str(Updates.plan.files[0].name)))
		"flatpak":
			head(v, "download", "libresim %s is out" % ver, "This copy is a Flatpak. Update it with your software centre, or with: flatpak update org.freesim.FreeSim")
			add(v, "What's new", true, _open_page)
			add(v, "Later", false, _close, true)
		"by_hand", "rpm":
			head(v, "download", "libresim %s is out" % ver, _why_by_hand())
			_notes(v)
			add(v, "Open the download page", true, _open_page)
			add(v, "Later", false, _close, true)
		"downloading", "held": _progress(v, ver)
		"unpacking":
			head(v, "download", "Getting %s ready" % ver, "Unpacking the download. This takes a moment.")
			add(v, "Keep going in the background", false, _close, true)
		"ready":
			head(v, "check", "%s is ready" % ver, "Downloaded and checked. libresim closes, updates and opens again. Pilots, saved flights and settings are kept.", ScenicTheme.OK)
			add(v, "Restart and update", true, func(): Updates.install_now())
			add(v, "When I quit", false, func():
				Updates.install_on_quit()
				_close(), true)
		"failed":
			head(v, "warn", "The update stopped", Updates.error + " Your version has not changed.", ScenicTheme.WARN)
			add(v, "Try again", true, func(): Updates.download())
			add(v, "Later", false, _close, true)
		"rolled_back":
			head(v, "warn", "%s did not start" % Updates.rolled_back, "The version you had is back in place, with everything in it. This update is skipped; the next one is offered as usual.", ScenicTheme.WARN)
			add(v, "OK", true, _close, true)
	finish()


## What happens to the scenery: `new` regions come with the update, the other installed ones stay as they are.
static func scenery_text(new: Array, installed: Array) -> String:
	if new.is_empty():
		return " Your scenery has not changed, so it is kept."
	var same := installed.filter(func(r): return not r in new)
	return " It brings new scenery for %s.%s" % [SceneryRegions.labels(new), "" if same.is_empty() else " %s %s not changed, so it is kept." % [SceneryRegions.labels(same), "has" if same.size() == 1 else "have"]]


func _news(v: VBoxContainer, ver: String) -> void:
	head(v, "download", "libresim %s" % ver, "You have %s. Download: %s.%s" % [AppVersion.current(), UpdateFeed.size_text(int(Updates.plan.bytes)),
		scenery_text(Updates.plan.packs.map(func(p): return str(p.region)), SceneryStore.ids().keys())])
	_notes(v)
	add(v, "Download update", true, func(): Updates.download())
	add(v, "Later", false, _close, true)
	add(v, "Skip this version", false, func():
		Updates.skip()
		_close())
	_add_link(v)


## dnf fetches the package itself. Made from the checked file name, not from the list's address: it is run with sudo.
static func rpm_command(ver: String, file: String) -> String:
	return "sudo dnf install %sv%s/%s" % [UpdateFeed.downloads, ver, file]


func _commands(v: VBoxContainer, ver: String, why: String, commands: String) -> void:
	head(v, "code", "libresim %s is out" % ver, why)
	ConfirmCard.body(v, commands).add_theme_color_override("font_color", ScenicTheme.TEXT)
	add(v, "Copy the commands", true, func():
		DisplayServer.clipboard_set(commands)
		buttons[0].text = "Copied")
	add(v, "Later", false, _close, true)
	_add_link(v)


func _why_by_hand() -> String:
	if bool(Updates.install.get("moved", false)):
		return "libresim can't update itself from here. Move it to your Applications folder, open it from there, and it can."
	if Updates.plan.is_empty():
		return "This release has no update for your system that the game can install by itself."
	return "libresim can't update itself here: its folder is read-only. Download the new version and put it in the place of the old one."


func _progress(v: VBoxContainer, ver: String) -> void:
	head(v, "download", "Downloading %s" % ver, "Paused while you fly." if view == "held" else "")
	bar(v)
	_on_progress(Updates.done, int(Updates.plan.get("bytes", 1)))
	add(v, "Keep downloading in the background", false, _close, true)
	add(v, "Cancel download", false, func():
		Updates.cancel()
		_close())


func _on_progress(done: int, total: int) -> void:
	if not view in ["downloading", "held"]:
		return
	var runs := view == "downloading"
	set_bar(done / maxf(total, 1.0), flow_text(done, total, Updates.speed) if runs else UpdateFeed.part_text(done, total),
		left_text(total - done, Updates.speed) if runs else "")


func _notes(v: VBoxContainer) -> void:
	var lines: Array = Updates.release.get("notes", [])
	if not lines.is_empty():
		box(v, "\n".join(lines.map(func(n): return "•  " + n)))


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
