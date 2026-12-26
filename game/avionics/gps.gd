class_name Gps
extends Node
## Simple GPS (Garmin 196 class): direct-to an airport or navaid by ident, plus a modest
## multi-leg route (RoutePlan): the first leg is flown, and the GPS sequences to the next one
## when the aircraft passes within 1 nm of the active waypoint. An arrival fix approached from behind gets a base fix first
## (_base_turn). SID / STAR constraints (controls/gps/constraints) go through FmsConstraints (vnav): the managed climb and
## descent limits, the speed limit, the constraint log and the met / missed state.
## In: Props "controls/gps/target" (active ident), "controls/gps/route_next" (idents after it).
## Out: "avionics/gps/{ident, brg_mag, dist_nm, ete, xtk_nm, valid}".
## Magnetic from the world's grid bearings with the local field (core/mag_field.gd): the bearing at the aircraft, each leg's
## course at the leg's start.

const NM := 1852.0

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var db: NavDatabase
var plan := RoutePlan.new()
var _tick := TickRate.new(TICK_HZ)
var _last_target := ""
var _last_next: Array = []
var _last_rev := 0  # route/rev: a route edited in flight (RouteSetup.update_live) re-reads the waypoint positions
var _tod_key := ""  # cruise|destination once a descent has been commanded
var _based := ""  # the arrival fix a base fix was decided for (_base_turn)
var _checked := ""  # the active waypoint _base_turn last looked at
var vnav := FmsConstraints.new()  # SID / STAR constraints: limits for the managed climb and descent, met / missed
var _cstr_last := {}


func target_position(ident: String) -> Variant:
	return db.position_of(ident)


## Follow Props (set by the map, the session or tests) and sequence the route.
func _sync(p: Vector2) -> void:
	var ident: String = str(Props.get_v("controls/gps/target", ""))
	var next: Array = Props.get_v("controls/gps/route_next", [])
	var rev := int(Props.get_v(RouteSetup.REV_PROP, 0))
	if ident != _last_target or next != _last_next or rev != _last_rev:
		var leg_from := plan.from_pos if ident == _last_target else p  # direct-to: the leg starts here
		plan = RoutePlan.from_idents(ident, next, target_position)
		plan.from_pos = leg_from
		_last_target = ident
		_last_next = next.duplicate()
		_last_rev = rev
	var was := str(plan.active().get("ident", ""))
	if plan.update(p):
		vnav.passed(was, Props.get_v(RouteSetup.CSTR_PROP, {}), Units.m_to_ft(AfInputs.indicated_alt_m()),
			Units.mps_to_kt(Props.get_f("fdm/cas_mps")), float(Props.get_v("mcdu/init/cruise_fl", 0.0)) * 100.0)
		_last_target = plan.active().ident
		_last_next = plan.next_idents()
		Props.set_v("controls/gps/target", _last_target)
		Props.set_v("controls/gps/route_next", _last_next.duplicate())
	_base_turn(p)


## An arrival fix (RunwayWaypoints "F") that has become the active waypoint behind the aircraft's back (a route arriving from the
## far side of the airport): fly a base fix abeam it first (RunwayWaypoints.base_for), so the turn onto the final is about 90 deg
## and LOC captures before the glide slope intercept. Once per arrival fix (a pilot who deletes the base fix keeps it deleted).
func _base_turn(p: Vector2) -> void:
	if plan.is_empty() or db == null:
		return
	var id := str(plan.active().ident)
	if id == _checked:  # decided for this active waypoint already: no parse each tick
		return
	_checked = id
	var kind := str(RunwayWaypoints.parse(id).get("kind", ""))
	if not kind in ["F", "A", "B"]:
		_based = ""  # en route (a new flight, a new arrival): decide again at the next arrival fix
	if id == _based or kind != "F":
		return
	_based = id
	var b := RunwayWaypoints.base_for(id, p, db.airports)
	if b == "" or db.position_of(b) == null:
		return
	Props.set_v("controls/gps/target", b)
	Props.set_v("controls/gps/route_next", [id] + plan.next_idents())
	_sync(p)


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h > 0.0:
		update()


