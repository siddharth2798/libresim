class_name CircuitBreakers
extends RefCounted
## The circuit breakers of an aircraft that has a breakers.json (AircraftDef key "breakers"); without the file nothing changes.
## Electrical (systems/electrical.gd) owns one and runs it in its own tick: begin(), draw() per load, finish().
##   controls/electrical/breakers/<id>  1 = in, 0 = out (pulled or tripped), default 1; the panel buttons and the
##                                      "breakers_in" action write it, a trip sets it to 0
##   systems/electrical/feeds/<name>    is that consumer's breaker in (published here, read through feed(); absent = in)
##   failures/<id>                      the short circuits ("faults") and over-voltages ("overvoltage") of the file
## breakers.json: breakers [{id, label, amps, feeds [consumer names], loads {electrical load: share of it}, source}],
## faults [{id, breaker, load, amps}] (extra amps while that load is on), overvoltage {breaker, trip_v, volts, stays, once}
## (`stays`: every reset trips again; `once`: a passing one, a reset cures it), failures [ids for systems/failure_catalog.gd].
## A breaker trips on heat: TRIP_S / ((amps / rating)^2 - 1) seconds over its rating, never at or under it.

const PATH := "controls/electrical/breakers/"
const FEED := "systems/electrical/feeds/"
## Inside the published band of an aircraft thermal breaker (Mechanical Products Series 16 data sheet, 25 C) from twice to ten
## times the rating, both for 5-7.5 A and 8-70 A. Cessna's own part (S1360, CM3589) has no published curve that we found.
const TRIP_S := 20.0
const COOL_S := 10.0  # estimate: a hot breaker cools in this
const OVERVOLT_S := 0.1  # the regulator's over-voltage sensor, estimate

static var _files := {}  # aircraft folder -> breakers.json content

var list: Array = []
var _spec := {}
var _closed: Array[bool] = []
var _amps: Array[float] = []
var _heat: Array[float] = []  # 1 = trips
var _paths: Array[String] = []
var _by_load := {}  # load -> [[breaker index, share]]
var _faults := {}  # load -> [[failure path, breaker index, amps]]
var _field := -1  # the alternator field's breaker
var _over_s := 0.0
var _passed := false  # the passing over-voltage has done its trip
var _published := false


static func data(def: AircraftDef) -> Dictionary:
	if not _files.has(def.dir):
		_files[def.dir] = def.json("breakers")
	return _files[def.dir]


## {property: 1} for every breaker of the aircraft: the state at the start of a flight (input/aircraft_controls.gd).
static func defaults(def: AircraftDef) -> Dictionary:
	var out := {}
	for b in data(def).get("breakers", []):
		out[PATH + str(b.id)] = 1
	return out


## Is the breaker of this consumer in? True for an aircraft without breakers.
static func feed(consumer: String) -> bool:
	return Props.get_b(FEED + consumer, true)


## Push every breaker in (the "breakers_in" action).
static func push_all_in() -> void:
	var all := defaults(AircraftDef.current())
	for p in all:
		Props.set_v(p, all[p])


func _init(def: AircraftDef) -> void:
	for p in Props.dump(FEED):  # another aircraft's
		Props.erase(p)
	_spec = data(def)
	list = _spec.get("breakers", [])
	var at := {}
	for i in list.size():
		var b: Dictionary = list[i]
		at[b.id] = i
		_paths.append(PATH + str(b.id))
		if not Props.has(_paths[i]):
			Props.set_v(_paths[i], 1)
		_closed.append(true)
		_amps.append(0.0)
		_heat.append(0.0)
		var loads: Dictionary = b.get("loads", {})
		for l in loads:
			_by_load.get_or_add(l, []).append([i, float(loads[l])])
	for f in _spec.get("faults", []):
		_faults.get_or_add(f.load, []).append(["failures/" + str(f.id), int(at[f.breaker]), float(f.amps)])
	_field = int(at.get(_spec.get("overvoltage", {}).get("breaker", ""), -1))


## Read the buttons; call before draw().
func begin() -> void:
	var moved := not _published
	for i in list.size():
		var shut := Props.get_f(_paths[i], 1.0) > 0.5
		moved = moved or shut != _closed[i]
		_closed[i] = shut
		_amps[i] = 0.0
	if moved:
		_publish()


## Amps the bus gives a load that is switched on and would take `amps`: less behind an open breaker, more with a short.
func draw(load_name: String, amps: float) -> float:
	var out := amps
	for s in _by_load.get(load_name, []):
		if _closed[s[0]]:
			_amps[s[0]] += amps * s[1]
		else:
			out -= amps * s[1]
	for f in _faults.get(load_name, []):
		if _closed[f[1]] and Props.get_b(f[0]):
			_amps[f[1]] += f[2]
			out += f[2]
	return out


func field_in() -> bool:
	return _field < 0 or _closed[_field]


## The regulator's voltage: `normal`, or the over-voltage while such a failure is on.
func regulated(normal: float) -> float:
	if _field < 0:
		return normal
	var o: Dictionary = _spec.overvoltage
	if not Props.get_b("failures/" + str(o.once)):
		_passed = false
	elif not _passed:
		return float(o.volts)
	return float(o.volts) if Props.get_b("failures/" + str(o.stays)) else normal


## Trip what has been over its rating, and the alternator field on an over-voltage, after `dt` at `volts`.
func finish(dt: float, volts: float) -> void:
	var tripped := false
	for i in list.size():
		var over: float = _amps[i] / float(list[i].amps)
		_heat[i] = _heat[i] + dt * (over * over - 1.0) / TRIP_S if over > 1.0 else maxf(_heat[i] - dt / COOL_S, 0.0)
		if _heat[i] >= 1.0:
			tripped = _open(i) or tripped
	if _field >= 0:
		_over_s = _over_s + dt if volts >= float(_spec.overvoltage.trip_v) else 0.0
		if _over_s >= OVERVOLT_S:
			_passed = Props.get_b("failures/" + str(_spec.overvoltage.once))
			_over_s = 0.0
			tripped = _open(_field) or tripped
	if tripped:
		_publish()


func save_state() -> Dictionary:
	return {"passed": _passed}


func load_state(d: Dictionary) -> void:
	_passed = bool(d.get("passed", false))


func _open(i: int) -> bool:
	_heat[i] = 0.0
	_closed[i] = false
	Props.set_v(_paths[i], 0)
	return true


func _publish() -> void:
	_published = true
	for i in list.size():
		for c in list[i].get("feeds", []):
			Props.set_v(FEED + str(c), _closed[i])
