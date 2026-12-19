class_name SceneryTab
extends VBoxContainer
## Options > Scenery: the regions with their sizes, what each is doing, and Download or Remove; the small coast map; get
## everything, take files the player brought, show the folder. In a source checkout it says that every region is there.
## On the pause screen nothing is removed: the flight may be over it.

signal changed

var map: CoastMap
var rows := {}  # region -> RegionRow
var all_btn: Button
var question: ConfirmCard
var _col: VBoxContainer
var _line: Label
var _files: FileDialog
var _asked_files := false  # files were given here: say here what became of them


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(MenuTheme.heading("Scenery"))
	_line = MenuTheme.note("")
	add_child(_line)
	if not SceneryStore.managed():
		_line.text = "The whole coast, Mumbai to Kerala, is installed."
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	add_child(h)
	map = CoastMap.new()
	h.add_child(map)
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 8)
	h.add_child(_col)
	var foot := HFlowContainer.new()
	foot.add_theme_constant_override("h_separation", 10)
	foot.add_theme_constant_override("v_separation", 8)
	add_child(foot)
	all_btn = _pill(foot, "", func(): Scenery.get_regions(SceneryRegions.offered()))
	_pill(foot, "I have the files", _choose_files)
	_pill(foot, "Show folder", func(): OS.shell_show_in_file_manager(SceneryStore.root()))
	add_child(MenuTheme.note("Downloads come from github.com, which sees your IP address, and start only when you press a button. Deleting the game does not delete the scenery."))
	Scenery.changed.connect(_build)
	Scenery.progressed.connect(_progress)
	visibility_changed.connect(_build)
	_build()


func _pill(to: Control, text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(what)
	ScenicTheme.style_pill(b, false)
	b.custom_minimum_size = Vector2(0, 38)
	to.add_child(b)
	return b


func _build() -> void:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had := focus != null and _col.is_ancestor_of(focus)
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	rows = {}
	var flying: bool = is_inside_tree() and Scenery.in_flight()
	for r in SceneryRegions.ids():
		var row := RegionRow.new(r)
		_col.add_child(row)
		rows[r] = row
		match Scenery.status(r):
			"installed":
				if r != SceneryRegions.starter() and not flying:
					row.add_button("Remove", _ask_remove.bind(r))
			"missing":
				row.add_button("Download" if not r in Scenery.queue else "Try again", _ask_for.bind(r))
			"waiting":
				row.add_button("Cancel", Scenery.cancel.bind(r))
			"loading":
				row.add_button("Continue" if Scenery.state == "paused" else "Pause", Scenery.resume_queue if Scenery.state == "paused" else Scenery.pause)
				row.add_button("Cancel", Scenery.cancel.bind(r))
	if had:  # the button that was pressed is gone: keep the keyboard in the list
		for b in _col.find_children("*", "Button", true, false):
			b.grab_focus.call_deferred()
			break
	var lacking := SceneryStore.lacking(SceneryRegions.offered()).filter(func(r): return not r in Scenery.queue)  # add-ons by their own row only
	all_btn.visible = lacking.size() > 1
	all_btn.text = "Download everything, %s" % UpdateFeed.size_text(SceneryStep.bytes_of(lacking))
	_line.text = line(SceneryStore.used_bytes(), SceneryStore.room_left(), Scenery.state, Scenery.error, _asked_files)
	_progress()


## The line under the heading (pure, tested).
static func line(used: int, left: int, state: String, error: String, brought: bool) -> String:
	match state:
		"failed": return "The download stopped. %s What is here is kept." % error
		"full": return "There is not enough space: %s free. Make room, then press Try again." % UpdateFeed.size_text(left)
		"wrong": return "These are not this version's scenery files, or they are damaged."
		"held": return "The download waits while you fly."
		"checking": return "Checking the files." if brought else "Checking the download."
	return "%s on this computer, %s free. Kept apart from the game, so updates stay small." % [UpdateFeed.size_text(used), UpdateFeed.size_text(left)]


func _progress() -> void:
	var states := {}
	for r in rows:
		var row: RegionRow = rows[r]
		var st := Scenery.status(r)
		var size_ := UpdateFeed.size_text(SceneryStore.download_bytes(r))
		states[r] = {"installed": "ok", "missing": ""}.get(st, "half")
		if st == "missing":
			states.erase(r)
		row.set_mark({"installed": "ok", "missing": ""}.get(st, "dl"))
		row.set_part(Scenery.part(r) if st in ["loading", "unpacking"] else -1.0)
		var about := str(SceneryRegions.region(r).about)
		match st:
			"installed": row.set_texts(UpdateFeed.size_text(int(SceneryStore.pack(r).bytes)), "on disk", "Installed · always included" if r == SceneryRegions.starter() else "Installed")
			"missing":
				if SceneryStore.out(r):
					row.set_texts(size_, "to download", about)
				else:
					row.set_texts("", "", "Not out yet: comes with a later version")
			"waiting": row.set_texts(size_, "comes next", about)
			"loading": row.set_texts("%d %%" % int(100.0 * Scenery.part(r)), "", _coming(SceneryStore.download_bytes(r)))
			"unpacking": row.set_texts("%d %%" % int(100.0 * Scenery.part(r)), "", "Unpacking" if Scenery.state == "unpacking" else "Checking")
	map.states = states


func _coming(total: int) -> String:
	return StepCard.flow_line(Scenery.done, total, Scenery.speed) if Scenery.state == "downloading" else UpdateFeed.part_text(Scenery.done, total)


func _ask_for(r: String) -> void:
	_asked_files = false
	if r in Scenery.queue:
		Scenery.resume_queue()
	else:
		Scenery.get_regions([r])


func _choose_files() -> void:
	_files = FileDialog.new()
	_files.title = "Choose the scenery files"
	_files.access = FileDialog.ACCESS_FILESYSTEM
	_files.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_files.use_native_dialog = true
	_files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	_files.files_selected.connect(func(paths): _use(Array(paths)))
	_files.file_selected.connect(func(path): _use([path]))
	add_child(_files)
	_files.popup_centered_ratio(0.7)


func _use(paths: Array) -> void:
	_asked_files = true
	Scenery.use_files(paths)


func _ask_remove(r: String) -> void:
	if question != null:
		return
	question = ConfirmCard.ask("Remove %s?" % SceneryRegions.label(r), "This frees %s. Your saved flights and scores there are kept. You can download it again." % UpdateFeed.size_text(int(SceneryStore.pack(r).bytes)), "Remove", ScenicTheme.WARN, [], "warn")
	question.cancelled.connect(_close_question)
	question.confirmed.connect(func():
		_close_question()
		Scenery.remove(r)
		changed.emit())
	var top: Node = self  # over the whole menu, not inside the tab's scroll area
	while top.get_parent() is Control:
		top = top.get_parent()
	top.add_child(question)


func _close_question() -> void:
	if question != null:
		question.queue_free()
		question = null


func _exit_tree() -> void:
	_close_question()
