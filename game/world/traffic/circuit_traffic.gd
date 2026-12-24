class_name CircuitTraffic
extends Node3D
## A few light aircraft in the circuit and on the ground of the airport the player is at (ATC A2, docs/ATC.md "Traffic").
## Feeds the logic (TrafficSite, TrafficField), spawns and frees out of sight, draws (TrafficModel), and publishes:
##   atc/rwy_busy   traffic is on the runway in use
##   traffic/list   [{id, type, leg, eta, pos, up, rwy, apt}], nearest to landing first
## Never in a lesson or a challenge; frozen while paused; hidden in a replay; not saved: after a load or a reset (a jump) it
## starts afresh. Option: UserOptions ai_traffic. Everything is loaded in the background.

const TICK_HZ := 30.0
const CAPS := {"low": 1, "medium": 2, "high": 3, "ultra": 4, "max": 4}
const NEAR := 12000.0    # m: traffic for the nearest airport within this; dropped beyond FAR
const FAR := 15600.0
const JUMP := 1500.0     # m between two ticks: a loaded flight, a reset
const SEEN_AIR := 2500.0 # spawned farther than this from the camera, or out of its view
const SEEN_GROUND := 1200.0
const HIGHEST := 1200.0  # m above the field: higher ground around it, nobody joins from outside
const GONE := 7000.0     # a leaving aircraft is freed at this distance (its body stops being drawn at 4 to 6 km)

var site: TrafficSite      # null = no traffic here
var env := {}
var terrain: TerrainQuadtree
var _tick := TickRate.new(TICK_HZ)
var _models := {}        # agent id -> TrafficModel
var _refused := ""       # airport and runway that cannot have traffic
var _w := {}             # last world snapshot (1 Hz)
var _slow := 0.0
var _pub := 0.0
var _since := 0.0
var _t := 0.0
var _n := 0
var _night := 0.0
var _last := Vector2(INF, INF)
var _asked := false      # the model is loading
var _scene: PackedScene


## flight.gd calls this once the aircraft is placed.
static func add(flight: Node) -> void:
	if Session.training != "" or TrafficModel.path() == "":
		return
	var nav: Node = flight.get_node("Avionics/Nav")
	var ab: AirportBuilder = flight.get_node("Airports")
	if ab.data == null or nav.db == null:
		return
	var n := CircuitTraffic.new()
	n.name = "CircuitTraffic"
	n.terrain = flight.get_node("Terrain")
	n.env = AtcWorld.make_env(nav.db.airports, nav.db.coms, ab.data.runways, flight.get_node("AirportOps").data, nav.db.ils)
	flight.add_child(n)


static func cap() -> int:
	return int(CAPS.get(Graphics.preset, 2)) if bool(UserOptions.get_v("ai_traffic")) and Session.training == "" else 0


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h > 0.0 and not SimHold.active():
		update(h)


func update(h: float) -> void:
	_t += h
	_since = 0.0
	var p: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
	var here := Vector2(p.x, p.y)
	if here.distance_to(_last) > JUMP:
		clear()
	_last = here
	_slow -= h
	if _slow <= 0.0:
		_slow = 1.0
		_look(here)
	if site != null and not site.ready() and not site.prepare():
		var key := site.icao + site.field.ident
		clear()
		_refused = key
	if site != null:
		site.see_player(p)
		site.field.step(h)
	_pub -= h
	if _pub <= 0.0:
		_pub = 0.25
		_publish()


## Drop all traffic at once (a jump, the option, out of range).
func clear() -> void:
	for id in _models:
		_models[id].queue_free()
	_models.clear()
	if site != null:
		site.close()
		site = null
	_refused = ""


func _exit_tree() -> void:
	clear()
	_publish()  # nothing left behind for the next flight, which may be a lesson
	if _asked and _scene == null:
		ResourceLoader.load_threaded_get(TrafficModel.path())  # hands the unfinished request back


# ---- once a second ----

func _look(here: Vector2) -> void:
	if cap() <= 0:
		if site != null:
			clear()
		return
	var ap := AtcWorld.nearest_airport(env, here, FAR if site != null else NEAR)
	if ap.is_empty():
		if site != null:
			clear()
		return
	if site == null and not TrafficPlan.type_ok(str(ap.type)):
		return
	_w = AtcWorld.snapshot(env, 0.0)
	_night = LightLogic.night_factor(Props.get_f("environment/sun_elev_deg", 30.0))
	if site == null:
		_open_site(str(ap.icao), here)
		return
	var f := site.field
	f.closed = str(ap.icao) != site.icao or not _open() or not site.cross_ok(_w) or site.other_runway(_w)
	_retire()
	if f.closed and f.agents.is_empty():
		clear()
	elif site.ready() and not f.closed and not f.emergency and f.agents.size() < cap() and _model_ready():
		_spawn()


## Weather and time of day.
func _open() -> bool:
	return TrafficPlan.weather_ok(_w) and TrafficPlan.hours_ok(float(_w.time_h))


func _open_site(icao: String, here: Vector2) -> void:
	var key := icao + str(_w.rwy)
	if key == _refused or str(_w.apt) != icao or not _open():
		return
	var pick := TrafficPlan.pick_end(env.runways, icao, str(_w.rwy))
	if pick.is_empty() or not TrafficPlan.cross_ok(pick.e, float(_w.wind_dir), float(_w.wind_kt)):
		_refused = key
		return
	site = TrafficSite.new()
	site.open(icao, pick, env.ops.get(icao, {}), here, terrain)
	if not _asked:
		_asked = ResourceLoader.load_threaded_request(TrafficModel.path()) == OK


