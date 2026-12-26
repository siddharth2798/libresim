class_name FdmTurbopropProps
extends RefCounted
## The Props side of turboprop engines (EngineTurboprop + PropellerGoverned; FdmNode calls read() before every physics
## tick and publish() after it). Skipped for other engines, so their Props stay as they were. Contract: docs/C208-PLAN.md.
## Reads (engine n >= 2 from controls/<name>_<n> when it exists, else the shared one):
##   controls/prop_lever 0..1 (0 FEATHER, 0.1 MIN 1,600 rpm .. 1 MAX 1,900 rpm), controls/condition 0 CUTOFF / 1 LOW IDLE /
##   2 HIGH IDLE, controls/reverse_<n> 0..1 (0..0.5 beta, 1 full reverse), controls/starter_motor (MOTOR, no igniters),
##   controls/ignition (ON = continuous igniters), controls/inertial_separator (BYPASS), controls/cabin_heat (bleed air), systems/electrical/{starter_ok, bus_volts},
##   failures/oil_pressure, itt_hot, prop_governor_fine, prop_governor_coarse (fdm/turboprop_faults.gd; _<n> for n >= 2).
##   (controls/throttle and controls/starter: FdmNode, as for every engine.)
## Publishes engines/<n>/: ng_pct, itt_k, torque_nm (propeller shaft), power_w, beta (0..1 blade in beta / reverse),
##   blade_deg, feathered, igniters, hot_start, prop_rpm_set. (rpm = propeller rpm, running, fuel_flow_kgs, oil_*, egt_k = ITT:
##   FdmNode.) Engine 1 also as engine/ng_pct, engine/itt_k, engine/torque_nm.


static func read(f: FDM) -> void:
	var starter_ok := Props.get_b("systems/electrical/starter_ok", true)
	var volts := Props.get_f("systems/electrical/bus_volts", TurbopropStart.STARTER_VOLTS)
	for i in f.units.size():
		var e := f.units[i].engine
		if not e is EngineTurboprop:
			continue
		var tp := e as EngineTurboprop
		tp.starter_volts = volts
		tp.prop_lever = _f("prop_lever", i, 1.0)
		tp.condition = clampf(_f("condition", i, 1.0), 0.0, 2.0)
		tp.reverse = clampf(Props.get_f("controls/reverse_%d" % (i + 1)), 0.0, 1.0)
		tp.starter_motor = _b("starter_motor", i) and starter_ok
		tp.ignition = _b("ignition", i)
		tp.sep_bypass = _b("inertial_separator", i)
		tp.cabin_heat = _b("cabin_heat", i)
		var sfx := "" if i == 0 else "_%d" % (i + 1)  # failures/<id> for engine 1, failures/<id>_<n> for the others
		tp.faults.oil_pressure = Props.get_b("failures/oil_pressure" + sfx)
		tp.faults.itt_hot = Props.get_b("failures/itt_hot" + sfx)
		tp.faults.gov_fine = Props.get_b("failures/prop_governor_fine" + sfx)
		tp.faults.gov_coarse = Props.get_b("failures/prop_governor_coarse" + sfx)


static func publish(f: FDM) -> void:
	for i in f.units.size():
		var e := f.units[i].engine
		if not e is EngineTurboprop:
			continue
		var tp := e as EngineTurboprop
		var p := tp.prop
		var b := "engines/%d/" % (i + 1)
		Props.set_v(b + "ng_pct", tp.ng * 100.0)
		Props.set_v(b + "itt_k", tp.itt_k)
		Props.set_v(b + "torque_nm", maxf(tp.torque, 0.0))
		Props.set_v(b + "power_w", maxf(tp.power_w, 0.0))
		Props.set_v(b + "beta", p.beta_fraction())
		Props.set_v(b + "blade_deg", p.blade_deg)
		Props.set_v(b + "feathered", p.feathered())
		Props.set_v(b + "igniters", tp.igniters)
		Props.set_v(b + "hot_start", tp.hot_start)
		Props.set_v(b + "prop_rpm_set", p.governed_rpm(tp.prop_lever))
		if i == 0:
			Props.set_v("engine/ng_pct", tp.ng * 100.0)
			Props.set_v("engine/itt_k", tp.itt_k)
			Props.set_v("engine/torque_nm", maxf(tp.torque, 0.0))


static func _f(name: String, i: int, default: float) -> float:
	var own := "controls/%s_%d" % [name, i + 1]
	return Props.get_f(own if i > 0 and Props.has(own) else "controls/" + name, default)


static func _b(name: String, i: int) -> bool:
	var own := "controls/%s_%d" % [name, i + 1]
	return Props.get_b(own if i > 0 and Props.has(own) else "controls/" + name)
