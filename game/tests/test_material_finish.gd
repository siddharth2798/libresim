extends RefCounted
## A320 material shading (aircraft/common/material_finish.gd). The table and the cabin-glow
## factor are pure; nothing here loads a glb.


var _preset := ""


## The tier follows the player's saved preset: tests pin one and put it back.
func _pin(p: String) -> void:
	_preset = Graphics.preset
	Graphics.preset = p


func _unpin() -> void:
	Graphics.preset = _preset


func test_a320_material_table() -> String:
	var t: Dictionary = MaterialFinish.table("a320", FinishTiers.MEDIUM)
	var want := {
		"a320_fuselage": [0.48, 0.0],
		"a320_engine": [0.36, 0.02],
		"a320_inlet": [0.14, 1.0],
		"a320_spinner": [0.3, 0.8],
		"a320_gear": [0.55, 0.05],
		"wheel_mat": [0.9, 0.0],
		"a320_glass": [0.08, 0.05],
		"a320_fd_leather": [0.65, 0.0],
		"a320_fd_glare": [0.7, 0.0],
	}
	for k in want:
		if not t.has(k):
			return "missing %s" % k
		if not is_equal_approx(float(t[k].roughness), float(want[k][0])) or not is_equal_approx(float(t[k].metallic), float(want[k][1])):
			return "%s roughness %s metallic %s" % [k, t[k].roughness, t[k].metallic]
	var fuse: Dictionary = t.a320_fuselage
	if not fuse.has("clearcoat") or not is_equal_approx(float(fuse.clearcoat), 0.22):
		return "fuselage clearcoat %s" % fuse.get("clearcoat", "missing")
	if not is_equal_approx(float(fuse.clearcoat_roughness), 0.4):
		return "fuselage clearcoat roughness %s" % fuse.clearcoat_roughness
	var eng_row: Dictionary = t.a320_engine
	if not is_equal_approx(float(eng_row.clearcoat), 0.16) or not is_equal_approx(float(eng_row.clearcoat_roughness), 0.45):
		return "engine clearcoat %s" % eng_row
	if not MaterialFinish.table("c172").is_empty():
		return "c172 must not take the A320 finish table"
	if MaterialFinish.legend_names().has("a320_screen"):
		return "a320_screen is a display, not a window or a legend light"
	if fuse.get("tint", Color.WHITE).v > 0.92:
		return "fuselage paint is not toned below pure white: %s" % fuse.get("tint")
	return ""


## Low pays for no clearcoat, High+ gets the glossiest one; every preset names its tier.
func test_finish_follows_the_preset() -> String:
	var low: Dictionary = MaterialFinish.table("a320", FinishTiers.LOW)
	var high: Dictionary = MaterialFinish.table("a320", FinishTiers.HIGH)
	if low.a320_fuselage.has("clearcoat") or low.a320_engine.has("clearcoat"):
		return "Low still has a clearcoat"
	if float(high.a320_fuselage.clearcoat) <= 0.22 or float(high.a320_fuselage.clearcoat_roughness) >= 0.4:
		return "High fuselage coat not glossier than Medium: %s" % high.a320_fuselage
	if FinishTiers.weathered(FinishTiers.LOW) or not FinishTiers.weathered(FinishTiers.MEDIUM):
		return "weathering pass: off on Low, on from Medium"
	var want := {"low": 0, "medium": 1, "high": 2, "ultra": 2, "max": 2}
	for p in want:
		if FinishTiers.of_preset(p) != want[p] or not Graphics.PRESETS[p].has("finish"):
			return "preset %s finish %s, want %s" % [p, FinishTiers.of_preset(p), want[p]]
	return ""


## Changing the preset in flight restamps the live materials: the coat and the weathering pass follow.
func test_retier_switches_coat_and_weathering() -> String:
	_pin("high")
	var root := Node3D.new()
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.resource_name = "a320_fuselage"
	mesh.surface_set_material(0, paint)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	MaterialFinish.stamp_surfaces(root, "a320", true)
	var live := mi.get_active_material(0) as StandardMaterial3D
	var err := ""
	if live == null or not live.clearcoat_enabled or live.next_pass == null:
		err = "High: no coat or no weathering pass"
	FinishTiers.retier(root, FinishTiers.LOW)
	if err == "" and (live.clearcoat_enabled or live.next_pass != null):
		err = "Low kept the coat (%s) or the weathering pass" % live.clearcoat_enabled
	FinishTiers.retier(root, FinishTiers.HIGH)
	if err == "" and (not live.clearcoat_enabled or not is_equal_approx(live.clearcoat, 0.42) or live.next_pass == null):
		err = "back to High did not restore the coat and the pass"
	root.free()
	_unpin()
	return err


