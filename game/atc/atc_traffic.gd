class_name AtcTraffic
extends RefCounted
## What the tower does with the circuit traffic (world/traffic/, /traffic/list in the world snapshot as w.traffic): hold short
## for one on final, "line up and wait" behind one that is landing or taking off, the landing number, "continue approach", a
## go-around when the runway is still occupied, and traffic information. No traffic in the list = nothing changes.

const FINAL_S := 60.0     # s: one this close to landing keeps the player off the runway
const NEAR_M := 3000.0    # traffic information within this, and NEAR_UP of height
const NEAR_UP := 300.0
const AGAIN_S := 120.0    # s before the same aircraft is mentioned again
const WHERE := {"upwind": "on upwind", "crosswind": "on crosswind", "downwind": "on downwind", "base": "on base", "final": "on final",
	"lineup": "on the runway", "takeoff": "departing", "rollout": "on the runway", "join": "joining downwind",
	"leave": "leaving the circuit"}

var _told := {}  # aircraft id -> time of the last traffic information


## The traffic at this airport: [{id, type, leg, eta, pos, up, rwy, apt}], next to land first.
static func here(apt: String) -> Array:
	var l: Array = Props.get_v("traffic/list", [])
	return l.filter(func(e): return str(e.apt) == apt)


static func text(e: Dictionary) -> String:
	return "another aircraft on the runway" if e.is_empty() else "%s %s" % [e.type, WHERE.get(str(e.leg), "on the ground")]


## The one on the runway, {} when none is known.
static func occupier(w: Dictionary) -> Dictionary:
	for e in w.get("traffic", []):
		if str(e.leg) in ["lineup", "takeoff", "rollout"]:
			return e
	return {}


## The one the player must wait for before lining up: on short final, or itself lining up. Behind one that lands or takes
## off the answer is "line up and wait".
static func hold_for(w: Dictionary, rwy: String) -> Dictionary:
	for e in w.get("traffic", []):
		if str(e.rwy) == rwy and (float(e.eta) < FINAL_S or str(e.leg) == "lineup"):
			return e
	return {}


## Seconds to the player's own landing: along the approach, else to the airport and round half a circuit.
static func own_eta(w: Dictionary) -> float:
	var v := maxf(float(w.get("gs", 0.0)), 25.0)
	var a: Dictionary = w.get("appr", {})
	if not a.is_empty():
		return maxf(-float(a.along), 0.0) / v
	return float(w.get("apt_dist", 1e9)) / v + 90.0


## Those that land before the player, the last of them (the one to follow) at the end.
static func ahead(w: Dictionary, rwy: String) -> Array:
	var own := own_eta(w)
	return w.get("traffic", []).filter(func(e): return str(e.rwy) == rwy and float(e.eta) < own)


## ", number 2, traffic, Cessna on downwind" for the joining instruction, "" when the player is number one.
static func seq_text(w: Dictionary, rwy: String) -> String:
	var l := ahead(w, rwy)
	return "" if l.is_empty() else ", number %d, traffic, %s" % [l.size() + 1, text(l[-1])]


## "2 o'clock, 1 mile" from the player's nose.
static func clock_text(w: Dictionary, e: Dictionary) -> String:
	var d: Vector2 = Vector2(e.pos) - Vector2(w.pos)
	var h := posmod(int(round((rad_to_deg(atan2(d.x, d.y)) - float(w.hdg)) / 30.0)), 12)
	var n := maxi(int(round(d.length() / 1852.0)), 1)
	return "%d o'clock, %d mile%s" % [12 if h == 0 else h, n, "" if n == 1 else "s"]


# ---- unprompted calls, for the monitor (`m`) ----

## At the holding point after "hold short": line up once the arrival is past.
static func at_hold(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	var rwy := c.runway_for(w)
	if c.flag("st_wait_lineup") and hold_for(w, rwy).is_empty() and m._tell("tower", "lineup", w, now, {"rwy": rwy}, func(): c.s.lineup_ok = true):
		c.clear_flag("st_wait_lineup")


## On final without a clearance: cleared to land when the runway is free and nobody is ahead; sent around when it is still
## occupied at 200 ft.
static func on_final(m: AtcMonitor, w: Dictionary, now: float) -> void:
	var c := m.c
	var rwy := c.runway_for(w)
	if bool(w.rwy_free) and ahead(w, rwy).is_empty():
		if m._tell("tower", "land_clear", w, now, {"rwy": rwy}, func(): c.s.cleared_land = true):
			c.clear_flag("land_wait")
	elif not bool(w.rwy_free) and float(w.agl) < AtcMonitor.GO_AGL_M and float(w.vs) < -0.3:
		var then := func():
			c.set_state("inbound")
			c.set_flag("st_rf")  # the instruction already says what to report
		if m._tell("tower", "go_around", w, now, {"rwy": rwy}, then):
			c.clear_flag("land_wait")
			c.set_flag("adv_land")  # the tower has said it: no advisory on top


## Traffic information, once per aircraft every two minutes. Not while distress traffic has the frequency.
func watch(m: AtcMonitor, w: Dictionary, now: float) -> void:
	if bool(w.wow) or not str(m.c.s.state) in ["departed", "enroute", "inbound", "final"] or AtcEmergency.distress(m.c):
		return
	for e in w.get("traffic", []):
		if not str(e.leg) in ["upwind", "crosswind", "downwind", "base", "final"] or now - float(_told.get(e.id, -1e9)) < AGAIN_S:
			continue
		if Vector2(e.pos).distance_to(w.pos) < NEAR_M and absf(float(e.up) - float(w.up)) < NEAR_UP:
			if m._tell("tower", "traffic_info", w, now, {"clock": clock_text(w, e), "traffic": text(e)}):
				_told[e.id] = now
			return
