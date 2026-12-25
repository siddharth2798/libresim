extends RefCounted
## E2E: the effect of each failure only the turboprop has (systems/failure_catalog.gd OPTIONAL), one at a time in the air.
## Called by sc_systems.gd failures().

const IDS := ["flameout", "chip_detector", "oil_pressure", "itt_hot", "prop_governor_fine", "prop_governor_coarse",
	"fuel_valve_left", "fuel_valve_right", "starter", "standby_alt", "ahrs", "ap"]


## Fails `id`, looks for its effect, repairs it: [seen, what was measured].
static func try_failure(r, fm: Node, id: String) -> Array:
	var res: Array = await _with_ap(r, fm, id) if id in ["ahrs", "ap"] else await _standby(r, fm) if id == "standby_alt" else await _plain(r, fm, id)
	fm.repair(id)
	if id == "flameout":  # dead until relit: start it again for the failures after it
		for u in r.f.get_node("Fdm").fdm.units:
			u.warm_start(true)
	await r.wait(6.0 if id.begins_with("prop_") else 2.0)
	return res


static func _plain(r, fm: Node, id: String) -> Array:
	var prop: String = {"flameout": "engine/ng_pct", "oil_pressure": "engine/oil_press_pa", "itt_hot": "engine/itt_k",
		"prop_governor_fine": "engine/rpm", "prop_governor_coarse": "engine/rpm"}.get(id, "")
	var a: float = r.p(prop) if prop != "" else 0.0
	fm.fail_now(id)
	await r.wait(8.0 if prop != "" else 1.5)
	var b: float = r.p(prop) if prop != "" else 0.0
	var det := "%s %.0f -> %.0f" % [prop, a, b]
	match id:
		"flameout": return [b < a * 0.8, det]
		"oil_pressure": return [b < a * 0.5, det]
		"itt_hot": return [b > a + 50.0, det]
		"prop_governor_fine": return [b > a + 10.0, det]
		"prop_governor_coarse": return [b < a - 10.0, det]
		"chip_detector":
			var notes := r.get_tree().get_first_node_in_group("notifications") as Notifications
			return [notes != null and notes.has("fail:chip_detector"), "caution card shown=%s" % (notes != null and notes.has("fail:chip_detector"))]
		"starter": return [not bool(r.p("systems/electrical/starter_ok", true)), "starter_ok=%s" % r.p("systems/electrical/starter_ok", true)]
	var feed: Array = r.p("fuel/feed", [])  # fuel_valve_*: that wing feeds nothing, the other all
	var i := 0 if id.ends_with("left") else 1
	return [feed.size() >= 2 and float(feed[i]) == 0.0 and float(feed[1 - i]) > 0.9, "fuel/feed %s" % [feed]]


## With the main generator gone the standby alternator carries load; without it the battery gives more.
static func _standby(r, fm: Node) -> Array:
	Props.set_v("controls/electrical/standby_alt", true)
	fm.fail_now("alternator")
	await r.wait(3.0)
	var a: float = r.p("systems/electrical/battery_amps")
	fm.fail_now("standby_alt")
	await r.wait(3.0)
	var b: float = r.p("systems/electrical/battery_amps")
	fm.repair("alternator")
	return [b < a - 5.0, "generator off: battery %.1f A, standby alternator off too: %.1f A" % [a, b]]


## The autopilot flies, drops out at the failure and cannot be engaged again.
static func _with_ap(r, fm: Node, id: String) -> Array:
	r.pilot.active = false
	Props.set_v("controls/pitch", 0.0)
	Props.set_v("controls/roll", 0.0)
	_press_ap(r)
	await r.wait(1.0)
	var on: bool = r.p("ap/ap1", false)
	fm.fail_now(id)
	await r.wait(1.0)
	var off: bool = not r.p("ap/ap1", false)
	_press_ap(r)
	await r.wait(1.0)
	var refused: bool = not r.p("ap/ap1", false)
	r.pilot.active = true
	return [on and off and refused, "engaged %s, dropped out %s, refused %s" % [on, off, refused]]


static func _press_ap(r) -> void:
	Props.set_v("controls/afcs/ap", int(r.p("controls/afcs/ap", 0)) + 1)
