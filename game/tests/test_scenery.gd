extends Node
## A packaged game's scenery (core/scenery/) and its first-start card (ui/menu/scenery_card.gd, scenery_screen.gd), without a
## network. Downloading, pausing and unpacking for real: tools/package/test_update_flow.py. Scratch folders only.

const DIR := "user://scenery_test"
const ID := "0123456789abcdef"
const OTHER := "fedcba9876543210"

var _keep := {}
var _nodes: Array[Node] = []


func _begin() -> void:
	if _keep.is_empty():
		_keep = {"cfg": SceneryStore.cfg_path, "need": SceneryStore.need_path, "root": SceneryStore._root}
	_wipe()
	DirAccess.make_dir_recursive_absolute(_path("scenery"))
	SceneryStore.cfg_path = DIR + "/scenery.cfg"
	SceneryStore.need_path = DIR + "/need.json"
	SceneryStore._root = _path("scenery")


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if _keep.is_empty():
		return
	SceneryStore.cfg_path = _keep.cfg
	SceneryStore.need_path = _keep.need
	SceneryStore._root = _keep.root
	_keep = {}
	_wipe()


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for d in ["scenery", "elsewhere"]:
		var at := _path(d)
		if DirAccess.dir_exists_absolute(at):
			for sub in DirAccess.get_directories_at(at):
				SceneryStore.remove_tree(at.path_join(sub) + "/" if d == "elsewhere" else at.path_join(sub))
			for f in DirAccess.get_files_at(at):
				DirAccess.remove_absolute(at.path_join(f))
			DirAccess.remove_absolute(at)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(_path("").trim_suffix("/"))


func _path(sub: String) -> String:
	return ProjectSettings.globalize_path(DIR).path_join(sub)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _put_scenery(id: String) -> void:
	_write(SceneryStore.data_of(id).path_join("terrain/tile.bin"), "x")
	_write(SceneryStore.data_of(id).path_join("scenery.json"), JSON.stringify({"id": id}))


static func _need() -> Dictionary:
	return {"id": ID, "count": 4, "bytes": 2_700_000_000, "files": [{"name": "libresim-scenery-%s.tar.gz" % ID, "size": 2_100_000_000,
		"sha256": "0123456789".sha256_text(), "url": UpdateFeed.REPO + "/releases/download/scenery-%s/x.tar.gz" % ID}]}


func _card(state := "offer") -> SceneryCard:
	var i := SceneryInstall.new(_need())
	i.state = state
	add_child(i)
	_nodes.append(i)
	var c := SceneryCard.new(i)
	add_child(c)
	_nodes.append(c)
	return c


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func test_a_source_checkout_never_asks_for_scenery() -> String:
	_begin()
	_write(SceneryStore.need_path, JSON.stringify(_need()))
	if SceneryStore.missing():
		return "a source checkout reads data/processed"
	return "" if Paths.data_dir().ends_with("data/processed") or OS.get_environment("FREESIM_DATA") != "" else "data_dir is %s" % Paths.data_dir()


func test_need_file_is_read_and_bad_ones_are_not() -> String:
	_begin()
	if not SceneryStore.need().is_empty():
		return "no file, no need"
	_write(SceneryStore.need_path, JSON.stringify(_need()))
	if SceneryStore.need().get("id") != ID:
		return "need: %s" % SceneryStore.need()
	for bad in ["../../x", "", "ABCDEF0123456789", ID + "0"]:
		var n := _need()
		n.id = bad
		_write(SceneryStore.need_path, JSON.stringify(n))
		if not SceneryStore.need().is_empty():
			return "id '%s' must be refused: it names a folder" % bad
	return ""


func test_only_a_whole_scenery_counts_and_others_are_cleaned() -> String:
	_begin()
	_write(SceneryStore.data_of(ID).path_join("terrain/tile.bin"), "x")
	if SceneryStore.installed(ID):
		return "no scenery.json: not whole"
	_put_scenery(OTHER)
	SceneryStore.clean_others(ID)
	if not SceneryStore.installed(OTHER):
		return "the old scenery stays until the new one is there"
	_put_scenery(ID)
	_write(SceneryStore.root().path_join("my notes.txt"), "mine")
	_write(SceneryStore.root().path_join("photos/a.txt"), "mine")
	SceneryStore.clean_others(ID)
	if SceneryStore.installed(OTHER) or not SceneryStore.installed(ID):
		return "the other version's scenery should go, this one's stay"
	if not FileAccess.file_exists(SceneryStore.root().path_join("my notes.txt")) or not DirAccess.dir_exists_absolute(SceneryStore.root().path_join("photos")):
		return "nothing but sceneries may be deleted"
	DirAccess.remove_absolute(SceneryStore.root().path_join("photos/a.txt"))
	DirAccess.remove_absolute(SceneryStore.root().path_join("photos"))
	return ""


