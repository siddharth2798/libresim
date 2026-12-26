extends RefCounted
## The livery masks and registration boxes are tied to the UV layout of the C172's exterior.glb: a rebuild of the model
## (tools/blender/c172_hires) may move vertices but must keep where each part lies on the atlases. Checked by what the masks
## paint: the wing all body colour but for its two tips, the struts and gear legs their own region, each registration box its own side.

const TIP_M := 5.3  # m from the centre line: the tip caps start here, and with them the accent colour


## [position, uv] of every vertex of the meshes whose name begins with one of `names`, in the glb's frame (x aft, y up, z across).
func _vertices(def: AircraftDef, names: Array, material := "") -> Array:
	var root := (load(def.path("exterior")) as PackedScene).instantiate()
	var out := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not names.any(func(n): return String(mi.name).begins_with(n)):
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if material != "" and (mat == null or mat.resource_name != material):
				continue
			var a := mi.mesh.surface_get_arrays(s)
			for i in a[Mesh.ARRAY_VERTEX].size():
				out.append([a[Mesh.ARRAY_VERTEX][i], a[Mesh.ARRAY_TEX_UV][i]])
	root.free()
	return out


func _mask(def: AircraftDef, key: String, atlas: String) -> Image:
	for r in Livery.of(def).regions:
		for m in r.masks:
			if r.key == key and m.atlas == atlas:
				return LiveryPaint.mask_image(def, m.mask)
	return null


func _painted(mask: Image, uv: Vector2) -> bool:
	var p := Vector2i((uv - uv.floor()) * Vector2(mask.get_size()))
	return mask.get_pixelv(p.min(mask.get_size() - Vector2i.ONE)).r > 0.5


func test_livery_c172_wing_paint_lands_on_the_wing_and_the_accent_on_its_tips() -> String:
	var def := AircraftDef.load_def("c172")
	var body := _mask(def, "body", "wing")
	var accent := _mask(def, "accent", "wing")
	var got := _vertices(def, ["wing_"], "external_mat_wing")
	var bare := 0
	var tips := {-1.0: 0, 1.0: 0}
	for v in got:
		var across: float = v[0].z
		if _painted(accent, v[1]):
			if absf(across) < TIP_M:
				return "accent colour %.2f m from the centre line, inboard of the tips" % absf(across)
			tips[signf(across)] += 1
		elif not _painted(body, v[1]):
			bare += 1
	if got.size() < 5000 or tips[-1.0] < 300 or tips[1.0] < 300:
		return "%d wing vertices, accent on %s" % [got.size(), tips]
	return "" if bare < got.size() * 0.02 else "%d of %d wing vertices lie on no paint mask" % [bare, got.size()]


func test_livery_c172_struts_and_registration_boxes_lie_on_their_parts() -> String:
	var def := AircraftDef.load_def("c172")
	var struts := _mask(def, "struts", "fuselage")
	var out := 0
	var on := 0
	var side := {"box": [], "mirror_box": []}
	var slot: Dictionary = Livery.of(def).stickers.filter(func(s): return s.key == "side")[0]
	for v in _vertices(def, ["fuselage"], "exterior-parts.002"):
		if absf(v[0].z) > 0.75:  # outboard of the cabin this mesh is the wing struts
			out += 1
			on += int(_painted(struts, v[1]))
		for k in side:
			var b: Array = slot[k]
			if Rect2(b[0], b[1], b[2], b[3]).has_point(v[1] * Vector2(struts.get_size())):
				side[k].append(v[0])
	if out < 300 or on < out * 0.95:
		return "%d of %d strut vertices take the struts colour" % [on, out]
	var z := []
	for k in side:
		if side[k].size() < 50 or side[k].any(func(p): return p.x < 1.8 or signf(p.z) != signf(side[k][0].z)):
			return "%s holds %d vertices, not all on one side behind the cabin" % [k, side[k].size()]
		z.append(signf(side[k][0].z))
	return "" if z[0] != z[1] else "both registration boxes are on the same side"
