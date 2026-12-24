class_name AirportLights
extends RefCounted
## Builds the complete aerodrome lighting of one airport as a Node3D: runway lights,
## approach lights, PAPIs, taxiway lights, stop bars, apron floodlights and stand boards. One
## MultiMesh per material group; positions relative to the airport anchor (ENU).
## mats: group name -> material (see RunwayLights.GROUPS) plus "pool".

const BIG_AIRPORT_TAXIWAYS := 20  # more taxiways than this: green centreline lights
const MIN_LIT_LEN := 600.0

var root: Node3D
var papis: Array = []  # [[ident, units]] for read-outs
var masts: Array = []  # apron floodlights (ApronLightLayout records: masts, poles, facade floods)
var banks: Array = []  # their banks for ApronLamps (ApronFloodlights.bank_records)
var counts := {}  # group -> light count
var _icao := ""


## Remove the masts' collision (the airport is being unloaded).
func release() -> void:
	ObstacleRegistry.remove_group("masts:" + _icao)


## Runway descriptor used by the layouts. ils_rwys: idents of runway ends with an ILS;
## gs: ident -> ENU Vector2 of the glide-slope antenna. a, b, len: the paved ends; per end i (RunwayInfo, the eAIP): thr
## (landing threshold) and rex (runway extremity) in metres from that paved end, lda, spec (AD 2.14 lights facts, {} = the
## rules of thumb). gs_dist: glide path antenna past the landing threshold.
static func describe(rw: Dictionary, ils_rwys: Array, gs := {}) -> Dictionary:
	var e0: Dictionary = rw.ends[0]
	var e1: Dictionary = rw.ends[1]
	var a := Vector2(e0.x, e0.y)
	var b := Vector2(e1.x, e1.y)
	var L := a.distance_to(b)
	var thr := [RunwayInfo.thr(rw, 0), RunwayInfo.thr(rw, 1)]
	var spec := [RunwayInfo.lights(rw, 0), RunwayInfo.lights(rw, 1)]
	var ils := [str(e0.ident) in ils_rwys, str(e1.ident) in ils_rwys]
	var gs_dist := [-1.0, -1.0]
	for i in 2:
		var id := str(rw.ends[i].ident)
		if gs.has(id):
			var d := (b - a) / L * (1.0 if i == 0 else -1.0)
			var t: Vector2 = (a if i == 0 else b) + d * float(thr[i])
			gs_dist[i] = (gs[id] - t).dot(d)
	var cl: bool = ils[0] or ils[1] or L >= 2000.0
	var rex := [RunwayInfo.rex(rw, 0), RunwayInfo.rex(rw, 1)]
	return {"a": a, "b": b, "len": L, "width": float(rw.width), "u": (b - a) / L,
		"idents": [str(e0.ident), str(e1.ident)], "ils": ils, "gs_dist": gs_dist,
		"thr": thr, "rex": rex, "spec": spec,
		"lda": [RunwayInfo.landing_length(rw, 0), RunwayInfo.landing_length(rw, 1)],
		"instrument": ils[0] or ils[1] or L >= 1800.0,
		"centreline": bool(spec[0].get("centreline", cl)) or bool(spec[1].get("centreline", cl)),
		"centre_m": minf(float(spec[0].get("centre_m", 30.0)), float(spec[1].get("centre_m", 30.0)))
			if spec[0].has("centre_m") or spec[1].has("centre_m") else RunwayLightLayout.CENTRE_SPACING,
		# lit stopway at paved end i: the stopway beyond the runway end of the reciprocal direction (A14 5.3.16)
		"stop": [rex[0] if bool(spec[1].get("stopway", false)) else 0.0, rex[1] if bool(spec[0].get("stopway", false)) else 0.0]}


## Lit runways: ICAO-coded airports (not strips like IN-xxxx), at least MIN_LIT_LEN long, not NIL in AD 2.14 (VAJJ, VOSH).
static func is_lit(icao: String, rw: Dictionary) -> bool:
	return not icao.begins_with("IN-") and float(rw.length) >= MIN_LIT_LEN and not RunwayInfo.dark(rw)


## An airport without lit runways (VAJJ, VOSH): its landing T and the lights of its obstacles (AD 2.10) only.
func _build_dark(runways: Array, hf: Callable, mats: Dictionary, facts: Dictionary, obstacles: Array) -> void:
	if runways.is_empty():
		return
	var anchor := Vector2(runways[0].ends[0].x, runways[0].ends[0].y)
	root.set_meta("anchor", anchor)
	var stop := LightSet.new(anchor)
	ObstacleLights.add(obstacles, stop)
	var flood := LightSet.new(anchor)
	_landing_t(facts, runways, hf, anchor, flood)
	for s in [["stop", stop], ["flood", flood]]:
		counts[s[0]] = s[1].count
		var mi: MultiMeshInstance3D = s[1].make_instance(mats.get(s[0]), s[0])
		if mi:
			root.add_child(mi)


