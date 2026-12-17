extends Node
## The C208 cockpit looks like a closed room in game (tools/blender/c208_interior_ao.py, c208_windows.py): every opaque
## interior material carries the baked ambient-occlusion map, the map is VRAM-compressed with mipmaps (rule 21), the
## materials still turn into the camera-relative cockpit shader with the map on it, and the glb stays in its budget.
## Before: no AO at all (the sky lit the footwell and the space under the glareshield as brightly as the seat tops).
## Surface detail (leather grain, crinkle paint, fabric, carpet, satin metal, textured plastic) with grime and wear:
## tools/blender/c208_detail_maps.py, c208_interior_masks.py, aircraft.json cockpit.surface_detail. The glareshield is a
## low lip, the cream stays warm in shade, and the default eye frames the panel (the last three tests).

const GLB := "res://aircraft/c208/models/interior.glb"
const AO_IMPORT := "res://aircraft/c208/models/interior_c208_interior_ao.png.import"
const TRI_BUDGET := 100000  # near the C172 (58k) to A320 (96k) range
const NO_AO := ["c208_ck_screen"]  # the displays are drawn into their own UVs

var _built: Array = []


func teardown() -> void:
	for n in _built:
		if is_instance_valid(n):
			n.free()
	_built.clear()


func _glb() -> Node3D:
	var glb: Node3D = (load(GLB) as PackedScene).instantiate()
	_built.append(glb)
	return glb


static func _materials(root: Node) -> Dictionary:
	var out := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null:
				out[m.resource_name] = m
	return out


func test_c208_interior_materials_carry_baked_ao() -> String:
	var mats := _materials(_glb())
	var with_ao := 0
	for k in mats:
		var m: BaseMaterial3D = mats[k]
		if k in NO_AO:
			continue
		if not m.ao_enabled or m.ao_texture == null:
			return "%s has no AO map" % k
		if m.ao_on_uv2:
			return "%s reads AO from UV2 (the cockpit shader would reject it)" % k
		with_ao += 1
	return "" if with_ao >= 15 else "only %d materials with AO" % with_ao


func test_c208_interior_ao_is_vram_compressed_with_mipmaps() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(AO_IMPORT) != OK:
		return "no " + AO_IMPORT
	if int(cfg.get_value("params", "compress/mode", 0)) != 2:
		return "AO map is not VRAM-compressed (compress/mode %s)" % cfg.get_value("params", "compress/mode")
	if not bool(cfg.get_value("params", "mipmaps/generate", false)):
		return "AO map has no mipmaps"
	return ""


## Every interior material turns into the cockpit shader (it needs double-sided lit materials, as the C172 and A320
## glbs have; the C208's were single-sided, so its whole cockpit stayed on StandardMaterial3D drawn from render-space
## numbers), and the AO map survives the conversion as the shader's texture_ambient_occlusion.
func test_c208_ao_survives_the_cockpit_shader() -> String:
	var mats := _materials(_glb())
	for k in mats:
		if CockpitSurface.shader_for(mats[k]) == null:
			return "%s does not convert to the cockpit shader" % k
	for k in ["c208_ck_panel", "c208_ck_wall", "c208_ck_seat", "c208_ck_glareshield"]:
		var m: BaseMaterial3D = mats[k]
		var s := CockpitSurface.make(m)
		if s.get_shader_parameter("texture_ambient_occlusion") != m.ao_texture:
			return "%s lost its AO map in the cockpit shader" % k
		if float(s.get_shader_parameter("ao_light_affect")) > 0.5:
			return "%s AO darkens direct light too (%.2f)" % [k, s.get_shader_parameter("ao_light_affect")]
	return ""


## In the built aircraft every visible C208 cockpit surface draws camera-relative (tests/test_cockpit_precision.gd
## checks the C172 and A320 the same way).
func _cockpit() -> Node3D:
	var was: String = Session.setup.aircraft
	Session.setup.aircraft = "c208"
	var n := FdmNode.new()
	n.fdm = FDM.new(AircraftDef.load_def("c208"))
	var m := AircraftModel.new()
	add_child(m)
	m.build(n)
	Session.setup.aircraft = was
	_built.append_array([m, n])
	var p := m.cockpit.find_children("*", "CockpitPrecision", true, false)[0] as CockpitPrecision
	p.scan()
	return m.cockpit


func test_every_c208_cockpit_surface_is_camera_relative() -> String:
	var meshes := _cockpit().find_children("*", "MeshInstance3D", true, false)
	for mn in meshes:
		var mi := mn as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if not (mat is ShaderMaterial and (mat as ShaderMaterial).shader != null \
					and ((mat as ShaderMaterial).shader.code.contains("CKPT_PRECISE_MODELVIEW") \
					or (mat as ShaderMaterial).shader.code.contains("cockpit_surface.gdshaderinc"))):
				return "%s surface %d (%s) is drawn from render-space numbers" % [mi.name, i, mat]
	return "" if meshes.size() > 20 else "only %d cockpit meshes" % meshes.size()


