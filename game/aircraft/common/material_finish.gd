class_name MaterialFinish
extends Node
## A320 roughness, metal, clearcoat, AO and panel normals. wheel_mat is shared with the C172.

const PANE := preload("res://aircraft/common/glass.gdshader")
const RAIN := preload("res://aircraft/common/windshield_rain.gdshader")
const WEATHER := preload("res://aircraft/common/weathering.gdshader")
const CABIN_COLOR := Color(1.0, 0.68, 0.40)
const CABIN_GLOW_MAX := 0.45
const PARKED_DIM := 0.35
const AO_AFFECT := 0.15
const _MODEL := "res://aircraft/a320/models/"

static var _weather: ShaderMaterial

## Roughness and metal per material; the clearcoat and paint tint follow the graphics preset (FinishTiers; tier -1 = the
## running preset). With the fuselage roughness / metal map bound, bind_maps turns its numbers into 1.0 multipliers.
static func table(aircraft_id: String, tier: int = -1) -> Dictionary:
	if aircraft_id != "a320":
		return {}
	var t := tier if tier >= 0 else FinishTiers.level()
	return {
		"a320_fuselage": FinishTiers.apply("a320_fuselage", {"roughness": 0.48, "metallic": 0.0}, t),
		"a320_engine": FinishTiers.apply("a320_engine", {"roughness": 0.36, "metallic": 0.02}, t),
		"a320_inlet": {"roughness": 0.14, "metallic": 1.0},
		"a320_spinner": {"roughness": 0.3, "metallic": 0.8},
		"a320_gear": {"roughness": 0.55, "metallic": 0.05},
		"wheel_mat": {"roughness": 0.9, "metallic": 0.0},
		"a320_glass": {"roughness": 0.08, "metallic": 0.05},
		"a320_fd_leather": {"roughness": 0.65, "metallic": 0.0},
		"a320_fd_glare": {"roughness": 0.7, "metallic": 0.0},
	}

static func legend_names() -> Array:
	return ["a320_fd_buttons", "a320_fcu", "a320_radio"]

static func cabin_glow(sun_elev_deg: float, on_ground: bool, engines_on: bool) -> float:
	var night := LightLogic.night_factor(sun_elev_deg)
	if night <= 0.0:
		return 0.0
	if on_ground and not engines_on:
		return night * PARKED_DIM
	return night

static func legend_energy(night: float, dim: float, powered: bool) -> float:
	if night <= 0.0 or not powered:
		return 0.0
	return night * (0.10 + 0.22 * clampf(dim, 0.0, 1.0))

static func _chart(exterior: bool) -> Dictionary:
	if not exterior:
		return {"ao": _MODEL + "interior_ao.png", "stem": "interior"}
	return {
		"a320_fuselage": {"ao": _MODEL + "exterior_ao.png", "normal": _MODEL + "exterior_panels.png", "scale": 0.65, "stem": "exterior_panels"},
		"a320_engine": {"ao": _MODEL + "exterior_ao.png", "normal": _MODEL + "exterior_engine_panels.png", "scale": 0.55, "stem": "exterior_engine_panels"},
		"a320_gear": {"ao": _MODEL + "exterior_ao.png", "stem": "exterior_gear"},
		"a320_plain_333": {"ao": _MODEL + "exterior_ao.png"},
	}

static func bind_maps(mat: BaseMaterial3D, tex: Texture2D = null, exterior: bool = true) -> void:
	if mat == null or mat.resource_name == "wheel_mat":
		return
	var spec: Dictionary = {}
	if exterior:
		spec = _chart(true).get(mat.resource_name, {})
		if spec.is_empty():
			return
	elif mat.resource_name == "" or mat.resource_name == "a320_glass" or mat.resource_name == "a320_screen":
		return
	else:
		spec = _chart(false)
	var ao: Texture2D = tex if tex != null else _load_tex(str(spec.get("ao", "")))
	if ao != null:
		mat.ao_texture = ao
		mat.ao_enabled = true
		mat.ao_light_affect = AO_AFFECT
	_bind_scalar_maps(mat, str(spec.get("stem", "")))
	if not spec.has("scale"):
		return
	var nrm: Texture2D = tex if tex != null else _load_tex(str(spec.get("normal", "")))
	if nrm == null:
		return
	mat.normal_enabled = true
	mat.normal_texture = nrm
	mat.normal_scale = float(spec.scale)

