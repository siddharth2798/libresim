extends Node
## The second A320 exterior pass: signs, strengths of detail and wear, window shades, openings and thrust line
## (aircraft/common/finish_detail.gd, tools/blender/a320_hires/, tools/a320_surface_maps.py).

const Ext := preload("res://tests/test_a320_exterior_detail.gd")
const MODEL := "res://aircraft/a320/models/"
const GLB := MODEL + "exterior.glb"
const SIGNS := 55
const PORTAL_SHADERS := ["decals", "weathering"]  # drawn on the closed skin, which stays in the model behind an open door


static func _mesh(root: Node, n: String) -> Mesh:
	var mi := root.find_child(n, true, false) as MeshInstance3D
	return mi.mesh if mi != null else null


## The thrust and the engine ground contacts act where the engines are drawn (they were 12 cm inboard).
func test_thrust_line_is_at_the_modelled_engines() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var fan := {}
	for side in ["L", "R"]:
		fan[side] = Ext._data(Ext._at(root.find_child("pivot_fan_" + side, true, false), root).origin).y
	root.free()
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://aircraft/a320/config.json"))
	var ys := _engine_ys(cfg, [])
	if ys.size() != 4:
		return "expected two engines and two engine contacts, found y %s" % str(ys)
	for y: float in ys:
		var want: float = fan.L if y < 0.0 else fan.R
		if absf(y - want) > 0.01:
			return "force at y %.3f, the engine is at %.3f" % [y, want]
	return ""


func _engine_ys(v: Variant, out: Array) -> Array:
	if v is Dictionary:
		var p: Variant = v.get("pos_m")
		if p is Array and (v.has("tsfc_kg_per_n_s") or (v.get("type") == "STRUCTURE" and absf(p[1]) > 5.0 and absf(p[1]) < 6.5)):
			out.append(float(p[1]))
		for k in v:
			_engine_ys(v[k], out)
	elif v is Array:
		for x in v:
			_engine_ys(x, out)
	return out


## Every door that opens has its gap in the model at the same place, or an open door would not fit its frame.
func test_door_gaps_match_the_doors_that_open() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var pts := Ext._points(root, "detail_door_gaps")
	root.free()
	if pts.is_empty():
		return "no door gaps in the model"
	for d: Dictionary in AircraftDef.load_def("a320").section("ground").doors:
		var lo := Vector2(INF, INF)
		var hi := -lo
		for p in pts:
			if p.y * float(d.side) > 0.0 and absf(p.x - float(d.x_m)) < float(d.w_m) * 0.5 + 0.15:
				if d.kind == "passenger" or p.z < -0.6:
					lo = lo.min(Vector2(p.x, p.z))
					hi = hi.max(Vector2(p.x, p.z))
		if absf((lo.x + hi.x) * 0.5 - float(d.x_m)) > 0.04 or absf(hi.x - lo.x - float(d.w_m)) > 0.08:
			return "%s: gap x %.3f to %.3f, door centre %.3f width %.2f" % [d.id, lo.x, hi.x, d.x_m, d.w_m]
		if absf(lo.y - float(d.sill_z_m)) > 0.06 or absf(hi.y - lo.y - float(d.h_m)) > 0.12:
			return "%s: gap z %.3f to %.3f, sill %.3f height %.2f" % [d.id, lo.y, hi.y, d.sill_z_m, d.h_m]
	return ""


