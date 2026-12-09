class_name CloudBolt
extends RefCounted
## Where a lightning strike happens (docs/CLOUD-PLAN.md C6). WeatherFx picks the moment; this picks the place: inside one
## of the storm cells near the camera (CloudTower.cells, the same cells as the towers, rain curtains and storm winds),
## or, without storm cells, somewhere in the deck MIN_M..MAX_M away. The clouds are lit from inside around it (the
## shader's `bolt`, R_M), the scene-wide flash fades with its distance (reach), and the thunder takes its distance.

const MIN_M := 3000.0
const MAX_M := 20000.0
const R_M := 2500.0  # glow radius inside the cloud (the shader's BOLT_R)
const CELL_Z := Vector2(1500.0, 6000.0)  # m above the base, inside a storm cell
const DECK_Z := Vector2(300.0, 1500.0)  # m above the base, in a deck


## The strike's place (ENU) for a camera at cam_w, the storm cells near it and the cloud base.
static func place(cam_w: Vector3, cells: Array, base_m: float, rng: RandomNumberGenerator) -> Vector3:
	if not cells.is_empty():
		var c: Dictionary = cells[rng.randi() % cells.size()]
		var a := rng.randf() * TAU
		var r := rng.randf() * 0.6 * float(c.radius)
		var ce: Vector2 = c.center
		return Vector3(ce.x + cos(a) * r, ce.y + sin(a) * r, base_m + rng.randf_range(CELL_Z.x, CELL_Z.y))
	var a2 := rng.randf() * TAU
	var d := rng.randf_range(MIN_M, MAX_M)
	return Vector3(cam_w.x + cos(a2) * d, cam_w.y + sin(a2) * d, base_m + rng.randf_range(DECK_Z.x, DECK_Z.y))


## Share of the scene-wide flash a strike dist_m away gives: full within MIN_M, a quarter by 30 km.
static func reach(dist_m: float) -> float:
	return 1.0 - 0.75 * smoothstep(MIN_M, 30000.0, dist_m)
