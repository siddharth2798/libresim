extends Node
## A packaged game's scenery regions (core/scenery/): which region a place or a route needs, what counts as installed, how a
## pack goes in and out, and what the loader does with its queue. No network: downloading and unpacking for real is
## tools/package/test_update_flow.py. The cards and screens: test_scenery_ui.gd. Scratch folders only.

const DIR := "user://scenery_test"
const ALL := ["leh", "gujarat", "mumbai_pune", "konkan_goa", "karnataka", "kerala"]
const ADD_ONS := ["leh", "gujarat"]
const COAST := ["mumbai_pune", "konkan_goa", "karnataka", "kerala"]

var _fx: SceneryFixture
var _nodes: Array[Node] = []


func _begin(installed: Array = []) -> void:
	if _fx != null:
		_fx.end()
	_fx = SceneryFixture.new(DIR, installed)


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if _fx != null:
		_fx.end()
		_fx = null


func _loader() -> SceneryInstall:
	var l := SceneryFixture.Loader.new()
	add_child(l)
	_nodes.append(l)
	return l


func test_regions_run_from_north_to_south() -> String:
	if SceneryRegions.ids() != ALL or SceneryRegions.starter() != "mumbai_pune":
		return "regions: %s, starter %s" % [SceneryRegions.ids(), SceneryRegions.starter()]
	var last := INF
	for r in SceneryRegions.all().filter(func(q): return q.has("south_m")):
		var s := float(r.south_m)
		if s >= last or (s > -1e8 and fmod(s, 30720.0) != 0.0 and fmod(s, 7680.0) != 0.0):
			return "%s ends at %s: below the one before, on a tile border" % [r.id, s]
		last = s
	for r in SceneryRegions.all().filter(func(q): return q.has("boxes")):
		for b in r.boxes:
			# Goa's top edge meets the starter, which is always there: a level-0 border will do
			if b.any(func(v): return fmod(float(v), 7680.0 if r.id == "konkan_goa" else 30720.0) != 0.0):
				return "%s: the box %s is not on tile borders" % [r.id, b]
	for c in [[1.7e6, "leh"], [983041.0, "leh"], [983039.0, "gujarat"], [153600.0, "gujarat"], [153599.0, "mumbai_pune"], [0.0, "mumbai_pune"], [-337920.0, "mumbai_pune"], [-337921.0, "konkan_goa"], [-399361.0, "karnataka"], [-675841.0, "kerala"], [-1013759.0, "kerala"], [-1013760.0, "kerala"], [-1.2e6, "kerala"]]:
		if SceneryRegions.at(-60000.0, c[0]) != c[1]:  # along the coast: inland the states' boxes decide
			return "%s m north is in %s, not %s" % [c[0], SceneryRegions.at(-60000.0, c[0]), c[1]]
	if SceneryRegions.at(-134000.0, -877000.0) != "kerala":
		return "Agatti's island comes with Kerala: 2 MB is no download of its own"
	return "" if SceneryRegions.labels(["konkan_goa", "kerala"]) == "Goa, Kerala and Lakshadweep" else SceneryRegions.labels(["konkan_goa", "kerala"])


## Ladakh is an add-on: the first start never offers it, only a flight that needs it asks for it.
func test_an_add_on_is_never_offered_at_the_first_start() -> String:
	if not ADD_ONS.all(func(r): return SceneryRegions.addon(r)) or SceneryRegions.addon(SceneryRegions.starter()):
		return "%s must be add-ons and the starter must not" % [ADD_ONS]
	return "" if SceneryRegions.offered() == COAST else "first start offers %s" % [SceneryRegions.offered()]


func test_a_line_names_every_region_it_crosses_once() -> String:
	var down := SceneryRegions.along([Vector2(0, 0), Vector2(250000, -950000)])
	if down != COAST:
		return "Mumbai to Kochi: %s" % [down]
	if SceneryRegions.along([Vector2(0, 0), Vector2(0, -345000), Vector2(0, 0)]) != ["mumbai_pune", "konkan_goa"]:
		return "there and back names each region once"
	return "" if SceneryRegions.along([Vector2(0, -900000)]) == ["kerala"] else "one point, one region"


