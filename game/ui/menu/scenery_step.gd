class_name SceneryStep
extends StepCard
## What the two scenery cards share (SceneryFirstCard on the first start, SceneryGetCard later): the steps "Use a scenery
## file", "not in yet", "Not enough space" and "That is not this scenery", and the file and folder dialogs. A card shows what
## its loader does (the autoload Scenery; tests give their own) and presses its buttons.

signal quit_pressed

var loader: SceneryInstall
var view := ""
var _file_step := false  # "Use a scenery file" is open


func _init(what: SceneryInstall = null) -> void:
	loader = what


func _ready() -> void:
	if loader == null:
		loader = Scenery
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	loader.changed.connect(_build)
	loader.progressed.connect(_show_progress)
	_build()


func _build() -> void:  # each card
	pass


func _show_progress() -> void:
	pass


## The regions this card is about.
func regions() -> Array:
	return []


func _leave(v: VBoxContainer) -> void:  # the quiet way out of the failed and full steps
	add(v, "Quit, continue later", false, func(): quit_pressed.emit(), true)


## Builds one of the shared steps; false when `view` is not one.
func shared_step(v: VBoxContainer) -> bool:
	match view:
		"file":
			var names := file_names(SceneryStore.lacking(regions()))
			head(v, "folder", "Use a scenery file" if names.size() == 1 else "Use scenery files", "On a computer with internet, download %s from the libresim releases page on GitHub, then choose %s here. The game stays offline." % (["this", "it"] if names.size() == 1 else ["these", "them"]))
			box(v, "\n".join(names)).add_theme_font_size_override("font_size", 13)
			add(v, "Choose the file" if names.size() == 1 else "Choose the files", true, _choose_files)
			add(v, "Copy the download address" if names.size() == 1 else "Copy the download addresses", false, _copy_address)
			add(v, "Back", false, to_file.bind(false), true)
		"failed":
			var have := loader.on_disk(loader.queue)
			head(v, "warn", "The scenery is not in yet", loader.error + (" What is here (%s) is kept." % UpdateFeed.size_text(have) if have > 0 else ""), ScenicTheme.WARN)
			add(v, "Try again", true, loader.resume_queue)
			add(v, "I have the file", false, to_file.bind(true))
			_leave(v)
		"full":
			head(v, "warn", "Not enough space", full_text(loader.room_needed(not _file_step), SceneryStore.room_left()), ScenicTheme.WARN)
			add(v, "Check again", true, loader.resume_queue)
			if SceneryStore.ids().is_empty():  # with a region installed the others go beside it
				add(v, "Choose another folder", false, _choose_folder)
			_leave(v)
		"wrong":
			head(v, "warn", "That is not this scenery", "The file is damaged or belongs to another version. This version needs:", ScenicTheme.WARN)
			box(v, "\n".join(file_names(SceneryStore.lacking(regions())))).add_theme_font_size_override("font_size", 13)
			add(v, "Choose another file", true, _choose_files)
			add(v, "Back", false, to_file.bind(false), true)
		_:
			return false
	return true


static func full_text(needed: int, left: int) -> String:
	return "This needs %s free while it installs. You have %s free." % [UpdateFeed.size_text(needed), UpdateFeed.size_text(left)]


static func file_names(list: Array) -> Array:
	var out := []
	for r in list:
		out.append_array(SceneryStore.pack(str(r)).get("files", []).map(func(f): return str(f.name)))
	return out


## The bytes to download for these regions, less what is here already.
static func bytes_of(list: Array) -> int:
	return list.reduce(func(a, r): return a + SceneryStore.download_bytes(str(r)), 0)


func to_file(on: bool) -> void:
	_file_step = on
	if not on and loader.state in ["wrong", "failed", "full"]:
		loader.settle()
	else:
		_build()


func _copy_address() -> void:
	var urls := []
	for r in SceneryStore.lacking(regions()):
		urls.append_array(SceneryStore.pack(str(r)).files.map(func(f): return str(f.url)))
	DisplayServer.clipboard_set("\n".join(urls))
	buttons[1].text = "Copied"


func _choose_files() -> void:
	var d := _dialog("Choose the scenery files", FileDialog.FILE_MODE_OPEN_FILES)
	d.files_selected.connect(func(paths): loader.use_files(Array(paths)))
	d.file_selected.connect(func(path): loader.use_files([path]))
	d.popup_centered_ratio(0.7)


func _choose_folder() -> void:
	var d := _dialog("Where should the scenery go?", FileDialog.FILE_MODE_OPEN_DIR)
	d.dir_selected.connect(func(dir):
		SceneryStore.choose_root(dir)
		loader.resume_queue())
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
