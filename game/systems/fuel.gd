class_name FuelSystem
extends Node
## Which tanks feed the engines and whether they get fuel at all. Line fuel keeps the engines
## running ~line_s seconds after the supply is lost (starvation is not instant).
## The aircraft's aircraft.json "systems.fuel" sets "feed": "selector" (C172S: selector LEFT / BOTH /
## RIGHT picks the tanks by side; the separate red shutoff knob cuts the fuel) or "all" (every tank with
## fuel feeds, no selector) or "tank_valves" (C208B: each wing tank's valve controls/fuel/left_tank / right_tank, true = on,
## and the firewall shutoff controls/fuel/firewall_shutoff, true = closed), "line_s", "unusable_kg_per_tank" and
## "leak_kg_per_h" (what a leaking tank loses). "line_kg" > 0 is a reservoir of that much fuel instead of line_s seconds: it
## lasts as long as the engine's own fuel flow lets it (C208B: about 3 min at high power, POH 3-34).
## Inputs: controls/fuel/selector (1 left, 2 right, 3 both; the dial order is ORDER), controls/fuel/shutoff
##         (true = closed), fuel/tank_kg (per tank, from the FDM),
##         failures/fuel_leak_left / _right (true -> the tanks on that side drain extra),
##         failures/fuel_valve_left / _right (with "tank_valves": that wing's valve stays closed whatever its switch),
##         failures/flameout (rising edge: no fuel reaches the engine for FLAMEOUT_S, past the line fuel, so the flame goes
##         out; a turboprop then relights only with its igniters on, ignition ON or the starter; the flag stays set until repaired).
## Outputs: fuel/feed (per tank, fractions summing to 1), fuel/leak_kgs (per tank), fuel/available, fuel/reservoir (0..1 full, only with line_kg).

const DEFAULTS := {"feed": "selector", "line_s": 6.0, "unusable_kg_per_tank": 4.08, "leak_kg_per_h": 13.6, "line_kg": 0.0}

const TICK_HZ := 60.0  # docs/USAGE.md "Tick rates"
const ORDER := [1, 3, 2]  # selector values in dial order, left to right: LEFT, BOTH, RIGHT
const LABELS := {1: "LEFT", 2: "RIGHT", 3: "BOTH"}
const FLAMEOUT_S := 1.0  # fuel interruption of a flame-out (failures/flameout)

var _p := DEFAULTS.duplicate()
var _tick := TickRate.new(TICK_HZ)
var _sides: Array[String] = []  # per tank: left | right | centre
var _line := 0.0  # s, or kg with line_kg
var _flameout_was := false
var _flameout_t := 0.0  # s of fuel interruption left


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	var def := AircraftDef.current()
	_p.merge(def.section("systems").get("fuel", {}), true)
	_sides.clear()
	for t in def.config().tanks:
		var y: float = t.pos_m[1]
		_sides.append("left" if y < -0.1 else ("right" if y > 0.1 else "centre"))
	_line = _full()
	if not Props.has("controls/fuel/selector"):
		Props.set_v("controls/fuel/selector", 3)
	if not Props.has("controls/fuel/shutoff"):
		Props.set_v("controls/fuel/shutoff", false)


func _physics_process(dt: float) -> void:
	if SimHold.active():  # paused or replaying: the fuel in the line holds
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


func _reservoir() -> bool:
	return float(_p.line_kg) > 0.0


func _full() -> float:
	return _p.line_kg if _reservoir() else _p.line_s


## Tank feed for `dt`, the true time since the last run (the line fuel counts it down).
func update(dt: float) -> void:
	var kg = Props.get_v("fuel/tank_kg", null)
	var feed: Array = []
	var leak: Array = []
	var sel: int = Props.get_v("controls/fuel/selector", 3)
	var valves: bool = _p.feed == "tank_valves"
	var closed := Props.get_b("controls/fuel/firewall_shutoff" if valves else "controls/fuel/shutoff")
	var leak_kgs: float = _p.leak_kg_per_h / 3600.0
	var total := 0.0
	for i in _sides.size():
		var has_fuel: bool = kg is Array and i < kg.size() and float(kg[i]) > float(_p.unusable_kg_per_tank)
		var fed: bool = _p.feed == "all" or sel == 3 or (sel == 1 and _sides[i] == "left") or (sel == 2 and _sides[i] == "right")
		if valves:
			fed = _sides[i] == "centre" or (Props.get_b("controls/fuel/%s_tank" % _sides[i], true) \
				and not Props.get_b("failures/fuel_valve_" + _sides[i]))
		var w := 1.0 if has_fuel and fed and not closed else 0.0
		feed.append(w)
		total += w
		leak.append(leak_kgs if _sides[i] != "centre" and Props.get_b("failures/fuel_leak_" + _sides[i]) else 0.0)
	if total > 0.0:
		_line = _full()
		for i in feed.size():
			feed[i] /= total
	else:
		_line = maxf(_line - dt * (Props.get_f("engine/fuel_flow_kgs") if _reservoir() else 1.0), 0.0)
	if _reservoir():
		Props.set_v("fuel/reservoir", _line / _full())
	Props.set_v("fuel/feed", feed)
	Props.set_v("fuel/leak_kgs", leak)
	var flameout := Props.get_b("failures/flameout")
	if flameout and not _flameout_was:
		_flameout_t = FLAMEOUT_S
	_flameout_was = flameout
	_flameout_t = maxf(_flameout_t - dt, 0.0) if _flameout_t > 0.0 else 0.0
	var reach := total > 0.0 or (_line > 0.0 and not (closed and _reservoir()))  # the shutoff is after the reservoir
	Props.set_v("fuel/available", reach and _flameout_t <= 0.0)


## Saved props from before the selector lost its OFF position (value 0): the selector goes to BOTH and the
## shutoff knob closes instead, so the engine is still cut off from its fuel. Edits `props` in place.
static func migrate_props(props: Dictionary) -> void:
	if props.has("controls/fuel/selector") and not ORDER.has(int(props["controls/fuel/selector"])):
		props["controls/fuel/selector"] = 3
		props["controls/fuel/shutoff"] = true


## Saved with a flight situation (core/situation_systems.gd).
func save_key() -> String:
	return "fuel"


func save_state() -> Dictionary:
	return {"line": _line, "flameout": _flameout_was}  # a flame-out that already happened does not happen again on load


func load_state(d: Dictionary) -> void:
	_line = minf(float(d.get("line", _line)), _full())  # a save from before the reservoir holds seconds
	_flameout_was = bool(d.get("flameout", Props.get_b("failures/flameout")))
