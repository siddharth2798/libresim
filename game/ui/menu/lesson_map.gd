class_name LessonMap
extends RefCounted
## "Where you start" of a lesson or challenge (training/lessons.json, challenges.json, read only) on the region map of
## the Training and Challenges screen (lesson_map_page.gd, SetupMap): the airport, its runway lit and the start arrow (on
## the runway, or in the air on the extended centreline with the dashed approach track, the same geometry as
## airport_page.gd), and how to frame it: close in on the airport for a runway start, wide enough for the start and the
## runway for an air start (so an air start is never off the edge, as it was on the old small diagram). Also the pins:
## how many items start at each airport. Pure statics over airport records ({icao, runways, taxiways}, the shape
## AirportData.load_all() gives; tests pass their own), no nodes.

const CLOSE_ACROSS_NM := 2.4  # a runway start: inside SetupMapAirport.CLOSE_NM, so the runways and their idents show
const AIR_MARGIN_NM := 2.0  # an air start: this much map past the start and past the threshold
const RUNWAY_MARGIN_NM := 0.5  # a runway start: the runway's length plus this

static var _all: Array = []  # AirportData.load_all(), read on first use


## {ok, icao, runways, taxiways, runway (ident), start: {pos, heading, from, label}} of a lesson; ok = false when its
## airport or runway is not in `airports` (the page then shows the text only). `airports` empty = the game's data.
static func spec(lesson: Dictionary, airports := []) -> Dictionary:
	var s: Dictionary = lesson.get("setup", {})
	var icao := str(s.get("airport", ""))
	var want := str(s.get("runway", ""))
	var out := {"ok": false, "icao": icao, "runways": [], "taxiways": [], "runway": want, "start": {}}
	var apt := airport(icao, airports)
	if apt.is_empty():
		return out
	for r in apt.runways:
		for e in r.ends:
			if str(e.ident) != want:
				continue
			var h := deg_to_rad(float(e.heading_true))
			var thr := Vector2(float(e.x), float(e.y))
			var f := Vector2(sin(h), cos(h))
			if str(s.get("start", "runway")) == "air":
				var nm := float(s.get("air_nm", 5.0))
				out.start = {"pos": thr - f * nm * 1852.0, "heading": float(e.heading_true), "from": thr, "label": "%s nm out" % FailuresLogic.fmt(nm)}
			else:
				out.start = {"pos": thr + f * 25.0, "heading": float(e.heading_true), "from": Vector2.INF, "label": ""}
			out.ok = true
			out.runways = apt.runways
			out.taxiways = apt.get("taxiways", [])
			return out
	return out


## The airport record of `icao` in `airports` (empty = AirportData.load_all(), cached); {} when absent.
static func airport(icao: String, airports := []) -> Dictionary:
	if airports.is_empty():
		if _all.is_empty():
			_all = AirportData.load_all()
		airports = _all
	for a in airports:
		if str(a.icao) == icao:
			return a
	return {}


## What the region map shows for `sp` (a spec): {selected (icao), sel: {runway, stand}, start (or {}), centre (world
## metres, or null: frame the airport as Free flight does), across_nm}. A runway start frames the airport close in; an
## air start frames the start, the dashed track and the threshold with AIR_MARGIN_NM to spare.
static func view_of(sp: Dictionary) -> Dictionary:
	var out := {"selected": str(sp.get("icao", "")), "sel": {"runway": str(sp.get("runway", "")), "stand": ""},
		"start": {}, "centre": null, "across_nm": CLOSE_ACROSS_NM}
	if not bool(sp.get("ok", false)):
		out.across_nm = SetupMap.FIT_NM
		return out
	var st: Dictionary = sp.start
	out.start = st
	var from: Vector2 = st.get("from", Vector2.INF)
	if from == Vector2.INF:  # the whole runway you take off from, not just its threshold
		var rw := _runway_of(sp)
		out.centre = st.pos if rw.is_empty() else (rw[0] + rw[1]) * 0.5
		if not rw.is_empty():
			out.across_nm = maxf(CLOSE_ACROSS_NM * 0.6, rw[0].distance_to(rw[1]) / 1852.0 + RUNWAY_MARGIN_NM)
		return out
	var pos: Vector2 = st.pos
	out.centre = (from + pos) * 0.5
	out.across_nm = from.distance_to(pos) / 1852.0 + 2.0 * AIR_MARGIN_NM
	return out


## The two ends ([Vector2, Vector2]) of the runway in `sp` that has its ident, [] when none has.
static func _runway_of(sp: Dictionary) -> Array:
	for r in sp.get("runways", []):
		for e in r.ends:
			if str(e.ident) == str(sp.get("runway", "")):
				return [Vector2(float(r.ends[0].x), float(r.ends[0].y)), Vector2(float(r.ends[1].x), float(r.ends[1].y))]
	return []


## icao -> how many of `items` (lessons or challenges) start there, for the map's pins.
static func pins(items: Array) -> Dictionary:
	var out := {}
	for it in items:
		var icao := str((it.get("setup", {}) as Dictionary).get("airport", ""))
		if icao != "":
			out[icao] = int(out.get(icao, 0)) + 1
	return out


## Index of the first of `items` that starts at `icao`, -1 when none does (a click on a pinned airport selects it).
static func first_at(items: Array, icao: String) -> int:
	for i in items.size():
		if str((items[i].get("setup", {}) as Dictionary).get("airport", "")) == icao:
			return i
	return -1
