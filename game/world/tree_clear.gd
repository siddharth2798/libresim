class_name TreeClear
extends RefCounted
## Where no tree may stand around a runway (runways.json), whatever the land-class mask says (tools/11 burns OSM
## aeroways into it, but only the paved surface; a strip that only runways.json knows, such as a helipad recorded with
## a runway, would otherwise get trees). Used by every tree path with the same answer: TreeSampler.build (worker
## threads: the index is built once on the main thread, then only read), TreeLod and the collision discs
## (Trees._tree_cell). Loaded lazily from the generated data; empty without it.
##   blocked(e, n)          the paved ribbon: runway + SHOULDER_M each side (ground cover keeps the grass beside it)
##   tree_blocked(e, n, top)  for a tree whose canopy top is `top` m AMSL: the ribbon, the runway strip (ICAO Annex 14:
##                          140 m each side of a code 3-4 runway, 40 / 30 m for shorter ones, 60 m past each end), the
##                          runway end safety area beyond it (240 / 120 m long, twice the runway wide) and the approach
##                          surface off each end (from the strip end: inner half-width 150 m, 15 % splay, 2 % slope for a
##                          code 3-4 runway; 40 m, 10 %, 4 % for a shorter one), which a tree may not pierce, nor the
##                          transitional surface beside the strip and the approach surface (1:7 for a code 3-4 runway,
##                          1:5 for a shorter one; from the strip edge on the runway's height abeam). Before, only
##                          the ribbon was kept clear: a tree 8 m from the edge of Mumbai's runway stood in a wing's path.
## Where the AIP itself lists trees that stand through those surfaces (airport_trees.json, tools/airport_trees.py; Agatti),
## the published fact wins: outside the published strip a tree may stand near a surveyed one, or further out behind it,
## up to the surveyed top (_published).
## Runway code from its length (Annex 14 aeroplane reference field length, the runway length here): 1200 m and up = 3-4.

const SHOULDER_M := 7.5
const CELL := 500.0  # index cell (m)
const TREE_MAX_M := 25.0  # tallest tree (TreeSpecies.shape: 22 m): the approach surface past this height needs no check
const STRIP_END_M := 60.0
const PUBLISHED := "res://world/airport_trees.json"
const NEAR_M := 60.0  # a surveyed row is a "group of trees": how far beside the runway it reaches (estimate)
const BEHIND_M := 100.0  # and how far to each side the trees behind it, seen from the runway, count as hidden by it (estimate)

static var _cells := {}  # Vector2i -> Array of records: [a, b, half width] (ribbon) or a runway Dictionary (_runway)
static var _loaded := false


## Main thread, before any worker asks (Trees._ready).
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var rw = Paths.load_json("runways.json")
	if rw == null:
		return
	var published: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PUBLISHED)).airports
	for r in (rw if rw is Array else rw.get("runways", [])):
		var a := Vector2(r.ends[0].x, r.ends[0].y)
		var b := Vector2(r.ends[1].x, r.ends[1].y)
		add(a, b, float(r.width) * 0.5 + SHOULDER_M)
		add_runway(a, b, float(r.width), float(r.ends[0].get("h", 0.0)), float(r.ends[1].get("h", 0.0)), published.get(r.get("airport", ""), {}))


## A paved ribbon from a to b, `hw` m each side.
static func add(a: Vector2, b: Vector2, hw: float) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * hw
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * hw
	_index(lo, hi, [a, b, hw])


## The strip, end safety areas and approach surfaces of the runway a-b (width m, end elevations ha / hb m AMSL).
## published: the aerodrome's entry of airport_trees.json, {} without one.
static func add_runway(a: Vector2, b: Vector2, width: float, ha: float, hb: float, published := {}) -> void:
	var r := surfaces(a.distance_to(b), width)
	r.merge({"a": a, "b": b, "dir": (b - a).normalized(), "len": a.distance_to(b), "ha": ha, "hb": hb})
	if not published.is_empty():
		var side := Vector2(r.dir.y, -r.dir.x)
		r["pub_strip"] = published.strip
		r["pub"] = published.trees.map(func(t): return Vector3((Vector2(t[0], t[1]) - a).dot(r.dir), (Vector2(t[0], t[1]) - a).dot(side), t[2]))
	var reach: float = r.ext + maxf(r.resa, TREE_MAX_M / r.slope)
	var half: float = maxf(r.strip, r.app0 + r.div * TREE_MAX_M / r.slope) + TREE_MAX_M / r.trans  # + the transitional
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in [a - r.dir * reach, b + r.dir * reach]:
		lo = lo.min(p - Vector2.ONE * half)
		hi = hi.max(p + Vector2.ONE * half)
	_index(lo, hi, r)