func _model_ready() -> bool:
	if _scene == null and _asked:
		var st := ResourceLoader.load_threaded_get_status(TrafficModel.path())
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_scene = ResourceLoader.load_threaded_get(TrafficModel.path())
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_asked = false
	return _scene != null


# ---- aircraft come and go out of sight ----

func _spawn() -> void:
	var on_ground := site.field.agents.filter(func(b): return not b.airborne()).size()
	var a := TrafficAgent.new()
	a.id = _n + 1
	if not (on_ground < cap() / 2 and _park(a)) and not _join(a):
		return  # nowhere out of sight just now
	_n += 1
	a.keep()
	site.field.agents.append(a)
	var m := TrafficModel.new()
	add_child(m)
	m.build(_scene)
	_models[a.id] = m
	_draw(a, m, 1.0)


## A parked one, that starts to taxi after a while.
func _park(a: TrafficAgent) -> bool:
	for l in site.lines:
		var at: Vector2 = l.out[0]
		if site.field.agents.any(func(b): return b.out == l.out) or at.distance_to(Vector2(site.field.p_x, site.field.p_y)) < 45.0 or not _hidden(at.x, at.y, SEEN_GROUND):
			continue
		_take(a, l)
		a.th = a.stand_th
		a.x = at.x
		a.y = at.y
		a.up = site.height(at.x, at.y)
		a.timer = 15.0 + float(_n % 3) * 20.0
		a.laps = 2 + _n % 2
		return true
	return false


## One already in the circuit, on the crosswind or downwind leg; it lands and parks where there is a free taxi line.
func _join(a: TrafficAgent) -> bool:
	var p := site.field.path
	for k in 6:
		var s := lerpf(p.s_cross + 200.0, p.s_base - 700.0, float((k + _n) % 6) / 5.0)
		p.at(s)
		if not _hidden(p.x, p.y, SEEN_AIR) or not site.field.gap_at(s):
			continue
		if site.field.on and not site.field.p_wow and Vector2(p.x - site.field.p_x, p.y - site.field.p_y).length() < SEEN_AIR:
			continue
		a.phase = "circuit"
		a.s = s
		a.x = p.x
		a.y = p.y
		a.th = wrapf(p.th, -PI, PI)
		a.up = minf(CircuitPath.HEIGHT, p.approach_height(s, 0.0))
		a.v = 42.0
		_home(a)
		return true
	if site.field.out_up > HIGHEST or site.field.agents.any(func(b): return b.phase == "join"):
		return false
	p.join(0.0)  # the whole circuit is in view: one comes in from outside
	if not _hidden(p.x, p.y, SEEN_AIR):
		return false
	a.phase = "join"
	a.x = p.x
	a.y = p.y
	a.th = p.th
	a.up = site.field.out_up
	a.v = 42.0
	_home(a)
	return true


## Where it will stop after its circuits: a free taxi line, or nowhere (then it flies away).
func _home(a: TrafficAgent) -> void:
	a.laps = 2 + _n % 3
	for l in site.lines:
		if not site.field.agents.any(func(b): return b.out == l.out):
			_take(a, l)
			return


func _take(a: TrafficAgent, l: Dictionary) -> void:
	a.out = l.out
	a.enter = l.enter
	a.back = l.back
	a.stand_th = float(l.th)


func _retire() -> void:
	for a in site.field.agents.duplicate():
		var gone: bool = a.phase == "leave" and _hidden(a.x, a.y, GONE, false)
		if gone or (site.field.closed and not a.airborne() and a.phase != "rollout" and _hidden(a.x, a.y, SEEN_GROUND)):
			site.field.agents.erase(a)
			_models[a.id].queue_free()
			_models.erase(a.id)


## Farther than `m` from the camera, or (when `behind` counts) outside its view, or the loading film covers everything.
func _hidden(x: float, y: float, m: float, behind := true) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or BusyOverlay.root_veil(get_tree()) != null:
		return true
	var at := FloatingOrigin.to_render_d(site.east(x, y), site.north(x, y), site.level)
	var d := at.distance_to(cam.global_position)
	return d > m or behind and d > 150.0 and not cam.is_position_in_frustum(at)


# ---- the player, the radio, drawing ----

func _publish() -> void:
	var busy := site != null and site.field.busy()
	if Props.get_b("atc/rwy_busy") != busy:
		Props.set_v("atc/rwy_busy", busy)
	var out := site.listing() if site != null else []
	if not out.is_empty() or Props.get_v("traffic/list", []) != []:
		Props.set_v("traffic/list", out)


func _process(dt: float) -> void:
	if site == null:
		return
	visible = not Props.get_b("replay/active")
	if not visible:
		return
	var held := SimHold.active()  # placed all the same: the origin may shift under a moving camera
	_since += 0.0 if held else dt
	var k := minf(_since * TICK_HZ, 1.0)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	for a in site.field.agents:
		var m: TrafficModel = _models[a.id]
		_draw(a, m, k)
		if not held:
			m.animate(dt, _t + _since + a.id * 0.37, eye, a, _night)


func _draw(a: TrafficAgent, m: TrafficModel, k: float) -> void:
	var x := lerpf(a.px, a.x, k)
	var y := lerpf(a.py, a.y, k)
	m.place(site.east(x, y), site.north(x, y), site.level + lerpf(a.pup, a.up, k), site.hdg - lerp_angle(a.pth, a.th, k), a.pitch, a.bank)
