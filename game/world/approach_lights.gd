class_name ApproachLights
extends RefCounted
## Approach lighting systems (pure layout), by the AD 2.14 type and length of the end (RunwayLightLayout.spec: approach
## "cat2" | "cat1" | "sals" | "none", approach_m) or, without them, by rule of thumb:
## - precision: a centreline of 5-light white barrettes every 30 m to the system's length (900 m by default), a crossbar
##   at 300 m (CAT I, A14 5.3.4.10) plus one at 150 m and red side-row barrettes over the inner 270 m (CAT II / III only,
##   A14 5.3.4.22), and sequenced flashers ("the rabbit") from the far end in to 330 m, 2 Hz. ILS ends without AIP facts
##   get the CAT I pattern.
## - simple (SALS): 3-light barrettes every 60 m to its length (420 m by default), crossbar at 300 m when it reaches it.
##   Other ends of runways >= 1200 m get one by default; shorter runways none.
## Fixtures stand LIFT above the ground under them (no pole is drawn, so they must not float where the approach ground falls away).
## Both start at the landing threshold (RunwayLightLayout.threshold_frame), over the displaced area when it is displaced.

const LIFT := 0.6
const FULL_LEN := 900.0
const SIMPLE_LEN := 420.0
const FLASH_IN := 330.0  # flashers from the far end down to here
const FLASH_SPAN := 0.6  # fraction of the 0.5 s cycle the sequence takes
const SIDE_ROWS := 270.0  # CAT II / III red side rows from the threshold out to here


## The approach system of end i: [kind ("cat2", "cat1", "sals", "none"), length m].
static func kind(r: Dictionary, i: int) -> Array:
	var sp := RunwayLightLayout.spec(r, i)
	var k := str(sp.get("approach", ""))
	if k == "":
		k = "cat1" if r.ils[i] else ("sals" if r.len >= 1200.0 else "none")
	var dflt := FULL_LEN if k.begins_with("cat") else SIMPLE_LEN
	return [k, float(sp.get("approach_m", dflt))]


## Approach lights of end i of runway r: steady lights into s, flashers into flash.
static func build(r: Dictionary, i: int, hf: Callable, s: LightSet, flash: LightSet) -> void:
	var ks := kind(r, i)
	if ks[0] == "cat1" or ks[0] == "cat2":
		precision(r, i, hf, s, flash, ks[1], ks[0] == "cat2")
	elif ks[0] == "sals":
		simple(r, i, hf, s, ks[1])


static func _h(hf: Callable, p: Vector2) -> float:
	return hf.call(p.x, p.y) + LIFT


## Barrette distances: every step metres out to len_m, plus one at len_m when the last falls 15 m or more short of it.
static func stations(step: float, len_m: float) -> Array:
	var out := []
	var d := step
	while d <= len_m + 1.0:
		out.append(d)
		d += step
	if out.is_empty() or len_m - float(out[-1]) >= 15.0:
		out.append(len_m)
	return out


## Flash phase (0..1 of the cycle) of a flasher dist metres out of a system len_m long: the farthest fires first.
static func flash_phase(dist: float, len_m := FULL_LEN) -> float:
	return (len_m - dist) / maxf(len_m - FLASH_IN, 30.0) * FLASH_SPAN


static func precision(r: Dictionary, i: int, hf: Callable, s: LightSet, flash: LightSet, len_m := FULL_LEN,
		cat2 := false) -> void:
	var f := RunwayLightLayout.threshold_frame(r, i)
	var t: Vector2 = f[0]
	var o: Vector2 = -f[1]  # outward, along the approach
	var side := Vector2(o.y, -o.x)
	var W := RunwayLightLayout.WHITE
	for dist: float in stations(30.0, len_m):
		var c := t + o * dist
		for k in range(-2, 3):  # centreline barrette
			var p: Vector2 = c + side * k * 1.05
			s.add(p.x, p.y, _h(hf, p), W, o, 3.0, 0.04, false, 0.0, 1.1)
		if cat2 and dist <= SIDE_ROWS:  # red side-row barrettes, in line with the touchdown zone
			for sg in [-1.0, 1.0]:
				for k in 3:
					var p2: Vector2 = c + side * sg * (RunwayLightLayout.tdz_gauge(r.width) + k * 1.5)
					s.add(p2.x, p2.y, _h(hf, p2), RunwayLightLayout.RED, o, 3.0, 0.04, false, 0.0, 1.0)
		if (cat2 and is_equal_approx(dist, 150.0)) or is_equal_approx(dist, 300.0):
			var reach := 7.5 if dist < 200.0 else 15.0
			for sg in [-1.0, 1.0]:
				var w := 3.0 if dist < 200.0 else 4.5
				while w <= reach + 0.1:
					var p3: Vector2 = c + side * sg * w
					s.add(p3.x, p3.y, _h(hf, p3), W, o, 3.0, 0.04, false, 0.0, 1.1)
					w += 1.5
		if dist >= FLASH_IN - 1.0:
			var p4: Vector2 = c - o * 2.0
			flash.add(p4.x, p4.y, _h(hf, p4) + 0.4, Color(0.85, 0.9, 1.0), o, 2.0, 0.05, false,
				1.0 + flash_phase(dist, len_m), 1.6)


static func simple(r: Dictionary, i: int, hf: Callable, s: LightSet, len_m := SIMPLE_LEN) -> void:
	var f := RunwayLightLayout.threshold_frame(r, i)
	var t: Vector2 = f[0]
	var o: Vector2 = -f[1]
	var side := Vector2(o.y, -o.x)
	var W := RunwayLightLayout.WHITE
	for dist: float in stations(60.0, len_m):
		var c := t + o * dist
		for k in range(-1, 2):
			var p: Vector2 = c + side * k * 1.0
			s.add(p.x, p.y, _h(hf, p), W, o, 3.0, 0.05, false, 0.0, 1.0)
		if is_equal_approx(dist, 300.0):
			for sg in [-1.0, 1.0]:
				for k in 4:
					var p2: Vector2 = c + side * sg * (4.5 + k * 3.5)
					s.add(p2.x, p2.y, _h(hf, p2), W, o, 3.0, 0.05, false, 0.0, 1.0)