## <stem>_rm.png (R roughness, G metal; tools/a320_surface_maps.py, in the strength the player chose: FinishDetail) when it is in the repo: the map holds the absolute values,
## so the material's numbers become 1.0 multipliers.
static func _bind_scalar_maps(mat: BaseMaterial3D, stem: String) -> void:
	var rm := _load_tex(FinishDetail.rm_path(stem)) if stem != "" else null
	if rm == null:
		return
	mat.roughness_texture = rm
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic_texture = rm
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness = 1.0
	mat.metallic = 1.0

static func _load_tex(path: String) -> Texture2D:
	return FinishMaps.of(path)

static func restamp(mat: BaseMaterial3D) -> void:
	if mat == null or mat.resource_name == "wheel_mat":
		return
	var spec: Dictionary = table("a320").get(mat.resource_name, {})
	if not spec.is_empty():
		_write(mat, spec)
	bind_maps(mat)

static func _wants(name: String, spec: Dictionary, exterior: bool) -> bool:
	if name == "":
		return false
	if spec.has(name) or (exterior and _chart(true).has(name)):
		return true
	return not exterior and name != "a320_glass" and name != "a320_screen" and name != "wheel_mat"

static func stamp_surfaces(root: Node, aircraft_id: String, exterior: bool) -> void:
	var spec := table(aircraft_id)
	if spec.is_empty() or root == null:
		return
	var made := {}
	var pane: ShaderMaterial
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mesh_mat := mesh.surface_get_material(i)
			var src_name := mesh_mat.resource_name if mesh_mat != null else ""
			if exterior and str(mi.name).begins_with("FanLCFM56"):
				if not made.has("a320_fan"):
					made["a320_fan"] = _fan_blade(mi as MeshInstance3D, i)
				(mi as MeshInstance3D).set_surface_override_material(i, made["a320_fan"])
				continue
			if src_name == FinishDetail.DECALS:
				FinishDetail.dress(mi as MeshInstance3D, i)
				continue
			if not _wants(src_name, spec, exterior):
				continue
			var inst := mi as MeshInstance3D
			if src_name == "a320_glass" and not exterior:
				if pane == null:
					pane = _pane(spec[src_name])
				inst.set_surface_override_material(i, pane)
				continue
			if made.has(src_name):
				inst.set_surface_override_material(i, made[src_name])
				continue
			var active := inst.get_active_material(i)
			var base: BaseMaterial3D = null
			if active is BaseMaterial3D:
				base = active
			elif mesh_mat is BaseMaterial3D:
				base = mesh_mat
			if base == null:
				continue
			var d := base.duplicate() as BaseMaterial3D
			d.resource_name = src_name
			if spec.has(src_name):
				_write(d, spec[src_name])
			bind_maps(d, null, exterior)
			if exterior and src_name == "a320_fuselage":
				d.next_pass = _weather_mat() if FinishTiers.weathered(FinishTiers.level()) else null
			elif exterior and src_name == "a320_glass":
				_cabin_glass(d)
			made[src_name] = d
			inst.set_surface_override_material(i, d)

static func _fan_blade(mi: MeshInstance3D, i: int) -> BaseMaterial3D:
	var active := mi.get_active_material(i)
	var base := active as BaseMaterial3D
	if base == null and mi.mesh != null:
		base = mi.mesh.surface_get_material(i) as BaseMaterial3D
	if base == null:
		base = StandardMaterial3D.new()
	var d := base.duplicate() as BaseMaterial3D
	d.resource_name = "a320_fan"
	_write(d, {"roughness": 0.4, "metallic": 0.72})
	d.normal_enabled = false
	d.albedo_color = Color(0.42, 0.43, 0.45)
	return d

