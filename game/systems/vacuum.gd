class_name Vacuum
extends Node
## Engine-driven vacuum pump powering the attitude and heading indicators.
## Suction rises with RPM (regulated to 5.0 inHg above ~1200 RPM).
## aircraft.json systems.vacuum: "pumps" (default 1; the C172S has two with check valves, so one alone holds the suction) and
## "source". failures/vacuum_pump stops the first (left), failures/vacuum_pump_2 the second; with none left suction decays to zero.
## Publishes systems/vacuum/suction_inhg (0..5.5) and, per pump, left_low / right_low: its own output below LOW_INHG.

const LOW_INHG := 3.0  # L VAC / R VAC lamp (C172S information manual, section 7)
const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var suction := 0.0
var _tick := TickRate.new(TICK_HZ)
var _pumps := 1
var _from_ng := false  # aircraft.json systems.vacuum.source "ng": bleed-air ejector on a turboprop, full suction from 50 % Ng


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	var mine: Dictionary = AircraftDef.current().section("systems").get("vacuum", {})
	_from_ng = str(mine.get("source", "rpm")) == "ng"
	_pumps = int(mine.get("pumps", 1))


func _physics_process(dt: float) -> void:
	if SimHold.paused():  # the suction lag holds while paused
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## Suction for `dt`, the true time since the last run.
func update(dt: float) -> void:
	var rpm := Props.get_f("engine/rpm")
	var target := clampf(rpm / 1200.0, 0.0, 1.0) * 5.0
	if _from_ng:
		target = clampf(Props.get_f("engines/1/ng_pct") / 50.0, 0.0, 1.0) * 5.0
	var left := 0.0 if Props.get_b("failures/vacuum_pump") else target
	var right := target if _pumps > 1 and not Props.get_b("failures/vacuum_pump_2") else 0.0
	Props.set_v("systems/vacuum/left_low", left < LOW_INHG)
	Props.set_v("systems/vacuum/right_low", _pumps > 1 and right < LOW_INHG)
	target = maxf(left, right)
	suction = lerpf(suction, target, clampf(dt * 2.0, 0.0, 1.0))
	Props.set_v("systems/vacuum/suction_inhg", suction)


## Saved with a flight situation (core/situation_systems.gd).
func save_key() -> String:
	return "vacuum"


func save_state() -> Dictionary:
	return {"suction": suction}


func load_state(d: Dictionary) -> void:
	suction = float(d.get("suction", suction))