func test_cabin_glow_follows_the_sun() -> String:
	if MaterialFinish.cabin_glow(45.0, false, true) != 0.0:
		return "full sun glow should be 0, got %s" % MaterialFinish.cabin_glow(45.0, false, true)
	if MaterialFinish.cabin_glow(6.0, true, false) != 0.0:
		return "sun above 5 deg should be 0"
	var night := MaterialFinish.cabin_glow(-10.0, false, true)
	if night <= 0.0:
		return "sun down glow should be > 0, got %s" % night
	var parked := MaterialFinish.cabin_glow(-10.0, true, false)
	if parked <= 0.0 or parked >= night:
		return "parked with engines off should be a dimmer positive glow, got %s vs %s" % [parked, night]
	return ""


## The livery pass duplicates the material and swaps albedo. Roughness, metal and clearcoat stay.
func test_albedo_swap_keeps_shading() -> String:
	_pin("medium")
	var err := _albedo_swap()
	_unpin()
	return err


func _albedo_swap() -> String:
	var src := StandardMaterial3D.new()
	src.resource_name = "a320_fuselage"
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	src.albedo_texture = ImageTexture.create_from_image(img)
	MaterialFinish.restamp(src)
	var img2 := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img2.fill(Color.RED)
	var swapped := ImageTexture.create_from_image(img2)
	var d := src.duplicate() as StandardMaterial3D
	d.albedo_texture = swapped
	d.next_pass = src.next_pass
	MaterialFinish.restamp(d)
	if d.roughness_texture == null or not is_equal_approx(d.roughness, 1.0) or not is_equal_approx(d.metallic, 1.0):
		return "fuselage roughness / metal map lost on albedo swap (rough %s metal %s)" % [d.roughness, d.metallic]
	if d.albedo_texture != swapped:
		return "albedo texture was not the swapped one"
	if not d.clearcoat_enabled or not is_equal_approx(d.clearcoat, 0.22) or not is_equal_approx(d.clearcoat_roughness, 0.4):
		return "clearcoat lost on albedo swap"
	var eng := StandardMaterial3D.new()
	eng.resource_name = "a320_engine"
	MaterialFinish.restamp(eng)
	if not is_equal_approx(eng.roughness, 0.36) or not is_equal_approx(eng.metallic, 0.02):
		return "engine shading rough %s metal %s" % [eng.roughness, eng.metallic]
	if not eng.clearcoat_enabled or not is_equal_approx(eng.clearcoat, 0.16):
		return "engine clearcoat missing"
	var tyre := StandardMaterial3D.new()
	tyre.resource_name = "wheel_mat"
	tyre.roughness = 0.55
	MaterialFinish.restamp(tyre)
	if not is_equal_approx(tyre.roughness, 0.55):
		return "restamp must leave wheel_mat alone (C172 tyres share that name)"
	return ""