## The landing T where runways.json has a site for one, its outline lights into flood when it is lit.
func _landing_t(facts: Dictionary, runways: Array, hf: Callable, anchor: Vector2, flood: LightSet) -> void:
	var lt := LandingT.site(facts.get("ldi", {}) if facts.get("ldi") is Dictionary else {}, runways)
	if lt.is_empty():
		return
	root.add_child(LandingT.mesh(lt[0], lt[1], hf, anchor))
	if bool(facts.ldi.get("lit", false)):
		LandingT.add_lights(lt[0], lt[1], hf, flood)


## facts: the aerodrome's AD 2.15 facts (runways.json "aerodromes"): landing T, lit wind direction indicators.
## obstacles: its rows of obstacles.json (ObstacleLights).
func build(icao: String, runways: Array, taxiways: Array, ils: Array, ops: Dictionary,
		hf: Callable, mats: Dictionary, facts := {}, obstacles := []) -> Node3D:
	root = Node3D.new()
	root.name = "lights_" + icao
	var lit := runways.filter(func(rw): return is_lit(icao, rw))
	if lit.is_empty():
		_build_dark(runways, hf, mats, facts, obstacles)
		return root
	var anchor := Vector2(lit[0].ends[0].x, lit[0].ends[0].y)
	root.set_meta("anchor", anchor)
	var sets := {}
	for g in mats:
		if g != "pool":
			sets[g] = LightSet.new(anchor)
	var ils_rwys := []
	var gs := {}
	for e in ils:
		if e.airport == icao:
			ils_rwys.append(str(e.runway))
			gs[str(e.runway)] = Vector2(e.gs.x, e.gs.y)
	var rs := []
	var boxes := []
	for rw in lit:
		var r := describe(rw, ils_rwys, gs)
		rs.append(r)
		RunwayLightLayout.build(r, hf, sets.rwy)
		for i in 2:
			ApproachLights.build(r, i, hf, sets.app, sets.flash)  # AD 2.14 type and length (none: nothing)
			var u := Papi.units(r, i, hf, r.gs_dist[i])
			if not u.is_empty():
				Papi.add_units(u, sets.papi, boxes)
				papis.append([r.idents[i], u])
	var tl := TaxiwayLights.new(taxiways, rs, ops.get("stands", []))
	var centre := taxiways.size() > BIG_AIRPORT_TAXIWAYS
	for ti in taxiways.size():
		tl.taxiway(taxiways, ti, centre, hf, sets.taxi)
	for hp in ops.get("holds", []):
		tl.hold(Vector2(hp.x, hp.y), hf, sets.stop)
	_icao = icao
	for m in ApronLightLayout.build(ops.get("stands", []), runways, ops, icao):  # masts / poles are solid too
		if m.kind == "facade" or OpsSolids.add_pole("masts:" + icao, m.p, 0.6, m.h, hf.call(m.p.x, m.p.y), "a floodlight mast"):
			masts.append(m)
	ApronFloodlights.add_heads(masts, hf, sets.flood)
	banks = ApronFloodlights.bank_records(masts, hf, icao)
	if bool(facts.get("wdi_lit", false)):  # illuminated wind direction indicators (AD 2.15; A14 5.1.1.5)
		for ws in ops.get("windsocks", []):
			sets.flood.add(ws.x, ws.y, hf.call(ws.x, ws.y) + 6.6, Color(1.0, 0.95, 0.85), Vector2.ZERO, 0.0, 0.0, false, 0.0, 0.8)
	_landing_t(facts, runways, hf, anchor, sets.flood)
	ObstacleLights.add(obstacles, sets.stop)
	for g in sets:
		counts[g] = sets[g].count
		var mi: MultiMeshInstance3D = sets[g].make_instance(mats[g], g)
		if mi:
			root.add_child(mi)
	var hs := Papi.housings(boxes, anchor)
	if hs:
		root.add_child(hs)
	# per 400 m cell (VisChunks): masts and lamp frames get draw distances; the light pools stay (the night look from afar)
	for cell in VisChunks.cells(masts, func(m): return m.p):
		for m in ApronFloodlights.meshes(cell, hf, anchor, mats.get("pool")):
			if m.name != "flood_pools":
				VisRanges.set_range(m, VisChunks.cell_range(VisChunks.mast_size(cell)))
			root.add_child(m)
	var boards := StandBoards.boards(ops.get("stands", []), ops).filter(func(b): return OpsSolids.add_pole(
		"masts:" + icao, b.p, 0.3, StandBoards.H + StandBoards.BOARD.y, hf.call(b.p.x, b.p.y), "a stand number board"))
	root.add_child(StandBoards.build(boards, hf, anchor))
	return root
