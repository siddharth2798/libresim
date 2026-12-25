class_name AtcSquawk
extends RefCounted
## The special transponder codes as the controller sees them (AIP India ENR 1.6 §13.3-13.5; docs/knowledge/cpl/):
##   7700  emergency: acknowledged, priority, asked once for the nature (unless MAYDAY or PAN was already called)
##   7600  radio failure: asked once to acknowledge if the radio works; with a dead COM1 the tower uses light signals:
##         steady green = cleared to land, steady red = give way and keep circling
##   7500  one plain "confirm squawk", as the rules have it. An answer or no answer both count as confirmation; nothing
##         more is said and the screen shows nothing.
## A code counts after HOLD s: dialling 7000 -> 7700 passes through the others.

const CODES := ["7700", "7600", "7500"]
const HOLD := 5.0
const LIGHT_M := 4000.0  # light signals are seen on the approach this close to the threshold

var _code := ""
var _t := 0.0
var _done := ""  # the code already dealt with


## A new flight (flight.gd, before a save is applied): an emergency code left from the last one goes back to 7000.
static func forget() -> void:
	if "%04d" % int(Props.get_v("controls/xpdr/code", 7000)) in CODES:
		Props.set_v("controls/xpdr/code", 7000)


## Called with every snapshot by the monitor (not in a lesson).
func step(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var code := str(w.get("xpdr", ""))
	if code != _code:
		_code = code
		_t = now
		_done = ""
	var c := m.c
	var was := str(c.s.emergency)
	if now - _t >= HOLD and code != was:
		if code in CODES:
			if code != _done and not AtcEmergency.declared(c):
				_seen(m, code, w, now)
			_done = code  # a cancelled emergency is not asked about again while the old code stays on
		elif was in CODES and code != "":  # back on a normal code ("" = switched off: nothing is seen, nothing changes)
			c.s.emergency = ""
			c.clear_flag("sq_affirm")
			c.rev += 1
			if was == "7700":
				AtcEmergency.tell(m, "squawk_normal", w, now)
	if c.s.emergency == "7600" and not bool(w.com1_ok) and not bool(w.wow):
		_lights(m, w, now)


func _seen(m: AtcMonitor, code: String, w: Dictionary, now: float) -> void:
	var c := m.c
	c.s.emergency = code
	c.rev += 1
	match code:
		"7700":
			if not AtcEmergency.tell(m, "squawk_7700", w, now, {"rwy": AtcReplies.arrival_runway(c, w)}) and bool(w.com1_ok) and m.controlled(w):
				var f := AtcFacilities.facility_for(w, "tower")
				c.system("squawk_7700_seen", w, now, {"fac2": f.name, "freq2": f.mhz})
		"7600":
			if bool(w.com1_ok):
				AtcEmergency.tell(m, "squawk_7600", w, now)
			elif m.controlled(w):
				c.system("lost_comms", w, now, {"rwy": AtcReplies.arrival_runway(c, w)})
		"7500":
			AtcEmergency.tell(m, "confirm_squawk", w, now)


## The tower's lamp, on the approach to a runway of a controlled field.
func _lights(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	var a: Dictionary = w.appr
	if not m.controlled(w) or a.is_empty() or float(a.along) < -LIGHT_M or float(a.along) > 0.0 or c.s.cleared_land:
		return
	if bool(w.rwy_free):
		c.s.cleared_land = true
		c.s.runway = str(a.ident)
		c.clear_flag("light_red")
		c.set_state("final")
		c.system("light_green", w, now, {"rwy": a.ident})
	elif not c.flag("light_red"):
		c.set_flag("light_red")
		c.system("light_red", w, now, {"rwy": a.ident})
