class_name AtcHandoff
extends RefCounted
## Handovers between the units of an airport, for the monitor (atc_monitor.gd, `m`): "contact Tower 118.1" at the holding
## point, on the way in and after take-off, and the reminder when COM1 stays on the old unit. An aircraft in distress is
## not sent to another frequency (atc_emergency.gd).


## The unit COM1 is tuned to hands the pilot over to another unit of the airport.
static func to(m: AtcMonitor, w: Dictionary, now: float, to_role: String) -> bool:
	var c := m.c
	var t := AtcFacilities.tuned(w)
	if m.silent or t.role == "" or not AtcFacilities.has_role(w, to_role) or AtcEmergency.distress(c):
		return false
	var x := {"fac": t.name, "fac2": AtcFacilities.name_of(w, to_role), "freq": AtcFacilities.freq_of(w, to_role)}
	var sl := c.slots(w, x)
	c.say("controller", "handoff", t.role, sl, now + AtcMonitor.CALL_GAP, pending(c, to_role, now), true)
	c.say("readback", "handoff", "*", sl, now + AtcMonitor.CALL_GAP + c.readback_gap)
	return true


## What a heard handover does: it is open until COM1 is on the next unit.
static func pending(c: AtcController, role: String, now: float) -> Callable:
	return func():
		c.s.handoff = role
		c.s.handoff_at = now


## At the holding point: the unit COM1 is tuned to says "contact Tower", or the radio says what to tune.
static func at_hold(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	if m.silent or c.flag("st_ho") or str(w.ctl) != "published" or AtcFacilities.role_for(w, "tower") == "":
		return
	c.set_flag("st_ho")
	if AtcFacilities.handles(w, "tower") or to(m, w, now, "TWR"):
		return
	if c.assist:
		return  # the next call tunes COM1 by itself (atc_assist.gd)
	var f := AtcFacilities.facility_for(w, "tower")
	c.system("tune_hint", w, now, {"fac2": f.name, "freq2": f.mhz})


## Climbing out: to Approach, or "frequency change approved" where there is none.
static func departure(m: AtcMonitor, w: Dictionary, now: float, agl: float) -> void:
	var c := m.c
	if agl > 900.0 or not m.controlled(w) or AtcEmergency.distress(c):
		c.set_flag("st_dep_ho")  # too late / nobody to hand over
		return
	if AtcFacilities.separate(w, "APP"):
		var x := {"fac2": AtcFacilities.name_of(w, "APP"), "freq": AtcFacilities.freq_of(w, "APP")}
		if m._tell("tower", "handoff", w, now, x, pending(c, "APP", now)):
			c.set_flag("st_dep_ho")
	elif m._tell("tower", AtcAirline.depart_key(c.profile), w, now):
		c.set_flag("st_dep_ho")


## A handover is pending until COM1 handles the next unit; after 25 s the radio says what to tune.
static func watch(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	var h := str(c.s.handoff)
	if h == "" or m.silent:
		return
	var svc: String = {"TWR": "tower", "GND": "ground", "APP": "approach"}.get(h, "")
	if svc == "" or AtcFacilities.handles(w, svc) or AtcEmergency.distress(c):
		c.s.handoff = ""
		c.rev += 1
	elif now - float(c.s.handoff_at) > 25.0 and not c.flag("st_hint_" + h) and bool(w.com1_ok) and not c.assist:
		c.set_flag("st_hint_" + h)
		var f := AtcFacilities.facility_for(w, svc)
		if float(f.mhz) > 0.0:
			c.system("tune_hint", w, now, {"fac2": f.name, "freq2": f.mhz})