func test_delete_stays_inside_the_updaters_folders() -> String:
	_begin()
	_write(_path("other/keep.txt"), "mine")
	SceneryStore.remove_tree(_path("other"))
	var ok := FileAccess.file_exists(_path("other/keep.txt"))
	DirAccess.remove_absolute(_path("other/keep.txt"))
	DirAccess.remove_absolute(_path("other"))
	return "" if ok else "remove_tree deleted a folder that is not the updater's"


func test_another_folder_is_remembered() -> String:
	_begin()
	if not SceneryStore.choose_root(_path("elsewhere")):
		return "the folder could not be made"
	SceneryStore.forget_root()
	var want := _path("elsewhere").path_join(SceneryStore.FOLDER)
	var got := SceneryStore.root()
	DirAccess.remove_absolute(want)
	return "" if got == want else "root %s, not %s" % [got, want]


func test_a_brought_file_must_be_the_right_one() -> String:
	_begin()
	var good := _path("good.bin")
	_write(good, "0123456789")
	_write(_path("same size.bin"), "012345678x")
	var need := [{"name": "a", "size": 10, "sha256": "0123456789".sha256_text()}]
	if SceneryInstall.match_files(need, [_path("same size.bin"), good]) != [good]:
		return "the right file is found by its content, whatever its name"
	return "" if SceneryInstall.match_files(need, [_path("same size.bin")]) == [] else "a file with other content must be refused"


func test_every_step_has_a_card_and_a_way_out() -> String:
	_begin()
	for c in [["offer", "Download scenery"], ["downloading", "Read the handbook while you wait"], ["paused", "Continue"], ["failed", "Try again"], ["full", "Check again"], ["wrong", "Choose another file"]]:
		var card := _card(c[0])
		if card.view != c[0] or card.buttons[0].text != c[1]:
			return "%s: %s, first button '%s'" % [c[0], card.view, card.buttons[0].text]
		var quits := []
		card.quit_pressed.connect(func(): quits.append(1))
		card._input(_esc())
		if quits.is_empty() and c[0] != "wrong":
			return "%s: Esc should quit (the download goes on next time)" % c[0]
	for busy in ["checking", "unpacking"]:
		if not _card(busy).buttons.is_empty():
			return "%s runs by itself" % busy
	return ""


func test_first_card_says_size_space_and_who_sees_what() -> String:
	var t := SceneryCard.offer_text(2_100_000_000, 0, 2_700_000_000)
	for want in ["2.1 GB, once", "2.7 GB (4.9 GB while installing)", "github.com, which sees your IP address"]:
		if not t.contains(want):
			return "missing '%s' in: %s" % [want, t]
	if not SceneryCard.offer_text(2_100_000_000, 800_000_000, 1).contains("0.8 GB is here already"):
		return "a started download should show"
	return "" if SceneryCard.full_text(4_900_000_000, 2_700_000_000, 3_200_000_000).contains("You have 3.2 GB free") else "full: the numbers"


func test_i_have_the_file_names_it_and_goes_back() -> String:
	_begin()
	var card := _card()
	card.buttons[1].pressed.emit()
	if card.view != "file" or not card.find_children("*", "Label", true, false).any(func(l): return l.text == "libresim-scenery-%s.tar.gz" % ID):
		return "the card should name the file: %s" % card.view
	card._input(_esc())
	return "" if card.view == "offer" else "Back should return to the first card: %s" % card.view


func test_screen_shows_the_credit_and_goes_on_when_done() -> String:
	_begin()
	var s: Control = load("res://ui/menu/scenery_screen.tscn").instantiate()
	s.dry_run = true
	s.install = SceneryInstall.new(_need())
	add_child(s)
	_nodes.append(s)
	if s.get_node_or_null("Credits") == null:
		return "the picture is licensed map imagery: its credit line must show"
	s.card.quit_pressed.emit()
	if s.quits != 1:
		return "Quit should quit"
	s.install._set_state("done")
	return "" if s.went_on else "the first launch should go on by itself"


func test_options_show_where_the_scenery_is() -> String:
	_begin()
	var plain := InternetTab.new()
	add_child(plain)
	_nodes.append(plain)
	_write(SceneryStore.need_path, JSON.stringify(_need()))
	var packaged := InternetTab.new()
	add_child(packaged)
	_nodes.append(packaged)
	var has := func(t: Node): return t.find_children("*", "Button", true, false).any(func(b): return b.text == "Show folder")
	return "" if has.call(packaged) and not has.call(plain) else "the Scenery row belongs to a packaged game"
