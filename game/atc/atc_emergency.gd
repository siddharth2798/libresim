class_name AtcEmergency
extends RefCounted
## Distress and urgency (docs/ATC.md "Emergencies"; rules: docs/knowledge/cpl/radiotelephony.md, sar_interception_signals.md).
## The pilot's MAYDAY and PAN PAN calls, the replies (acknowledge, priority, a runway, silence on the frequency for distress
## only) and cancelling them. The special transponder codes are watched in atc_squawk.gd.
## c.s.emergency (/atc/emergency): "" | mayday | pan (declared by radio) | 7700 | 7600 | 7500 (seen on the transponder).
## While it is not "" the other traffic keeps clear (world/traffic/).

const CALLS := ["mayday", "pan", "cancel_emergency", "affirm", "squawk_7700", "squawk_7600", "squawk_back"]
const GUARD_MHZ := 121.5
const LAND_M := 9000.0  # an aircraft in distress this close to the threshold is cleared to land unasked
const GLIDE := 8.0      # engine out: the field is within reach at this glide ratio (a light single, with some margin)


static func active(c: AtcController) -> bool:
	return str(c.s.emergency) != ""


static func declared(c: AtcController) -> bool:
	return str(c.s.emergency) in ["mayday", "pan"]


## Distress: MAYDAY, or 7700 on the transponder.
static func distress(c: AtcController) -> bool:
	return str(c.s.emergency) in ["mayday", "7700"]


# ---- what the radio offers ----

static func _entry(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label, "kind": "call"}


## The call that a serious failure asks for: "mayday", "pan" or "" (none, or already made).
static func offered(c: AtcController, w: Dictionary) -> String:
	var level := str((w.get("trouble", {}) as Dictionary).get("level", ""))
	if level == "" or c.s.emergency == level or c.s.emergency == "mayday":
		return ""
	return level


## The normal list of calls with the emergency put in: first while a serious failure is present and not declared, and
## the way to cancel a declared one last.
static func with_calls(c: AtcController, w: Dictionary, calls: Array, most: int) -> Array:
	var out := calls.duplicate()
	var id := offered(c, w)
	if id != "":
		out.push_front(_entry(id, "Declare %s: %s" % ["MAYDAY" if id == "mayday" else "PAN PAN", w.trouble.nature]))
	if declared(c):
		out = out.slice(0, most - 1)
		out.append(_cancel(c))
	return out.slice(0, most)


## The emergency page of the radio (E), always reachable: at most four rows.
static func page(c: AtcController, w: Dictionary) -> Array:
	var out := []
	if c.s.emergency == "7500" and not c.flag("sq_affirm"):
		out.append(_entry("affirm", "Answer: affirm"))
	if c.s.emergency != "mayday":
		out.append(_entry("mayday", "Declare MAYDAY (distress)"))
	if not declared(c):
		out.append(_entry("pan", "Declare PAN PAN (urgency)"))
	else:
		out.append(_cancel(c))
	var code := str(w.get("xpdr", ""))
	if code in AtcSquawk.CODES:
		out.append(_entry("squawk_back", "Squawk %s again" % c.s.squawk))
	if code != "7700":
		out.append(_entry("squawk_7700", "Squawk 7700 (emergency)"))
	if code != "7600":
		out.append(_entry("squawk_7600", "Squawk 7600 (radio failure)"))
	return out.slice(0, 4)


static func _cancel(c: AtcController) -> Dictionary:
	return _entry("cancel_emergency", "Cancel %s" % ("MAYDAY" if c.s.emergency == "mayday" else "PAN PAN"))


## The bar's hint while an emergency is offered or declared, "" otherwise (radio assist).
static func hint(c: AtcController, w: Dictionary) -> String:
	match offered(c, w):
		"mayday": return "Fly first, then declare MAYDAY"
		"pan": return "Fly first, then declare PAN PAN"
	if c.s.emergency == "mayday" and str(c.s.state) in ["inbound", "final"]:
		return "Next: land, runway %s is kept clear" % c.runway_for(w)
	return ""