func test_every_airport_is_in_the_region_a_player_expects() -> String:
	for c in [["VABB", "mumbai_pune"], ["VAPO", "mumbai_pune"], ["VAAV", "mumbai_pune"], ["VARG", "mumbai_pune"], ["VOSR", "mumbai_pune"], ["VAKP", "mumbai_pune"], ["VA1M", "mumbai_pune"], ["VOGO", "konkan_goa"], ["VOGA", "konkan_goa"], ["VOBM", "karnataka"], ["VOSH", "karnataka"], ["VOML", "karnataka"], ["VOBL", "karnataka"], ["VOBG", "karnataka"], ["VOMY", "karnataka"], ["VOHB", "karnataka"], ["VOGB", "karnataka"], ["VOCI", "kerala"], ["VOKN", "kerala"], ["VILH", "leh"], ["VASU", "gujarat"], ["VABJ", "gujarat"], ["VADU", "gujarat"], ["VADN", "gujarat"], ["VOTV", "kerala"], ["VOAT", "kerala"]]:
		if SceneryRegions.of_airport(c[0]) != c[1]:
			return "%s is in '%s', not %s" % [c[0], SceneryRegions.of_airport(c[0]), c[1]]
	return "" if SceneryRegions.of_airport("XXXX") == "" else "an unknown airport has no region"


## The user's rule: a state or union territory is in one pack only, and the pack's name or its line of places says which.
func test_each_state_is_in_one_pack_that_names_it() -> String:
	var states := {"Ladakh": "leh", "Gujarat": "gujarat", "Daman and Diu": "gujarat", "Maharashtra": "mumbai_pune", "Goa": "konkan_goa",
		"Karnataka": "karnataka", "Kerala": "kerala", "Lakshadweep": "kerala", "Tamil Nadu": "kerala"}
	for s in states:
		var named := SceneryRegions.all().filter(func(r): return s in str(r.label) or s in str(r.about)).map(func(r): return r.id)
		if named != [states[s]]:
			return "%s is named by %s, not only %s" % [s, named, states[s]]
	for r in SceneryRegions.all():
		if not states.keys().any(func(s): return s in str(r.label)):
			return "the name '%s' says no state" % r.label
	for c in [[-60000.0, 135000.0, "mumbai_pune"], [-58000.0, 186000.0, "gujarat"], [40000.0, -333000.0, "konkan_goa"], [40000.0, -325000.0, "mumbai_pune"], [235000.0, 248000.0, "mumbai_pune"], [380000.0, -155000.0, "karnataka"], [77000.0, -418000.0, "karnataka"], [467000.0, -610000.0, "karnataka"], [329000.0, -375000.0, "karnataka"]]:  # Dahanu, Daman, Mopa, north of the Terekhol, Jalgaon, Kalaburagi, Karwar, Bengaluru, Hampi
		if SceneryRegions.at(c[0], c[1]) != c[2]:
			return "%s, %s is in %s, not %s" % [c[0], c[1], SceneryRegions.at(c[0], c[1]), c[2]]
	return ""


## The first start installs only the starter: the lessons and most challenges must be there.
func test_lessons_start_in_the_starter_region() -> String:
	for l in TrainingLogic.load_lessons():
		var a := str(l.setup.get("airport", ""))
		if a != "" and SceneryRegions.of_airport(a) != SceneryRegions.starter():
			return "lesson %s starts at %s in %s" % [l.id, a, SceneryRegions.of_airport(a)]
	return ""


func test_route_of_a_setup_starts_with_the_departure() -> String:
	var r := SceneryRegions.of_setup({"airport": "VOCI", "route": {"dest": "VABB", "wps": []}})
	if r.is_empty() or r[0] != "kerala" or r.size() != 4:
		return "Kochi to Mumbai: %s" % [r]
	return "" if SceneryRegions.of_setup({"airport": "VABB", "route": {}}) == ["mumbai_pune"] else "no route: the start only"


func test_need_file_is_read_and_bad_ones_are_not() -> String:
	_begin()
	if not SceneryStore.managed() or SceneryStore.download_bytes("kerala") != 750_000_000:
		return "need: %s" % SceneryStore.need()
	for bad in [["id", "../../x"], ["id", ""], ["id", "ABCDEF0123456789"], ["region", "../x"], ["region", "atlantis"]]:
		var n := SceneryFixture.need()
		n.packs[1][bad[0]] = bad[1]
		SceneryFixture.write(SceneryStore.need_path, JSON.stringify(n))
		SceneryStore.forget()
		if SceneryStore.managed():
			return "%s '%s' must be refused: it names a folder" % bad
	return ""


func test_a_source_checkout_has_every_region_and_never_asks() -> String:
	_begin()
	if SceneryStore.missing():
		return "a source checkout reads data/processed"
	_fx.end()
	_fx = null
	if SceneryStore.managed() or not SceneryStore.lacking(ALL).is_empty() or RegionMark.lacks("VOCI") != "":
		return "no need.json: everything is there"
	return "" if Paths.data_dir().ends_with("data/processed") or OS.get_environment("FREESIM_DATA") != "" else "data_dir is %s" % Paths.data_dir()


