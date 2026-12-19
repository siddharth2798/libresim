class_name SceneryFirstCard
extends SceneryStep
## The first start of a packaged game: "Where do you want to fly?". The starter region is always taken, the others can be
## ticked; then the download, region by region. As soon as the starter is in the player can start, the rest goes on in the
## menus; when nothing is left to wait for, the game goes on by itself (`go_on`). ui/menu/scenery_screen.gd holds it.

signal go_on
signal handbook_pressed

const WIDTH := 700.0

var picked: Array = []  # the ticked regions, the starter first
var rows := {}  # region -> RegionRow, of the step shown
var map: CoastMap
var sum: Label
var folder: Label  # "Saves to <the whole path>" on the pick step
var change: Button


func _ready() -> void:
	name = "SceneryFirstCard"
	picked = [SceneryRegions.starter()]
	var kept = SceneryStore.kept("wanted", [])
	for r in (kept if kept is Array else []):
		if r in SceneryRegions.offered() and not r in picked:
			picked.append(r)
	super()


func regions() -> Array:
	return SceneryRegions.ids()


func starter_in() -> bool:
	return SceneryStore.has(SceneryRegions.starter())


## Which step: "pick" | "loading" | one of the shared ones.
func view_now() -> String:
	if _file_step and not loader.busy() and loader.state != "wrong":
		return "file"
	if loader.state in ["failed", "full", "wrong"]:
		return loader.state
	return "pick" if loader.state == "idle" and not starter_in() else "loading"


func _build() -> void:
	if starter_in() and loader.queue.is_empty() and loader.state == "idle":
		go_on.emit()
		return
	view = view_now()
	rows = {}
	map = null
	var v := begin(WIDTH if view in ["pick", "loading"] else 460.0)
	if shared_step(v):
		finish()
	elif view == "pick":
		_pick(v)
	else:
		_loading(v)


func _pick(v: VBoxContainer) -> void:
	ConfirmCard.heading(v, "Where do you want to fly?")
	body(v, "Choose your scenery. You can add or remove regions at any time.").custom_minimum_size.x = WIDTH - 80.0
	var col := _beside_map(v)
	for r in SceneryRegions.offered():  # not the add-ons (Ladakh): they come with the flight that needs them
		var lock: bool = r == SceneryRegions.starter()
		var row := RegionRow.new(r, not lock)
		row.set_mark("on" if r in picked else "")
		row.set_texts(UpdateFeed.size_text(SceneryStore.download_bytes(r)), "always included" if lock else "")
		row.toggled.connect(_tick.bind(r))
		col.add_child(row)
		rows[r] = row
	_folder_line(v)
	var line := HBoxContainer.new()
	v.add_child(line)
	var from := ConfirmCard.body(line, "From github.com, which sees your IP address")
	from.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	from.add_theme_font_size_override("font_size", 14)
	sum = ConfirmCard.body(line, "")
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sum.add_theme_font_override("font", ScenicTheme.font("semibold"))
	sum.add_theme_color_override("font_color", ScenicTheme.TEXT)
	for l in [from, sum]:
		l.custom_minimum_size.x = 0
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	add(v, "Continue the download" if loader.on_disk(picked) > 0 else "Download", true, func(): loader.get_regions(picked))
	var pair := _pair(v)
	add(pair, "I have the files", false, to_file.bind(true)).size_flags_horizontal = SIZE_EXPAND_FILL
	add(pair, "Quit", false, func(): quit_pressed.emit(), true).size_flags_horizontal = SIZE_EXPAND_FILL
	_sum_up()
	ring(rows.values().filter(func(r): return r.pickable) + [change] + buttons)
	buttons[0].grab_focus.call_deferred()