# ---- the calls ----

static func handle(c: AtcController, id: String, w: Dictionary, now: float) -> void:
	if id.begins_with("squawk_"):  # works without the radio
		_set_code(c, str(c.s.squawk) if id == "squawk_back" else id.substr(7), w, now)
		return
	if not bool(w.get("com1_ok", true)):
		c.system(AtcController.com_key(w), w, now)
		return
	match id:
		"mayday", "pan":
			_declare(c, id, w, now)
		"cancel_emergency":
			_cancel_call(c, w, now)
		"affirm":
			_affirm(c, w, now)


## Dial the transponder: from the emergency page, or by radio assist when the controller gives a code. (The Caravan's and
## the A320's transponders cannot be dialled in the cockpit, so the page is their only way.)
static func _set_code(c: AtcController, code: String, w: Dictionary, now: float) -> void:
	c.hook("squawk", code)
	c.system("squawk_set", w, now, {"xpdr": code})


## Who hears a call on COM1: {role, name}. Any unit of the airport takes an emergency call, and the tower listens on
## 121.5; role "" = nobody.
static func unit(w: Dictionary) -> Dictionary:
	var t := AtcFacilities.tuned(w)
	if t.role == "" and str(w.get("ctl", "")) == "published" and absf(float(w.get("com1_mhz", 0.0)) - GUARD_MHZ) < 0.004:
		var r := AtcFacilities.role_for(w, "tower")
		return {"role": r, "name": AtcFacilities.name_of(w, r)}
	return {"role": t.role, "name": t.name}


static func _declare(c: AtcController, id: String, w0: Dictionary, now: float) -> void:
	var w := w0
	var u := unit(w)
	if u.role == "" and c.assist:  # assist: the emergency call goes to a unit that answers
		w = AtcAssist.tune_service(c, "tower", w, now)
		u = unit(w)
	var ground := bool(w.wow)
	var x := {"fac": u.name if u.role != "" else ("%s traffic" % w.apt_name if str(w.apt) != "" else "any station"),
		"rwy": AtcReplies.arrival_runway(c, w)}
	x.merge(_message(id, w))
	var key := id + ("_gnd" if ground else "")
	var sl := c.slots(w, x)
	var t := c.say("pilot", key, "*", sl, now)
	if u.role == "":
		c.s.emergency = id  # nobody answers, but the traffic on the frequency hears it
		c.rev += 1
		_unheard(c, w, now + 2.0)
		return
	var ask := id == "mayday" and str(w.xpdr) != "7700"  # urgency keeps its code
	sl.opt_sq = ", squawk 7700" if ask else ""
	var tr := c.reply_time(t)
	var then := func():
		c.s.emergency = id
		if ask and c.assist:
			_set_code(c, "7700", w, tr)
		if ground:
			return
		c.s.airport = w.apt
		c.s.runway = x.rwy
		if id == "mayday":
			c.s.handoff = ""
			c.set_state("inbound")
	c.say("controller", key, u.role, sl, tr, then, true)
	if not ground:
		c.say("readback", id, "*", sl, tr + c.readback_gap)
	if id == "mayday":  # silence is imposed for distress only
		c.say("controller", "silence", u.role, sl, tr + c.readback_gap + 1.5)


## Slots of the message: nature, intention, heading, and what else is useful.
static func _message(id: String, w: Dictionary) -> Dictionary:
	var tr: Dictionary = w.get("trouble", {})
	var nature := str(tr.get("nature", "require immediate assistance" if id == "mayday" else "require priority"))
	var fuel := nature.contains("fuel below")
	var intent := "landing at %s" % w.apt_name
	if str(w.apt) == "" or (nature == "engine failure" and float(w.apt_dist) > float(w.agl) * GLIDE):
		intent = "making a forced landing"
	return {"nature": nature, "intent": intent, "opt_fuel": " FUEL" if fuel and id == "mayday" else "", "opt_rest": AtcTrouble.rest_text(w),
		"where": "runway %s" % w.rwy if bool(w.on_runway) else str(w.where)}