func test_installed_means_this_versions_pack() -> String:
	_begin(["mumbai_pune"])
	_fx.put("kerala", {}, SceneryFixture.OTHER)
	if SceneryStore.installed() != ["mumbai_pune"] or SceneryStore.lacking(ALL) != ["leh", "gujarat", "konkan_goa", "karnataka", "kerala"]:
		return "installed %s" % [SceneryStore.installed()]
	if SceneryStore.ids() != {"mumbai_pune": SceneryFixture.ID, "kerala": SceneryFixture.OTHER}:
		return "the updater must hear of both: %s" % SceneryStore.ids()
	return "" if SceneryStore.used_bytes() == 1_810_000_000 else "used %d" % SceneryStore.used_bytes()


func test_a_pack_goes_in_beside_the_others_and_replaces_its_old_one() -> String:
	_begin()
	_fx.put("mumbai_pune", {"terrain/a.bin": "base"})
	_fx.put("kerala", {"terrain/k1.bin": "old", "terrain/k2.bin": "old"}, SceneryFixture.OTHER)
	_fx.put_staged("kerala", {"terrain/k1.bin": "new", "terrain/k3.bin": "new"})
	var why := SceneryStore.merge("kerala")
	if why != "":
		return why
	var d := SceneryStore.data_dir()
	if FileAccess.get_file_as_string(d.path_join("terrain/k1.bin")) != "new" or not FileAccess.file_exists(d.path_join("terrain/k3.bin")):
		return "the new files are not in"
	if FileAccess.file_exists(d.path_join("terrain/k2.bin")):
		return "a file only the old pack had must go"
	if FileAccess.get_file_as_string(d.path_join("terrain/a.bin")) != "base" or not SceneryStore.has("kerala"):
		return "the other region must stay, and this one count as installed"
	return "" if not DirAccess.dir_exists_absolute(SceneryStore.root().path_join("staged/kerala")) else "the staged copy should be gone"


## 0.5.0 cut the packs by state: Belagavi went from the pack that is now Goa to Karnataka, and Ratnagiri to Maharashtra.
func test_a_file_that_moved_to_another_pack_stays() -> String:
	_begin()
	_fx.put("konkan_goa", {"terrain/goa.bin": "old", "terrain/belagavi.bin": "old", "terrain/gone.bin": "old"}, SceneryFixture.OTHER)
	_fx.put_staged("karnataka", {"terrain/belagavi.bin": "new"})
	_fx.put_staged("konkan_goa", {"terrain/goa.bin": "new"})
	for r in ["karnataka", "konkan_goa"]:  # the order of adopt()
		var why := SceneryStore.merge(r)
		if why != "":
			return why
	var d := SceneryStore.data_dir()
	if FileAccess.get_file_as_string(d.path_join("terrain/belagavi.bin")) != "new":
		return "Karnataka's new file went with Goa's old pack"
	if FileAccess.file_exists(d.path_join("terrain/gone.bin")):
		return "a file no pack has must go"
	_fx.put("konkan_goa", {"terrain/belagavi.bin": "new"}, SceneryFixture.OTHER)
	SceneryStore.remove("konkan_goa")
	return "" if FileAccess.file_exists(d.path_join("terrain/belagavi.bin")) else "removing a pack must leave the others' files"


func test_an_interrupted_move_is_finished_at_the_next_start() -> String:
	_begin(["mumbai_pune"])
	_fx.put_staged("kerala", {"terrain/k1.bin": "new", "terrain/k2.bin": "new"})
	var staged := SceneryStore.root().path_join("staged/kerala/data/terrain/k1.bin")
	DirAccess.make_dir_recursive_absolute(SceneryStore.data_dir().path_join("terrain"))
	DirAccess.rename_absolute(staged, SceneryStore.data_dir().path_join("terrain/k1.bin"))  # the power went after one file
	_fx.put_staged("karnataka", {"terrain/x.bin": "x"}, SceneryFixture.OTHER)  # of another version
	if SceneryStore.has("kerala"):
		return "half in is not installed"
	SceneryStore.adopt()
	if not SceneryStore.has("kerala") or not FileAccess.file_exists(SceneryStore.data_dir().path_join("terrain/k2.bin")):
		return "the move should be finished"
	return "" if not DirAccess.dir_exists_absolute(SceneryStore.root().path_join("staged/karnataka")) and not SceneryStore.has("karnataka") else "another version's pack is not used and goes"


