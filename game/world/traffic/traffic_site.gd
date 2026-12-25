class_name TrafficSite
extends RefCounted
## The airport the circuit traffic is at: the runway end in use, the runway frame (CircuitPath) placed in the world with
## 64-bit numbers (a Vector2 near 1e6 m is off by 6 cm), the ground height, and the preparation done over many ticks: the
## taxi lines on a worker thread, the ground under the circuit one point a tick (a height tile is read from disk once).

var icao := ""
var end := {}                # runways.json end in use
var field := TrafficField.new()
var lines: Array = []        # TrafficPlan.ground_lines
var level := 0.0             # height of the touchdown zone, m
var hdg := 0.0               # grid heading, rad
var _terrain: TerrainQuadtree
var _sin := 0.0
var _cos := 1.0
var _task := -1
var _out := 0.0              # m along the ways in and out checked
var _check := 0.0            # s of the ground check, INF = done


## Start preparing. pick = TrafficPlan.pick_end; ops = airport_ops.json's airport; here = the player (world).
func open(apt: String, pick: Dictionary, ops: Dictionary, here: Vector2, terrain: TerrainQuadtree) -> void:
	icao = apt
	end = pick.e
	_terrain = terrain
	hdg = deg_to_rad(float(end.heading_true))
	_sin = sin(hdg)
	_cos = cos(hdg)
	level = height(CircuitPath.TOUCH_X, 0.0)
	field.path = CircuitPath.new(float(pick.r.length))
	field.ident = str(end.ident)
	field.half_w = maxf(float(pick.r.width), 20.0) * 0.5
	field.height = Callable(self, "height")
	_check = field.path.s_cross
	var avoid := [TrafficPlan.to_frame(end, here.x, here.y)]
	_task = WorkerThreadPool.add_task(func(): lines = TrafficPlan.ground_lines(ops, pick.r, pick.e, avoid), false, "circuit traffic taxi lines")


## One tick of the preparation. False = high ground under the circuit: no traffic at this runway.
func prepare() -> bool:
	if _check < INF:
		if not TrafficPlan.clear_at(field.path, _check, height):
			return false
		_check += TrafficPlan.CHECK_M
		if _check >= field.path.s_final:
			_check = INF
			_out = 0.0
	elif _out < CircuitPath.JOIN_M * 2.0:  # the ways in (abeam) and out (along downwind): how high must they be
		var p := field.path
		var in_ := _out < CircuitPath.JOIN_M
		p.join(_out)
		var g := height(p.x, p.y) if in_ else height(CircuitPath.BASE_X - (_out - CircuitPath.JOIN_M), CircuitPath.ABEAM)
		field.out_up = maxf(field.out_up, g + 200.0)
		_out += 500.0
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_wait()
	return true


func ready() -> bool:
	return _check == INF and _out >= CircuitPath.JOIN_M * 2.0 and _task < 0


## Must be called before the last reference goes (the height callable and the worker refer to this object).
func close() -> void:
	_wait()
	field.height = Callable()


func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func east(x: float, y: float) -> float:
	return float(end.x) + x * _sin - y * _cos


func north(x: float, y: float) -> float:
	return float(end.y) + x * _cos + y * _sin


## Ground height above the touchdown zone, in the runway frame.
func height(x: float, y: float) -> float:
	return _terrain.height_at(east(x, y), north(x, y)) - level if _terrain != null else 0.0


## The wind now favours another runway by more than a light tailwind on ours.
func other_runway(w: Dictionary) -> bool:
	return str(w.rwy) != field.ident and GroundChoice.headwind_true(end, float(w.wind_dir), float(w.wind_kt)) < -2.0


func cross_ok(w: Dictionary) -> bool:
	return TrafficPlan.cross_ok(end, float(w.wind_dir), float(w.wind_kt))


## Tell the field where the player is.
func see_player(p: Vector3) -> void:
	var f := field
	f.on = true
	var at := TrafficPlan.to_frame(end, p.x, p.y)
	f.p_x = at.x
	f.p_y = at.y
	f.p_wow = Props.get_b("fdm/wow", true)
	f.p_up = Props.get_f("fdm/agl_m") if f.p_wow else p.z - level
	f.p_th = wrapf(hdg - Props.get_f("fdm/heading_rad"), -PI, PI)
	f.p_gs = Props.get_f("fdm/groundspeed_mps")
	f.p_half = float(GroundParams.ground().across_m)
	f.p_claim = Props.get_b("atc/lineup_ok") or Props.get_b("atc/cleared_takeoff")
	f.emergency = str(Props.get_v("atc/emergency", "")) in ["mayday", "pan", "7700", "7600"]


## /traffic/list: what the radio knows of the traffic, nearest to landing first.
func listing() -> Array:
	var out := []
	for a in field.agents:
		if a.phase != "parked":
			out.append({"id": a.id, "type": "Cessna", "leg": a.path_leg(field), "eta": a.eta(field.path),
				"pos": Vector2(east(a.x, a.y), north(a.x, a.y)), "up": level + a.up, "rwy": field.ident, "apt": icao})
	out.sort_custom(func(m, n): return m.eta < n.eta)
	return out
