extends RefCounted
## Cumulonimbus towers (docs/CLOUD-PLAN.md C3): the storm cells drawn as towers with anvils on High and up. Structure
## and the GDScript twin (CloudTower) only; pictures are muted captures (USAGE "Cumulonimbus towers").

const INC := "res://world/cloud_tower.gdshaderinc"
const Z0 := 3700.0  # a deck top (base 1200 + the 2.5 km slab)
const TOP := 11000.0


static func _const(src: String, name: String) -> float:
	var m := RegEx.create_from_string("const float " + name + " = ([0-9.eE+-]+);").search(src)
	return float(m.get_string(1)) if m != null else NAN


func test_shader_numbers_twin_the_script() -> String:
	var src := FileAccess.get_file_as_string(INC)
	var want := {"TOWER_CORE_K": CloudTower.CORE_K, "TOWER_ANVIL_K": CloudTower.ANVIL_K, "TOWER_ANVIL_M": CloudTower.ANVIL_M,
		"TOWER_TOP_FADE_M": CloudTower.TOP_FADE_M, "TOWER_MAX_M": CloudTower.REACH_M, "TOWER_BULGE_M": CloudTower.BULGE_M,
		"TOWER_BULGE_K": CloudTower.BULGE_K, "TOWER_ERODE": CloudTower.ERODE, "TOWER_SHARP": CloudTower.SHARP,
		"TOWER_TURRET_M": CloudTower.TURRET_M, "TOWER_TURRET_K": CloudTower.TURRET_K}
	for k in want:
		if not is_equal_approx(_const(src, k), float(want[k])):
			return "%s = %s in the shader, %s in CloudTower" % [k, _const(src, k), want[k]]
	if not src.contains("uniform vec4 tower_cells[4]") or CloudTower.MAX != 4:
		return "the shader holds CloudTower.MAX (4) cells"
	var vol := FileAccess.get_file_as_string("res://world/volumetric_clouds.gdshader")
	for s in ['#include "res://world/cloud_tower.gdshaderinc"', "tower_span(ro, rd,", "if (towers_first) tower_march(", "exp(-t_first *"]:
		if not vol.contains(s):
			return "the raymarch lacks '%s' (towers marched in depth order with the deck)" % s
	return ""


func test_cells_are_the_storm_cells() -> String:
	var t_s := 1234.0
	var wind := Vector2(6.0, -2.0)
	var cam := Vector2(15000.0, -8000.0)
	var towers := CloudTower.cells(cam, t_s, wind, 0.8)
	var curtains := VfogRules.storm_cells(cam, t_s, wind, 0.8)
	if towers.is_empty() or towers.size() > CloudTower.MAX:
		return "storms 0.8 should give 1..4 towers, got %d" % towers.size()
	for i in mini(towers.size(), curtains.size()):
		if (towers[i].center as Vector2).distance_to(curtains[i].center) > 1e-3:
			return "tower %d is not the rain curtain's cell" % i
	for tw in towers:  # each is a CloudStorm cell at its drifted centre
		var q: Vector2 = tw.center - wind * (CloudStorm.DRIFT_K * t_s)
		var cl := CloudStorm.cell(floori(q.x / CloudStorm.CELL_M), floori(q.y / CloudStorm.CELL_M), 0.8, 7)
		if not cl.on or CloudStorm.center_at(cl, t_s, wind).distance_to(tw.center) > 1e-3:
			return "a tower is not where CloudStorm puts its cell"
	return "" if CloudTower.cells(cam, t_s, wind, 0.0).is_empty() else "no storms, no towers"


func test_tower_shape() -> String:
	var cell := {"center": Vector2.ZERO, "radius": 2000.0, "strength": 1.0}
	var lean := Vector2(3000.0, 0.0)
	if CloudTower.density(Vector3(0, 0, Z0 - 10.0), cell, Z0, TOP, lean) != 0.0 or CloudTower.density(Vector3(3000, 0, TOP + 10.0), cell, Z0, TOP, lean) != 0.0:
		return "nothing below the deck top or above the tower top"
	if CloudTower.density(Vector3(0, 0, 6000.0), cell, Z0, TOP, lean) < 0.3:
		return "the column core must be cloud"
	if CloudTower.density(Vector3(20000, 0, 6000.0), cell, Z0, TOP, lean) != 0.0:
		return "nothing far from the cell"
	var h := TOP - Z0
	if CloudTower.radius_at(2000.0, 0.99, h) < 2.5 * CloudTower.radius_at(2000.0, 0.5, h):
		return "the anvil must spread well beyond the column"
	# the top sits downwind: at 95 % height the cloud is around center + lean * 0.9, not over the cell
	var z := Z0 + 0.95 * h
	var down := CloudTower.density(Vector3(lean.x * 0.9025, 0, z), cell, Z0, TOP, lean)
	var up := CloudTower.density(Vector3(-lean.x * 0.9025 - 6000.0, 0, z), cell, Z0, TOP, lean)
	if down <= up:
		return "the anvil must lean downwind (%.2f downwind vs %.2f upwind)" % [down, up]
	if CloudTower.lean(Vector2(100, 0)).length() > CloudTower.LEAN_MAX + 1e-3:
		return "the lean is capped"
	return ""