## Annex 14 sizes (m, and the approach splay and slope) for a runway of this length and width.
static func surfaces(length: float, width: float) -> Dictionary:
	if length >= 1200.0:
		return {"strip": 140.0, "ext": STRIP_END_M, "resa": 240.0, "resa_hw": width, "app0": 150.0, "div": 0.15, "slope": 0.02,
			"trans": 1.0 / 7.0}
	return {"strip": 40.0 if length >= 800.0 else 30.0, "ext": STRIP_END_M if length >= 800.0 else 30.0, "resa": 120.0,
		"resa_hw": width, "app0": 40.0, "div": 0.10, "slope": 0.04, "trans": 0.2}


static func _index(lo: Vector2, hi: Vector2, rec: Variant) -> void:
	for cy in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
		for cx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
			var k := Vector2i(cx, cy)
			if not _cells.has(k):
				_cells[k] = []
			_cells[k].append(rec)


## True if a trunk or bush at world (east, north) would stand on a runway or its shoulder.
static func blocked(e: float, n: float) -> bool:
	var segs = _cells.get(Vector2i(floori(e / CELL), floori(n / CELL)))
	if segs == null:
		return false
	var p := Vector2(e, n)
	for s in segs:
		if s is Array and _on_ribbon(p, s):
			return true
	return false


## True if a tree at world (east, north) with its canopy top at `top` m AMSL may not stand: on the ribbon, in a runway
## strip or end safety area, or through an approach surface. top = -INF checks only the ground areas.
static func tree_blocked(e: float, n: float, top := -INF) -> bool:
	var segs = _cells.get(Vector2i(floori(e / CELL), floori(n / CELL)))
	if segs == null:
		return false
	var p := Vector2(e, n)
	for s in segs:
		if s is Array:
			if _on_ribbon(p, s):
				return true
		elif _in_runway_areas(p, s, top) and not (s.has("pub") and _published(p, s, top)):
			return true
	return false


static func _on_ribbon(p: Vector2, s: Array) -> bool:
	var a: Vector2 = s[0]
	var ab: Vector2 = s[1] - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t) < s[2]


static func _in_runway_areas(p: Vector2, r: Dictionary, top: float) -> bool:
	var d: Vector2 = r.dir
	var rel: Vector2 = p - r.a
	var along := rel.dot(d)
	var across := absf(rel.dot(Vector2(d.y, -d.x)))
	var past := maxf(-along, along - float(r.len)) - float(r.ext)  # m beyond the strip end (< 0: alongside the strip)
	if past <= 0.0:
		if across < float(r.strip):
			return true
		if top == -INF:
			return false  # the transitional surface beside the strip, from its edge on the runway's height there
		var hc := lerpf(float(r.ha), float(r.hb), clampf(along / float(r.len), 0.0, 1.0))
		return top > hc + float(r.trans) * (across - float(r.strip))
	if past <= float(r.resa) and across < float(r.resa_hw):
		return true
	if top == -INF:
		return false
	var h0: float = r.ha if along < 0.0 else r.hb
	var edge := float(r.app0) + float(r.div) * past
	var surf := h0 + float(r.slope) * past  # the approach surface; beside it the transitional rises from its edge
	return top > surf + float(r.trans) * maxf(across - edge, 0.0)


## True where the AIP's surveyed trees show that a tree with its top at `top` m AMSL does stand (-INF: any tree at all).
static func _published(p: Vector2, r: Dictionary, top: float) -> bool:
	var d: Vector2 = r.dir
	var rel: Vector2 = p - r.a
	var along := rel.dot(d)
	var across := rel.dot(Vector2(d.y, -d.x))
	var length: float = r.len
	var past := maxf(-along, along - length)
	if absf(across) < float(r.pub_strip[0]) and past < float(r.pub_strip[1]):
		return false  # in the published strip: never
	for t: Vector3 in r.pub:
		if top > t.z:
			continue
		if Vector2(along, across).distance_to(Vector2(t.x, t.y)) <= NEAR_M:
			return true
		var t_past := maxf(-t.x, t.x - length)
		if t_past > 0.0 and past >= t_past and (t.x < 0.0) == (along < 0.0) and absf(across - t.y) <= BEHIND_M:
			return true
	return false


static func clear() -> void:
	_cells.clear()
	_loaded = false
