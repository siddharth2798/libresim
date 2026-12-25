class_name LiveryArt
extends RefCounted
## Art that covers a whole region: the picture of a ready-made livery (the whole side view) and pilot pictures set to "cover"
## (one side, or the fin). Each is a layer {image, part, scale, dx, dy, mirror, ready}. `draw` lays the layers over the skin
## (livery_view.gd) into a sheet the size of the atlas, on the GPU; livery.gdshader then uses that sheet as the colour of the
## regions, so windows, panel lines and shading stay and nothing outside the paint is touched.
## A pilot picture reads the right way round on both sides; a ready-made design is laid nose to nose instead.

const SHADER := preload("res://aircraft/common/livery_art.gdshader")
const WIPE := preload("res://aircraft/common/livery_wipe.gdshader")
const FILL := "cover"  # value of a slot's "fit"; anything else is a badge in its box (livery_stickers.gd)
const PARTS := {"side": LiveryView.SIDE, "fin": LiveryView.FIN}
const ZOOM_MAX := 3.0
const BLEED := 5.0  # px drawn past the edge of an island, so mipmaps do not pull in the old colour


## The layers that touch this atlas, bottom first. `stored` is the setup entry of the aircraft.
static func layers(def: AircraftDef, lv: Dictionary, stored: Variant, atlas_id: String) -> Array:
	var out := []
	var view: Dictionary = lv.get("view", {})
	if view.is_empty() or not view.parts.has(atlas_id) or not stored is Dictionary:
		return out
	var ready := LiveryReady.art_path(def.id, str(stored.get("ready", "")))
	if ready != "":
		out.append({"image": ready, "part": LiveryView.ALL, "scale": 1.0, "dx": 0.0, "dy": 0.0, "mirror": true, "ready": true})
	var raw := LiveryStickers.sanitize(stored.get("stickers"))
	for slot in lv.stickers:
		var st: Dictionary = raw.get(slot.key, {})
		if not PARTS.has(slot.key) or not covers(st):
			continue
		out.append({"image": str(st.image), "part": PARTS[slot.key], "scale": clampf(float(st.get("scale", 1.0)), 1.0, ZOOM_MAX),
			"dx": clampf(float(st.get("dx", 0.0)), -1.0, 1.0), "dy": clampf(float(st.get("dy", 0.0)), -1.0, 1.0),
			"mirror": bool(st.get("mirror", true)), "ready": false})
	return out


## True for a slot entry with a picture that covers its region.
static func covers(st: Variant) -> bool:
	return st is Dictionary and str(st.get("image", "")) != "" and str(st.get("fit", "")) == FILL


## A text key of the layers for the texture caches ("" for none).
static func key(list: Array) -> String:
	var bits := PackedStringArray()
	for l in list:
		bits.append("%s:%d:%.2f:%.2f:%.2f:%d" % [l.image, l.part, l.scale, l.dx, l.dy, 1 if l.mirror else 0])
	return "|".join(bits)


## The part of a picture that shows: Rect2(centre, size) in 0..1 of the picture. It always fills the region: at scale 1 one
## direction shows whole and the other is cropped; dx and dy slide it over what is cropped. far = the side with the nose right.
static func crop(iw: int, ih: int, region_aspect: float, l: Dictionary, far: bool) -> Rect2:
	var ia := float(maxi(iw, 1)) / float(maxi(ih, 1))
	var show := Vector2(minf(1.0, region_aspect / ia), minf(1.0, ia / region_aspect)) / maxf(l.scale, 1.0)
	var dx: float = -l.dx if far else l.dx  # the same place on the aircraft, not in the picture
	return Rect2(Vector2(0.5 - dx * (1.0 - show.x) * 0.5, 0.5 - l.dy * (1.0 - show.y) * 0.5), show)


## The nodes that draw the layers into a sheet of `size` px: for each of eight small offsets and then in place, wipe the
## footprint and draw every layer, so the bleed past the island edges holds the same finished art. [] when nothing can be drawn.
static func nodes(host: Node, def: AircraftDef, lv: Dictionary, atlas_id: String, size: Vector2i, list: Array, scale := 1.0) -> Array:
	var view: Dictionary = lv.view
	var sides: Array = await LiveryView.sides(host, def, view, atlas_id, def.dir + "/" + str(lv.atlases[atlas_id]))
	var meshes := [_mesh(sides[0], size), _mesh(sides[1], size)] if sides.size() == 2 else [null, null]
	var draws := []  # [mesh, material, texture]
	for l in list:
		var tex := texture(l)
		if tex == null:
			continue
		for i in 2:
			if meshes[i] != null and (i == 0 or l.mirror):
				draws.append([meshes[i], _material(view, l, i == 1, tex), tex])
	var out := []
	if draws.is_empty():
		return out
	var wipe := ShaderMaterial.new()
	wipe.shader = WIPE
	draws = [[meshes[0], wipe, null], [meshes[1], wipe, null]].filter(func(d): return d[0] != null) + draws
	for i in 9:
		var off := Vector2.ZERO if i == 8 else Vector2.from_angle(i * TAU / 8.0) * BLEED * scale
		var group := Node2D.new()
		group.position = off
		for d in draws:
			var m := MeshInstance2D.new()
			m.mesh = d[0]
			m.texture = d[2]
			m.material = d[1]
			group.add_child(m)
		out.append(group)
	return out


## The picture of a layer: a shipped texture, or the pilot's file with mipmaps. null when it is gone.
static func texture(l: Dictionary) -> Texture2D:
	if l.ready:
		return load(l.image) as Texture2D
	var img := LiveryStore.load_image(l.image)
	if img == null:
		return null
	img = img.duplicate()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _mesh(side: Dictionary, size: Vector2i) -> ArrayMesh:
	if side.pts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = Transform2D(0.0, Vector2(size), 0.0, Vector2.ZERO) * (side.pts as PackedVector2Array)
	arr[Mesh.ARRAY_TEX_UV] = side.uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return m


static func _material(view: Dictionary, l: Dictionary, far: bool, tex: Texture2D) -> ShaderMaterial:
	var area := LiveryView.area(view, l.part)
	var c := crop(tex.get_width(), tex.get_height(), LiveryView.aspect(view, l.part), l, far)
	var a := LiveryView.to_view(view, view.root[0])
	var b := LiveryView.to_view(view, view.root[1])
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	mat.set_shader_parameter("crop", Vector4(0.5, 0.5, 1, 1) if l.ready else Vector4(c.position.x, c.position.y, c.size.x, c.size.y))
	mat.set_shader_parameter("turned", far and not l.ready)
	mat.set_shader_parameter("root", Vector4(a.x, a.y, b.x, b.y))
	mat.set_shader_parameter("part", l.part)
	return mat