func test_every_strength_has_its_map_and_a_choice() -> String:
	for pair in [["aircraft_detail", FinishDetail.RM], ["aircraft_wear", FinishDetail.WEAR]]:
		if UserOptions.CHOICES[pair[0]] != (pair[1] as Dictionary).keys():
			return "%s: the choices and the strengths differ" % pair[0]
		if not UserOptions.DEFAULTS[pair[0]] in UserOptions.CHOICES[pair[0]]:
			return "%s: the default is no choice" % pair[0]
	var was := [UserOptions.get_v("aircraft_detail"), UserOptions.get_v("aircraft_wear")]
	var weather := ShaderMaterial.new()
	weather.shader = preload("res://aircraft/common/weathering.gdshader")
	var seen := {}
	var last := -1.0
	var bad := ""
	for i in 4:
		UserOptions._v["aircraft_detail"] = UserOptions.CHOICES.aircraft_detail[i]
		UserOptions._v["aircraft_wear"] = UserOptions.CHOICES.aircraft_wear[i]
		FinishDetail.push(weather)
		var path := FinishDetail.rm_path("exterior_panels")
		seen[path] = true
		if not ResourceLoader.exists(path):
			bad = path + " is missing"
		var w := float(weather.get_shader_parameter("wear"))
		if w <= last:
			bad = "wear %s is not stronger than the one before" % UserOptions.CHOICES.aircraft_wear[i]
		last = w
	UserOptions._v["aircraft_detail"] = was[0]
	UserOptions._v["aircraft_wear"] = was[1]
	if bad == "" and seen.size() != 4:
		bad = "the four strengths share maps: %s" % str(seen.keys())
	if bad == "" and weather.get_shader_parameter("wear_map") == null:
		bad = "no wear map on the weathering pass"
	return bad


func test_signs_are_a_mesh_of_their_own_that_reads_the_paint() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var mesh := _mesh(root, "detail_decals")
	var arr: Array = mesh.surface_get_arrays(0) if mesh != null else []
	root.free()
	if arr.is_empty() or arr[Mesh.ARRAY_TEX_UV2] == null or arr[Mesh.ARRAY_COLOR] == null:
		return "no signs, or they lost the place of their paint or their ink"
	var spots := {}
	for uv in (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
		if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
			return "a sign reads its paint at %s, off the sheet" % str(uv)
		spots[uv.snappedf(0.0001)] = true
	if absi(spots.size() - SIGNS) > 4:  # one spot for a whole sign; two may share one
		return "%d paint spots for %d signs" % [spots.size(), SIGNS]
	var m := FinishDetail.decal_mat()
	for p in ["sheet", "paint", "paint_engine"]:
		if m.get_shader_parameter(p) == null:
			return "signs without " + p
	var host := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	host.add_child(mi)
	mi.set_surface_override_material(0, m)
	var red := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGB8))
	PaintPipeline.override(host, MODEL + "exterior_fuselage.png", red)
	var got = m.get_shader_parameter("paint")
	var blue := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGB8))
	load("res://ui/menu/livery_preview_paint.gd").assign(host, MODEL + "exterior_fuselage.png", blue)
	var menu = m.get_shader_parameter("paint")
	host.free()
	if menu != blue:
		return "the livery page does not recolour the signs"
	return "" if got == red else "a new livery does not reach the signs"


## A multiplying layer halves the picture on the Mobile renderer (the whole fuselage was grey on Medium).
func test_dirt_multiplies_only_on_forward_plus() -> String:
	var code := (load("res://aircraft/common/weathering.gdshader") as Shader).code
	var guard := code.find("#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS")
	var other := code.find("#else")
	if guard < 0 or code.count("blend_mul") != 1 or not (guard < code.find("blend_mul") and code.find("blend_mul") < other):
		return "blend_mul outside the Forward+ branch"
	return "" if code.contains("ALPHA = 1.0 - dot(keep") else "no alpha version for the other renderers"