## No flat plastic: every opaque C208 interior material draws with surface detail (tools/blender/c208_detail_maps.py,
## aircraft.json cockpit.surface_detail): a tiling map with roughness variation on UV2 in metres, grime and wear on.
## Before: 21 materials, each one RGB and one roughness value, no textures but the AO.
func test_every_c208_interior_material_has_surface_detail() -> String:
	var seen := {}
	for mn in _cockpit().find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as ShaderMaterial
			if mat == null or not mat.resource_name.begins_with("c208_ck_") or mat.resource_name in NO_AO:
				continue
			var k := mat.resource_name
			if mat.shader != CockpitSurface.LIT_DETAIL:
				return "%s draws without surface detail" % k
			var tex := mat.get_shader_parameter("texture_detail") as Texture2D
			if tex == null or float(mat.get_shader_parameter("detail_rough")) <= 0.0:
				return "%s has no detail map or no roughness variation" % k
			if float(mat.get_shader_parameter("detail_grime")) <= 0.0:
				return "%s has no grime (no AO atlas with masks?)" % k
			if mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2] == null:
				return "%s on %s has no UV2 (metres) for its detail map" % [k, mi.name]
			seen[k] = tex
	if seen.size() < 18:
		return "only %d materials with surface detail" % seen.size()
	var maps := {}
	for k in seen:
		maps[seen[k]] = true
	return "" if maps.size() <= 6 else "%d detail maps for %d materials (share them)" % [maps.size(), seen.size()]


## The detail maps are small, VRAM-compressed and mipmapped (rule 21), and they vary: a flat map would add nothing. The
## atlas carries grime (G) and wear (B), not only AO.
func test_c208_detail_maps_vary_and_are_compressed() -> String:
	for name in ["leather", "paint", "fabric", "carpet", "metal", "plastic"]:
		var path := "res://aircraft/c208/models/detail_%s.png" % name
		var cfg := ConfigFile.new()
		if cfg.load(path + ".import") != OK:
			return "no %s.import" % path
		if int(cfg.get_value("params", "compress/mode", 0)) != 2 or not bool(cfg.get_value("params", "mipmaps/generate", false)):
			return "%s is not VRAM-compressed with mipmaps" % path
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null or img.get_width() > 512:
			return "%s missing or larger than 512 px" % path
		var lo := Color(1, 1, 1, 1)
		var hi := Color(0, 0, 0, 0)
		for y in range(0, img.get_height(), 7):
			for x in range(0, img.get_width(), 7):
				var c := img.get_pixel(x, y)
				lo = Color(minf(lo.r, c.r), minf(lo.g, c.g), minf(lo.b, c.b), minf(lo.a, c.a))
				hi = Color(maxf(hi.r, c.r), maxf(hi.g, c.g), maxf(hi.b, c.b), maxf(hi.a, c.a))
		if hi.r - lo.r < 0.05 or (hi.b - lo.b < 0.03 and hi.a - lo.a < 0.03):
			return "%s barely varies (normal %.2f, albedo %.2f, rough %.2f)" % [path, hi.r - lo.r, hi.b - lo.b, hi.a - lo.a]
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(AO_IMPORT.trim_suffix(".import")))
	var g := 0.0
	var b := 0.0
	for y in range(0, atlas.get_height(), 16):
		for x in range(0, atlas.get_width(), 16):
			var c := atlas.get_pixel(x, y)
			g += c.g
			b = maxf(b, c.b)
	return "" if g > 50.0 and b > 0.3 else "AO atlas carries no grime / wear masks (G sum %.1f, B max %.2f)" % [g, b]


## Each standby gauge is drawn on its dial: a "round" spot is lifted clear of the frontmost part of cockpit.panel_mesh
## (aircraft/common/cockpit.gd), and with the glareshield roll and the side wall in that mesh, or the panel's lower edge
## leaning 5 cm aft, the quads moved towards the eye and drew below their dials. The C208 dial faces stand in front of
## their bezels, so the spots are plain and each quad sits on its spot.
func test_c208_standby_gauges_sit_on_their_dials() -> String:
	var ck := _cockpit()
	var model := ck.get_parent() as AircraftModel
	var spots: Dictionary = AircraftDef.load_def("c208").section("cockpit").spots
	for k in ["sby_asi", "sby_ai", "sby_alt"]:
		var p: Array = spots[k].pos
		var want := ck.global_transform.affine_inverse() * (model.global_transform * model.fg_to_local(Vector3(p[0], p[1], p[2])))
		var best := INF
		for n in ck.get_children():
			if n is MeshInstance3D and (n as MeshInstance3D).mesh is QuadMesh:
				best = minf(best, (n as MeshInstance3D).position.distance_to(want))
		if best > 0.01:
			return "%s gauge drawn %.3f m from its dial" % [k, best]
	return ""


