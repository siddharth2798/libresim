extends Node
## C208 exterior shading (tools/blender/c208_ao.py): the painted skin (fuselage, wing and tail atlases) carries a baked
## ambient-occlusion map, so the sky and reflected light darken where parts meet (wing root on the cabin roof, the
## wing's underside over the cabin, the cargo pod on the belly, strut and fin roots) on every preset. Before: no AO map,
## the whole skin evenly lit by the sky. Their imports are VRAM-compressed with mipmaps (test_perf_settings).

const PARTS := ["c208_fuselage", "c208_wing", "c208_tail"]


func test_c208_skin_has_baked_ao() -> String:
	var inst: Node = (load("res://aircraft/c208/models/exterior.glb") as PackedScene).instantiate()
	var found := {}
	var err := ""
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null or not mat.resource_name in PARTS:
				continue
			found[mat.resource_name] = true
			if not mat.ao_enabled or mat.ao_texture == null:
				err = "%s: no baked AO map" % mat.resource_name
			elif mat.ao_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_RED:
				err = "%s: AO read from the red channel (glTF occlusion)" % mat.resource_name
			elif not mat.ao_texture.resource_path.ends_with("_ao.png"):
				err = "%s: AO map %s" % [mat.resource_name, mat.ao_texture.resource_path]
			elif mat.ao_light_affect > 0.0:
				err = "%s: AO darkens the sky light only; the sun has real shadows" % mat.resource_name
	inst.free()
	if err == "" and found.size() != PARTS.size():
		err = "painted skin materials found: %s" % found.keys()
	return err
