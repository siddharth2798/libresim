class_name TrafficPlan
extends RefCounted
## Decides whether an airport gets circuit traffic and prepares it (pure, called once per airport and runway change):
## which runway, the circuit, and the taxi lines between the general aviation stands and the runway. No traffic at
## heliports, at large airports (airliner fields have no light aircraft circuit), where a runway is one-way (Leh), on
## runways under 700 m, where high ground lies under the left-hand circuit, or in weather below VFR circuit limits.

const TYPES := ["medium_airport", "small_airport"]
const MIN_RUNWAY := 700.0
const MIN_CEILING_FT := 1500.0  # above the field, and 5 km: the VFR limits of a control zone (AIP ENR 1.2)
const MIN_VIS := 5000.0
const MAX_WIND_KT := 25.0
const MAX_CROSS_KT := 15.0
const HOURS := [5.0, 22.0]      # local time: after dark only in the evening (training flights at a lit aerodrome)
const CLEARANCE := 150.0        # m between the ground and the circuit
const HOLD_M := 45.0            # holding point: beyond the runway edge
const STANDS := 2               # stands (and taxi lines) prepared at most
const TRIES := 12               # runway nodes tried for a way on and off
const CHECK_M := 300.0          # spacing of the ground check
const EXIT_X := 600.0           # first runway exit a landing aircraft can take


static func type_ok(type: String) -> bool:
	return type in TYPES


## `w` as AtcWorld.snapshot() makes it (cloud, visibility, wind, field height).
static func weather_ok(w: Dictionary) -> bool:
	var ceiling := AtcAerodrome.cloud_height_ft(w) if float(w.cloud_cover) > 0.5 else 1e9
	return ceiling >= MIN_CEILING_FT and float(w.vis) >= MIN_VIS and float(w.wind_kt) <= MAX_WIND_KT


static func hours_ok(time_h: float) -> bool:
	return time_h >= HOURS[0] and time_h < HOURS[1]


## The runway record and end that `ident` names at `icao`, if traffic can use it both ways round (land and take off).
static func pick_end(runways: Array, icao: String, ident: String) -> Dictionary:
	for r in runways:
		if r.airport != icao or float(r.length) < MIN_RUNWAY:
			continue
		for e in r.ends:
			if str(e.ident) == ident and AtcAerodrome.runway_allowed(icao, "land", ident) and AtcAerodrome.runway_allowed(icao, "takeoff", ident) \
					and bool(e.get("takeoff", true)) and bool(e.get("land", true)):
				return {"r": r, "e": e}
	return {}


static func cross_ok(e: Dictionary, wind_dir: float, wind_kt: float) -> bool:
	var head := GroundChoice.headwind_true(e, wind_dir, wind_kt)
	return head > -3.0 and sqrt(maxf(wind_kt * wind_kt - head * head, 0.0)) <= MAX_CROSS_KT


## World (east, north) <-> the runway frame of end e. World numbers stay 64-bit floats (Vector2 is 32-bit).
static func to_frame(e: Dictionary, east: float, north: float) -> Vector2:
	var h := deg_to_rad(float(e.heading_true))
	var de := east - float(e.x)
	var dn := north - float(e.y)
	return Vector2(de * sin(h) + dn * cos(h), -de * cos(h) + dn * sin(h))


## Does the circuit clear the ground? `height` is height(x, y) above the field level in the runway frame.
static func clear_of_ground(p: CircuitPath, height: Callable) -> bool:
	var s := p.s_cross
	while s < p.s_final:
		if not clear_at(p, s, height):
			return false
		s += CHECK_M
	return true


## One point of that check: the game takes one a tick, since a height tile is read from disk the first time.
static func clear_at(p: CircuitPath, s: float, height: Callable) -> bool:
	p.at(s)
	return float(height.call(p.x, p.y)) <= p.approach_height(s, 0.0) - CLEARANCE * (1.0 if s < p.s_base else 0.4)