func test_c208_interior_within_triangle_budget() -> String:
	var tris := 0
	for n in _glb().find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(i)
			var idx = a[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return "" if tris > 40000 and tris < TRI_BUDGET else "interior has %d triangles (budget %d)" % [tris, TRI_BUDGET]


## Vertices of the interior glb's mesh `name` in the glb frame (x aft, y up, z = -model y).
func _verts(name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mi := _glb().find_child(name, true, false) as MeshInstance3D
	for i in mi.mesh.get_surface_count():
		for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			out.append(mi.transform * v)
	return out


## The glareshield is a low padded lip over the panel's top edge, a few cm above the displays, and its top runs nearly
## flat to the windshield's lower edge (tools/blender/c208_glare.py). Before: the lip stood 9 cm above the screens and
## the top rose 15 cm to the glass, a tall black arch over the panel.
func test_c208_glareshield_is_a_low_lip_over_the_displays() -> String:
	var screen_top := -INF
	for v in _verts("screen_mfd"):
		screen_top = maxf(screen_top, v.y)
	var lo := INF
	var hi := -INF
	for v in _verts("glareshield"):
		if absf(v.z) > 0.05 and absf(v.z) < 0.15:  # beside the centre post and the compass
			lo = minf(lo, v.y)
			hi = maxf(hi, v.y)
	if lo - screen_top > 0.07:
		return "glareshield lip %.3f m above the screens" % (lo - screen_top)
	return "" if hi - lo < 0.125 else "glareshield rises %.3f m from its lip to the windshield" % (hi - lo)


## The cream walls and trim stay warm and light in shade: a warm albedo, little grime, and the shader adds the sun's
## bounce inside the cabin (global ckpt_bounce, zero at night). Before: a paler albedo under the blue sky ambient alone,
## grime 0.6, and the walls read blue grey.
func test_c208_cabin_cream_stays_warm() -> String:
	var mats := _materials(_glb())
	for k in ["c208_ck_wall", "c208_ck_trim"]:
		var c: Color = (mats[k] as BaseMaterial3D).albedo_color.srgb_to_linear()
		if c.r < 0.6 or c.r - c.b < 0.22:
			return "%s albedo %s is not a warm cream" % [k, c]
		if float(AircraftDef.load_def("c208").section("cockpit").surface_detail[k].grime) > 0.35:
			return "%s grime greys it" % k
	var code := FileAccess.get_file_as_string("res://aircraft/common/cockpit_surface.gdshaderinc")
	if not code.contains("ckpt_bounce") or not code.contains("2.7552"):
		return "the cockpit shader has no cabin bounce or multi-bounce AO"
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.light_energy = 2.0
	var b := CockpitPrecision.sun_bounce(sun)
	sun.visible = false
	var off := CockpitPrecision.sun_bounce(sun)
	sun.free()
	if not (b.x > b.z and b.z > 0.0) or off != Vector3.ZERO:
		return "sun bounce %s, hidden sun %s" % [b, off]
	return "" if CockpitPrecision.sun_bounce(null) == Vector3.ZERO else "bounce with no sun"


## From the default eye (cockpit.eye, 0.12 rad rest pitch, 70 deg vertical view) the displays sit in the lower half,
## 0.68-0.78 m from the eye (a Caravan pilot's eye to PFD distance), and the overhead console's lower edge shows at the
## top. Before: the eye 13 cm further aft, the PFD 0.85 m away and drawn 169 px wide at 1600 x 900 (now about 203 px).
func test_c208_default_eye_frames_the_panel() -> String:
	var e: Array = AircraftDef.load_def("c208").section("cockpit").eye
	var eye := Vector3(e[0], e[2], -e[1])
	var spot: Array = AircraftDef.load_def("c208").section("cockpit").spots.pfd_l.pos
	var pfd := Vector3(spot[0], spot[2], -spot[1])
	var centre := rad_to_deg(-0.12)
	var down := centre - rad_to_deg(atan2(pfd.y - eye.y, eye.x - pfd.x))
	if eye.distance_to(pfd) < 0.68 or eye.distance_to(pfd) > 0.78:
		return "eye %.2f m from the PFD" % eye.distance_to(pfd)
	if down < 8.0 or down > 25.0:
		return "PFD %.1f deg under the view centre" % down
	var sizes := []  # GDU 1040A housing 0.300 x 0.196 m (before 0.27 x 0.215); 3 in class standby dials
	for name in ["bezel_pfd_l", "face_sby_ai"]:
		var box := AABB(_verts(name)[0], Vector3.ZERO)
		for v in _verts(name):
			box = box.expand(v)
		sizes.append(box.size)
	if absf(sizes[0].z - 0.300) > 0.006 or sizes[0].y > 0.21 or sizes[1].z < 0.062:
		return "bezel %.3f x %.3f m, standby dial %.3f m" % [sizes[0].z, sizes[0].y, sizes[1].z]
	var low := Vector3(0, INF, 0)
	for v in _verts("overhead_switch_console"):
		if v.y < low.y:
			low = v
	var up := rad_to_deg(atan2(low.y - eye.y, eye.x - low.x)) - centre
	return "" if up > 5.0 and up < 30.0 else "overhead's lower edge %.1f deg over the view centre" % up
