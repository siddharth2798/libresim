class_name Electrical
extends Node
## 28 V system (C172S numbers by default: 24 V battery, 60 A alternator that needs ~1000+ RPM), master switches, avionics master,
## loads from switches. Simplified bus model: bus voltage = alternator regulation if it can carry the load, else battery voltage
## under load. Battery state of charge integrates current.
## Numbers: aircraft.json "systems.electrical" over DEFAULTS: battery_ah, alt_max_a, alt_rpm_min / alt_rpm_ramp (alternator ramps
## up over that many RPM), bus_volts (regulated), bat_v_empty / bat_v_full (open circuit), bat_ohm, charge_gain / charge_min_a
## (charge current taper), starter_a, flap_motor_a, low_volts, powered_volts, starter_min_volts, loads (amps at 28 V per consumer).
## Switches (Props controls/electrical/*): master_bat, master_alt, avionics, pitot_heat; lights from controls/lights/*.
## Failures: failures/alternator, failures/battery (dead/flat), failures/starter (the starter never engages: starter_ok false,
## no cranking load), failures/standby_alt (the standby alternator gives nothing).
## Turboprop (C208B): "alt_source" "ng" drives the generator from engines/1/ng_pct (alt_rpm_min / alt_rpm_ramp in % Ng)
## instead of engine/rpm; "starter_generator" true = the generator is the starter, no output while cranking (controls/starter
## or controls/starter_motor); "standby_alt_a" > 0 adds a standby alternator on controls/electrical/standby_alt, regulated
## standby_drop_v lower: it carries the bus only when the generator cannot, and publishes standby_amps.
## "starter_cutout_ng" > 0: the generator control unit drops the starter at that % Ng, whatever the switch says, until the switch
## has been back to OFF; the generator still waits for the switch (POH: it comes on line with the starter OFF).
## Circuit breakers, short circuits and the over-voltage trip: systems/circuit_breakers.gd (`breakers`), for an aircraft with a
## breakers.json.
## "alt_excite_soc": an alternator that is not running needs at least this battery charge to come on line (its field and the
## battery contactor take battery power: C172S manual, sections 3 and 7), so a battery run flat locks it out.
## Publishes systems/electrical/{bus_volts, battery_amps, soc, low_volts, powered, avionics_powered, gauges_powered, tc_powered,
##   flaps_powered, starter_ok, starter_hot (cranked past starter_max_s)} (and generator_online with a starter-generator)

const DEFAULTS := {
	"alt_source": "rpm",
	"starter_generator": false,
	"starter_cutout_ng": 0.0,
	"standby_alt_a": 0.0,
	"standby_drop_v": 1.0,
	"alt_excite_soc": 0.0,
	"battery_ah": 12.75,  # C172S: 24 V, 12.75 Ah ([IM] Sec 6, 24-02-R)
	"alt_max_a": 60.0,
	"alt_rpm_min": 450.0,  # some output at idle (592 RPM), all of it from 1,300
	"alt_rpm_ramp": 850.0,
	"bus_volts": 28.5,
	"bat_v_empty": 23.2,  # open-circuit voltage at 0 / 100 % charge
	"bat_v_full": 25.6,
	"bat_ohm": 0.05,  # cranking ~150 A sags to ~17-18 V
	"charge_gain": 40.0,  # charge current = (1 - soc) * gain + min, capped by spare alternator output
	"charge_min_a": 0.5,
	"starter_a": 150.0,
	"flap_motor_a": 8.0,  # on a 10 A breaker; the running current is not published
	"low_volts": 24.5,
	"powered_volts": 20.0,
	"starter_max_s": 30.0,  # cranking without a rest before the caution (172S: 10 s on, 20 s off, three times; 208B: 30 s on)
	"starter_min_volts": 15.0,  # starter contactor drops out below this (flat battery)
	"loads": {  # amps at 28 V
		"base": 3.0, "avionics": 6.0, "pitot_heat": 4.5, "nav": 2.0, "beacon": 1.5,
		"strobe": 2.5, "taxi": 4.0, "landing": 7.0, "panel": 1.0,
	},
}

const TICK_HZ := 60.0  # docs/USAGE.md "Tick rates"

var soc := 0.9  # battery state of charge 0..1
var _tick := TickRate.new(TICK_HZ)
var _crank_s := 0.0  # s of cranking, cooling off at half the rate
var _starter_cut := false  # the starter was dropped at starter_cutout_ng and its switch is still on
var _alt_live := false  # the alternator is on line and feeds its own field
var _p := DEFAULTS.duplicate(true)
var breakers := CircuitBreakers.new(AircraftDef.make("", {}, ""))  # none until _ready


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	var mine: Dictionary = AircraftDef.current().section("systems").get("electrical", {})
	_p = DEFAULTS.duplicate(true)
	_p.merge(mine, true)
	_p.loads = DEFAULTS.loads.duplicate()
	_p.loads.merge(mine.get("loads", {}), true)
	breakers = CircuitBreakers.new(AircraftDef.current())
	for k in ["master_bat", "master_alt", "avionics"]:
		if not Props.has("controls/electrical/" + k):
			Props.set_v("controls/electrical/" + k, true)


