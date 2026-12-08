extends Node
## Pilots (core/pilot_store.gd, core/pilots.gd): the list, its limits, the legacy-file migration, a folder per pilot and what is bound
## to the pilot (key and joystick bindings, last flight, challenge bests, lesson stars, saves, plans). Every file is in a scratch
## folder under user://; the player's pilots and files are never read for a check and never written.

const ROOT := "user://_test_pilot_store/"

var _keep := {}


func teardown() -> void:
	Pilots.reset_store()
	if not _keep.is_empty():
		Session.setup = _keep.setup
		Session.save_path = _keep.save
		Session.interactive_override = _keep.override
		Session.skip_menu = _keep.skip
		SituationStore.dir = _keep.saves
		PlanStore.dir = _keep.plans
		TrainingLogic.save_path = _keep.stars
		ChallengeScore.save_path = _keep.bests
		_keep = {}
	PilotLegacy._remove(ROOT.trim_suffix("/"))


func _store(legacy := "") -> PilotStore:
	PilotLegacy._remove(ROOT.trim_suffix("/"))
	DirAccess.make_dir_recursive_absolute(ROOT)
	return PilotStore.new(ROOT, legacy)


## The module paths redirect to "" (= the pilot's) for a test, and come back after.
func _own_paths() -> void:
	_keep = {"setup": Session.setup, "save": Session.save_path, "override": Session.interactive_override, "skip": Session.skip_menu,
		"saves": SituationStore.dir, "plans": PlanStore.dir, "stars": TrainingLogic.save_path, "bests": ChallengeScore.save_path}
	Session.save_path = ""
	Session.skip_menu = false
	Session.interactive_override = 0
	SituationStore.dir = ""
	PlanStore.dir = ""
	TrainingLogic.save_path = ""
	ChallengeScore.save_path = ""


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# ---- the list ----------------------------------------------------------------------------------

func test_create_trims_and_keeps_the_list_after_a_reload() -> String:
	var s := _store()
	var r := s.create("  Asha   Rao ", "violet")
	if not r.ok or s.get_pilot(r.id).name != "Asha Rao":
		return "name should be trimmed and inner spaces collapsed: %s" % [s.get_pilot(r.id)]
	var again := PilotStore.new(ROOT)
	if again.count() != 1 or again.current_id() != r.id or again.get_pilot(r.id).color != "violet":
		return "the list should survive a reload: %s" % [again.pilots]
	return ""


func test_names_are_one_to_sixteen_characters_and_unique_ignoring_case() -> String:
	var s := _store()
	for bad in ["", "   ", "x".repeat(17)]:
		if s.create(bad, "blue").ok:
			return "'%s' should be refused" % bad
	if not s.create("x".repeat(16), "blue").ok:
		return "16 characters is allowed"
	if not s.create("Asha", "green").ok:
		return "a plain name should work"
	for dup in ["asha", "ASHA", "  Asha "]:
		var r := s.create(dup, "amber")
		if r.ok or not str(r.error).contains("already"):
			return "'%s' duplicates Asha and must say so: %s" % [dup, r]
	return "" if s.count() == 2 else "refused names must not be added (%d)" % s.count()


func test_at_most_five_pilots() -> String:
	var s := _store()
	for i in PilotStore.MAX_PILOTS:
		if not s.create("P%d" % i, "blue").ok:
			return "pilot %d should be allowed" % i
	var r := s.create("Six", "blue")
	if r.ok or s.count() != PilotStore.MAX_PILOTS or s.can_add():
		return "a sixth pilot must be refused: %s" % [r]
	return ""


func test_rename_and_recolour() -> String:
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	var b: String = s.create("Rohan", "green").id
	if s.rename(b, "asha") == "":
		return "renaming to another pilot's name must be refused"
	if s.rename(a, "ASHA") != "" or s.get_pilot(a).name != "ASHA":
		return "a pilot may change the case of their own name"
	s.recolor(b, "coral")
	s.recolor(a, "no-such-colour")
	var again := PilotStore.new(ROOT)
	if again.get_pilot(b).color != "coral" or again.get_pilot(a).color != "blue":
		return "colours: %s" % [again.pilots]
	return ""


