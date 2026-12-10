extends Node
## Autoload "Props": the simulator property tree. A flat map of path -> value,
## e.g. "fdm/ias_mps", "controls/throttle", "systems/electrical/bus_volts".
## Modules communicate only through here. Values are SI unless the name says otherwise.

var _p := {}

## Strict mode (off in the game; tests and `run_tests.tscn -- --props-misses` turn it on): a get_f / get_b / get_v of a
## path nobody has set is counted in `misses` (path -> reads). The default is still returned, so nothing behaves
## differently; a typo'd path that silently reads 0.0 shows up in the list. `has()` is the way to probe an optional
## property and is never counted. The static twin is tests/test_props_paths.gd (every literal read has a writer).
var strict := false
var misses := {}


func get_f(path: String, default := 0.0) -> float:
	if strict and not _p.has(path):
		_miss(path)
	return _p.get(path, default)


func get_b(path: String, default := false) -> bool:
	if strict and not _p.has(path):
		_miss(path)
	return _p.get(path, default)


func get_v(path: String, default: Variant = null) -> Variant:
	if strict and not _p.has(path):
		_miss(path)
	return _p.get(path, default)


func _miss(path: String) -> void:
	misses[path] = int(misses.get(path, 0)) + 1


## The reads of unset paths since the last call (path -> count), and starts the list again.
func take_misses() -> Dictionary:
	var out := misses
	misses = {}
	return out


func set_v(path: String, value: Variant) -> void:
	_p[path] = value


func has(path: String) -> bool:
	return _p.has(path)


## Removes a property (a test puts a property back to "unset" with it).
func erase(path: String) -> void:
	_p.erase(path)


## All properties under a prefix (for debugging / save files).
func dump(prefix := "") -> Dictionary:
	var out := {}
	for k in _p:
		if k.begins_with(prefix):
			out[k] = _p[k]
	return out


func restore(d: Dictionary) -> void:
	for k in d:
		_p[k] = d[k]
