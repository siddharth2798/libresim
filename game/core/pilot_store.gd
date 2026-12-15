class_name PilotStore
extends RefCounted
## The pilot list on this computer and each pilot's folder (docs/USAGE.md "Pilots"). Pure data and file work, no nodes:
## the Pilots autoload (core/pilots.gd) wraps one of these for the game, tests make their own over a scratch folder.
##   <root>/pilots.json            {version, last, legacy_migrated, pilots: [{id, name, color, created, last_used, last_flown, tour, flown}]}
##   <root>/pilots/<id>/<file>     one pilot's own files: key and joystick bindings, challenge bests, lesson stars, the last
##                                 flight setup, saved flights (saves/) and route plans (plans/)
## The first pilot ever created also receives a copy of the files the game kept in <legacy> (the user folder) before there
## were pilots, once (`legacy_migrated`); the originals stay where they are.
## tour: "due" for a new pilot until the start screen's tour ended or was skipped (ui/menu/welcome_flow.gd), then "done"; "" for
## pilots from before it, and for a first pilot who brought older files along (not new to the game).
## flown: the answer to "Have you flown before?" (core/pilot_flown.gd), "" for pilots from before the question.
## Names: trimmed, 1 to MAX_NAME characters, unique ignoring case. At most MAX_PILOTS; the last pilot cannot be deleted.

const VERSION := 1
const MAX_PILOTS := 5
const MAX_NAME := 16
## [key, label, colour]: the eight swatches of the New pilot sheet.
const COLORS := [
	["blue", "Blue", Color("7cc8ff")], ["green", "Green", Color("6fe3a0")], ["amber", "Amber", Color("ffb454")],
	["coral", "Coral", Color("ff6b57")], ["violet", "Violet", Color("b69cff")], ["pink", "Pink", Color("ff8fc8")],
	["teal", "Teal", Color("5fe0d6")], ["yellow", "Yellow", Color("f2e15f")],
]
## What a player had in the user folder before pilots (one pilot's data now).
const LEGACY_FILES := ["key_bindings.json", "input_bindings.json", "challenges.json", "training.json", "last_flight.json"]
const LEGACY_DIRS := ["saves", "plans"]

var root := "user://"
var legacy := "user://"
var pilots: Array[Dictionary] = []
var last := ""  # id of the pilot who flew last (the one the picker focuses)
var legacy_migrated := false
var persist := true  # false: changes stay in memory (a test run or probe must not write the player's pilots)


func _init(root_dir := "user://", legacy_dir := "") -> void:
	root = root_dir
	legacy = legacy_dir if legacy_dir != "" else root_dir
	load_list()


func list_file() -> String:
	return root.path_join("pilots.json")


func pilot_dir(id: String) -> String:
	return root.path_join("pilots").path_join(id)


## The file `name` inside pilot `id`'s folder ("" id: the legacy user-folder file, so a game with no pilot yet works as before).
func path_of(id: String, file: String) -> String:
	return pilot_dir(id).path_join(file) if id != "" else legacy.path_join(file)


func load_list() -> void:
	pilots.clear()
	last = ""
	legacy_migrated = false
	if not FileAccess.file_exists(list_file()):
		return
	var json := JSON.new()  # parse() reports a damaged file as a code; parse_string() would also log an engine error
	if json.parse(FileAccess.get_file_as_string(list_file())) != OK or not json.data is Dictionary:
		return  # a damaged list is an empty list: the New pilot sheet comes up
	var d: Dictionary = json.data
	legacy_migrated = bool(d.get("legacy_migrated", false))
	for p in d.get("pilots", []):
		if p is Dictionary and valid_id(str(p.get("id", ""))) and str(p.get("name", "")).strip_edges() != "" and pilots.size() < MAX_PILOTS:
			pilots.append({"id": str(p.id), "name": clean(str(p.name)), "color": color_key(str(p.get("color", ""))),
				"created": str(p.get("created", "")), "last_used": str(p.get("last_used", "")), "last_flown": str(p.get("last_flown", "")), "tour": str(p.get("tour", "")),
				"flown": PilotFlown.clean(str(p.get("flown", "")))})
	last = str(d.get("last", ""))
	if find(last) < 0:
		last = ""


func save_list() -> bool:
	if not persist:
		return true
	DirAccess.make_dir_recursive_absolute(root)
	var f := FileAccess.open(list_file(), FileAccess.WRITE)
	if f == null:
		push_warning("PilotStore: cannot write %s" % list_file())
		return false
	f.store_string(JSON.stringify({"version": VERSION, "last": last, "legacy_migrated": legacy_migrated, "pilots": pilots}, "  "))
	return true


# ---- reading ------------------------------------------------------------------------------------

func count() -> int:
	return pilots.size()


func find(id: String) -> int:
	for i in pilots.size():
		if pilots[i].id == id:
			return i
	return -1


func get_pilot(id: String) -> Dictionary:
	var i := find(id)
	return pilots[i] if i >= 0 else {}


## The pilot who flew last, else the first, else {}.
func current() -> Dictionary:
	var i := find(last)
	if i >= 0:
		return pilots[i]
	return pilots[0] if not pilots.is_empty() else {}


func current_id() -> String:
	return str(current().get("id", ""))