## Saved with a flight situation (core/situation_systems.gd).
func save_key() -> String:
	return "electrical"


func save_state() -> Dictionary:
	return {"soc": soc, "alt_live": _alt_live, "breakers": breakers.save_state()}


func load_state(d: Dictionary) -> void:
	soc = float(d.get("soc", soc))
	_alt_live = bool(d.get("alt_live", soc > 0.0))
	breakers.load_state(d.get("breakers", {}))


func _physics_process(dt: float) -> void:
	if SimHold.active():  # paused or replaying: the battery charge holds
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## Bus, battery and publishing for `dt`, the true time since the last run (the charge integrates it).
func update(dt: float) -> void:
	breakers.begin()
	var bat_on := Props.get_b("controls/electrical/master_bat") and not Props.get_b("failures/battery")
	var alt_on := Props.get_b("controls/electrical/master_alt") and bat_on and breakers.field_in() \
		and not Props.get_b("failures/alternator")
	var rpm := Props.get_f("engines/1/ng_pct") if _p.alt_source == "ng" else Props.get_f("engine/rpm")
	var starter_failed := Props.get_b("failures/starter")
	var selected := Props.get_b("controls/starter") or Props.get_b("controls/starter_motor")
	_starter_cut = selected and (_starter_cut or (_p.starter_cutout_ng > 0.0 and rpm >= _p.starter_cutout_ng))
	var cranking := selected and not starter_failed and not _starter_cut
	var load := 0.0
	if bat_on:
		load += breakers.draw("base", _p.loads.base)
		if Props.get_b("controls/electrical/avionics"):
			load += breakers.draw("avionics", _p.loads.avionics)
		if Props.get_b("controls/electrical/pitot_heat"):
			load += breakers.draw("pitot_heat", _p.loads.pitot_heat)
		for l in ["nav", "beacon", "strobe", "taxi", "landing", "panel"]:
			if Props.get_b("controls/lights/" + l):
				load += breakers.draw(l, _p.loads[l])
		if cranking:
			load += _p.starter_a
		if Props.get_b("systems/electrical/flap_motor_running"):
			load += breakers.draw("flap_motor", _p.flap_motor_a)
	_crank_s = _crank_s + dt if cranking and bat_on else maxf(_crank_s - 0.5 * dt, 0.0)
	Props.set_v("systems/electrical/starter_hot", _crank_s > _p.starter_max_s)
	var ramp := clampf((rpm - _p.alt_rpm_min) / _p.alt_rpm_ramp, 0.0, 1.0)
	var alt_avail: float = _p.alt_max_a * ramp if alt_on and not (_p.starter_generator and (cranking or _starter_cut)) else 0.0
	if not _alt_live and soc <= _p.alt_excite_soc:
		alt_avail = 0.0
	_alt_live = alt_avail > 0.0
	if _p.starter_generator:
		Props.set_v("systems/electrical/generator_online", alt_avail > 0.0)
	var regulated := breakers.regulated(_p.bus_volts)
	if _p.standby_alt_a > 0.0:
		var ready := bat_on and Props.get_b("controls/electrical/standby_alt") and not Props.get_b("failures/standby_alt")
		var standby: float = _p.standby_alt_a * ramp if ready and alt_avail < load else 0.0
		Props.set_v("systems/electrical/standby_amps", minf(load - alt_avail, standby) if standby > 0.0 else 0.0)
		if standby > 0.0:
			alt_avail += standby
			regulated -= _p.standby_drop_v
	var bat_v: float = lerpf(_p.bat_v_empty, _p.bat_v_full, soc)
	var volts := 0.0
	var bat_amps := 0.0
	if bat_on:
		if alt_avail >= load:
			volts = regulated
			bat_amps = minf((1.0 - soc) * _p.charge_gain + _p.charge_min_a, alt_avail - load)  # charging
		else:
			bat_amps = -(load - alt_avail)
			volts = bat_v - _p.bat_ohm * absf(bat_amps)  # internal resistance + wiring
		soc = clampf(soc + bat_amps * dt / 3600.0 / _p.battery_ah, 0.0, 1.0)
		if soc <= 0.0:
			volts = 0.0
	breakers.finish(dt, volts)
	var powered: bool = volts > _p.powered_volts
	var avionics := powered and Props.get_b("controls/electrical/avionics")
	Props.set_v("systems/electrical/bus_volts", volts)
	Props.set_v("systems/electrical/battery_amps", bat_amps)
	Props.set_v("systems/electrical/soc", soc)
	Props.set_v("systems/electrical/low_volts", bat_on and volts < _p.low_volts)
	Props.set_v("systems/electrical/powered", powered)
	Props.set_v("systems/electrical/avionics_powered", avionics)
	Props.set_v("systems/electrical/gauges_powered", powered and CircuitBreakers.feed("gauges"))
	Props.set_v("systems/electrical/tc_powered", powered and CircuitBreakers.feed("turn_coordinator"))
	Props.set_v("systems/electrical/flaps_powered", powered and CircuitBreakers.feed("flaps"))
	Props.set_v("systems/electrical/starter_ok", bat_on and volts > _p.starter_min_volts and not starter_failed and not _starter_cut)
