class_name CloudLayer
extends MeshInstance3D
## Drives the full-screen volumetric cloud pass (volumetric_clouds.gdshader).
## Child of the camera. Noise textures are generated once (FastNoiseLite, seamless).
## The CPU copy of the density (for in-cloud fog) lives in SkyTime.cloud_density.
## High / Max march into a smaller view and upscale (world/cloud_upscale.gd); the mesh here stays the full-resolution path.

## Material.render_priority of the cloud quad (and the cloud upscale blit): after the heat shimmer (-10), before the
## sun glare (20). Distance sorting alone did not keep full-screen quads in this order.
const PRIORITY := 10

var steps := 24  # set by graphics presets
var light_steps := 1  # samples along the sun ray per march step (graphics presets: 1..4)
var max_dist := 25000.0  # m: end of the march (graphics presets "cloud_dist"); the cloud fades out before it
var detail_3d := false  # C1 shape (3D erosion, curl warp, per-cell tops): graphics preset "cloud_detail_3d", detail_3d_for
var adaptive := false  # C2 adaptive stepping (cloud_march.gdshaderinc): graphics preset "cloud_adaptive"
var shear := Vector2.ZERO  # m: lean downwind per 900 m of height (CloudShape.shear_now, set by SkyTime)
var life := Vector2.ZERO  # (storm clock s, amplitude): cells grow and decay (CloudCycle.life_now, set by SkyTime; C4)
var kind := ""  # the cloud kind (environment/cloud_kind, set by SkyTime): cumulus draws a 2.5 km slab on the 3D path
var slab := CloudField.THICK  # m: the drawn slab, CloudField.slab_m(kind, 3D drawn); the shader's cloud_thick
var tower_steps := 0  # C3 cumulonimbus towers: march steps across them (graphics preset "cloud_towers"; 0 = none)
var tower_wait := 0.0  # s until CloudTower.feed picks the cells again
var tower_writes := 0  # times the tower cell array was written (tests: only when a cell moved MOVE_M or the set changed)
var _tower_sent: Array = []
var _shape_bound := false  # the 3D noise textures are on the material (once CloudShape has built them)
var _mat := ShaderMaterial.new()
var _lo: NoiseTexture2D
var _hi: NoiseTexture2D
var _img_lo: Image
var _img_hi: Image
var base := 1400.0
var cover := 0.0
var drift := Vector2.ZERO
var air_haze := 1.8e-5  # clear-air haze extinction (1/m) for the clouds' aerial perspective (SkyTime)
var mean_d := Vector3.ZERO  # mean density at 20 / 50 / 80 % of the layer height (the far veil, _update_mean)
var _mean_key := -1
var shadow := Vector4.ZERO  # last cloud_shadow global: (base m, coverage, strength, drawn slab m)
var _screen: QuadMesh
var _up: CloudUpscale
## Write-on-change (PERFORMANCE-RULES 10): update_layer and set_inside run every frame, but most of their values
## stand still. Material uniforms go through a SkyParams (same steps as the sky); the ground-shadow globals through
## _set_global; the noise texture global is set once (re-setting a texture global re-queues every terrain material).
var _p := SkyParams.new(_mat)
var _globals_sent := {}
var global_writes := 0  # globals actually written (tests, profiling)
var _noise_published := false
const _GLOBAL_STEP := {&"cloud_uv_off": 1.0e-5, &"cloud_shadow": 0.002, &"cloud_sun": SkyParams.STEP_DIR}  # uv: 0.09 m


func _init() -> void:
	# air_haze is ~2e-5 1/m: any change counts; positions in metres follow at a centimetre
	_p.step_by_name = {&"air_haze": 0.0, &"max_dist": 1.0, &"cam_world": 0.01, &"wind_offset": 0.01, &"shear": 0.5, &"life_t": 1.0, &"life_amp": 0.002}


