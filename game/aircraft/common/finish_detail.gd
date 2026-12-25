class_name FinishDetail
extends RefCounted
## How strong the fine detail of the airliner paint is: two choices of the player (Options, Graphics), on every preset that has
## the pass they need (FinishTiers.weathered: Medium and up; the roughness map is on every preset).
##   aircraft_detail  Off | Subtle | Normal | Strong   the roughness / metal map of that strength, and the rivets
##   aircraft_wear    Clean | Light | Used | Heavy     dirt, soot and worn edges (weathering.gdshader)
## And the signs on the skin: decal_mat().

const MODEL := "res://aircraft/a320/models/"
const RM := {"Off": "_rm_plain", "Subtle": "_rm_subtle", "Normal": "_rm", "Strong": "_rm_strong"}
const RIVETS := {"Off": 0.0, "Subtle": 0.5, "Normal": 1.0, "Strong": 1.8}
const WEAR := {"Clean": 0.0, "Light": 0.45, "Used": 1.0, "Heavy": 1.8}
const SIGN_M := 0.36  # size of a sign, for the distance it is drawn to (VisRanges.end_for)
const HALF_LENGTH := 19.0  # the signs are one mesh with its centre in mid-fuselage
const DECALS := "a320_decals"

const SHADE_GLOW := Color(0.13, 0.11, 0.09)  # what a pulled-down window shade lets through of the cabin light

## Parts too small to see from far: start of the node name -> size of what has to be made out (m).
const SMALL := {"detail_lines_": 0.12, "detail_hoses_": 0.12, "detail_clamps_": 0.1, "detail_placard": 0.12, "detail_tyre_text_": 0.15,
	"detail_door_handles": 0.2, "detail_door_recesses": 0.2, "detail_hub_": 0.4, "detail_brake_": 0.5}
const SPREAD_M := {"detail_door_handles": 15.0, "detail_door_recesses": 15.0}  # one mesh for all doors: its middle to the far ones

static var _shade_map: ImageTexture
static var _decals := preload("res://aircraft/common/decals.gdshader")


static func detail() -> String:
	var v := str(UserOptions.get_v("aircraft_detail"))
	return v if RM.has(v) else "Normal"


static func wear() -> String:
	var v := str(UserOptions.get_v("aircraft_wear"))
	return v if WEAR.has(v) else "Light"


## The roughness / metal map file of `stem` for the chosen strength (the normal one where a stem has no strengths).
static func rm_path(stem: String) -> String:
	var p: String = MODEL + stem + str(RM[detail()]) + ".png"
	return p if ResourceLoader.exists(p) else MODEL + stem + "_rm.png"


## The strengths on the weathering pass.
static func push(weather: ShaderMaterial) -> void:
	weather.set_shader_parameter("wear", WEAR[wear()])
	weather.set_shader_parameter("rivets", RIVETS[detail()])
	if weather.get_shader_parameter("wear_map") == null and ResourceLoader.exists(MODEL + "exterior_wear.png"):
		weather.set_shader_parameter("wear_map", load(MODEL + "exterior_wear.png"))


## A choice changed in the options: every live airliner takes it (MaterialFinish.refresh).
static func changed(tree: SceneTree) -> void:
	tree.call_group(&"aircraft_finish", &"refresh")


## The material of the signs. PaintPipeline.override hands it the painted sheets by the meta "paint" ({atlas file: parameter}).
static func decal_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = DECALS
	m.shader = _decals
	m.render_priority = 1  # after the paint's weathering pass
	m.set_shader_parameter("sheet", load(MODEL + "exterior_decals.png"))
	var sheets := {MODEL + "exterior_fuselage.png": "paint", MODEL + "exterior_engine.png": "paint_engine"}
	for p in sheets:
		m.set_shader_parameter(sheets[p], load(p))
	m.set_meta(&"paint", sheets)
	return m


## The signs choose their ink by the paint under them: `mat` learns the new sheet of the atlas file `atlas` if it is theirs.
static func repaint_sign(mat: Material, atlas: String, sheet: Texture2D) -> void:
	if mat is ShaderMaterial and mat.get_meta(&"paint", {}).has(atlas):
		mat.set_shader_parameter(mat.get_meta(&"paint")[atlas], sheet)


## The night glow of the cabin windows: bright below the window shade, faint behind it. The glass carries the place of the
## shade's edge in UV2 (tools/blender/a320_hires/cabin.py glow_uv); glass without it (the cockpit) reads 0 and glows whole.
static func shades(mat: BaseMaterial3D) -> void:
	if _shade_map == null:
		var img := Image.create_empty(4, 64, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		img.fill_rect(Rect2i(0, 32, 4, 31), SHADE_GLOW)  # the last row stays white: v 0 blends with it where textures repeat
		_shade_map = ImageTexture.create_from_image(img)
	mat.emission_energy_multiplier = 0.0
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_on_uv2 = true
	mat.emission_texture = _shade_map


## The small parts are drawn only while they can be seen (PERFORMANCE-RULES 15), and never cast shadows.
static func small_parts(glb: Node) -> void:
	for mi in glb.find_children("detail_*", "MeshInstance3D", true, false):
		for start in SMALL:
			if str(mi.name).begins_with(start):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				VisRanges.set_range(mi, VisRanges.end_for(SMALL[start]) + float(SPREAD_M.get(start, 0.0)))


## Signs cast no shadow and are drawn only while they can be seen.
static func dress(mi: MeshInstance3D, i: int) -> void:
	mi.set_surface_override_material(i, decal_mat())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	VisRanges.set_range(mi, VisRanges.end_for(SIGN_M) + HALF_LENGTH)
