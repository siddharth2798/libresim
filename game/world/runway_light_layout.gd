class_name RunwayLightLayout
extends RefCounted
## ICAO Annex 14 / FAA runway lights for one runway (pure layout, no nodes): edge lights every <= 60 m (white; last 600 m or last
## third yellow toward the far end on instrument runways), green threshold / red end bars across the full width, green wing bars
## on long or precision runways, centreline lights every 15 m (white, alternating red/white 900-300 m from the end, red in the last
## 300 m), touchdown-zone barrettes over the first 900 m of ILS ends.
## A runway descriptor r (AirportLights.describe): a, b (Vector2 ENU ends), len, width, u (unit a->b), ils (Array[bool] per end),
## instrument, centreline, and per end the eAIP thr / rex / lda / spec (older dicts without them: no offsets).
## eAIP offsets (A14 5.3.8-5.3.12): no runway lights on the pavement before a runway extremity (stopway, blast pad); edge
## lights over a displaced threshold's area show red toward that end's approach; green threshold and wing bars at the landing
## threshold, red end bar at the runway extremity; touchdown zone from the threshold. spec (AD 2.14) can shorten the lit edge
## (edge_m from the threshold), drop the threshold bars, the red end bar ahead of the end, the wing bars or the touchdown
## zone, add touchdown-zone lights, set the centreline spacing (centre_m) and light a stopway red (A14 5.3.16).

const WHITE := Color(1.0, 0.92, 0.78)
const YELLOW := Color(1.0, 0.68, 0.18)
const GREEN := Color(0.12, 1.0, 0.45)
const RED := Color(1.0, 0.09, 0.04)
const BLUE := Color(0.12, 0.28, 1.0)

const EDGE_SPACING := 60.0
const EDGE_OUT := 1.5  # edge lights outside the runway edge
const CENTRE_SPACING := 15.0  # AD 2.14 centre_m (15 or 30 m) where given
const EDGE_LIFT := 0.35  # elevated fixtures
const INSET_LIFT := 0.08


## All runway-surface lights of r into s.
static func build(r: Dictionary, hf: Callable, s: LightSet) -> void:
	edges(r, hf, s)
	for i in 2:
		threshold_bar(r, i, hf, s)
	if r.centreline:
		centreline(r, hf, s)
	for i in 2:
		if bool(spec(r, i).get("tdz", r.ils[i])):
			touchdown_zone(r, i, hf, s)
		stopway(r, i, hf, s)


## Paved end position and inward unit vector of end i (0 = a, 1 = b).
static func end_frame(r: Dictionary, i: int) -> Array:
	return [r.a, r.u] if i == 0 else [r.b, -r.u]


## Landing threshold position and inward unit vector of end i (the paved end unless displaced).
static func threshold_frame(r: Dictionary, i: int) -> Array:
	var f := end_frame(r, i)
	return [f[0] + f[1] * off(r, "thr", i), f[1]]


## eAIP offset key ("thr" | "rex") of end i in metres from its paved end; 0 for descriptors without it.
static func off(r: Dictionary, key: String, i: int) -> float:
	return float(r[key][i]) if r.has(key) else 0.0


static func spec(r: Dictionary, i: int) -> Dictionary:
	return r.spec[i] if r.has("spec") else {}


## Landing distance of end i (threshold to the far runway extremity).
static func lda(r: Dictionary, i: int) -> float:
	return float(r.lda[i]) if r.has("lda") else float(r.len)


## The lit stretch of the runway in metres from a: [from, to] (runway extremities, shortened by an AD 2.14 edge_m).
static func lit_span(r: Dictionary) -> Vector2:
	var span := Vector2(off(r, "rex", 0), r.len - off(r, "rex", 1))
	var lit := false
	var unlit := false
	for i in 2:
		var e := float(spec(r, i).get("edge_m", -1.0))
		if e > 0.0:
			var t := off(r, "thr", i)
			var p := Vector2(t, t + e) if i == 0 else Vector2(r.len - t - e, r.len - t)
			span = Vector2(maxf(span.x, p.x), minf(span.y, p.y))
			lit = true
		elif e == 0.0:
			unlit = true
	return Vector2.ZERO if unlit and not lit else span  # edge_m 0 at every end that says: no edge lights