static func _unheard(c: AtcController, w: Dictionary, at: float) -> void:
	var f := AtcFacilities.facility_for(w, "tower") if str(w.get("ctl", "")) == "published" else {"mhz": -1.0, "name": ""}
	if float(f.mhz) > 0.0:
		c.system("no_reply", w, at, {"fac2": f.name, "freq2": f.mhz})
	else:
		c.system("emergency_unheard", w, at)


static func _cancel_call(c: AtcController, w: Dictionary, now: float) -> void:
	var was := str(c.s.emergency)
	var u := unit(w)
	var sl := c.slots(w, {"fac": u.name if u.role != "" else "%s traffic" % w.apt_name})
	var t := c.say("pilot", "cancel_mayday" if was == "mayday" else "cancel_pan", "*", sl, now)
	if u.role == "":
		c.s.emergency = ""
		c.rev += 1
		return
	var back := str(w.xpdr) == "7700"
	sl.opt_sq = ", squawk %s" % c.s.squawk if back else ""
	var tr := c.reply_time(t)
	var then := func():
		c.s.emergency = ""
		if back and c.assist:
			_set_code(c, str(c.s.squawk), w, tr)
	c.say("controller", "emergency_cancelled", u.role, sl, tr, then)
	if was == "mayday":
		c.say("controller", "distress_ended", u.role, sl, tr + 1.5)


## The answer to "confirm squawk": said once, and nothing more is asked.
static func _affirm(c: AtcController, w: Dictionary, now: float) -> void:
	c.set_flag("sq_affirm")
	var u := unit(w)
	var sl := c.slots(w, {"fac": u.name})
	var t := c.say("pilot", "affirm", "*", sl, now)
	if u.role != "":
		c.say("controller", "roger", u.role, sl, c.reply_time(t))


# ---- what the controller does unasked ----

## A line from the unit COM1 is on (not tied to a service: an aircraft in distress stays on its frequency).
static func tell(m: AtcMonitor, key: String, w: Dictionary, now: float, extra := {}, then := Callable()) -> bool:
	var u := unit(w)
	if m.silent or u.role == "" or not bool(w.com1_ok) or not m.controlled(w):
		return false
	var x := extra.duplicate()
	x.fac = u.name
	var c := m.c
	var sl := c.slots(w, x)
	c.say("controller", key, u.role, sl, now + AtcMonitor.CALL_GAP, then, true)
	if c.phr.has("readback", key, c.profile):
		c.say("readback", key, "*", sl, now + AtcMonitor.CALL_GAP + c.readback_gap)
	return true


## In the air in distress: cleared to land as soon as the runway is near and free, on whatever unit it talks to.
## True = the normal approach calls (report final, handover to the tower) are not made.
static func air_step(m: AtcMonitor, w: Dictionary, now: float) -> bool:
	var c := m.c
	if not distress(c):
		return false
	var a: Dictionary = w.appr
	if not c.s.cleared_land and not c.flag("emg_land") and bool(w.rwy_free) and not a.is_empty() and float(a.along) > -LAND_M:
		var rwy := AtcReplies.arrival_runway(c, w)
		var then := func():
			c.s.cleared_land = true
			c.s.runway = rwy
			c.set_state("final")
		if tell(m, "land_clear", w, now, {"rwy": rwy}, then):
			c.set_flag("emg_land")
	return true


## Down and slow: no "contact Ground", help is coming. True = said (or nobody to say it).
static func after_landing(m: AtcMonitor, w: Dictionary, now: float) -> bool:
	if not distress(m.c):
		return false
	tell(m, "landed_emergency", w, now)
	return true


## Parked: the emergency is over.
static func parked(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	if c.s.emergency == "mayday":
		tell(m, "distress_ended", w, now)
	if declared(c):
		c.s.emergency = ""
	c.clear_flag("emg_land")
