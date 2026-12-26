class_name Annunciators
extends Node
## Warning strip of a steam-panel Cessna (C172S: Pilot's Information Manual section 7; docs/knowledge/aircraft/c172_systems.md):
## L / R LOW FUEL, OIL PRESS, L / R VAC, VOLTS. A lamp flashes for flash_s when its fault appears, then burns steadily. All stay
## dark without bus power; the TST position (controls/annunciator_test, for TEST_S) lights every lamp.
## Added by AircraftSystems when aircraft.json has "systems.annunciators"; its values go over DEFAULTS.
## In: fuel/{left_kg, right_kg}, engine/oil_press_pa, systems/vacuum/{left_low, right_low}, systems/electrical/{low_volts, powered}.
## Out: systems/annunciators/<id> (the fault, steady) and systems/annunciators/<id>_lit (what the lamp shows now), id in IDS.

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"
const IDS := ["fuel_left", "fuel_right", "oil_press", "vac_left", "vac_right", "volts"]
const DEFAULTS := {"low_fuel_kg": 13.6, "low_fuel_s": 60.0, "oil_psi": 20.0, "flash_s": 10.0}  # 5 US gal of avgas
const PSI := 6894.757
const BLINK_S := 0.5
const TEST_S := 3.0

var _p := DEFAULTS.duplicate()
var _tick := TickRate.new(TICK_HZ)
var _low_s := {"fuel_left": 0.0, "fuel_right": 0.0}  # s the tank has been low (sloshing does not light the lamp)
var _on_s := {}  # id -> s since the fault appeared
var _test_s := 0.0


func _ready() -> void:
	_p.merge(AircraftDef.current().section("systems").get("annunciators", {}), true)


func _physics_process(dt: float) -> void:
	if SimHold.active():
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


func update(dt: float) -> void:
	var fault := {
		"fuel_left": _low_fuel("fuel_left", "fuel/left_kg", dt), "fuel_right": _low_fuel("fuel_right", "fuel/right_kg", dt),
		"oil_press": Props.get_f("engine/oil_press_pa") < float(_p.oil_psi) * PSI,
		"vac_left": Props.get_b("systems/vacuum/left_low"), "vac_right": Props.get_b("systems/vacuum/right_low"),
		"volts": Props.get_b("systems/electrical/low_volts"),
	}
	if Props.get_b("controls/annunciator_test"):
		_test_s += dt
		if _test_s >= TEST_S:
			Props.set_v("controls/annunciator_test", false)
	else:
		_test_s = 0.0
	var power := Props.get_b("systems/electrical/powered") and CircuitBreakers.feed("annunciators")
	for id in IDS:
		var on: bool = fault[id] and power
		_on_s[id] = float(_on_s.get(id, 0.0)) + dt if on else 0.0
		Props.set_v("systems/annunciators/" + id, on)
		Props.set_v("systems/annunciators/" + id + "_lit", power and (_test_s > 0.0 or (on and lamp(_on_s[id], float(_p.flash_s)))))


## Is a lamp on `t` seconds after its fault appeared: flashing first, then steady.
static func lamp(t: float, flash_s: float) -> bool:
	return t >= flash_s or fmod(t, 2.0 * BLINK_S) < BLINK_S


func _low_fuel(id: String, prop: String, dt: float) -> bool:
	var low := Props.has(prop) and Props.get_f(prop) < float(_p.low_fuel_kg)
	_low_s[id] = float(_low_s[id]) + dt if low else 0.0
	return low and float(_low_s[id]) >= float(_p.low_fuel_s)
