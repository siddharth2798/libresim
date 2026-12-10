class_name Vacuum
extends Node
## Engine-driven vacuum pump powering the attitude and heading indicators.
## Suction rises with RPM (regulated to 5.0 inHg above ~1200 RPM).
## failures/vacuum_pump -> suction decays to zero.
## Publishes systems/vacuum/suction_inhg (0..5.5).

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var suction := 0.0
var _tick := TickRate.new(TICK_HZ)
var _from_ng := false  # aircraft.json systems.vacuum.source "ng": bleed-air ejector on a turboprop, full suction from 50 % Ng


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	_from_ng = str(AircraftDef.current().section("systems").get("vacuum", {}).get("source", "rpm")) == "ng"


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
	if Props.get_b("failures/vacuum_pump"):
		target = 0.0
	suction = lerpf(suction, target, clampf(dt * 2.0, 0.0, 1.0))
	Props.set_v("systems/vacuum/suction_inhg", suction)


## Saved with a flight situation (core/situation_systems.gd).
func save_key() -> String:
	return "vacuum"


func save_state() -> Dictionary:
	return {"suction": suction}


func load_state(d: Dictionary) -> void:
	suction = float(d.get("suction", suction))