func test_removing_a_region_takes_only_its_files() -> String:
	_begin()
	_fx.put("mumbai_pune", {"terrain/a.bin": "base"})
	_fx.put("kerala", {"terrain/k.bin": "k", "../../outside.txt": "never"})
	SceneryStore.remove("kerala")
	if SceneryStore.has("kerala") or FileAccess.file_exists(SceneryStore.data_dir().path_join("terrain/k.bin")):
		return "Kerala should be gone"
	if not FileAccess.file_exists(SceneryStore.data_dir().path_join("terrain/a.bin")):
		return "the other region must stay"
	var l := _loader()
	l.remove("mumbai_pune")
	return "" if SceneryStore.has("mumbai_pune") else "the starter cannot be removed: the game needs it"


func test_delete_stays_inside_the_games_folders() -> String:
	_begin()
	SceneryFixture.write(_fx.path("other/keep.txt"), "mine")
	SceneryStore.remove_tree(_fx.path("other"))
	return "" if FileAccess.file_exists(_fx.path("other/keep.txt")) else "remove_tree deleted a folder that is not the game's"


func test_another_folder_is_remembered() -> String:
	_begin()
	if not SceneryStore.choose_root(_fx.path("elsewhere")):
		return "the folder could not be made"
	SceneryStore.forget()
	var want := _fx.path("elsewhere").path_join(SceneryStore.FOLDER)
	return "" if SceneryStore.root() == want else "root %s, not %s" % [SceneryStore.root(), want]


func test_the_queue_goes_in_order_and_takes_no_region_twice() -> String:
	_begin(["mumbai_pune"])
	var l := _loader()
	l.get_regions(["kerala", "mumbai_pune"])
	l.get_regions(["kerala", "karnataka"])
	if l.queue != ["kerala", "karnataka"] or l.status("kerala") != "loading" or l.status("karnataka") != "waiting" or l.status("konkan_goa") != "missing":
		return "queue %s: %s, %s, %s" % [l.queue, l.status("kerala"), l.status("karnataka"), l.status("konkan_goa")]
	l.done = 375_000_000
	if absf(l.part("kerala") - 0.5) > 0.001 or l.part("karnataka") != 0.0:
		return "half of Kerala: %s" % l.part("kerala")
	l.cancel("kerala")
	if l.queue != ["karnataka"] or l.status("karnataka") != "loading":
		return "cancelled: the next one goes on, %s %s" % [l.queue, l.state]
	l.cancel("karnataka")
	return "" if l.state == "idle" and l.queue.is_empty() else "nothing left: %s" % l.state


func test_a_failed_download_can_be_left_and_asked_for_again() -> String:
	_begin(["mumbai_pune"])
	var l := _loader()
	l.queue = ["kerala"]
	l._set_state("failed", "No connection.")
	if l.status("kerala") != "missing":
		return "a stopped download can be asked for again: %s" % l.status("kerala")
	l.settle()
	if l.state != "paused" or l.error != "":
		return "left: %s" % l.state
	l.get_regions(["kerala"])
	return "" if l.state == "downloading" else "asked again: %s" % l.state


func test_a_download_goes_on_next_time_unless_the_internet_is_off() -> String:
	_begin(["mumbai_pune"])
	SceneryStore.keep("wanted", ["kerala", "atlantis"])
	var was = UserOptions.get_v("internet")
	UserOptions._v["internet"] = Internet.OFF
	var l := _loader()
	l.resume()
	var off := [l.state, l.queue]
	UserOptions._v["internet"] = ""
	l.resume()
	UserOptions._v["internet"] = was
	if off != ["paused", ["kerala"]]:
		return "switched off: nothing starts by itself, %s" % [off]
	return "" if l.state == "downloading" and l.queue == ["kerala"] else "else it goes on: %s %s" % [l.state, l.queue]


func test_brought_files_are_matched_by_content() -> String:
	_begin(["mumbai_pune"])
	var n := SceneryFixture.need()
	var texts := ["0123456789", "abcdefghij"]
	for p in n.packs:
		if p.region == "kerala":
			p.files = range(2).map(func(i): return {"name": "k.a%s" % "ab"[i], "size": 10, "sha256": texts[i].sha256_text(), "url": ""})
	SceneryFixture.write(SceneryStore.need_path, JSON.stringify(n))
	SceneryStore.forget()
	SceneryStore._root = _fx.path("scenery")
	for i in 2:
		SceneryFixture.write(_fx.path("other/any name %d" % i), texts[i])
	SceneryFixture.write(_fx.path("other/same size"), "012345678x")
	var f := ["other/same size", "other/any name 1", "other/any name 0"].map(_fx.path)
	var got := SceneryFiles.match_files(f)
	if got != {"kerala": [f[2], f[1]]}:
		return "both parts, in order, whatever their names: %s" % got
	return "" if SceneryFiles.match_files([f[0], f[1]]).is_empty() else "one part missing: not enough"