## Colour of an edge light dist_to_end metres before the far end, seen by a pilot rolling toward it.
static func edge_color(dist_to_end: float, r: Dictionary, length := -1.0) -> Color:
	var L: float = r.len if length < 0.0 else length
	if r.instrument and dist_to_end < minf(600.0, L / 3.0):
		return YELLOW
	return WHITE


## Colour of the k-th centreline light dist_to_end metres before the far end.
static func centre_color(dist_to_end: float, k: int) -> Color:
	if dist_to_end < 300.0:
		return RED
	if dist_to_end < 900.0:
		return RED if k % 2 == 0 else WHITE
	return WHITE


## Edge lights over the lit span. Instrument runways and runways with a displaced threshold have a beam per direction:
## each shows its own caution zone, and red toward the approach over a displaced threshold's area.
static func edges(r: Dictionary, hf: Callable, s: LightSet) -> void:
	var span := lit_span(r)
	var L := span.y - span.x
	if L <= 1.0:
		return
	var u: Vector2 = r.u
	var side: Vector2 = Vector2(u.y, -u.x) * (r.width * 0.5 + EDGE_OUT)
	var t0 := off(r, "thr", 0)
	var t1: float = r.len - off(r, "thr", 1)
	var two: bool = r.instrument or t0 > span.x + 1.0 or t1 < span.y - 1.0
	var n := maxi(ceili(L / EDGE_SPACING), 1)
	for k in n + 1:
		var along: float = span.x + L * k / n
		var c: Vector2 = r.a + u * along
		for sg in [-1.0, 1.0]:
			var p: Vector2 = c + side * sg
			var h: float = hf.call(p.x, p.y) + EDGE_LIFT
			if two:
				s.add(p.x, p.y, h, RED if along < t0 - 1.0 else edge_color(span.y - along, r, L), -u, 3.0, 0.12)
				s.add(p.x, p.y, h, RED if along > t1 + 1.0 else edge_color(along - span.x, r, L), u, 3.0, 0.12)
			else:
				s.add(p.x, p.y, h, WHITE, u, 2.0, 0.25, true)


## Green threshold lights (beam out along the approach) at the landing threshold of end i, wing bars on long or precision
## runways, and red end lights (beam back along the runway) at its runway extremity, each across the full width.
static func threshold_bar(r: Dictionary, i: int, hf: Callable, s: LightSet) -> void:
	var f := end_frame(r, i)
	var d: Vector2 = f[1]
	var t: Vector2 = f[0] + d * off(r, "thr", i)
	var e: Vector2 = f[0] + d * off(r, "rex", i)
	var side := Vector2(d.y, -d.x)
	var half: float = r.width * 0.5
	var n := maxi(int(r.width / 3.0), 4)
	var green := bool(spec(r, i).get("threshold", true))
	var red := bool(spec(r, 1 - i).get("end", true))  # the end bar ahead of the reciprocal's roll
	for k in n + 1:
		var w: Vector2 = side * (-half + r.width * k / n) - d * 0.5
		if green:
			s.add(t.x + w.x, t.y + w.y, hf.call(t.x + w.x, t.y + w.y) + INSET_LIFT, GREEN, -d, 2.0, 0.04, false, 0.0, 1.1)
		if red and (k % 2 == 0 or t.distance_to(e) > 1.0):
			s.add(e.x + w.x, e.y + w.y, hf.call(e.x + w.x, e.y + w.y) + INSET_LIFT, RED, d, 2.0, 0.03, false, 0.0, 1.0)
	if green and bool(spec(r, i).get("wing", r.ils[i] or r.len >= 1800.0)):
		for sg in [-1.0, 1.0]:
			for k in 5:  # the innermost in the line of the edge lights, 10 m outward (A14 5.3.10.8)
				var p2: Vector2 = t + side * sg * (half + EDGE_OUT + k * 2.5) - d * 0.5
				s.add(p2.x, p2.y, hf.call(p2.x, p2.y) + EDGE_LIFT, GREEN, -d, 2.0, 0.04, false, 0.0, 1.1)


