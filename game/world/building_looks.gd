class_name BuildingLooks
extends RefCounted
## Regional building looks (docs/BUILDINGS-PLAN.md "Regional looks"): wall, roof and parapet colours per region, read
## once from building_looks.json and handed to the building shaders as uniforms (building_palette.gdshaderinc). Every
## tile has one look, so each look is one shared material: no extra draw calls, and a new region needs no shader code.

const PATH := "res://world/building_looks.json"
const ROWS := ["walls", "informal_walls", "flat", "informal_flat", "tile", "sheet"]  # twin of the shader's ROW_*
const PER_ROW := 5  # colours per row, twin of LOOK_COLOURS
## Tiles built before the looks carry a colour set in the wall height (0 city, 1 konkan, 2 kerala).
const LEGACY := ["mumbai", "konkan", "kerala"]

static var _looks: Array = []


static func all() -> Array:
	if _looks.is_empty():
		_looks = Paths.load_res_json(PATH)["looks"]
	return _looks


static func index_of(id: String) -> int:
	for i in all().size():
		if all()[i]["id"] == id:
			return i
	return 0


## Look of a tile without a LOOK trailer, from its old region bits.
static func of_legacy(region: int) -> int:
	return index_of(LEGACY[clampi(region, 0, LEGACY.size() - 1)])


## The colours of a look as the shader's look_pal: per row PER_ROW x (r, g, b, cumulative share).
static func palette(look: Dictionary) -> PackedVector4Array:
	var out := PackedVector4Array()
	for row in ROWS:
		var cols: Array = look.get(row, look.get(row.trim_prefix("informal_"), []))
		var sum := 0.0
		for i in PER_ROW:
			var c: Array = cols[mini(i, cols.size() - 1)]
			sum = sum + float(c[0]) if i < cols.size() - 1 else 1.0
			out.append(Vector4(c[1], c[2], c[3], sum))
	return out


## Set a look's uniforms on a building material (once, when the material is made).
static func apply(mat: ShaderMaterial, index: int) -> void:
	var look: Dictionary = all()[clampi(index, 0, all().size() - 1)]
	mat.set_shader_parameter("look_pal", palette(look))
	var cap = look["cap"]
	mat.set_shader_parameter("look_cap", Vector4(cap[0], cap[1], cap[2], 1.0) if cap != null else Vector4())
	mat.set_shader_parameter("look_window", float(look["window"]))
	mat.set_shader_parameter("look_stilts", 1.0 if look["stilts"] else 0.0)