## bind_maps takes a stand-in texture, so the real AO and panel pngs do not have to exist.
func test_bind_maps_keeps_table_shading() -> String:
	if not MaterialFinish.table("c172").is_empty():
		return "c172 table must stay empty"
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var alb_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	alb_img.fill(Color.WHITE)
	var alb := ImageTexture.create_from_image(alb_img)
	var row: Dictionary = MaterialFinish.table("a320", FinishTiers.MEDIUM)["a320_fuselage"]
	var fuse := StandardMaterial3D.new()
	fuse.resource_name = "a320_fuselage"
	fuse.albedo_texture = alb
	fuse.roughness = float(row.roughness)
	fuse.metallic = float(row.metallic)
	fuse.clearcoat_enabled = true
	fuse.clearcoat = float(row.clearcoat)
	fuse.clearcoat_roughness = float(row.clearcoat_roughness)
	MaterialFinish.bind_maps(fuse, tex)
	if not fuse.ao_enabled or fuse.ao_texture != tex:
		return "fuselage ao missing"
	if not fuse.normal_enabled or fuse.normal_texture != tex:
		return "fuselage normal missing"
	if not is_equal_approx(fuse.ao_light_affect, 0.15) or not is_equal_approx(fuse.normal_scale, 0.65):
		return "fuselage map strength ao %s scale %s" % [fuse.ao_light_affect, fuse.normal_scale]
	if fuse.roughness_texture == null or fuse.metallic_texture != fuse.roughness_texture \
			or fuse.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_RED or fuse.metallic_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_GREEN:
		return "fuselage roughness / metal map not bound as R / G of one texture"
	if not is_equal_approx(fuse.roughness, 1.0) or not is_equal_approx(fuse.metallic, 1.0):
		return "with the map bound the numbers must be 1.0 multipliers (%s %s)" % [fuse.roughness, fuse.metallic]
	if not fuse.clearcoat_enabled or not is_equal_approx(fuse.clearcoat, float(row.clearcoat)) or not is_equal_approx(fuse.clearcoat_roughness, float(row.clearcoat_roughness)):
		return "fuselage clearcoat changed"
	if fuse.albedo_texture != alb:
		return "albedo texture changed"
	var gear := StandardMaterial3D.new()
	gear.resource_name = "a320_gear"
	gear.roughness = 0.55
	MaterialFinish.bind_maps(gear, tex)
	if not gear.ao_enabled or gear.ao_texture != tex or gear.normal_enabled or gear.normal_texture != null:
		return "gear should take ao only"
	if not is_equal_approx(gear.roughness, 0.55):
		return "gear roughness changed"
	var tyre := StandardMaterial3D.new()
	tyre.resource_name = "wheel_mat"
	tyre.roughness = 0.41
	MaterialFinish.bind_maps(tyre, tex)
	if tyre.ao_enabled or tyre.ao_texture != null or tyre.normal_enabled or tyre.normal_texture != null:
		return "wheel_mat gained maps"
	if not is_equal_approx(tyre.roughness, 0.41):
		return "wheel_mat roughness changed"
	var other := StandardMaterial3D.new()
	other.resource_name = "c172_paint"
	MaterialFinish.bind_maps(other, tex)
	if other.ao_enabled or other.ao_texture != null or other.normal_enabled or other.normal_texture != null:
		return "unlisted material gained maps"
	var legend := StandardMaterial3D.new()
	legend.resource_name = "a320_fd_buttons"
	legend.roughness = 0.8
	MaterialFinish.bind_maps(legend, tex, false)
	if not legend.ao_enabled or legend.ao_texture != tex or legend.normal_enabled or legend.normal_texture != null:
		return "interior legend should take ao only"
	if not is_equal_approx(legend.roughness, 0.8):
		return "interior legend roughness changed"
	var glass := StandardMaterial3D.new()
	glass.resource_name = "a320_glass"
	MaterialFinish.bind_maps(glass, tex, false)
	if glass.ao_enabled or glass.ao_texture != null or glass.normal_texture != null:
		return "interior glass gained maps"
	return ""


## The fan mesh wears the cowl atlas. Its stamp is dark metal and does not take the cowl panel normal.
func test_fan_blades_stay_metal() -> String:
	var root := Node3D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.7, 0.7, 0.7))
	var alb := ImageTexture.create_from_image(img)
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.resource_name = "a320_engine"
	paint.albedo_texture = alb
	mesh.surface_set_material(0, paint)
	var fan := MeshInstance3D.new()
	fan.name = "FanLCFM56L"
	fan.mesh = mesh
	root.add_child(fan)
	var cowl := MeshInstance3D.new()
	cowl.name = "engine_cowl"
	cowl.mesh = mesh
	root.add_child(cowl)
	_pin("high")
	MaterialFinish.stamp_surfaces(root, "a320", true)
	_unpin()
	var blade := fan.get_surface_override_material(0) as StandardMaterial3D
	var skin := cowl.get_surface_override_material(0) as StandardMaterial3D
	root.free()
	if blade == null or skin == null or blade == skin:
		return "fan and cowl must not share a material"
	if blade.resource_name != "a320_fan" or blade.normal_enabled:
		return "fan stamp %s normal %s" % [blade.resource_name, blade.normal_enabled]
	if not is_equal_approx(blade.roughness, 0.4) or not is_equal_approx(blade.metallic, 0.72):
		return "fan metal %s %s" % [blade.roughness, blade.metallic]
	if blade.albedo_texture != alb:
		return "fan lost the atlas"
	if not skin.clearcoat_enabled or not is_equal_approx(skin.roughness, 0.36):
		return "cowl paint"
	return ""


