class_name SceneryCard
extends StepCard
## The first start of a packaged game: "One more step: the scenery". Download it, or use a file brought from another computer;
## then the progress, the unpacking, and what to do when something goes wrong. It shows what SceneryInstall does and presses
## its buttons; ui/menu/scenery_screen.gd holds both. Nothing goes online before "Download scenery".

signal quit_pressed
signal handbook_pressed

var install: SceneryInstall
var view := ""
var _file_step := false  # "Use a scenery file" is open
var _t0 := 0
var _from := -1


func _init(what: SceneryInstall) -> void:
	install = what


func _ready() -> void:
	name = "SceneryCard"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	install.changed.connect(_build)
	install.progressed.connect(_show_progress)
	_build()


static func view_for(state: String, file_step: bool) -> String:
	return "file" if file_step and state in ["offer", "paused", "failed"] else state


func _build() -> void:
	view = view_for(install.state, _file_step)
	var v := begin()
	var size := UpdateFeed.size_text(install.total)
	match view:
		"offer":
			head(v, "land", "One more step: the scenery", "The land from Mumbai to Kochi, its airports and buildings are a separate download, so the game itself stays small.")
			box(v, offer_text(install.total, install.done, int(install.need.get("bytes", 0))))
			add(v, "Download scenery" if install.done == 0 else "Continue the download", true, install.download)
			add(v, "I have the file", false, _to_file.bind(true))
			add(v, "Quit", false, func(): quit_pressed.emit(), true)
		"downloading":
			head(v, "download", "Downloading the scenery")
			_from = -1
			bar(v)
			_show_progress()
			body(v, "You can close the game. It carries on from here next time.")
			add(v, "Read the handbook while you wait", false, func(): handbook_pressed.emit())
			add(v, "Pause", false, install.pause)
			add(v, "Quit, continue later", false, func(): quit_pressed.emit(), true)
		"paused":
			head(v, "download", "Download paused", "%s is on your computer." % UpdateFeed.part_text(install.done, install.total))
			add(v, "Continue", true, install.download)
			add(v, "I have the file", false, _to_file.bind(true))
			add(v, "Quit, continue later", false, func(): quit_pressed.emit(), true)
		"checking":
			head(v, "download", "Checking the scenery", "This takes a few seconds.")
		"unpacking":
			head(v, "check", "Getting the scenery ready", "", ScenicTheme.OK)
			bar(v, ScenicTheme.OK)
			_show_progress()
			body(v, "This happens only once. The game opens by itself when it is done.")
		"file":
			head(v, "folder", "Use a scenery file", "On a computer with internet, download this from the libresim releases page on GitHub, then choose it here. The game stays offline.")
			box(v, "\n".join(_names())).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			add(v, "Choose the file" if _names().size() == 1 else "Choose the files", true, _choose_files)
			add(v, "Copy the download address", false, _copy_address)
			add(v, "Back", false, _to_file.bind(false), true)
		"failed":
			head(v, "warn", "The scenery is not in yet", install.error + (" %s is safe on your computer." % UpdateFeed.part_text(install.done, install.total) if install.done > 0 else ""), ScenicTheme.WARN)
			add(v, "Try again", true, install.download)
			add(v, "I have the file", false, _to_file.bind(true))
			add(v, "Quit, continue later", false, func(): quit_pressed.emit(), true)
		"full":
			head(v, "warn", "Not enough space", full_text(install.room_needed(not _file_step), int(install.need.get("bytes", 0)), SceneryStore.room_left()), ScenicTheme.WARN)
			add(v, "Check again", true, _again)
			add(v, "Choose another folder", false, _choose_folder)
			add(v, "Quit", false, func(): quit_pressed.emit(), true)
		"wrong":
			head(v, "warn", "That is not this scenery", "The file is damaged or belongs to another version. This version needs (%s):" % size, ScenicTheme.WARN)
			box(v, "\n".join(_names())).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			add(v, "Choose another file", true, _choose_files)
			add(v, "Back", false, _to_file.bind(false), true)
	finish()


## What the first card promises (pure, tested).
static func offer_text(total: int, done: int, unpacked: int) -> String:
	var room := SceneryStore.room_needed(unpacked, total)
	return "Download:  %s, once%s\nSpace on disk:  %s (%s while installing)\nFrom:  github.com, which sees your IP address" % [UpdateFeed.size_text(total),
		" (%.1f GB is here already)" % (done / 1e9) if done > 0 else "", UpdateFeed.size_text(unpacked), UpdateFeed.size_text(room)]


static func full_text(needed: int, unpacked: int, left: int) -> String:
	return "The scenery needs %s free while it installs, and %s after that. You have %s free." % [UpdateFeed.size_text(needed), UpdateFeed.size_text(unpacked), UpdateFeed.size_text(left)]


func _names() -> Array:
	return install.need.get("files", []).map(func(f): return str(f.name))


func _show_progress() -> void:
	if view == "unpacking":
		set_bar(install.unpacked, "Checked. Unpacking.", "%d %%" % int(100.0 * install.unpacked))
	elif view == "downloading":
		if _from < 0:
			_from = install.done
			_t0 = Time.get_ticks_msec()
		set_bar(install.done / maxf(install.total, 1.0), UpdateFeed.part_text(install.done, install.total),
			left_text(install.done - _from, install.total - install.done, (Time.get_ticks_msec() - _t0) / 1000.0))


func _to_file(on: bool) -> void:
	_file_step = on
	if not on and install.state == "wrong":
		install.state = "offer"
	_build()


func _again() -> void:
	if _file_step:
		install.state = "offer"
		_build()
	else:
		install.download()


func _copy_address() -> void:
	DisplayServer.clipboard_set("\n".join(install.need.get("files", []).map(func(f): return str(f.url))))
	buttons[1].text = "Copied"


func _choose_files() -> void:
	var d := _dialog("Choose the scenery file", FileDialog.FILE_MODE_OPEN_FILES)
	d.files_selected.connect(func(paths): install.use_files(Array(paths)))
	d.file_selected.connect(func(path): install.use_files([path]))
	d.popup_centered_ratio(0.7)


func _choose_folder() -> void:
	var d := _dialog("Where should the scenery go?", FileDialog.FILE_MODE_OPEN_DIR)
	d.dir_selected.connect(func(dir):
		SceneryStore.choose_root(dir)
		_again())
	d.popup_centered_ratio(0.7)


func _dialog(title: String, mode: FileDialog.FileMode) -> FileDialog:
	var d := FileDialog.new()
	d.title = title
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = mode
	d.use_native_dialog = true
	d.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	get_parent().add_child(d)  # not in the card: a step rebuild frees the card's children
	return d
