class_name ObstacleLights
extends RefCounted
## Red obstacle lights on the obstacles the AIP lists as lit (AD 2.10; FINDINGS_visual.md V11), from
## data/processed/obstacles.json {icao: [[x, y, z m AMSL, type], ...]} (tools/building/obstacle_lights.py). Type 0 is a low
## intensity light, steady red; type 1 a medium intensity one (45 m and up), red, 60 flashes a minute (A14 6.2.3, Type B:
## 20 to 60). They join the airport's "stop" group: one more draw call at most (an airport without lit runways), on at
## night and in low visibility like every light of that group, built and freed with the airport.

const FILE := "obstacles.json"
const FLASH := 2.0  # LightSet mode 2 + phase: 1 Hz, on half the time (world/light_point.gdshaderinc)
const SIZE := [1.0, 2.2]  # by type: 10 to 32 cd against 2000 cd, held down so a town does not outshine its runway


## The file's rows by airport; {} for scenery made before it existed.
static func load_all() -> Dictionary:
	if not FileAccess.file_exists(Paths.data(FILE)):
		return {}
	var d = Paths.load_json(FILE)
	return d if d is Dictionary else {}


## Adds the lights of one airport to s. Each flasher's phase comes from its position, so they do not blink as one.
static func add(rows: Array, s: LightSet) -> void:
	for r in rows:
		var kind := clampi(int(r[3]), 0, 1)
		var mode := 0.0 if kind == 0 else FLASH + phase(float(r[0]), float(r[1]))
		s.add(r[0], r[1], r[2], RunwayLightLayout.RED, Vector2.ZERO, 0.0, 0.0, false, mode, SIZE[kind])


static func phase(e: float, n: float) -> float:
	return snappedf(fposmod(e * 0.137 + n * 0.071, 0.95), 0.01)