## Only the fuselage has a roughness / metal map in the repo (exterior_panels_rm.png). Every other material keeps the caller's
## numbers: bind_maps binds no map that is not there.
func test_missing_roughness_metal_maps_keep_numbers() -> String:
	if not ResourceLoader.exists("res://aircraft/a320/models/exterior_panels_rm.png"):
		return "exterior_panels_rm.png missing (tools/a320_rough_metal.py)"
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.25, 0.25, 0.25))
	var tex := ImageTexture.create_from_image(img)
	var cases := [
		["a320_engine", true, 0.52, 0.04],
		["a320_gear", true, 0.55, 0.05],
		["a320_plain_333", true, 0.4, 0.3],
		["a320_fd_leather", false, 0.65, 0.0],
		["a320_fd_buttons", false, 0.8, 0.0],
		["a320_glass", false, 0.08, 0.05],
		["wheel_mat", true, 0.41, 0.0],
	]
	for c in cases:
		var mat := StandardMaterial3D.new()
		mat.resource_name = str(c[0])
		mat.roughness = float(c[2])
		mat.metallic = float(c[3])
		MaterialFinish.bind_maps(mat, tex, bool(c[1]))
		if mat.roughness_texture != null or mat.metallic_texture != null:
			return "%s bound a roughness or metal map that is not in the repo" % c[0]
		if not is_equal_approx(mat.roughness, float(c[2])) or not is_equal_approx(mat.metallic, float(c[3])):
			return "%s roughness %s metal %s" % [c[0], mat.roughness, mat.metallic]
	var eng := StandardMaterial3D.new()
	eng.resource_name = "a320_engine"
	eng.roughness = 0.11
	MaterialFinish.restamp(eng)
	if eng.roughness_texture != null or not is_equal_approx(eng.roughness, 0.36):
		return "restamp engine roughness %s map %s" % [eng.roughness, eng.roughness_texture]
	return ""


## Daylight keeps a floor (AP1 lit by the engaged autopilot, ap/ap1); night is brighter; off, a dead bus, and any other lamp are dark.
func test_annunciator_follows_the_switch_and_the_bus() -> String:
	var saved := {
		"ap/ap1": Props.get_v("ap/ap1", 0),
		"ap/ap2": Props.get_v("ap/ap2", 0),
		"controls/autobrake": Props.get_v("controls/autobrake", 0),
	}
	Props.set_v("ap/ap1", 1)
	Props.set_v("ap/ap2", 0)
	Props.set_v("controls/autobrake", 2)
	var day := CockpitLamps.energy(CockpitLamps.lit("lamp_ap1"), 0.0, 0.7, true)
	var night := CockpitLamps.energy(CockpitLamps.lit("lamp_ap1"), 1.0, 0.7, true)
	var dead := CockpitLamps.energy(true, 1.0, 0.7, false)
	var other := CockpitLamps.energy(CockpitLamps.lit("lamp_ap2"), 1.0, 0.7, true)
	var unknown := CockpitLamps.energy(CockpitLamps.lit("lamp_fault"), 1.0, 0.7, true)
	var med := CockpitLamps.lit("lamp_autobrake_med")
	var lo := CockpitLamps.lit("lamp_autobrake_lo")
	Props.set_v("ap/ap1", 0)
	var off := CockpitLamps.energy(CockpitLamps.lit("lamp_ap1"), 1.0, 0.7, true)
	for k in saved:
		Props.set_v(k, saved[k])
	if day < CockpitLamps.LAMP_DAY:
		return "day AP1 should sit on the day floor, got %s" % day
	if night <= day:
		return "night should be brighter than day, %s vs %s" % [night, day]
	if dead != 0.0 or off != 0.0 or other != 0.0 or unknown != 0.0:
		return "dark lamps: dead %s off %s other %s unknown %s" % [dead, off, other, unknown]
	if not med or lo:
		return "autobrake MED should be the only lit step (med %s lo %s)" % [med, lo]
	return ""