func test_the_last_pilot_cannot_be_deleted_and_a_delete_removes_the_folder() -> String:
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	if s.delete(a) or s.count() != 1:
		return "the last pilot must stay"
	var b: String = s.create("Rohan", "green").id
	_write(s.path_of(b, "challenges.json"), "{}")
	_write(s.path_of(b, "saves/one.json"), "{}")
	s.switch_to(b)
	if not s.delete(b):
		return "deleting one of two pilots should work"
	if DirAccess.dir_exists_absolute(s.pilot_dir(b)) or s.last != a or s.current_id() != a:
		return "the folder goes with the pilot and the other one becomes current (last=%s)" % s.last
	return "" if DirAccess.dir_exists_absolute(s.pilot_dir(a)) else "the other pilot's folder must stay"


func test_switch_remembers_who_flew_last() -> String:
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	var b: String = s.create("Rohan", "green").id
	if s.current_id() != a:
		return "the first pilot is current to begin with"
	s.switch_to(b)
	s.mark_flown(b)
	var again := PilotStore.new(ROOT)
	if again.current_id() != b or again.get_pilot(b).last_used == "" or PilotStore.flown_text(again.get_pilot(b)) == "New pilot":
		return "last used and last flown should persist: %s" % [again.get_pilot(b)]
	return "" if PilotStore.flown_text(again.get_pilot(a)) == "New pilot" else "a pilot who never flew says New pilot"


func test_a_store_that_does_not_persist_writes_nothing() -> String:
	var s := _store()
	s.persist = false
	var r := s.create("Asha", "blue")
	return "" if r.ok and s.count() == 1 and not FileAccess.file_exists(s.list_file()) and not DirAccess.dir_exists_absolute(s.pilot_dir(r.id)) \
		else "persist=false must keep everything in memory"


func test_damaged_files_give_a_sane_list() -> String:
	var s := _store()
	_write(s.list_file(), "garbage")
	if PilotStore.new(ROOT).count() != 0:
		return "a damaged list is an empty list"
	_write(s.list_file(), JSON.stringify({"last": "p00000009", "pilots": [{"id": "../evil", "name": "X"}, {"id": "p0000000a", "name": ""},
		{"id": "p0000000b", "name": "Ok", "color": "nope"}]}))
	var t := PilotStore.new(ROOT)
	return "" if t.count() == 1 and t.get_pilot("p0000000b").color == "blue" and t.current_id() == "p0000000b" else "bad entries are dropped: %s" % [t.pilots]


# ---- migration and folders --------------------------------------------------------------------

func test_the_first_pilot_gets_the_legacy_files_once_and_the_originals_stay() -> String:
	var s := _store()
	_write(ROOT + "key_bindings.json", '{"version":2,"keys":{}}')
	_write(ROOT + "challenges.json", '{"x":{"best":900}}')
	_write(ROOT + "saves/sit.json", "{}")
	_write(ROOT + "plans/route.json", "{}")
	s.load_list()
	var a: String = s.create("Asha", "blue").id
	for f in ["key_bindings.json", "challenges.json", "saves/sit.json", "plans/route.json"]:
		if not FileAccess.file_exists(s.path_of(a, f)):
			return "%s was not copied into the first pilot's folder" % f
		if not FileAccess.file_exists(ROOT + f):
			return "%s: the original must stay where it was" % f
	if FileAccess.get_file_as_string(s.path_of(a, "challenges.json")) != '{"x":{"best":900}}':
		return "the copy should hold the same data"
	var b: String = s.create("Rohan", "green").id
	if FileAccess.file_exists(s.path_of(b, "challenges.json")):
		return "only the first pilot receives the old files"
	s.delete(a)
	var c: String = s.create("Meera", "amber").id
	if FileAccess.file_exists(s.path_of(c, "challenges.json")) or not PilotStore.new(ROOT).legacy_migrated:
		return "the old files are handed over once, ever"
	return ""


func test_each_pilot_has_their_own_folder_and_no_pilot_means_the_plain_file() -> String:
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	var b: String = s.create("Rohan", "green").id
	if s.path_of(a, "key_bindings.json") == s.path_of(b, "key_bindings.json") or not s.path_of(a, "x.json").contains(a):
		return "paths must differ per pilot"
	return "" if s.path_of("", "x.json") == ROOT + "x.json" else "no pilot: the file in the user folder, as before pilots"


func test_a_folder_outside_pilots_is_never_deleted() -> String:
	_store()
	_write(ROOT + "keep/p00000001/a.json", "{}")
	PilotLegacy.remove_tree(ROOT + "keep/p00000001")
	return "" if FileAccess.file_exists(ROOT + "keep/p00000001/a.json") else "remove_tree must refuse a folder that is not in a pilots folder"


# ---- what is bound to the pilot ---------------------------------------------------------------

