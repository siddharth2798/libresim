extends Node
## Autoload "Pilots": who is flying (docs/USAGE.md "Pilots"). One PilotStore for the game, and the one small API the pilot-bound
## modules use to find their files:
##   Pilots.path("controls.cfg")   the file inside the current pilot's folder (user://pilots/<id>/...);
##                                 with no pilot yet (a fresh install, a test run) the plain user:// file, as before pilots
##   Pilots.resolve(over, "x")     `over` when a test or probe redirected the module, else Pilots.path("x")
## Per pilot: key and joystick bindings, challenge bests, lesson stars, the last flight setup, saved flights, route plans.
## Machine-wide (not per pilot): graphics, audio, Options, liveries, live weather, the Captain Pack's learned buttons.
## `changed`: the list changed (create, rename, recolour, delete). `switched`: another pilot is current, everything bound to
## the pilot was read again (Session setup, bindings), so a screen that cached any of it must refresh.
## Saving: only an interactive run writes the pilot list (Session.interactive(), core/save_guard.gd); tests use use_store().

signal changed
signal switched

var store: PilotStore
var picked := false  # a pilot was chosen in this launch: coming back from a flight does not ask again
var ask_override := -1  # tests: -1 decide, 0 never ask, 1 ask
var _own_store := true  # false: a test's store (it writes whatever it is told)


func _ready() -> void:
	store = PilotStore.new()


## Tests: use `s` (a PilotStore over a scratch folder) until reset_store().
func use_store(s: PilotStore) -> void:
	store = s
	_own_store = false
	picked = false


func reset_store() -> void:
	store = PilotStore.new()
	_own_store = true
	picked = false
	ask_override = -1


func _guard() -> PilotStore:
	if _own_store:
		store.persist = Session.interactive()
	return store


# ---- finding files ------------------------------------------------------------------------------

func current() -> Dictionary:
	return store.current()


func current_id() -> String:
	return store.current_id()


func count() -> int:
	return store.count()


func path(file: String) -> String:
	return store.path_of(store.current_id(), file)


func resolve(over: String, file: String) -> String:
	return over if over != "" else path(file)


## The current pilot's answer to "Have you flown before?" (core/pilot_flown.gd). Tests, probes and command-line flights start from
## the defaults whoever plays on this computer.
func flown() -> String:
	return "" if _own_store and not Session.interactive() else str(current().get("flown", ""))


## Should the start screen ask who is flying (first screen of a launch)? Not in tests, probes and command-line flights.
func pick_required() -> bool:
	if picked:
		return false
	return ask_override == 1 or (ask_override < 0 and Session.interactive())


# ---- changing -----------------------------------------------------------------------------------

func create(name: String, color: String, flown_before := "") -> Dictionary:
	var r := _guard().create(name, color, flown_before)
	if r.ok:
		changed.emit()
	return r


func rename(id: String, name: String) -> String:
	var err := _guard().rename(id, name)
	if err == "":
		changed.emit()
	return err


func recolor(id: String, color: String) -> void:
	_guard().recolor(id, color)
	changed.emit()


func set_flown(id: String, flown_before: String) -> void:
	_guard().set_flown(id, flown_before)
	changed.emit()


## Delete a pilot and their folder. Deleting the current pilot makes another one current.
func delete(id: String) -> bool:
	var was := current_id()
	if not _guard().delete(id):
		return false
	changed.emit()
	if was == id:
		_reload_bound()
	return true


## `id` is the pilot now: their files are read again. Counts as the choice of this launch.
func switch_to(id: String) -> bool:
	var was := current_id()
	var first := not picked  # a new pilot is already "current" (the first one made), but nothing was read from their folder yet
	if not _guard().switch_to(id):
		return false
	picked = true
	if was != id or first:
		_reload_bound()
	changed.emit()
	return true


func mark_flown() -> void:
	_guard().mark_flown(current_id())


func mark_toured() -> void:
	_guard().mark_toured(current_id())


## Read everything bound to the pilot again from the new pilot's folder.
func _reload_bound() -> void:
	Session.reload_for_pilot()
	Props.set_v("input/bindings_rev", int(Props.get_v("input/bindings_rev", 0)) + 1)  # a running joystick reader reloads
	switched.emit()
