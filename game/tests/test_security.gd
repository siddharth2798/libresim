extends Node
## Files and answers that may come from someone else (a shared save, a pack list, the update list) or hold any text (a
## folder name): none of them may run a command, make objects or reach files outside their own folder.

var _scratch := ""
var _keep := {}


func _dir() -> String:
	if _scratch == "":
		_scratch = OS.get_user_data_dir().path_join("_test_security_%d" % OS.get_process_id())
		DirAccess.make_dir_recursive_absolute(_scratch.path_join("saves"))
	return _scratch


func teardown() -> void:
	if _keep.has("setup"):
		Session.setup = _keep.setup
	if _keep.has("saves_dir"):
		SituationStore.dir = _keep.saves_dir
	_keep = {}
	if _scratch != "":
		for f in ["saves/a.json", "outside.json", "it's here; touch pwned #.mkv", "pwned"]:
			DirAccess.remove_absolute(_scratch.path_join(f))
		DirAccess.remove_absolute(_scratch.path_join("saves"))
		DirAccess.remove_absolute(_scratch)
		_scratch = ""


## The MP4 conversion runs in a shell; a folder or file name with a quote in it used to end the quoted path and run the
## rest as a command. Run the real script with `true` in place of ffmpeg (the machine's ffmpeg is not what is tested, and
## one waiting on a terminal would hang the run): the marker must not appear.
func test_recording_conversion_never_runs_a_path() -> String:
	var marker := _dir().path_join("pwned")
	var mkv := _dir().path_join("it's here; touch pwned #.mkv")
	var mp4 := mkv.get_basename() + ".mp4"
	var args: PackedStringArray = load("res://ui/session_recorder.gd").convert_args(mkv, mp4)
	for a in args.slice(0, 2):
		if a.contains("it's here"):
			return "a path is part of the shell script: %s" % a
	if args.slice(2) != PackedStringArray(["libresim-mp4", mkv, mp4]):
		return "the paths must be the script's $1 and $2: %s" % str(args)
	if not args[1].begins_with("ffmpeg -nostdin "):
		return "the conversion must never read the terminal (-nostdin): %s" % args[1]
	args[1] = args[1].replace("ffmpeg ", "true ").replace("rm -f", "true")
	var cwd_args := PackedStringArray(["-c", "cd \"$1\" && shift && exec /bin/sh \"$@\" </dev/null", "x", _dir()]) + args
	OS.execute("/bin/sh", cwd_args)
	if FileAccess.file_exists(marker):
		return "a quote in the file name ran a command"
	return ""


## A save carries the whole setup; the recording folder (and switch) of this computer stay as they are, so a shared save
## cannot pick where recordings are written, opened or converted.
func test_save_keeps_this_computers_recording_settings() -> String:
	_keep.setup = Session.setup
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.record_dir = "/mine"
	Session.setup.record = false
	Situation.apply_setup({"record": true, "record_dir": "/somewhere/else", "record_fps": 60, "wind_kt": 7.0})
	var s := Session.setup
	if s.record_dir != "/mine" or s.record != false or int(s.record_fps) != int(Session.DEFAULT.record_fps):
		return "recording settings came from the save: dir %s, record %s, fps %s" % [s.record_dir, s.record, s.record_fps]
	if float(s.wind_kt) != 7.0:
		return "the flight's own settings must still come from the save (wind %s)" % s.wind_kt
	return ""


## Saved values are plain (ints, vectors, arrays); text that would make an object or load a file is dropped.
func test_save_values_never_make_objects() -> String:
	for bad in ["Object(RefCounted,\"script\":null)", "Resource(\"res://icon.svg\")", "[1, Object(RefCounted,\"script\":null)]"]:
		var v: Variant = Situation._dec({"$var": bad})
		if typeof(v) != TYPE_NIL:
			return "'%s' was decoded to %s" % [bad, str(v)]
	for good in [Vector3(1, 2, 3), 42, PackedFloat32Array([1.5, 2.5]), [1, "two", Vector2(3, 4)]]:
		if Situation._dec(Situation._enc(good)) != good:
			return "%s did not survive a save" % str(good)
	return ""


## A save name (it can come from the command line) is a file of the saves folder, never a path out of it.
func test_save_names_stay_in_the_saves_folder() -> String:
	_keep.saves_dir = SituationStore.dir
	SituationStore.dir = _dir().path_join("saves") + "/"
	var f := FileAccess.open(_dir().path_join("outside.json"), FileAccess.WRITE)
	f.store_string("{\"meta\": {}}")
	f.close()
	if not SituationStore.read("../outside").is_empty():
		return "read('../outside') reached a file outside the saves folder"
	SituationStore.delete("../outside")
	if not FileAccess.file_exists(_dir().path_join("outside.json")):
		return "delete('../outside') removed a file outside the saves folder"
	SituationStore.write({"meta": {}}, "a")
	if SituationStore.read("a").is_empty():
		return "a plain save name must still read"
	return ""


## Pack lists name files below data/; a name that climbs out or is absolute is never moved or deleted.
func test_scenery_pack_paths_stay_below_data() -> String:
	for good in ["tiles/a/b.bin", "airports.json", "x..y/z"]:
		if not SceneryStore.rel_ok(good):
			return "'%s' must be allowed" % good
	for bad in ["../x", "a/../../x", "/etc/hosts", "a\\..\\x", "C:/x", "", 7]:
		if SceneryStore.rel_ok(bad):
			return "'%s' must be refused" % str(bad)
	return ""


## The update list's scenery packs: only regions this game knows (a region becomes a folder and a file name).
func test_update_list_packs_need_a_known_region() -> String:
	var id := "0123456789abcdef"
	var d := {"scenery": {"packs": [{"region": "../../x", "id": id, "files": []}, {"region": "atlantis", "id": id, "files": []},
		{"region": SceneryRegions.ids()[0], "id": id, "files": []}]}}
	var got := UpdateFeed._packs(d)
	if got.size() != 1 or got[0].region != SceneryRegions.ids()[0]:
		return "only the known region may stay: %s" % str(got.map(func(p): return p.region))
	return ""


func test_live_weather_answers_are_bounded() -> String:
	if LiveSources.MAX_BYTES <= 0 or LiveSources.MAX_BYTES > 4_194_304:
		return "live weather answers need a size limit (MAX_BYTES %d)" % LiveSources.MAX_BYTES
	return ""