func _ready() -> void:
	_screen = QuadMesh.new()
	_screen.size = Vector2(1, 1)
	mesh = _screen
	_up = CloudUpscale.new()
	_up.name = "CloudUpscale"
	_up.bind(self)
	add_child(_up)
	_mat.shader = preload("res://world/volumetric_clouds.gdshader")
	CloudShape.start()  # the C1 noise, on a worker thread (the physics twin uses it on every preset)
	_lo = _noise(256, 0.012, 4, 1)
	_hi = _noise(256, 0.03, 3, 2)
	_lo.changed.connect(func(): _img_lo = _lo.get_image())
	_hi.changed.connect(func(): _img_hi = _hi.get_image())
	_mat.set_shader_parameter("noise_lo", _lo)
	_mat.set_shader_parameter("noise_hi", _hi)
	material_override = _mat
	extra_cull_margin = 1e6
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_offset = 1000.0  # after other transparents
	_mat.render_priority = PRIORITY


static func _noise(size: int, freq: float, octaves: int, seed: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = freq
	n.fractal_octaves = octaves
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.normalize = true
	t.noise = n
	return t


## Called by SkyTime each frame.
func update_layer(cam_world: Vector3, base_m: float, cov: float, dr: Vector2, sun_dir: Vector3, sun_col: Color, amb: Color, base_dark := 0.0) -> void:
	base = base_m
	cover = cov
	drift = dr
	visible = cover > 0.01 and steps > 0
	_p.stage(&"cam_world", cam_world)
	_p.stage(&"cloud_base", base)
	slab = CloudField.slab_m(kind, _shape_3d_on())
	_p.stage(&"cloud_thick", slab)
	_p.stage(&"coverage", cover)
	_p.stage(&"wind_offset", drift)
	_p.stage(&"sun_dir", sun_dir)
	_p.stage(&"sun_color", sun_col)
	_p.stage(&"ambient", amb)
	_p.stage(&"steps", steps)
	_p.stage(&"max_dist", max_dist)
	_p.stage(&"near_m", CloudTemporal.NEAR_CLEAR_M)
	_p.stage(&"air_haze", air_haze)
	_p.stage(&"light_steps", clampi(light_steps, 1, 4))
	_p.stage(&"base_dark", base_dark)
	_p.stage(&"shear", shear)
	_p.stage(&"life_t", life.x)  # a cell's life is 40 min long: a 1 s step is invisible
	_p.stage(&"life_amp", life.y)
	_p.stage(&"shape_3d", 1.0 if _shape_3d_on() else 0.0)
	_p.stage(&"adaptive", 1.0 if adaptive else 0.0)
	_p.flush()
	_update_mean()
	_publish_shadow(sun_dir, sun_col, base_dark)
	if _up != null and get_parent() is Camera3D:
		_up.call_deferred("sync")


## Tower march steps for a preset on this renderer: "cloud_towers" (0 on Low / Medium), none on the fallback.
static func tower_steps_for(preset: Dictionary, method: String) -> int:
	return int(preset.get("cloud_towers", 0)) if method != "gl_compatibility" else 0


## The storm cells to draw as towers (CloudTower.cells), the deck top z0, the tower top and the lean. The cell array is
## written only when the set changed or a cell moved CloudTower.MOVE_M (PERFORMANCE-RULES 10); no towers without the
## 3D shape (they are eroded with its noise).
func set_towers(list: Array, z0: float, top: float, lean_en: Vector2) -> void:
	if tower_steps <= 0 or not _shape_3d_on():
		list = []
	var dirty := list.size() != _tower_sent.size()
	for i in mini(list.size(), _tower_sent.size()):
		var a: Dictionary = list[i]
		var b: Dictionary = _tower_sent[i]
		if (a.center as Vector2).distance_to(b.center) > CloudTower.MOVE_M or absf(float(a.radius) - float(b.radius)) > 1.0:
			dirty = true
	if dirty:
		var arr := PackedVector4Array()
		arr.resize(CloudTower.MAX)
		for i in mini(list.size(), CloudTower.MAX):
			arr[i] = Vector4(list[i].center.x, list[i].center.y, float(list[i].radius), float(list[i].strength))
		_mat.set_shader_parameter("tower_cells", arr)
		_mat.set_shader_parameter("tower_n", mini(list.size(), CloudTower.MAX))
		_tower_sent = list.duplicate(true)
		tower_writes += 1
	_p.stage(&"tower_z0", z0)
	_p.stage(&"tower_top", top)
	_p.stage(&"tower_lean", lean_en)
	_p.stage(&"tower_steps", tower_steps)
	_p.flush()


## Whether the preset's cloud_detail_3d applies on this renderer: the Compatibility fallback keeps the cheap 2D path
## (CLOUD-PLAN: no new features there), whatever the preset.
static func detail_3d_for(preset: Dictionary, method: String) -> bool:
	return bool(preset.get("cloud_detail_3d", false)) and method != "gl_compatibility"


## True while the 3D shape is drawn: asked for (detail_3d) and its noise is on the material. The textures are made once,
## the first frame CloudShape has the noise (built off the main thread); until then the 2D shape is drawn.
func _shape_3d_on() -> bool:
	if detail_3d and not _shape_bound and CloudShape.is_ready():
		var t := CloudShape.textures()
		_mat.set_shader_parameter("shape_tex", t[0])
		_mat.set_shader_parameter("detail_3d", t[1])
		_shape_bound = true
	return detail_3d and _shape_bound


## Full-resolution march on this mesh. Off while CloudUpscale draws the half / quarter-res path (the node stays visible).
func set_screen_draw(on: bool) -> void:
	if on:
		mesh = _screen
	else:
		mesh = null


## Mean density of the layer at three heights (CPU twin of the shader's density over one 9 km noise tile), for
## the far veil beyond max_dist (volumetric_clouds.gdshader): recomputed when the coverage changes by 1 %.
func _update_mean() -> void:
	var key := (roundi(cover * 100.0) * 2 + (1 if _shape_3d_on() else 0)) * 10000 + roundi(slab)
	if key == _mean_key:
		return
	_mean_key = key
	var m := Vector3.ZERO
	const N := 12
	for k in 3:
		var sum := 0.0
		for j in N:
			for i in N:
				sum += density_at(Vector3((i + 0.5) * 9000.0 / N - drift.x, (j + 0.5) * 9000.0 / N - drift.y, base + slab * (0.2 + 0.3 * k)))
		m[k] = sum / (N * N)
	mean_d = m
	_mat.set_shader_parameter("mean_density", mean_d)


## In-cloud presentation (CloudInside): k the in-cloud factor, pocket_m a radius around the camera kept free of
## cloud (outside views, so the aircraft is not washed out by the march), glow a soft light towards the sun.
func set_inside(k: float, pocket_m: float, glow: Color, subject_w := 0.0) -> void:
	_p.stage(&"in_cloud", k)
	_p.stage(&"clear_r", pocket_m)
	_p.stage(&"glow_color", glow)
	_p.stage(&"vert_grad", CloudLook.VERT)
	_p.stage(&"subject_w", subject_w)
	_p.flush()


## Cloud shadows on the ground (terrain.gdshader): the same coverage noise, projected along the sun.
func _publish_shadow(sun_dir: Vector3, sun_col: Color, base_dark: float) -> void:
	var st := clampf(sun_col.get_luminance() * 1.1, 0.0, 1.0) * clampf(cover * 3.0, 0.0, 1.0) \
		* (1.0 - clampf(base_dark * 2.0, 0.0, 1.0)) * (1.0 if steps > 0 else 0.0)
	var wb := FloatingOrigin.wrap_base_value()
	shadow = Vector4(base, cover, st, slab)  # w: the drawn slab, so tall cells throw tall shadows (cloud_shadow.gdshaderinc)
	_set_global(&"cloud_shadow", shadow)
	_set_global(&"cloud_uv_off", Vector2(fposmod(wb.x + drift.x, 9000.0), fposmod(wb.y + drift.y, 9000.0)) / 9000.0)
	_set_global(&"cloud_sun", sun_dir.normalized())
	if not _noise_published and _img_lo != null:  # once the noise exists (its `changed` signal set _img_lo)
		_noise_published = true
		RenderingServer.global_shader_parameter_set("cloud_noise", _lo)
		global_writes += 1


func _set_global(name: StringName, v: Variant) -> void:
	if _globals_sent.has(name) and not SkyParams.changed(_globals_sent[name], v, _GLOBAL_STEP.get(name, -1.0)):
		return
	_globals_sent[name] = v
	RenderingServer.global_shader_parameter_set(name, v)
	global_writes += 1


## CPU copy of the drawn density at world ENU p (for in-cloud fog / effects): CloudField's twin on the shape this
## layer draws (2D or the C1 3D shape), with its shear.
func density_at(p: Vector3) -> float:
	return CloudField.density(p, base, cover, drift, shear, _shape_3d_on(), slab, life)
