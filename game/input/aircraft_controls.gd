class_name AircraftControls
extends RefCounted
## The pilot controls one aircraft offers: aircraft.json "controls".
##   actions  list of action groups (ControlActions.GROUPS), default = the C172 set (ControlActions.DEFAULT_GROUPS). Actions in
##            no group are offered by every aircraft.
##   levers   {"throttle": {separate: bool (throttle_1 / _2 independent), reverse: bool, reverse_frac: share of a joystick
##            lever's travel that is reverse (default 0.2), detents: [{name, pos, zone}]}}  pos: forward 0..1, reverse -1..0
##   flaps_lever {"settings": [sim flap setting per lever notch], "on_ground": {"<notch>": setting}} for a lever with fewer
##            notches than the sim has settings (A320: notches 0 1 2 3 FULL = settings 0 1 3 4 5, notch 1 on the ground =
##            setting 2); absent = notch i is setting i (control_steps.gd flap_setting)
##   defaults {"controls/gear": 1, ...} initial Props, over ControlActions.SEEDS
## An aircraft with a breakers.json also gets the "breakers" group and its breakers in at a flight's start.
## Which axis drives which prop: InputBindings.AXES; flap positions: fdm/flap_detents.
## Actions not offered are hidden from the controls page and help, not dropped from the saved profile.

var id := ""
var groups: Array = []
var engines := 1
var levers: EngineLevers
var defaults := {}
var flap_notches: Array = []  # sim flap setting per flaps-lever notch ([] = notch i is setting i)
var flap_ground := {}  # notch (as text) -> setting used instead while on the ground
var _offered := {}  # action -> true, for the listed groups


static func for_def(def: AircraftDef) -> AircraftControls:
	var sec := def.section("controls")
	var fuses := CircuitBreakers.defaults(def)
	var listed = sec.get("actions", ControlActions.DEFAULT_GROUPS)
	if not fuses.is_empty() and listed is Array:
		listed = listed + ["breakers"]
	var c := _build(def.id, listed, def.engine_count(), sec)
	c.defaults = fuses.merged(c.defaults, true)
	return c


static func current() -> AircraftControls:
	return for_def(AircraftDef.current())


## `prev` when it is still the current aircraft's, else rebuilt (cheap per-frame check).
static func refresh(prev: AircraftControls) -> AircraftControls:
	var def := AircraftDef.current()
	return prev if prev != null and prev.id == def.id else for_def(def)


## The C172 set on one engine (no aircraft needed).
static func default_set() -> AircraftControls:
	return _build("", ControlActions.DEFAULT_GROUPS, 1, {})


static func _build(aircraft_id: String, listed, engine_count: int, sec: Dictionary) -> AircraftControls:
	var c := AircraftControls.new()
	c.id = aircraft_id
	c.engines = maxi(engine_count, 1)
	for g in (listed if listed is Array else ControlActions.DEFAULT_GROUPS):
		if ControlActions.GROUPS.has(g):
			c.groups.append(str(g))
			for a in ControlActions.GROUPS[g]:
				c._offered[a] = true
		else:
			push_warning("AircraftControls: unknown action group '%s' in %s" % [g, aircraft_id])
	var lv = sec.get("levers", {})
	c.levers = EngineLevers.make(c.engines, lv.get("throttle", {}) if lv is Dictionary else {}, c.has_group("reverse"))
	var d = sec.get("defaults", {})
	c.defaults = d if d is Dictionary else {}
	var fl = sec.get("flaps_lever", {})
	if fl is Dictionary:
		c.flap_notches = fl.get("settings", []) if fl.get("settings") is Array else []
		c.flap_ground = fl.get("on_ground", {}) if fl.get("on_ground") is Dictionary else {}
	return c


func has_group(g: String) -> bool:
	return g in groups


func offers(action: String) -> bool:
	return ControlActions.group_of(action) == "" or _offered.has(action)


func _filter(list: Array) -> Array:
	return list.filter(func(a): return offers(a))


## Offered joystick axes, in InputBindings.AXES order.
func axes() -> Array:
	return _filter(InputBindings.AXES.keys())


func buttons() -> Array:
	return _filter(InputBindings.BUTTONS)


func held_keys() -> Array:
	return _filter(KeyBindings.HELD)


func press_keys() -> Array:
	return _filter(KeyBindings.PRESS)


## Every offered rebindable key action (the controls page rows).
func key_actions() -> Array:
	return held_keys() + press_keys()


## Initial Props of the offered features. A new flight only fills props that do not exist yet
## (a loaded situation keeps its values). A restart overwrites them with these defaults.
func seed_props() -> void:
	_write_defaults(false)


## Flight restart (F5, or a new flight in the same process): the tiller, trims, levers and
## switches go back to these defaults even when the pilot has already moved them.
func restore_defaults() -> void:
	_write_defaults(true)


func _write_defaults(overwrite: bool) -> void:
	var want := ControlActions.RAMP_SEEDS.duplicate()
	for g in groups:
		want.merge(ControlActions.SEEDS.get(g, {}), true)
	if has_group("engine_master"):
		for n in engines:
			want["controls/engine_master_%d" % (n + 1)] = false
	if levers.reverse:
		for n in engines:
			want["controls/reverse_%d" % (n + 1)] = 0.0
	want.merge(defaults, true)
	for p in want:
		if overwrite or not Props.has(p):
			Props.set_v(p, want[p])
	levers.sync_all()
