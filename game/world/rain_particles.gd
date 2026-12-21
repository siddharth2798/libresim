class_name RainParticles
extends GPUParticles3D
## Rain streaks in a box around the camera (world/rain_streak.gdshader draws each one as a
## camera-facing streak along its velocity). The box follows the camera without rotating;
## particles move at the rain's velocity relative to the camera (fall + wind - aircraft),
## so streaks lean into the wind and stretch with airspeed.
## Two looks (look()): the cockpit keeps its bold streaks past the windshield; an outside camera sees what a real camera
## does in rain, faint thin streaks motion-stretched by the shutter, none within OUT_NEAR m of the lens and fewer of
## them (OUT_SHARE of the preset's budget). The old outside look was the cockpit's: 2 m smears at up to 55 % opacity from
## 1.2 m, a white sheet over a chase view at speed. Shader values are written only when they change (PERFORMANCE rule 10).

const BOX := 40.0  # emission box edge (m)
const FALL := 8.0  # heavy-rain drop fall speed (m/s)
const OUT_NEAR := 4.0  # m: an outside camera draws no streak nearer than this...
const OUT_SOFT := 3.0  # ...and fades them in over the next metres
const OUT_SHARE := 0.6  # share of the particle budget drawn for an outside camera
const OUT_ALPHA := Vector2(0.08, 0.2)  # outside opacity, light .. heavy rain
const OUT_WIDTH := 0.007  # m: outside streak width (cockpit 0.016)
const OUT_EXPOSURE := 0.012  # s: an outside streak is the distance a drop moves in this (about a 1/80 s shutter)

var max_count := 6000  # set from the graphics preset
var param_writes := 0  # shader / material values written (tests: a steady rain writes nothing after the first frame)
var _proc := ParticleProcessMaterial.new()
var _draw := ShaderMaterial.new()
var _sent := {}  # shader parameter -> value last written


func _ready() -> void:
	amount = maxi(max_count, 1)
	lifetime = 0.9
	preprocess = 0.9
	local_coords = true
	fixed_fps = 0
	interpolate = false
	visibility_aabb = AABB(Vector3.ONE * -BOX, Vector3.ONE * BOX * 2.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_proc.emission_box_extents = Vector3.ONE * BOX * 0.5
	_proc.gravity = Vector3.ZERO
	_proc.spread = 2.0
	_proc.particle_flag_align_y = true
	process_material = _proc
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0, 0)
	_draw.shader = preload("res://world/rain_streak.gdshader")
	q.material = _draw
	draw_pass_1 = q
	emitting = false


func set_max(n: int) -> void:
	max_count = maxi(n, 0)
	if n > 0 and amount != n:
		amount = n


## The streak look for a rain rate 0..1, the rain's speed past the camera (m/s) and the view:
## {streak_len m, width m, alpha, near_fade m, near_soft m, share of the budget drawn}.
static func look(rain: float, speed: float, outside: bool) -> Dictionary:
	var r := clampf(rain, 0.0, 1.0)
	if outside:
		return {"streak_len": clampf(speed * OUT_EXPOSURE, 0.12, 1.0), "width": OUT_WIDTH,
			"alpha": lerpf(OUT_ALPHA.x, OUT_ALPHA.y, r), "near_fade": OUT_NEAR, "near_soft": OUT_SOFT, "share": r * OUT_SHARE}
	return {"streak_len": clampf(0.35 + speed * 0.022, 0.35, 2.2), "width": 0.016,
		"alpha": lerpf(0.3, 0.55, r), "near_fade": 2.2, "near_soft": 1.0, "share": r}


## rain: rate 0..1; rel_vel: rain velocity relative to the camera (render frame, m/s);
## light: brightness of the streaks (ambient grey); cam: the active camera; outside: an outside view (not the cockpit).
func update_rain(rain: float, rel_vel: Vector3, light: Color, cam: Camera3D, outside := false) -> void:
	var on := rain > 0.005 and max_count > 0 and cam != null
	if on != emitting:
		emitting = on
	visible = on or emitting
	if cam == null:
		return
	global_position = cam.global_position + rel_vel * -lifetime * 0.5  # upstream so streaks pass the camera
	global_basis = Basis.IDENTITY
	var spd := rel_vel.length()
	var lk := look(rain, spd, outside)
	if absf(amount_ratio - lk.share) > 0.005:
		amount_ratio = lk.share
	var dir := (rel_vel / maxf(spd, 0.01)).snapped(Vector3.ONE * 0.01)
	var vel := snappedf(spd, 0.5)
	if _sent.get("dir") != dir or _sent.get("vel") != vel:  # the process material too: only on a change (rule 10)
		_sent["dir"] = dir
		_sent["vel"] = vel
		_proc.direction = dir
		_proc.initial_velocity_min = vel * 0.92
		_proc.initial_velocity_max = vel * 1.05
	_put("streak_len", snappedf(lk.streak_len, 0.02))
	_put("width", lk.width)
	_put("alpha", snappedf(lk.alpha, 0.005))
	_put("near_fade", lk.near_fade)
	_put("near_soft", lk.near_soft)
	_put("tint", Color(snappedf(light.r, 0.01), snappedf(light.g, 0.01), snappedf(light.b, 0.01)))


func _put(p: String, v: Variant) -> void:
	if _sent.get(p) == v:
		return
	_sent[p] = v
	param_writes += 1
	_draw.set_shader_parameter(p, v)
