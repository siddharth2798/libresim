class_name FinishTiers
extends RefCounted
## How much exterior finish the graphics preset pays for (Graphics preset key "finish", MaterialFinish reads it):
##   0 Low     plain paint: no clearcoat, no weathering pass (one draw of the fuselage, not two)
##   1 Medium  soft clearcoat, leading-edge dirt and exhaust soot (the weathering next pass)
##   2 High+   glossy clearcoat that mirrors the sky at grazing angles, like fresh airliner paint
## The roughness / metal map (tools/a320_surface_maps.py), the panel normals and the AO are bound on every tier: they are
## texture reads, not passes. Paint is toned to a real white (TINT, about 0.88 albedo) so a low sun under AgX does not
## clip it to a flat white shape.

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const TINT := Color(0.88, 0.88, 0.9)
## Clearcoat [amount, roughness] per tier, for the materials that carry one.
const COAT := {
	"a320_fuselage": [[0.0, 0.0], [0.22, 0.4], [0.42, 0.14]],
	"a320_engine": [[0.0, 0.0], [0.16, 0.45], [0.3, 0.24]],
}


## The tier of the running preset (High when the Graphics autoload is absent).
static func level() -> int:
	var g := _graphics()
	return of_preset(str(g.get("preset"))) if g != null else HIGH


## The tier of preset `preset` (its "finish" key; High for an unknown preset).
static func of_preset(preset: String) -> int:
	var g := _graphics()
	var presets: Dictionary = g.get_script().get_script_constant_map().get("PRESETS", {}) if g != null else {}
	return clampi(int(presets.get(preset, {}).get("finish", HIGH)), LOW, HIGH)


static func _graphics() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Graphics") if tree != null else null


## `row` (a MaterialFinish table row) with this tier's clearcoat and tint. A tier without a coat drops the keys, so
## MaterialFinish._write turns the coat off on a live material when the preset goes down.
static func apply(name: String, row: Dictionary, tier: int) -> Dictionary:
	var out := row.duplicate()
	if COAT.has(name):
		var c: Array = COAT[name][clampi(tier, LOW, HIGH)]
		out.erase("clearcoat")
		out.erase("clearcoat_roughness")
		if float(c[0]) > 0.0:
			out["clearcoat"] = float(c[0])
			out["clearcoat_roughness"] = float(c[1])
	if name == "a320_fuselage":
		out["tint"] = TINT
	return out


## Whether the fuselage carries the weathering next pass on this tier.
static func weathered(tier: int) -> bool:
	return tier >= MEDIUM


## The weathering pass's soot streaks start at the aircraft.json "exhausts" nozzles (up to 4).
static func bind_exhaust(weather: ShaderMaterial, def: AircraftDef) -> void:
	var n := 0
	for e in def.section("exhausts").get("list", []):
		if n >= 4 or not (e is Dictionary):
			continue
		var p: Array = e.get("pos", [])
		if p.size() < 3:
			continue
		var raw: Array = e.get("dir", [1.0, 0.0, 0.0])
		var dir := Vector3(float(raw[0]), float(raw[1]), float(raw[2])) if raw.size() >= 3 else Vector3(1, 0, 0)
		if dir.length_squared() < 1e-8:
			dir = Vector3(1, 0, 0)
		weather.set_shader_parameter("nozzle%d" % n, Vector3(float(p[0]), float(p[1]), float(p[2])))
		weather.set_shader_parameter("dir%d" % n, dir)
		n += 1
	weather.set_shader_parameter("nozzle_count", float(n))


## The preset changed in flight: restamp every live exterior material of `glb` (the livery copies included) for `tier`.
## Runs once per preset change, never per frame.
static func retier(glb: Node, tier: int) -> void:
	var tab := MaterialFinish.table("a320", tier)
	for mi in glb.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat == null or mat.resource_name == "wheel_mat" or not tab.has(mat.resource_name):
				continue
			MaterialFinish._write(mat, tab[mat.resource_name])
			MaterialFinish.bind_maps(mat)
			if mat.resource_name == "a320_fuselage":
				mat.next_pass = MaterialFinish._weather_mat() if weathered(tier) else null
