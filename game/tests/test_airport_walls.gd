extends Node
## Perimeter walls (world/airport_walls.gd, wall_mesh.gd, airport_walls.json): shape, collision, streaming. The three
## tests that use the real terrain are in needs_data.gd.

const WALL := {"kind": "wall", "style": "plaster", "base_m": 0.0, "wall_m": 2.438, "top_m": 0.457, "bay_m": 3.0}
const FENCE := {"kind": "fence", "style": "mesh", "base_m": 0.6, "wall_m": 1.8, "top_m": 0.457, "bay_m": 3.0}
const SQUARE := [[0.0, 0.0, 100.0, 0.0, 100.0, 80.0, 0.0, 80.0, 0.0, 0.0]]  # anticlockwise: the outside is on the right

var _w: AirportWalls


func teardown() -> void:
	if _w:
		_w.free()
		_w = null
	FloatingOrigin.set_origin(Vector2.ZERO)


func _lines(airport: Dictionary) -> Array:
	var out := []
	for part in airport.parts:
		out.append_array(part.lines)
	return out


func _slope(e: float, _n: float) -> float:
	return 50.0 + e * 0.05


func _node() -> AirportWalls:
	_w = AirportWalls.new()
	add_child(_w)
	_w.set_process(false)  # the test calls update() and step()
	_w.setup(TerrainTileCache.new())
	return _w


func test_wall_has_the_height_of_the_law() -> String:
	var c: Dictionary = WallMesh.chunks([[0.0, 0.0, 60.0, 0.0]], WALL, _slope)[0]
	var top := -INF
	var brick := -INF
	for i in c.arrays[Mesh.ARRAY_VERTEX].size():
		var up: float = c.arrays[Mesh.ARRAY_TEX_UV][i].y
		var v: Vector3 = c.arrays[Mesh.ARRAY_VERTEX][i]
		var ground := _slope(v.x + c.at[0], 0.0)
		if absf(v.y + c.at[2] - ground - up) > 0.01:
			return "a vertex is %.2f m above the ground, its UV says %.2f" % [v.y + c.at[2] - ground, up]
		top = maxf(top, up)
		if c.arrays[Mesh.ARRAY_TEX_UV2][i].x < 0.5:
			brick = maxf(brick, up)
	return "" if absf(brick - 2.438) < 1e-3 and absf(top - 2.895) < 1e-3 else "masonry %.3f m, top %.3f m" % [brick, top]


