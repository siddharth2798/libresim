class_name LiveryView
extends RefCounted
## The aircraft seen from the side, for art that covers a whole side or the whole fin (livery_art.gd). The paint sheet cuts the
## skin into islands (doors, cowling, rudder, fairing), so a rectangle on the sheet can never cover a side; here every
## triangle knows both its place on the sheet and its place in the side view, and the picture is laid over it like paint.
## aircraft.json "livery.view" (metres, frame of exterior.glb: X aft, Y up, Z+ is the side with the nose on the left):
##   x [nose, tail], y [belly, fin tip]   the rectangle of the side view
##   crown                                top of the fuselage: a picture on the side ends here
##   root [[x,y],[x,y]]                   the line between fuselage and fin; the fin starts at the first x
##   parts {atlas: {mesh name: half width}}  the meshes that carry art, each up to |Z| = half width (not the wings of the same mesh)
##   covers {atlas: [[x,y,w,h]]}          markings baked in the sheet that art paints over
## View units: u 0 nose .. 1 tail, v 0 fin tip .. 1 belly.

const ALL := 0
const SIDE := 1
const FIN := 2
const THIN := 0.5  # a part with a half width up to this is a fin
const FIN_HALF := 0.12  # m, half the thickness of a light aircraft's fin

static var _geo := {}  # atlas id -> [left, right] of {pts, uv}; one aircraft at a time
static var _geo_id := ""


## The tolerant parse: {} when anything needed is missing (that aircraft then only has picture boxes).
static func parse(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("parts") is Dictionary:
		return {}
	var x := _pair(raw.get("x"))
	var y := _pair(raw.get("y"))
	var root = raw.get("root")
	if x == Vector2.ZERO or y == Vector2.ZERO or not root is Array or root.size() != 2:
		return {}
	var a := _pair(root[0], false)
	var b := _pair(root[1], false)
	if b.x <= a.x:
		return {}
	var covers := {}
	if raw.get("covers") is Dictionary:
		for id in raw.covers:
			covers[id] = raw.covers[id].map(func(r): return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	return {"x": x, "y": y, "crown": float(raw.get("crown", y.y)), "root": [a, b], "parts": raw.parts, "covers": covers}


static func _pair(v: Variant, rising := true) -> Vector2:
	if not v is Array or v.size() != 2:
		return Vector2.ZERO
	var p := Vector2(float(v[0]), float(v[1]))
	return p if not rising or p.y > p.x else Vector2.ZERO


## Metres (x, y) to view units.
static func to_view(view: Dictionary, p: Vector2) -> Vector2:
	return Vector2((p.x - view.x.x) / (view.x.y - view.x.x), (view.y.y - p.y) / (view.y.y - view.y.x))


## The rectangle a part fills, in view units.
static func area(view: Dictionary, part: int) -> Rect2:
	if part == ALL:
		return Rect2(0, 0, 1, 1)
	var a := to_view(view, view.root[0])
	var b := to_view(view, view.root[1])
	if part == FIN:
		return Rect2(a.x, 0.0, 1.0 - a.x, maxf(a.y, b.y))
	var top := to_view(view, Vector2(0.0, view.crown)).y
	return Rect2(0.0, top, 1.0, 1.0 - top)


## Width over height of a part in metres (a picture keeps its shape).
static func aspect(view: Dictionary, part: int) -> float:
	var r := area(view, part)
	return r.size.x * (view.x.y - view.x.x) / maxf(r.size.y * (view.y.y - view.y.x), 0.001)


## The two sides of the skin on this atlas, [left, right], each {pts: atlas 0..1, uv: view units}, three entries per triangle.
## The mesh arrays are read here; the sort (about 50,000 corners on the A320) runs on a worker so the loading film keeps playing.
static func sides(host: Node, def: AircraftDef, view: Dictionary, atlas_id: String, tex_path: String) -> Array:
	if _geo_id != def.id:
		_geo.clear()
		_geo_id = def.id
	if _geo.has(atlas_id):
		return _geo[atlas_id]
	var raw := collect(def, view, atlas_id, tex_path)
	var out := []
	if host != null and host.is_inside_tree():
		var task := WorkerThreadPool.add_task(func() -> void: out.append_array(split(view, raw)))
		while not WorkerThreadPool.is_task_completed(task):
			await host.get_tree().process_frame
			if not is_instance_valid(host) or not host.is_inside_tree():
				break
		WorkerThreadPool.wait_for_task_completion(task)
	else:
		out = split(view, raw)
	_geo[atlas_id] = out
	return out


## The surfaces of the exterior model that carry this atlas and are named in the view: [{xf, half, vs, uv, nor, id}].
static func collect(def: AircraftDef, view: Dictionary, atlas_id: String, tex_path: String) -> Array:
	var out := []
	var parts = view.parts.get(atlas_id)
	var path := def.dir + "/models/exterior.glb"
	if not parts is Dictionary or not ResourceLoader.exists(path):
		return out
	var half := {}
	for n in parts:
		half[str(n).replace(".", "_")] = float(parts[n])  # a node name cannot hold a dot
	var root := (load(path) as PackedScene).instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not half.has(str(m.name)):
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n is Node3D and n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null or mat.albedo_texture.resource_path != tex_path:
				continue
			var arr := m.mesh.surface_get_arrays(s)
			out.append({"xf": xf, "half": half[str(m.name)], "vs": arr[Mesh.ARRAY_VERTEX], "uv": arr[Mesh.ARRAY_TEX_UV],
				"nor": arr[Mesh.ARRAY_NORMAL], "id": arr[Mesh.ARRAY_INDEX]})
	root.free()
	return out


## Triangles to the side they face (or, seen edge-on, the side they are on). The edge-on ones come first, so that where the
## sheet is shared with a hidden face (a hinge gap) the visible skin is drawn last. On a thin part (a fin) faces that reach past
## the half width, or look up or down beyond the fin's own thickness, are the tailplane roots: left out. Pure (runs on a worker).
static func split(view: Dictionary, raw: Array) -> Array:
	var edge := [_empty(), _empty()]
	var skin := [_empty(), _empty()]
	for s in raw:
		var pos: PackedVector3Array = s.xf * (s.vs as PackedVector3Array)
		var uv: PackedVector2Array = s.uv
		var nor: PackedVector3Array = s.nor
		var id = s.id
		if uv.is_empty() or nor.is_empty() or id == null:
			continue
		var limit: float = s.half
		for t in range(0, id.size() - 2, 3):
			var a: int = id[t]
			var b: int = id[t + 1]
			var c: int = id[t + 2]
			var z := (pos[a].z + pos[b].z + pos[c].z) / 3.0
			if absf(z) > limit:
				continue
			var n: Vector3 = (s.xf.basis * (nor[a] + nor[b] + nor[c])).normalized()
			if limit <= THIN and maxf(absf(pos[a].z), maxf(absf(pos[b].z), absf(pos[c].z))) > (FIN_HALF if absf(n.y) > 0.7 else limit):
				continue
			var facing := absf(n.z) > 0.3
			var side := 0 if (n.z if facing else z) >= 0.0 else 1
			var to: Dictionary = (skin if facing else edge)[side]
			for k in [a, b, c]:
				to.pts.append(uv[k])
				to.uv.append(to_view(view, Vector2(pos[k].x, pos[k].y)))
	for i in 2:
		edge[i].pts.append_array(skin[i].pts)
		edge[i].uv.append_array(skin[i].uv)
	return edge


static func _empty() -> Dictionary:
	return {"pts": PackedVector2Array(), "uv": PackedVector2Array()}


static func clear() -> void:
	_geo.clear()
	_geo_id = ""