func test_presets_and_write_on_change() -> String:
	for p in ["low", "medium"]:
		if CloudLayer.tower_steps_for(Graphics.PRESETS[p], "mobile") != 0:
			return "%s draws no towers (physics only)" % p
	for p in ["high", "ultra", "max"]:
		if CloudLayer.tower_steps_for(Graphics.PRESETS[p], "forward_plus") <= 0:
			return "%s draws towers" % p
		if CloudLayer.tower_steps_for(Graphics.PRESETS[p], "gl_compatibility") != 0:
			return "the fallback draws no towers"
	var layer := CloudLayer.new()
	layer.steps = 24
	layer._ready()
	CloudShape.ensure()
	layer.detail_3d = true
	layer.tower_steps = 16
	layer.update_layer(Vector3.ZERO, 1200.0, 1.0, Vector2.ZERO, Vector3.UP, Color.WHITE, Color.GRAY)
	var a := [{"center": Vector2(5000, 0), "radius": 2000.0, "strength": 0.9}]
	var moved_a_little := [{"center": Vector2(5050, 0), "radius": 2000.0, "strength": 0.9}]
	var moved := [{"center": Vector2(5150, 0), "radius": 2000.0, "strength": 0.9}]
	var w0 := layer.tower_writes
	layer.set_towers(a, Z0, TOP, Vector2.ZERO)
	layer.set_towers(a, Z0, TOP, Vector2.ZERO)
	layer.set_towers(moved_a_little, Z0, TOP, Vector2.ZERO)
	var after_small := layer.tower_writes - w0
	layer.set_towers(moved, Z0, TOP, Vector2.ZERO)
	var n: int = layer._mat.get_shader_parameter("tower_n")
	layer.tower_steps = 0
	layer.set_towers(moved, Z0, TOP, Vector2.ZERO)
	var off: int = layer._mat.get_shader_parameter("tower_n")
	layer.free()
	if after_small != 1:
		return "the cell array must be written once, not again for a 50 m move (%d writes)" % after_small
	if n != 1:
		return "a 150 m move must be written (tower_n %d)" % n
	return "" if off == 0 else "no towers when the preset has none"


func test_the_drawn_tower_is_flown_through() -> String:
	var c := {"cover": 1.0, "base_m": 1200.0, "convection": 0.6, "storms": 0.8, "precip": 0.9, "land": 1.0, "heat": 0.5,
		"kind": CloudField.CUMULONIMBUS, "drift": Vector2.ZERO, "wind_en": Vector2(5.0, 0.0), "shear": Vector2.ZERO}
	var cells := CloudTower.cells_near(Vector2.ZERO, 0.0, c.wind_en, 0.8)
	if cells.is_empty():
		return "storms 0.8 should put a cell near the origin"
	var ce: Vector2 = cells[0].center
	var z := 1200.0 + CloudField.CU_DEPTH + 2000.0
	var p := Vector3(ce.x + CloudTower.lean(c.wind_en).x * 0.06, ce.y, z)
	var want := CloudTower.density_all(p, cells, 1200.0 + CloudField.CU_DEPTH, CloudField.CB_TOP_M, CloudTower.lean(c.wind_en))
	var got: float = CloudPhysics.evaluate(c, p, z, 0.0).density
	if want < 0.2:
		return "the test point should be inside the tower (%.2f)" % want
	return "" if got >= want - 1e-6 else "the physics must include the drawn tower (%.3f < %.3f)" % [got, want]


func test_the_column_is_broad_and_lumpy() -> String:
	# a 2 km cell: 1.5 km from the axis at 40 % height is still cloud on average (a broad cumulonimbus, not a pillar:
	# the old 0.75 core ended at ~1.4 km), and round that ring the density varies (turrets), it is no smooth cylinder
	CloudShape.ensure()
	var cell := {"center": Vector2.ZERO, "radius": 2000.0, "strength": 1.0}
	var lo := 1.0
	var hi := 0.0
	var sum := 0.0
	for i in 32:
		var a := TAU * float(i) / 32.0
		var d := CloudTower.density(Vector3(cos(a) * 1500.0, sin(a) * 1500.0, Z0 + 0.4 * (TOP - Z0)), cell, Z0, TOP, Vector2.ZERO)
		lo = minf(lo, d)
		hi = maxf(hi, d)
		sum += d
	if sum / 32.0 < 0.2:
		return "the column should be broad: mean density %.2f at 1.5 km from a 2 km cell's axis" % (sum / 32.0)
	return "" if hi - lo > 0.3 else "the tower's edge should be lumpy (density %.2f..%.2f round one ring)" % [lo, hi]


func test_haze_thins_with_height() -> String:
	var vol := FileAccess.get_file_as_string("res://world/volumetric_clouds.gdshader")
	if not is_equal_approx(_const(vol, "HAZE_H"), CloudLook.HAZE_H):
		return "HAZE_H = %s in the shader, %s in CloudLook" % [_const(vol, "HAZE_H"), CloudLook.HAZE_H]
	if not vol.contains("haze_height_mean(ro.z, ro.z + rd.z * th)"):
		return "the clouds' haze must use the path's mean height"
	if absf(CloudLook.haze_height_mean(0.0, 0.0) - 1.0) > 1e-6 or absf(CloudLook.haze_height_mean(-50.0, 0.0) - 1.0) > 1e-3:
		return "full haze at sea level"
	var low := CloudLook.haze_height_mean(0.0, 1000.0)
	var mid := CloudLook.haze_height_mean(3000.0, 6000.0)
	var high := CloudLook.haze_height_mean(10000.0, 11000.0)
	if not (low > mid and mid > high and mid < 0.35 and high < 0.05):
		return "haze must fall with height (%.2f, %.2f, %.2f)" % [low, mid, high]
	# symmetric in its ends and continuous at the short-path switch
	if absf(CloudLook.haze_height_mean(3000.0, 6000.0) - CloudLook.haze_height_mean(6000.0, 3000.0)) > 1e-6:
		return "the mean must not depend on the ray's direction"
	return "" if absf(CloudLook.haze_height_mean(2000.0, 2001.5) - CloudLook.haze_height_mean(2000.0, 2000.5)) < 1e-3 else "the mean jumps at short paths"