## A corner of the exhaust sign was pulled 45 mm aside where the grid met a gap, and that sign lay across the reverser doors,
## so it would hang in the air with the reversers open. Flat cells of a sign are rectangles; none lies on a moving door.
func test_signs_are_straight_and_off_the_reverser_doors() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	var mi := root.find_child("detail_decals", true, false) as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var at := Ext._at(mi, root)
	var doors := []
	for d: MeshInstance3D in root.find_children("Reverser?Door*", "MeshInstance3D", true, false):
		doors.append((Ext._at(d, root) * d.get_aabb()).grow(0.005))
	root.free()
	if doors.size() != 8:
		return "%d reverser doors" % doors.size()
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		var p := [at * pts[idx[t]], at * pts[idx[t + 1]], at * pts[idx[t + 2]]]
		var widest := 0.0
		for k in 3:
			widest = maxf(widest, rad_to_deg((p[(k + 1) % 3] - p[k]).angle_to(p[(k + 2) % 3] - p[k])))
			if doors.any(func(b): return b.has_point(p[k])):
				return "a sign lies on a reverser door at %s" % p[k]
		if absf(widest - 90.0) > 12.0:
			return "a sign is bent at %s: %.0f degrees" % [p[0], widest]
	return ""


## Whatever shows the model without the sign shader (a picture tool, a new screen) shows no signs, not white boxes.
func test_signs_without_their_shader_do_not_show() -> String:
	var root := (load("res://aircraft/a320/models/exterior.glb") as PackedScene).instantiate()
	var mi := root.find_child("detail_decals", true, false) as MeshInstance3D
	var m := mi.mesh.surface_get_material(0) as BaseMaterial3D
	var hidden := m != null and m.albedo_color.a == 0.0 and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	root.free()
	return "" if hidden else "the plain material of the signs is visible"


func test_open_doorways_hide_what_is_on_the_closed_door() -> String:
	for n in PORTAL_SHADERS:
		var code := FileAccess.get_file_as_string("res://aircraft/common/%s.gdshader" % n)
		if not code.contains("stencil_mode read, compare_not_equal, %d;" % CabinDoorModel.PORTAL_REF):
			return n + " is drawn over an open doorway"
	return ""


## At night a pulled-down shade is dark, an open window bright, the cockpit's glass bright.
func test_night_glow_stops_at_the_window_shades() -> String:
	var glass := StandardMaterial3D.new()
	FinishDetail.shades(glass)
	if not glass.emission_on_uv2 or glass.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or glass.emission_texture == null:
		return "the glass does not follow the shades"
	var map := glass.emission_texture.get_image()
	var at := func(v: float) -> float: return map.get_pixel(0, clampi(int(v * map.get_height()), 0, map.get_height() - 1)).get_luminance()
	if at.call(0.0) < 0.9 or at.call(0.4) < 0.9 or at.call(0.6) > 0.2:
		return "clear glass must glow and glass behind a shade must not"
	var root := (load(GLB) as PackedScene).instantiate()
	var mesh := _mesh(root, "detail_cabin_glass")
	var arr: Array = mesh.surface_get_arrays(0)
	root.free()
	if arr[Mesh.ARRAY_TEX_UV2] == null:
		return "the panes do not know where their shades end"
	var span := {}  # window -> lowest and highest v
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var k := Vector2i(roundi(vs[i].x / 0.266), int(signf(vs[i].z)))
		var v: float = arr[Mesh.ARRAY_TEX_UV2][i].y
		var s: Vector2 = span.get(k, Vector2(1.0, 0.0))
		span[k] = Vector2(minf(s.x, v), maxf(s.y, v))
	var shut := 0
	var clear := 0
	for s: Vector2 in span.values():
		shut += int(s.x > 0.49)
		clear += int(s.y < 0.53)
	return "" if shut >= 5 and clear >= 5 else "%d shades down, %d up of %d" % [shut, clear, span.size()]


func test_small_parts_are_not_drawn_far_away() -> String:
	var root := (load(GLB) as PackedScene).instantiate()
	FinishDetail.small_parts(root)
	var found := {}
	for mi in root.find_children("detail_*", "MeshInstance3D", true, false):
		for start: String in FinishDetail.SMALL:
			if str(mi.name).begins_with(start):
				found[start] = true
				if not (float(mi.get_meta("vis_base", 0.0)) > 20.0 and float(mi.get_meta("vis_base")) < 200.0):
					found.clear()
	root.free()
	return "" if found.size() == FinishDetail.SMALL.size() else "without a range or missing: only %s" % str(found.keys())