func test_wire_leans_outward_and_faces_point_out() -> String:
	var c: Dictionary = WallMesh.chunks(SQUARE, WALL, func(_e, _n): return 0.0)[0]
	var v: PackedVector3Array = c.arrays[Mesh.ARRAY_VERTEX]
	var uv2: PackedVector2Array = c.arrays[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array = c.arrays[Mesh.ARRAY_TEX_UV]
	for i in v.size():
		if uv2[i].x == 1.0 and uv[i].y > 2.8:
			var e: float = v[i].x + c.at[0]
			var n: float = -v[i].z + c.at[1]
			if e > -0.2 and e < 100.2 and n > -0.2 and n < 80.2:
				return "the wire top leans inward at %.1f, %.1f" % [e, n]
	return ""


func test_long_walls_are_cut_into_chunks_that_meet() -> String:
	var cs := WallMesh.chunks([[0.0, 0.0, 1800.0, 0.0]], WALL, _slope)
	if cs.size() != 4:
		return "%d chunks of an 1800 m wall, want 4" % cs.size()
	for i in 3:
		var b: PackedFloat64Array = cs[i].boxes
		if absf(b[b.size() - 4] - cs[i + 1].boxes[0]) > 1e-6:
			return "a gap between chunks %d and %d" % [i, i + 1]
	return ""


func test_wall_stops_an_aircraft_and_the_air_above_it_does_not() -> String:
	var c: Dictionary = WallMesh.chunks([[0.0, 0.0, 60.0, 0.0]], WALL, func(_e, _n): return 10.0)[0]
	var recs := WallMesh.records(c.boxes, "the perimeter wall")
	var hit := func(z: float) -> bool:
		return recs.any(func(r): return ObstacleShapes.segment_hits(Vector3(31.0, -4.0, z), Vector3(31.0, 4.0, z), r))
	if not hit.call(11.0) or not hit.call(12.7):
		return "flew through the wall"
	if hit.call(13.1):
		return "hit the air above the wall"
	return "" if recs.all(func(r): return r.soft) else "map data must be soft (forgiven in a taxiway corridor)"


## Hadapsar: mesh on a low wall; Shivamogga's front: bars. Neither has a wire top.
func test_fence_is_open_above_its_low_wall() -> String:
	for style in {"mesh": 2.0, "railing": 3.0}:
		var look := FENCE.merged({"style": style}, true)
		var c: Dictionary = WallMesh.chunks([[0.0, 0.0, 60.0, 0.0]], look, _slope)[0]
		var top := 0.0
		for i in c.arrays[Mesh.ARRAY_TEX_UV2].size():
			var kind: float = c.arrays[Mesh.ARRAY_TEX_UV2][i].x
			var up: float = c.arrays[Mesh.ARRAY_TEX_UV][i].y
			top = maxf(top, up)
			if kind != 0.0 and kind != {"mesh": 2.0, "railing": 3.0}[style]:
				return "a %s fence has surface %s" % [style, kind]
			if kind == 0.0 and up > 0.601:
				return "masonry %.2f m up a fence" % up
		if absf(top - 1.8) > 1e-3:
			return "the fence is %.2f m high" % top
	return ""


## Each airport has its own look, one material a look, and every value reaches the shader.
func test_each_airport_has_its_own_look() -> String:
	var w := AirportWalls.new()
	_w = w
	w.setup(null)
	var stone := w.material("VABB")
	if stone != w.material("VABB"):
		return "a second material for the same look (draw state changes for nothing)"
	if stone.get_shader_parameter("stone") != true or w.material("VOKN").get_shader_parameter("stone") != false:
		return "Mumbai's wall is stone, Kannur's is not"
	var red: Vector3 = w.material("VOKN").get_shader_parameter("body")
	if red.x < 3.0 * red.y:
		return "Kannur's wall is brick red, not %s" % red
	var names := stone.shader.get_shader_uniform_list().map(func(u): return u.name)
	var hirasar := w.material("VAHS")  # panels painted red and cream in turn
	if hirasar.get_shader_parameter("body2").x < 3.0 * hirasar.get_shader_parameter("body2").y or hirasar.get_shader_parameter("body").y < 0.4:
		return "Hirasar's wall is red and cream in turn"
	if w.material("VOKN").get_shader_parameter("body2") != red:
		return "Kannur's wall has one colour"
	if w._spec.looks["VOAT"].kind != "fence" or w.material("VOAT").get_shader_parameter("head") <= 0.0:
		return "Agatti has a fence (AIP), and the shader divides by head"
	for k in ["body", "body2", "pier", "coping", "mortar", "stone", "rows", "stain", "bay", "head", "coil_r"]:
		if stone.get_shader_parameter(k) == null or not k in names:
			return "%s does not reach the shader" % k
	for icao in w._sites:
		for part in w._sites[icao].parts:
			if not w._spec.looks.has(part.look):
				return "%s has no look %s" % [icao, part.look]
	return ""


func test_shader_is_opaque_and_works_on_every_renderer() -> String:
	var code := FileAccess.get_file_as_string("res://world/wall.gdshader")
	for bad in ["ALPHA", "blend_", "depth_draw_never", "depth_test_disabled", "dFdxFine", "instance uniform"]:
		if code.contains(bad):
			return "wall.gdshader uses " + bad
	return "" if code.contains("curve_drop") and code.contains("haze_color") else "no curvature or haze"


func test_every_drawn_line_is_sound() -> String:
	var doc = Paths.load_res_json(AirportWalls.FILE)
	if doc.airports.size() < 33:
		return "only %d airports" % doc.airports.size()
	for icao in doc.airports:
		for part in doc.airports[icao].parts:
			for line in part.lines:
				if line.size() < 4 or line.size() % 2 != 0:
					return "%s has a broken line" % icao
	return ""


func test_builds_near_airports_only_and_frees_them() -> String:
	var w := _node()
	var mumbai := Vector2(-56500.0, 37600.0)
	w.update(mumbai)  # inside the walls: at once
	if w.built() != ["VABB"] and not "VABB" in w.built():
		return "built %s at Mumbai" % [w.built()]
	if "VOCI" in w.built():
		return "Kochi's walls are up at Mumbai"
	var n := ObstacleRegistry.count()
	if n < 800:
		return "only %d solid pieces" % n
	var nodes := w.get_child_count()
	if nodes > 90:
		return "%d draw calls for two airports" % nodes
	w.update(Vector2(0.0, 500000.0))
	for i in nodes + 5:
		w.step()
	for g in ObstacleRegistry._groups:
		if str(g).begins_with("wall:"):
			return "walls left behind: %s" % g
	return ""


func test_far_airports_are_cut_on_the_worker() -> String:
	var w := _node()
	var r: Rect2 = w._sites["VOML"].rect
	w.update(Vector2(r.position.x - 1000.0, r.get_center().y))
	if w.get_child_count() > 0 or w._state.get("VOML", 0) != 1:
		return "an airport 1 km away was built on the main thread"
	WorkerThreadPool.wait_for_task_completion(w._task)
	w._task = -1
	w._state["VOML"] = 2
	for c in w._out.chunks:
		w._spawn.append(["VOML", c])
	w.step()
	return "" if w.get_child_count() == 1 else "%d chunks in one frame, want 1" % w.get_child_count()


## No wall in a runway, nor within 55 m past its ends or beside it, except Karad's (40 m off the end, tagged so in OSM).
## 55 m from the centreline, less where the strip is narrow: Agatti's published strip is 70 m wide (its surveyed fence stands
## 31 m off), Daman's 55 m on 10/28. Measured from the declared runway: at Bhavnagar AAI's own points put the wall 23 m past the
## end of 88 m of pavement that is no runway (rex).
func test_real_walls_keep_clear_of_runways() -> String:
	var doc = Paths.load_res_json(AirportWalls.FILE)
	for r in Paths.load_json("runways.json").runways:
		if not doc.airports.has(r.airport):
			continue
		var room: float = {"VA1M": 39.0, "VOAT": 31.0, "VADN": 42.0}.get(r.airport, 55.0)
		var a := Vector2(r.ends[0].x, r.ends[0].y)
		var b := Vector2(r.ends[1].x, r.ends[1].y)
		var along := (b - a).normalized()
		var from := a + along * float(r.ends[0].get("rex", 0.0))
		var to := b - along * float(r.ends[1].get("rex", 0.0))
		for line in _lines(doc.airports[r.airport]):
			for k in range(0, line.size() - 3, 2):
				var p := Vector2(line[k], line[k + 1])
				var q := Vector2(line[k + 2], line[k + 3])
				var c := Geometry2D.get_closest_points_between_segments(from, to, p, q)
				if c[0].distance_to(c[1]) < room:
					return "%s: a wall %.0f m from runway %s" % [r.airport, c[0].distance_to(c[1]), r.ends[0].ident]
				c = Geometry2D.get_closest_points_between_segments(a, b, p, q)
				if c[0].distance_to(c[1]) < float(r.width) * 0.5 + 5.0:
					return "%s: a wall on the pavement of runway %s" % [r.airport, r.ends[0].ident]
	return ""