## Where the scenery goes, in full, and Change… to put it in a folder inside another one (SceneryStore.choose_root).
func _folder_line(v: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	folder = ConfirmCard.body(h, folder_text(SceneryStore.root()))
	folder.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	folder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	folder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	folder.add_theme_font_size_override("font_size", 14)
	folder.custom_minimum_size.x = 0
	folder.size_flags_horizontal = SIZE_EXPAND_FILL
	change = Button.new()
	change.text = "Change…"
	ScenicTheme.style_pill(change, false)
	change.custom_minimum_size = Vector2(0, 38)
	change.size_flags_vertical = SIZE_SHRINK_CENTER
	change.pressed.connect(_change_folder)
	h.add_child(change)


static func folder_text(path: String) -> String:
	return "Saves to " + path


func _change_folder() -> void:
	var d := _dialog("Where should the scenery go?", FileDialog.FILE_MODE_OPEN_DIR)
	d.dir_selected.connect(use_folder)
	d.popup_centered_ratio(0.7)


## The folder picked in the dialog: the scenery goes into a folder inside it, and the line and the free space follow.
func use_folder(dir: String) -> void:
	if SceneryStore.choose_root(dir):
		_build()


func _tick(on: bool, region: String) -> void:
	if on and not region in picked:
		picked.append(region)
	elif not on:
		picked.erase(region)
	_sum_up()


func _sum_up() -> void:
	var states := {}
	for r in picked:
		states[r] = "on"
	map.states = states
	sum.text = sum_text(bytes_of(picked) - loader.on_disk(picked), SceneryStore.room_needed(picked, 0, false))


static func sum_text(to_get: int, on_disk: int) -> String:
	return "Download %s · %s on disk" % [UpdateFeed.size_text(to_get), UpdateFeed.size_text(on_disk)]


func _loading(v: VBoxContainer) -> void:
	var ready := starter_in()
	var rest := SceneryRegions.labels(loader.queue)
	ConfirmCard.heading(v, "%s is ready" % SceneryRegions.label(SceneryRegions.starter()) if ready else "Getting your scenery")
	body(v, "You can start flying. %s carries on while you are in the menus." % rest if ready
		else "You can close the game. It carries on from here next time.").custom_minimum_size.x = WIDTH - 80.0
	var col := _beside_map(v)
	for r in SceneryRegions.ids():
		if r in loader.queue or SceneryStore.has(r):
			rows[r] = RegionRow.new(r)
			col.add_child(rows[r])
	if ready:
		add(v, "Start", true, func(): go_on.emit())
	else:
		add(v, "Read the handbook while you wait", false, func(): handbook_pressed.emit())
	var pair := _pair(v)
	if loader.state == "paused":
		add(pair, "Continue", not ready, loader.resume_queue).size_flags_horizontal = SIZE_EXPAND_FILL
	elif loader.state == "downloading":
		add(pair, "Pause", false, loader.pause).size_flags_horizontal = SIZE_EXPAND_FILL
	add(pair, "Quit, continue later", false, func(): quit_pressed.emit(), true).size_flags_horizontal = SIZE_EXPAND_FILL
	_show_progress()
	finish()


func _show_progress() -> void:
	if view != "loading" or map == null:
		return
	var states := {}
	for r in rows:
		var row: RegionRow = rows[r]
		var total := SceneryStore.download_bytes(r)
		if SceneryStore.has(r):
			states[r] = "ok"
			row.set_mark("ok")
			row.set_part(-1.0)
			row.set_texts(UpdateFeed.size_text(total), "", "Ready to fly")
			continue
		states[r] = "half"
		var first: bool = not loader.queue.is_empty() and loader.queue[0] == r
		row.set_mark("dl" if first else "")
		row.set_part(loader.part(r) if first else -1.0)
		row.set_texts("%d %%" % int(100.0 * loader.part(r)) if first else UpdateFeed.size_text(total), "", _doing(first, total))
	map.states = states


func _doing(first: bool, total: int) -> String:
	if not first:
		return "Comes next"
	match loader.state:
		"paused": return "Paused at %s" % UpdateFeed.part_text(loader.done, total)
		"checking": return "Checking the download"
		"unpacking": return "Unpacking"
	return flow_line(loader.done, total, loader.speed) if loader.state == "downloading" else UpdateFeed.part_text(loader.done, total)


## A row with the small map at the left; returns the column for the region rows.
func _beside_map(v: VBoxContainer) -> VBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	map = CoastMap.new()
	h.add_child(map)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	h.add_child(col)
	return col


func _pair(v: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	return h