func test_switching_pilot_gives_different_controls_and_a_different_last_flight() -> String:
	_own_paths()
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	var b: String = s.create("Rohan", "green").id
	Pilots.use_store(s)
	Pilots.switch_to(a)
	var keys := KeyBindings.defaults()
	keys.mixture_rich = [KeyBindings.spec(KEY_Q)]
	KeyBindings.save_to(keys)
	var pad := InputBindings.defaults("joystick")
	pad.roll.axis = 4
	InputBindings.save_to(pad)
	_write(s.path_of(a, "last_flight.json"), JSON.stringify({"airport": "VABB"}))
	_write(s.path_of(b, "last_flight.json"), JSON.stringify({"airport": "VOMM"}))
	Session.reload_for_pilot()
	if str(Session.setup.airport) != "VABB" or KeyBindings.load_from().mixture_rich[0].key != KEY_Q or int(InputBindings.load_from().roll.axis) != 4:
		return "Asha's own files: %s %s" % [Session.setup.airport, KeyBindings.load_from().mixture_rich]
	var rev := int(Props.get_v("input/bindings_rev", 0))
	Pilots.switch_to(b)
	if str(Session.setup.airport) != "VOMM":
		return "the last flight follows the pilot (got %s)" % Session.setup.airport
	if KeyBindings.load_from().mixture_rich[0].key != KeyBindings.defaults().mixture_rich[0].key or int(InputBindings.load_from().roll.axis) == 4:
		return "Rohan must not see Asha's bindings"
	if int(Props.get_v("input/bindings_rev", 0)) != rev + 1:
		return "switching must bump input/bindings_rev so a running joystick reader reloads"
	Pilots.switch_to(a)
	return "" if KeyBindings.load_from().mixture_rich[0].key == KEY_Q else "Asha's bindings come back with Asha"


func test_saves_plans_bests_and_stars_are_per_pilot_and_tests_can_still_redirect() -> String:
	_own_paths()
	var s := _store()
	var a: String = s.create("Asha", "blue").id
	var b: String = s.create("Rohan", "green").id
	Pilots.use_store(s)
	Pilots.switch_to(a)
	var pa := [SituationStore.folder(), PlanStore.folder(), ChallengeScore.bests_path(), TrainingLogic.stars_path(), Session.last_flight_path()]
	Pilots.switch_to(b)
	var pb := [SituationStore.folder(), PlanStore.folder(), ChallengeScore.bests_path(), TrainingLogic.stars_path(), Session.last_flight_path()]
	for i in pa.size():
		if pa[i] == pb[i] or not str(pa[i]).contains(a) or not str(pb[i]).contains(b):
			return "path %d should be inside each pilot's folder: %s vs %s" % [i, pa[i], pb[i]]
	SituationStore.dir = "user://_x_saves/"
	TrainingLogic.save_path = "user://_x_stars.json"
	if SituationStore.folder() != "user://_x_saves/" or TrainingLogic.stars_path() != "user://_x_stars.json":
		return "a redirected path must win (tests and probes use it)"
	return ""


func test_no_pilot_means_the_modules_use_the_plain_user_files() -> String:
	_own_paths()
	Pilots.use_store(_store())
	return "" if KeyBindings.load_from() != null and Session.last_flight_path() == ROOT + "last_flight.json" and ChallengeScore.bests_path() == ROOT + "challenges.json" \
		else "with no pilot the old files are used (a fresh install and test runs behave as before)"


func test_only_an_interactive_run_writes_the_pilot_list() -> String:
	var real := "user://pilots.json"
	var stamp := FileAccess.get_modified_time(real) if FileAccess.file_exists(real) else -1
	var keep: int = Session.interactive_override
	Session.interactive_override = 0
	Pilots.reset_store()
	var before := Pilots.count()
	Pilots.create("ZZ Probe", "blue")
	var after_stamp := FileAccess.get_modified_time(real) if FileAccess.file_exists(real) else -1
	Pilots.reset_store()
	Session.interactive_override = keep
	if after_stamp != stamp or Pilots.count() != before:
		return "a test or probe run must not change the player's pilot list"
	return ""


func test_a_launch_asks_who_is_flying_only_when_it_should() -> String:
	Pilots.use_store(_store())
	var keep: int = Session.interactive_override
	Session.interactive_override = 0
	var quiet := Pilots.pick_required()  # tests, probes and command-line flights never ask
	Pilots.ask_override = 1
	var asks := Pilots.pick_required()
	Pilots.picked = true
	var after := Pilots.pick_required()  # once per launch
	Session.interactive_override = keep
	return "" if not quiet and asks and not after else "ask: %s / %s / %s" % [quiet, asks, after]