## The GPS solution from the aircraft's position now (30 Hz, TickRate; it holds no integrator).
func update() -> void:
	if db == null:
		return
	var p3: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var p := Vector2(p3.x, p3.y)
	_sync(p)
	var ok := Props.get_b("systems/electrical/avionics_powered", true) and not Props.get_b("failures/gps") and CircuitBreakers.feed("gps")
	Props.set_v("avionics/gps/valid", ok)
	if plan.is_empty() or not ok:
		Props.set_v("avionics/gps/ident", "")
		Props.set_v("avionics/fms/legs", [])
		_profile(p, p3.z, false)
		vnav.update([], {}, 0.0, 0.0, 0.0, "")
		if plan.is_empty():
			vnav.reset()
		return
	var tp: Vector2 = plan.active().pos
	var d: Vector2 = tp - p
	var dist := d.length()
	var gs := maxf(Props.get_f("fdm/groundspeed_mps"), 1.0)
	var from := plan.from_pos
	var leg: Vector2 = (tp - from).normalized() if from.distance_to(tp) > 1.0 else d.normalized()
	Props.set_v("avionics/gps/ident", plan.active().ident)
	Props.set_v("avionics/gps/brg_mag", MagField.mag_from_grid(rad_to_deg(atan2(d.x, d.y)), p))
	Props.set_v("avionics/gps/dist_nm", dist / NM)
	var secs := int(dist / gs)
	Props.set_v("avionics/gps/ete", "%d:%02d" % [secs / 60, secs % 60] if gs > 5.0 else "--")
	Props.set_v("avionics/gps/xtk_nm", ((p - from).cross(leg)) / NM)  # + = right of the leg
	Props.set_v("avionics/gps/valid", true)
	_legs(p)
	var ahead := plan.legs(p)
	var cstr: Dictionary = Props.get_v(RouteSetup.CSTR_PROP, {})
	_profile(p, p3.z, true, FmsConstraints.caps(ahead, cstr) if not cstr.is_empty() else [])
	var phase := str(Props.get_v("avionics/fms/phase", ""))
	if cstr != _cstr_last:  # a new route (a new flight, a refiled plan): a new log
		_cstr_last = cstr.duplicate(true)
		vnav.reset()
	vnav.update(ahead, cstr, Units.m_to_ft(AfInputs.indicated_alt_m()),
		Units.mps_to_kt(Props.get_f("fdm/cas_mps")), float(Props.get_v("mcdu/init/cruise_fl", 0.0)) * 100.0, phase)


## Course and distance of each leg, from the aircraft to the active waypoint and then waypoint to waypoint.
## avionics/fms/legs [{ident, course (deg magnetic), dist_nm}], for the MCDU F-PLN page.
func _legs(p: Vector2) -> void:
	var legs := []
	var a := p
	for w in plan.wps:
		var b: Vector2 = w.pos
		legs.append({"ident": w.ident, "course": MagField.mag_from_grid(RoutePlan.bearing_deg(a, b), a), "dist_nm": a.distance_to(b) / NM})
		a = b
	Props.set_v("avionics/fms/legs", legs)


## Managed vertical: publish the phase, and at top of descent set the FCU altitude once.
func _profile(p: Vector2, alt_m: float, route_ok: bool, caps: Array = []) -> void:
	if not route_ok or not Props.get_b("controls/fcu/vs_managed") or Props.get_b("fdm/wow"):
		_tod_key = ""
		Props.set_v("avionics/fms/phase", "")
		Props.set_v("avionics/fms/tod_nm", -1.0)
		Props.set_v("avionics/fms/to_tod_nm", -1.0)
		return
	var cruise := float(Props.get_v("mcdu/init/cruise_fl", 0.0)) * 100.0
	var dest: Dictionary = plan.wps.back()
	var ident := str(dest.get("ident", ""))
	var ap := db.airport(ident)
	if ap.is_empty():
		var parsed := RunwayWaypoints.parse(ident)
		if not parsed.is_empty():
			ap = db.airport(str(parsed.icao))
	if cruise <= 0.0 or ap.is_empty():
		Props.set_v("avionics/fms/phase", "")
		Props.set_v("avionics/fms/tod_nm", -1.0)
		Props.set_v("avionics/fms/to_tod_nm", -1.0)
		return
	var dist_nm := plan.remaining_m(p) / NM
	var d := VerticalProfile.decide(cruise, Units.m_to_ft(alt_m), dist_nm, Units.m_to_ft(float(ap.get("elev_m", 0.0))),
		str(Props.get_v("avionics/fms/phase", "")), caps)
	Props.set_v("avionics/fms/phase", d.phase)
	Props.set_v("avionics/fms/tod_nm", d.tod_nm)
	Props.set_v("avionics/fms/to_tod_nm", d.to_tod_nm)
	var key := "%d|%s" % [int(cruise), ident]
	if d.descend and _tod_key != key:
		_tod_key = key
		if Props.get_f("controls/fcu/alt_ft") > float(d.approach_ft) + 100.0:
			Props.set_v("controls/fcu/alt_ft", d.approach_ft)
			Props.set_v("controls/fcu/vert_select", "MANAGED")
	elif not d.descend:
		_tod_key = ""
