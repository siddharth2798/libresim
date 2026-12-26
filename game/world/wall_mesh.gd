class_name WallMesh
extends RefCounted
## Perimeter walls and fences (world/airport_walls.json, tools/airport_walls.py) as surface arrays and collision boxes, in
## chunks of about CHUNK_M. Heights come with the airport's look: a wall is wall_m of masonry with a top_m wire top leaning
## outward, a fence is mesh or bars up to wall_m on base_m of masonry. It follows the ground every STEP_M. The outside is on
## the right of a line. Pure and thread-safe when the height source is used by one thread only (AirportWalls' worker).
## UV = metres along, metres above the ground; UV2.x = what the surface is (wall.gdshader): 0 masonry, 1 wire top, 2 mesh, 3 bars.

const CHUNK_M := 500.0
const STEP_M := 12.0
const THICK_M := 0.23  # one-brick wall (estimate)
const LEAN_M := 0.3  # how far the wire top leans out (estimate)
const FOOT_M := 0.5  # built this far into the ground, so no gap shows on a slope
const BOX_HALF_M := 0.3  # collision half-thickness: ENU in 32 bits is only good to 0.13 m at Leh


## lines: [[x, y, x, y, ...]] ENU. look: {kind, style, base_m, wall_m, top_m, bay_m}. height_at(east, north) -> m.
## -> [{arrays, at [e, n, h] of the mesh origin, boxes PackedFloat64Array of [e0, n0, e1, n1, base, top]}]
static func chunks(lines: Array, look: Dictionary, height_at: Callable) -> Array:
	var out := []
	for line in lines:
		var st := _stations(line, height_at)
		var i := 0
		while i < st.size() - 1:
			var j := i + 1
			while j < st.size() - 1 and st[j][5] - st[i][5] < CHUNK_M:
				j += 1
			out.append(_chunk(st.slice(i, j + 1), look))
			i = j
	return out


## [e, n, right e, right n, ground, metres along] every STEP_M or less. right: to the outside, longer at a corner (mitre).
static func _stations(line: Array, height_at: Callable) -> Array:
	var pts := []
	for k in range(0, line.size() - 1, 2):
		var e := float(line[k])
		var n := float(line[k + 1])
		if pts.is_empty() or absf(e - pts[-1][0]) + absf(n - pts[-1][1]) > 0.05:
			pts.append([e, n])
	var out := []
	var along := 0.0
	for k in pts.size():
		var a := _right(pts, k - 1)
		var b := _right(pts, k)
		if a == Vector2.ZERO:
			a = b
		elif b == Vector2.ZERO:
			b = a
		var m := (a + b).normalized() if a.dot(b) > -0.9 else b
		m *= minf(1.0 / maxf(m.dot(b), 0.1), 2.0)
		out.append([pts[k][0], pts[k][1], m.x, m.y, height_at.call(pts[k][0], pts[k][1]), along])
		if k == pts.size() - 1:
			break
		var dx: float = pts[k + 1][0] - pts[k][0]
		var dy: float = pts[k + 1][1] - pts[k][1]
		var length := sqrt(dx * dx + dy * dy)
		var n_steps := ceili(length / STEP_M)
		for s in range(1, n_steps):
			var t := float(s) / n_steps
			var e: float = pts[k][0] + dx * t
			var n: float = pts[k][1] + dy * t
			out.append([e, n, b.x, b.y, height_at.call(e, n), along + length * t])
		along += length
	return out


## Unit vector to the right of segment k of pts, ZERO when there is none.
static func _right(pts: Array, k: int) -> Vector2:
	if k < 0 or k >= pts.size() - 1:
		return Vector2.ZERO
	return Vector2(pts[k + 1][1] - pts[k][1], pts[k][0] - pts[k + 1][0]).normalized()


static func _chunk(st: Array, look: Dictionary) -> Dictionary:
	var mid: Array = st[st.size() / 2]
	var at := [mid[0], mid[1], mid[4]]
	var fence: bool = look.kind == "fence"
	var h := float(look.base_m if fence else look.wall_m)
	var total := float(look.wall_m) if fence else h + float(look.top_m)
	var half := THICK_M * 0.5
	var strips := [  # [offset, height, offset, height, surface]
		[-half, -FOOT_M, -half, h, 0.0], [-half, h, half, h, 0.0], [half, h, half, -FOOT_M, 0.0]]
	if fence:
		strips.append([0.0, h, 0.0, total, 3.0 if look.style == "railing" else 2.0])
	else:
		strips.append([half, h, LEAN_M, total, 1.0])
	var run := float(look.bay_m) * 100.0  # (a whole number of bays: keeps the pattern running and the numbers small)
	var u0 := floorf(st[0][5] / run) * run
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var boxes := PackedFloat64Array()
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		boxes.append_array([a[0], a[1], b[0], b[1], minf(a[4], b[4]) - FOOT_M, (a[4] + b[4]) * 0.5 + total])
		for s in strips:
			var q := v.size()
			for c in [[a, s[0], s[1]], [b, s[0], s[1]], [b, s[2], s[3]], [a, s[2], s[3]]]:
				var p: Array = c[0]
				v.append(Vector3(p[0] + p[2] * c[1] - at[0], p[4] + c[2] - at[2], -(p[1] + p[3] * c[1] - at[1])))
				uv.append(Vector2(p[5] - u0, c[2]))
				uv2.append(Vector2(s[4], 0.0))
			var n := (v[q + 3] - v[q]).cross(v[q + 1] - v[q]).normalized()
			for k in 4:
				nrm.append(n)
			idx.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	return {"arrays": arr, "at": at, "boxes": boxes}


## Collision records of a chunk (main thread: ObstacleShapes counts its ids). Soft: the line is map data, so where a
## taxiway or runway corridor overlaps it, the aircraft is forgiven.
static func records(boxes: PackedFloat64Array, label: String) -> Array:
	var out := []
	for i in range(0, boxes.size(), 6):
		var a := Vector2(boxes[i], boxes[i + 1])
		var b := Vector2(boxes[i + 2], boxes[i + 3])
		var f := Vector2(boxes[i + 2] - boxes[i], boxes[i + 3] - boxes[i + 1]).normalized() * BOX_HALF_M
		var s := Vector2(f.y, -f.x)
		out.append(ObstacleShapes.poly(PackedVector2Array([a + s, b + s, b - s, a - s]), boxes[i + 4], boxes[i + 5], label, true))
	return out
