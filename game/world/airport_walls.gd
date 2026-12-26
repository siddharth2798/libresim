class_name AirportWalls
extends Node3D
## Draws the perimeter walls and fences of the airports near the camera and makes them solid. Where they stand is data
## (world/airport_walls.json, tools/airport_walls.py; docs/USAGE.md "Perimeter walls"), their shape is WallMesh.
## How each looks (stone, plaster, panels, colours, heights) comes from dated photos or is marked an estimate:
## tools/ref/airport_wall_looks.json.
## An airport within SYNC_M is built at once (the start airport, a load), others on a worker, nearest first, then one
## chunk a frame; beyond the build range x HYSTERESIS its chunks go, one a frame. One material a look, one draw call a chunk.

const FILE := "res://world/airport_walls.json"
const CHECK_S := 0.5
const JUMP_M := 2000.0  # the camera moved this far since the last check: check now
const SYNC_M := 500.0
const HYSTERESIS := 1.3
const MAX_RANGE_M := 8000.0  # a long lens does not build walls further out than this
const SEEN_AS_M := 5.4  # a long wall is seen past the range of its height alone: it counts as 2.9 m x a 10 m stretch

var _spec := {}
var _sites := {}  # icao -> {rect, parts: [{look, lines}]}
var _state := {}  # icao -> 1 on the worker, 2 built (its last chunks may still be in _spawn)
var _live := {}  # icao -> [[MeshInstance3D, obstacle group]]
var _spawn: Array = []  # [icao, chunk] waiting for a frame
var _drop: Array = []  # [MeshInstance3D, obstacle group] waiting to be freed
var _cache: TerrainTileCache  # the main thread's
var _worker_cache: TerrainTileCache
var _task := -1
var _out := {}  # the worker's: {icao, chunks}
var _mats := {}  # look -> ShaderMaterial
var _serial := 0
var _t := CHECK_S
var _last := Vector2(INF, INF)


static func add(parent: Node, cache: TerrainTileCache) -> void:
	var w := AirportWalls.new()
	w.name = "Walls"
	parent.add_child(w)
	w.setup(cache)


func setup(cache: TerrainTileCache, doc = null) -> void:
	_cache = cache
	_spec = doc if doc is Dictionary else Paths.load_res_json(FILE)
	for icao in _spec.airports:
		var a: Dictionary = _spec.airports[icao]
		var first: Array = a.parts[0].lines[0]
		var r := Rect2(float(first[0]), float(first[1]), 0.0, 0.0)
		for part in a.parts:
			for line in part.lines:
				for k in range(0, line.size() - 1, 2):
					r = r.expand(Vector2(line[k], line[k + 1]))
		_sites[icao] = {"rect": r, "parts": a.parts}
	FloatingOrigin.shifted.connect(_on_shift)


func _on_shift(d: Vector3) -> void:
	for icao in _live:
		for c in _live[icao]:
			c[0].position += d
	for c in _drop:
		c[0].position += d


## How far from an airport's walls they are built (m): their draw range and half a chunk.
static func build_range() -> float:
	var base := VisRanges.end_for(SEEN_AS_M)
	return clampf(maxf(VisRanges.effective(base), base * 0.5) + WallMesh.CHUNK_M * 0.5, 0.0, MAX_RANGE_M)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var w := FloatingOrigin.to_world(cam.global_position)
	var at := Vector2(w.x, w.y)
	_t += dt
	if _t >= CHECK_S or at.distance_to(_last) > JUMP_M:
		_t = 0.0
		_last = at
		update(at)
	step()


## One check from the camera (ENU): frees what is far, builds what is close, sends the nearest other one to the worker.
func update(at: Vector2) -> void:
	var reach := build_range()
	var next := ""
	var best := reach
	for icao in _sites:
		var d := CorridorBook.dist(_sites[icao].rect, at)
		var state: int = _state.get(icao, 0)
		if state == 2 and d > reach * HYSTERESIS:
			_free(icao)
		elif state != 2 and d < SYNC_M:
			_state[icao] = 2  # (a worker's result for it is dropped)
			for c in _cut(icao, _cache):
				_add(icao, c)
		elif state == 0 and d < best:
			best = d
			next = icao
	if next != "" and _task < 0:
		if _worker_cache == null:
			_worker_cache = TerrainTileCache.new()
		_state[next] = 1
		_out = {"icao": next}
		_task = WorkerThreadPool.add_task(_cut_into.bind(_out), false, "walls " + next)


## Every frame: takes the worker's result, adds one waiting chunk and frees one.
func step() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _state.get(_out.icao, 0) == 1:
			_state[_out.icao] = 2
			for c in _out.chunks:
				_spawn.append([_out.icao, c])
		_out = {}
	if not _spawn.is_empty():
		var s: Array = _spawn.pop_front()
		_add(s[0], s[1])
	if not _drop.is_empty():
		_remove(_drop.pop_back())


func _cut(icao: String, cache: TerrainTileCache) -> Array:
	var out := []
	for part in _sites[icao].parts:
		for c in WallMesh.chunks(part.lines, _spec.looks[part.look], cache.height_at):
			c["look"] = part.look
			out.append(c)
	return out


## The material of a look, made once: its values never change, so nothing is written per frame.
func material(look: String) -> ShaderMaterial:
	if not _mats.has(look):
		var l: Dictionary = _spec.looks[look]
		var m := ShaderMaterial.new()
		m.shader = preload("res://world/wall.gdshader")
		for k in ["body", "body2", "pier", "coping", "mortar"]:
			m.set_shader_parameter(k, Vector3(l[k][0], l[k][1], l[k][2]))
		m.set_shader_parameter("stone", l.style == "stone")
		m.set_shader_parameter("rows", float(l.rows))
		m.set_shader_parameter("stain", float(l.stain))
		m.set_shader_parameter("bay", float(l.bay_m))
		m.set_shader_parameter("head", maxf(l.base_m if l.kind == "fence" else l.wall_m, 0.01))  # (a fence without a low wall: 0; the shader divides by it)
		m.set_shader_parameter("coil_r", 0.42 * float(l.top_m) if l.coil else 0.0)
		_mats[look] = m
	return _mats[look]


func _cut_into(out: Dictionary) -> void:
	out["chunks"] = _cut(out.icao, _worker_cache)


func _add(icao: String, c: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(c.look)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # (the shader darkens the foot instead)
	mi.position = FloatingOrigin.to_render_d(c.at[0], c.at[1], c.at[2])
	add_child(mi)
	VisRanges.set_range(mi, VisRanges.end_for(SEEN_AS_M))
	_serial += 1
	var group := "wall:%s:%d" % [icao, _serial]
	for rec in WallMesh.records(c.boxes, "the perimeter " + str(_spec.looks[c.look].kind)):
		ObstacleRegistry.add(group, rec)
	if not _live.has(icao):
		_live[icao] = []
	_live[icao].append([mi, group])


func _free(icao: String) -> void:
	_spawn = _spawn.filter(func(s): return s[0] != icao)
	_drop.append_array(_live.get(icao, []))
	_live.erase(icao)
	_state.erase(icao)


func _remove(c: Array) -> void:
	ObstacleRegistry.remove_group(c[1])
	c[0].queue_free()


## The airports whose walls are standing (all their chunks).
func built() -> Array:
	return _state.keys().filter(func(k): return _state[k] == 2 and not _spawn.any(func(s): return s[0] == k))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for icao in _live.keys():
		_free(icao)
	for c in _drop:
		ObstacleRegistry.remove_group(c[1])
	_drop.clear()