## Inset centreline lights every centre_m (15 m by default, 30 m where AD 2.14 says) between the runway extremities, each
## with a beam per direction.
static func centreline(r: Dictionary, hf: Callable, s: LightSet) -> void:
	var u: Vector2 = r.u
	var lo := off(r, "rex", 0)
	var hi: float = r.len - off(r, "rex", 1)
	var sp := float(r.get("centre_m", CENTRE_SPACING))
	var n := int((hi - lo - sp) / sp)
	for k in n + 1:
		var along: float = lo + sp * 0.5 + k * sp
		if along > hi:
			break
		var p: Vector2 = r.a + u * along + Vector2(u.y, -u.x) * 0.6
		var h: float = hf.call(p.x, p.y) + INSET_LIFT
		s.add(p.x, p.y, h, centre_color(hi - along, k), -u, 6.0, 0.02, false, 0.0, 0.75)
		s.add(p.x, p.y, h, centre_color(along - lo, n - k), u, 6.0, 0.02, false, 0.0, 0.75)


## Half the gap between the inner touchdown-zone barrettes: the touchdown-zone marking's gauge (A14 5.3.13.2; the 22.5 m
## gauge of RunwayMarkings.aiming_point on runways of 55 m and wider).
static func tdz_gauge(width: float) -> float:
	return 11.25 if width >= 55.0 else 9.0


## Touchdown-zone lights: pairs of 3-light white barrettes every 30 m over the first 900 m past the threshold.
static func touchdown_zone(r: Dictionary, i: int, hf: Callable, s: LightSet) -> void:
	var f := threshold_frame(r, i)
	var t: Vector2 = f[0]
	var d: Vector2 = f[1]
	var side := Vector2(d.y, -d.x)
	var g := tdz_gauge(r.width)
	var along := 60.0
	while along <= minf(900.0, lda(r, i) * 0.5):
		for sg in [-1.0, 1.0]:
			for k in 3:
				var p: Vector2 = t + d * along + side * sg * (g + k * 1.5)
				s.add(p.x, p.y, hf.call(p.x, p.y) + INSET_LIFT, WHITE, -d, 4.0, 0.02, false, 0.0, 0.7)
		along += 30.0


## Red stopway lights (A14 5.3.16) on the stopway at paved end i (r.stop[i] metres of it): two rows in line with the edge
## lights at most 60 m apart and a row across its far end, all seen only by an aircraft rolling toward that end.
static func stopway(r: Dictionary, i: int, hf: Callable, s: LightSet) -> void:
	var len_m := float(r.stop[i]) if r.has("stop") else 0.0
	if len_m <= 1.0:
		return
	var f := end_frame(r, i)
	var e: Vector2 = f[0]
	var d: Vector2 = f[1]  # inward: the rolling aircraft comes from there, so the beam looks along d
	var side := Vector2(d.y, -d.x)
	var half: float = r.width * 0.5
	var n := maxi(ceili(len_m / EDGE_SPACING), 1)
	for k in n:  # from the paved end inward, short of the runway extremity (its red end bar is there)
		var c: Vector2 = e + d * (len_m * k / n)
		for sg in [-1.0, 1.0]:
			var p: Vector2 = c + side * sg * (half + EDGE_OUT)
			s.add(p.x, p.y, hf.call(p.x, p.y) + EDGE_LIFT, RED, d, 3.0, 0.0)
	var m := maxi(int(r.width / 6.0), 2)
	for k in range(1, m):
		var q: Vector2 = e + side * (-half + r.width * k / m)
		s.add(q.x, q.y, hf.call(q.x, q.y) + INSET_LIFT, RED, d, 2.0, 0.0, false, 0.0, 1.0)
