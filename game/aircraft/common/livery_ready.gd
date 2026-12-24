class_name LiveryReady
extends RefCounted
## The ready-made liveries: whole-aircraft designs to pick in one click. A design is one picture of the side view per aircraft
## (aircraft/<id>/livery/ready/<key>.png, painted by livery_art.gd) plus colours for the regions the side view does not show
## (wings, engines, tips). Names, order and colours: aircraft/common/livery_ready.json; both are made by
## tools/39_ready_liveries.py. The designs are the project's own: no airline name, logo or tail mark (docs/LICENSING.md).
## A pilot's entry then holds {ready: key, colors, stickers}; the colours can be changed afterwards.

const LIST := "res://aircraft/common/livery_ready.json"

static var _designs: Array = []


## [{key, name, note, colors: {aircraft id: {region: "#rrggbb"}}}] in the order of the gallery.
static func designs() -> Array:
	if _designs.is_empty():
		var raw = JSON.parse_string(FileAccess.get_file_as_string(LIST))
		_designs = raw.get("designs", []) if raw is Dictionary else []
	return _designs


## The designs this aircraft has.
static func for_aircraft(aircraft_id: String) -> Array:
	return designs().filter(func(d): return d.colors.has(aircraft_id))


static func design(aircraft_id: String, key: String) -> Dictionary:
	if key != "":
		for d in for_aircraft(aircraft_id):
			if d.key == key:
				return d
	return {}


static func has(aircraft_id: String, key: String) -> bool:
	return not design(aircraft_id, key).is_empty()


## The side-view picture ("" when there is no such design).
static func art_path(aircraft_id: String, key: String) -> String:
	return "res://aircraft/%s/livery/ready/%s.png" % [aircraft_id, key] if has(aircraft_id, key) else ""


static func thumb_path(aircraft_id: String, key: String) -> String:
	return "res://aircraft/%s/livery/ready/thumb_%s.webp" % [aircraft_id, key]


## The name for a menu line ("" when the entry has none).
static func name_of(aircraft_id: String, entry: Dictionary) -> String:
	return str(design(aircraft_id, str(entry.get("ready", ""))).get("name", ""))