func can_add() -> bool:
	return pilots.size() < MAX_PILOTS


## An id is safe to build a folder name from: "p" and 8 hex digits (what new_id makes).
static func valid_id(id: String) -> bool:
	if id.length() != 9 or not id.begins_with("p"):
		return false
	for c in id.substr(1):
		if not (c >= "0" and c <= "9") and not (c >= "a" and c <= "f"):
			return false
	return true


## Trimmed, inner runs of white space become one space, control characters dropped.
static func clean(name: String) -> String:
	var out := ""
	for c in name.strip_edges():
		if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
			continue
		if c == " " and out.ends_with(" "):
			continue
		out += c
	return out


## "" when `name` can be used (for pilot `except_id`: the one being renamed), else what to tell the player.
func name_problem(name: String, except_id := "") -> String:
	var n := clean(name)
	if n == "":
		return "Type a name for the pilot."
	if n.length() > MAX_NAME:
		return "Up to %d characters." % MAX_NAME
	for p in pilots:
		if p.id != except_id and str(p.name).to_lower() == n.to_lower():
			return "There is already a pilot called %s." % p.name
	return ""


static func color_key(key: String) -> String:
	for c in COLORS:
		if c[0] == key:
			return key
	return COLORS[0][0]


static func color_of(key: String) -> Color:
	for c in COLORS:
		if c[0] == key:
			return c[2]
	return COLORS[0][2]


## The first swatch no pilot uses yet (the sheet's starting choice).
func next_color() -> String:
	for c in COLORS:
		if not pilots.any(func(p): return p.color == c[0]):
			return c[0]
	return COLORS[0][0]


# ---- changing -----------------------------------------------------------------------------------

## Add a pilot: {ok, error, id}. The first one ever also gets the legacy files.
func create(name: String, color: String, flown := "") -> Dictionary:
	if not can_add():
		return {"ok": false, "error": "There can be %d pilots at most." % MAX_PILOTS, "id": ""}
	var err := name_problem(name)
	if err != "":
		return {"ok": false, "error": err, "id": ""}
	var id := _new_id()
	if persist:
		DirAccess.make_dir_recursive_absolute(pilot_dir(id))
	var tour := "" if pilots.is_empty() and has_legacy() else "due"
	pilots.append({"id": id, "name": clean(name), "color": color_key(color), "created": Time.get_datetime_string_from_system(false, true),
		"last_used": "", "last_flown": "", "tour": tour, "flown": PilotFlown.clean(flown)})
	if persist and not legacy_migrated:
		legacy_migrated = true
		PilotLegacy.copy_into(legacy, pilot_dir(id))
	if last == "":
		last = id
	save_list()
	return {"ok": true, "error": "", "id": id}


func rename(id: String, name: String) -> String:
	var i := find(id)
	if i < 0:
		return "No such pilot."
	var err := name_problem(name, id)
	if err == "":
		pilots[i].name = clean(name)
		save_list()
	return err


func recolor(id: String, color: String) -> void:
	var i := find(id)
	if i >= 0:
		pilots[i].color = color_key(color)
		save_list()


func set_flown(id: String, flown: String) -> void:
	var i := find(id)
	if i >= 0:
		pilots[i].flown = PilotFlown.clean(flown)
		save_list()


## Delete a pilot and everything in their folder: false for an unknown pilot and for the last one.
func delete(id: String) -> bool:
	var i := find(id)
	if i < 0 or pilots.size() <= 1:
		return false
	pilots.remove_at(i)
	if last == id:
		last = pilots[0].id
	if persist:
		PilotLegacy.remove_tree(pilot_dir(id))
	save_list()
	return true


## `id` is the pilot now (the picker focuses them next time).
func switch_to(id: String) -> bool:
	var i := find(id)
	if i < 0:
		return false
	last = id
	pilots[i].last_used = Time.get_datetime_string_from_system(false, true)
	save_list()
	return true


## Did somebody play here before there were pilots, whose files no pilot has yet?
func has_legacy() -> bool:
	return not legacy_migrated and LEGACY_FILES.any(func(f): return FileAccess.file_exists(legacy.path_join(f)))


## The pilot has seen the tour of the start screen, or skipped it.
func mark_toured(id: String) -> void:
	var i := find(id)
	if i >= 0 and pilots[i].tour != "done":
		pilots[i].tour = "done"
		save_list()


## The pilot started a flight or lesson today.
func mark_flown(id: String) -> void:
	var i := find(id)
	if i >= 0:
		pilots[i].last_flown = Time.get_date_string_from_system()
		save_list()


func _new_id() -> String:
	var id := "p%08x" % (randi() & 0x7fffffff)
	while find(id) >= 0 or DirAccess.dir_exists_absolute(pilot_dir(id)):
		id = "p%08x" % (randi() & 0x7fffffff)
	return id


## "Last flown 8 Dec" for the tile's second line; "New pilot" until they have flown.
static func flown_text(p: Dictionary) -> String:
	var d := str(p.get("last_flown", "")).split("-")
	if d.size() != 3 or int(d[1]) < 1 or int(d[1]) > 12:
		return "New pilot"
	return "Last flown %d %s" % [int(d[2]), ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][int(d[1]) - 1]]