static func _write(mat: BaseMaterial3D, spec: Dictionary) -> void:
	mat.roughness = float(spec.roughness)
	mat.metallic = float(spec.metallic)
	mat.clearcoat_enabled = spec.has("clearcoat")  # a tier without one turns it off (FinishTiers)
	if spec.has("clearcoat"):
		mat.clearcoat = float(spec.clearcoat)
		mat.clearcoat_roughness = float(spec.clearcoat_roughness)
	if spec.has("tint"):
		mat.albedo_color = spec.tint

static func _pane(spec: Dictionary) -> ShaderMaterial:
	var sh := ShaderMaterial.new()
	sh.shader = PANE
	sh.set_shader_parameter("pane_roughness", float(spec.roughness))
	sh.set_shader_parameter("pane_metallic", float(spec.metallic))
	return sh

static func _cabin_glass(mat: BaseMaterial3D) -> void:
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission = CABIN_COLOR
	mat.emission_enabled = false
	FinishDetail.shades(mat)
	if mat.next_pass == null:
		var drops := ShaderMaterial.new()
		drops.shader = RAIN
		mat.next_pass = drops

static func _weather_mat() -> ShaderMaterial:
	if _weather == null:
		_weather = ShaderMaterial.new()
		_weather.shader = WEATHER
		_weather.set_shader_parameter("amount", 0.0)
		FinishDetail.push(_weather)
	return _weather

static func _glow_now() -> float:
	var on := false
	var n := clampi(int(Props.get_f("engine/count", 2.0)), 1, 8)
	for i in n:
		on = on or Props.get_b("engines/%d/running" % (i + 1))
	return cabin_glow(LightLogic.sun_elev_now(), Props.get_b("fdm/wow", true), on)

func follow(glb: Node, cg: Vector3, def: AircraftDef) -> void:
	_glb = glb
	_def = def
	_cg = cg
	_model = get_parent() as Node3D
	_weather_mat()  # made even on Low, so a preset raised in flight finds the exhausts bound
	FinishTiers.bind_exhaust(_weather, def)
	_weather.set_shader_parameter("cg", cg)
	_weather.set_shader_parameter("amount", 1.0)
	FinishDetail.push(_weather)
	add_to_group(&"aircraft_finish")
	_push_frame()
	_paint_glass(_glow_now() * CABIN_GLOW_MAX)
	_tier = FinishTiers.level()
	var g := get_node_or_null("/root/Graphics")
	if g != null and g.has_signal("changed"):
		g.changed.connect(_on_preset)

## The player changed the strength of the surface detail or the wear (FinishDetail.changed).
func refresh() -> void:
	if _glb != null:
		FinishTiers.retier(_glb, _tier)
		FinishDetail.push(_weather)
		PaintHd.on_preset(self, _glb, _def)

func _on_preset(_p: String) -> void:
	var t := FinishTiers.level()
	if t != _tier and _glb != null:
		_tier = t
		FinishTiers.retier(_glb, t)
	PaintHd.on_preset(self, _glb, _def)

func _process(_dt: float) -> void:
	var e := _glow_now() * CABIN_GLOW_MAX
	if not is_equal_approx(e, _glow):
		_glow = e
		_paint_glass(e)
	if _model != null and FinishTiers.weathered(_tier):  # Low draws no weathering pass: nothing to feed
		_push_frame()

func _exit_tree() -> void:
	if _weather != null:
		_weather.set_shader_parameter("amount", 0.0)

func _push_frame() -> void:
	if _model == null or _weather == null:
		return
	_weather.set_shader_parameter("aircraft_inv", _model.global_transform.affine_inverse())

func _paint_glass(energy: float) -> void:
	if _glb == null:
		return
	for mi in _glb.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mesh_mat := mesh.surface_get_material(i)
			if mesh_mat == null or mesh_mat.resource_name != "a320_glass":
				continue
			var live := (mi as MeshInstance3D).get_active_material(i) as StandardMaterial3D
			if live == null:
				continue
			live.emission = CABIN_COLOR
			live.emission_enabled = energy > 0.001
			live.emission_energy_multiplier = energy

var _glb: Node
var _def: AircraftDef
var _model: Node3D
var _cg := Vector3.ZERO
var _glow := -1.0
var _tier := FinishTiers.HIGH
