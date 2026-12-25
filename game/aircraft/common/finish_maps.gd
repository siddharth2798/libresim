class_name FinishMaps
extends RefCounted
## The larger versions of the airliner's maps that no livery paints: panel relief (8192 px), gloss, engine relief and landing
## gear (4096 px). They lie in models/hd/ under the names of the normal ones, imported as images, and are used by "Aircraft
## textures" High and 8K (PaintHd.level). follow() makes them one after the other on a worker thread, compressed (Bc7Encoder);
## the normal maps show until then, and stay where the machine cannot make big ones. Freed when the setting goes down.

const DIR := "res://aircraft/a320/models/"
const HD := "hd/"
const RELIEF := DIR + "exterior_panels.png"
const GEAR := DIR + "exterior_gear.png"
const NEEDS := {RELIEF: 2}  # the level a map needs; the others need 1

static var _big := {}  # normal file -> Texture2D
static var _run := 0  # a newer follow() ends an older one


## The map to bind for the normal file `path`: the big one when it is ready.
static func of(path: String) -> Texture2D:
	if _big.has(path):
		return _big[path]
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func hd_file(path: String) -> String:
	return DIR + HD + path.get_file()


## The normal files whose big version belongs to `level`, in the strength of the gloss map the player chose.
static func wanted(level: int) -> Array:
	return [RELIEF, FinishDetail.rm_path("exterior_panels"), DIR + "exterior_engine_panels.png", GEAR].filter(
			func(p): return level >= int(NEEDS.get(p, 1)) and ResourceLoader.exists(hd_file(p)))


## Brings the maps of the model `glb` to the running level: after loading, and after a change of preset, setting or strength.
static func follow(host: Node, glb: Node) -> void:
	_run += 1
	var run := _run
	var need := wanted(PaintHd.level())
	var old := _big.keys().filter(func(p): return not need.has(p))
	for p in old:
		_big.erase(p)
	if not old.is_empty():
		_bind(glb)
	while not need.is_empty() and is_instance_valid(glb) and glb is Node3D and not glb.visible and is_instance_valid(host) and host.is_inside_tree():
		await host.get_tree().process_frame  # hidden while the paint is made: not two big pictures in memory at once
	for p in need:
		if _big.has(p):
			continue
		if run != _run or not is_instance_valid(glb) or not is_instance_valid(host) or not host.is_inside_tree():
			return
		var img: Image = await PaintHd.on_worker(host, PaintHd.read.bind(hd_file(p)))
		if run != _run or not is_instance_valid(glb) or img == null:
			return
		_big[p] = PaintTexture.make(img)
		_big[p].set_meta(&"atlas", p)
		_bind(glb)


static func _bind(glb: Node) -> void:
	if not is_instance_valid(glb):
		return
	FinishTiers.retier(glb, FinishTiers.level())
	for mi in glb.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count() if m.mesh != null else 0:
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.albedo_texture != null and PaintPipeline.source_of(mat.albedo_texture) == GEAR:
				mat.albedo_texture = of(GEAR)