## Taxi lines of up to STANDS general aviation stands, nearest the runway first, each {out, enter, back, th} in the runway
## frame. `avoid` = frame points to keep 45 m from (the player's stand). [] = no usable taxi graph: circuits only.
static func ground_lines(a: Dictionary, r: Dictionary, e: Dictionary, avoid: Array) -> Array:
	var taxi: Dictionary = a.get("taxi", {})
	if taxi.get("nodes", {}).is_empty():
		return []
	var half := maxf(float(r.width), 20.0) * 0.5
	var run := float(r.length)
	var cands := []
	for st in GroundChoice.offered(a.get("stands", []), "ga"):
		var at := to_frame(e, float(st.x), float(st.y))
		if st.get("jetbridge", false) or absf(at.y) < half + HOLD_M or avoid.any(func(q): return at.distance_to(q) < 45.0):
			continue
		cands.append([at.length(), st, at])
	cands.sort_custom(func(m, n): return m[0] < n[0])
	var exits := []
	var entries := []  # taxi nodes on the runway, nearest the threshold first (the graph may be in several pieces)
	for id in taxi.nodes:
		var q := to_frame(e, float(taxi.nodes[id][0]), float(taxi.nodes[id][1]))
		if absf(q.y) < half + 60.0 and q.x > EXIT_X and q.x < run + 50.0:
			exits.append([q.x, taxi.nodes[id]])
		if absf(q.y) < half and q.x > -50.0 and q.x < run + 50.0:
			entries.append([q.x, taxi.nodes[id]])
	exits.sort_custom(func(m, n): return m[0] < n[0])
	entries.sort_custom(func(m, n): return m[0] < n[0])
	var out := []
	for c in cands.slice(0, 6):
		if out.size() >= STANDS:
			break
		if out.any(func(o): return (o.out as PackedVector2Array)[0].distance_to(c[2]) < 20.0):
			continue
		var line := {}
		for x in entries.slice(0, TRIES):
			line = _depart(taxi, e, c[1], c[2], Vector2(x[1][0], x[1][1]), half, run)
			if not line.is_empty():
				break
		if line.is_empty():
			continue
		line.back = _arrive(taxi, e, c[1], c[2], exits, half)
		if line.back.is_empty():
			line.back = _same_way(line.out, line.enter, run)
		line.th = deg_to_rad(float(e.heading_true) - float(c[1].heading_deg))
		out.append(line)
	return out


static func _route(taxi: Dictionary, e: Dictionary, from: Vector2, to: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for q in TaxiRoute.find(taxi, from, to).get("path", []):
		pts.append(to_frame(e, q.x, q.y))
	return pts


static func _depart(taxi: Dictionary, e: Dictionary, st: Dictionary, at: Vector2, to: Vector2, half: float, run: float) -> Dictionary:
	var pts := _route(taxi, e, Vector2(st.x, st.y), to)
	if pts.size() < 2:
		return {}
	var line := PackedVector2Array([at])
	var edge := half + HOLD_M
	for i in pts.size():
		var a := line[line.size() - 1]
		var b := pts[i]
		if absf(b.y) < edge and b.x > -edge and b.x < run + edge:  # the runway strip begins here: the holding point
			if absf(a.y) <= edge or signf(a.y) != signf(b.y) and absf(b.y) > 1.0:
				return {}
			var hold := a.lerp(b, (absf(a.y) - edge) / maxf(absf(a.y) - absf(b.y), 0.1))
			var x := clampf(b.x, 15.0, run - 15.0)
			if absf(hold.x - x) > 250.0:
				return {}
			line.append(hold)
			if run - x >= MIN_RUNWAY:
				return {"out": line, "enter": PackedVector2Array([hold, Vector2(x, 0.0), Vector2(x + 25.0, 0.0)])}
			var y := 5.0 * signf(hold.y)  # no taxiway near the threshold: backtrack on the runway and turn round there
			return {"out": line, "enter": PackedVector2Array([hold, Vector2(x, y), Vector2(60.0, y), Vector2(25.0, 0.0)])}
		line.append(b)
	return {}


## No taxiway further on leads home: turn round on the runway (5 m radius) and leave it where the way out enters it.
static func _same_way(out: PackedVector2Array, enter: PackedVector2Array, run: float) -> PackedVector2Array:
	var x := enter[1].x
	var side := signf(enter[0].y)
	var back := PackedVector2Array([Vector2(maxf(x, EXIT_X), 0.0)])
	if x < EXIT_X:
		var turn := minf(EXIT_X + 100.0, run - 40.0)
		back[0].x = turn
		for q in [Vector2(3.5, 1.5), Vector2(5.0, 5.0), Vector2(3.5, 8.5), Vector2(0.0, 10.0)]:
			back.append(Vector2(turn + q.x, q.y * side))
		back.append(Vector2(x, 6.0 * side))
	for i in range(out.size() - 1, -1, -1):
		back.append(out[i])
	return back


static func _arrive(taxi: Dictionary, e: Dictionary, st: Dictionary, at: Vector2, exits: Array, half: float) -> PackedVector2Array:
	for x in exits.slice(0, TRIES):
		var pts := _route(taxi, e, Vector2(x[1][0], x[1][1]), Vector2(st.x, st.y))
		var line := PackedVector2Array([Vector2(x[0], 0.0)])
		var ok := pts.size() >= 2 and pts[0].distance_to(to_frame(e, x[1][0], x[1][1])) < 30.0  # else the node has no taxiway
		var off := false
		for q in pts:
			off = off or absf(q.y) > half + HOLD_M
			if off and absf(q.y) < half + 10.0 or signf(q.y) != signf(at.y) and absf(q.y) > half:
				ok = false  # it would cross the runway again
				break
			if q.distance_to(line[line.size() - 1]) > 1.0:
				line.append(q)
		if ok:
			line.append(at)
			return line
	return PackedVector2Array()
