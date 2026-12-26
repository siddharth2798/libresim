class_name SceneryFixture
extends RefCounted
## A pretend packaged game for the scenery tests: a need.json with every region (the four coast ones and the add-ons Ladakh and Gujarat) and a store in a scratch folder where
## regions count as installed when the test says so. Nothing is downloaded: `Loader` only notes what it would do.
##   var fx := SceneryFixture.new("user://my_test", ["mumbai_pune"])   ...   fx.end()

const ID := "0123456789abcdef"
const OTHER := "fedcba9876543210"
const BYTES := {"leh": [120_000_000, 160_000_000], "gujarat": [900_000_000, 1_200_000_000], "mumbai_pune": [680_000_000, 920_000_000], "konkan_goa": [360_000_000, 490_000_000], "karnataka": [250_000_000, 340_000_000], "kerala": [750_000_000, 890_000_000]}


## The real loader without the network.
class Loader extends SceneryInstall:
	func _next() -> void:
		queue = SceneryStore.lacking(queue)
		_set_state("idle" if queue.is_empty() else "downloading")

	func _keep_queue() -> void:
		pass


var dir := ""
var _keep := {}


func _init(dir_: String, installed: Array = []) -> void:
	dir = dir_
	_keep = {"cfg": SceneryStore.cfg_path, "need": SceneryStore.need_path, "root": SceneryStore._root, "queue": Scenery.queue, "state": Scenery.state, "done": Scenery.done}
	wipe()
	DirAccess.make_dir_recursive_absolute(path("scenery"))
	SceneryStore.cfg_path = dir + "/scenery.cfg"
	SceneryStore.need_path = dir + "/need.json"
	write(SceneryStore.need_path, JSON.stringify(need()))
	SceneryStore.forget()
	SceneryStore._root = path("scenery")
	for r in installed:
		put(r)


func end() -> void:
	SceneryStore.cfg_path = _keep.cfg
	SceneryStore.need_path = _keep.need
	SceneryStore.forget()
	SceneryStore._root = _keep.root
	Scenery.queue = _keep.queue
	Scenery.state = _keep.state
	Scenery.done = _keep.done
	wipe()


func path(sub: String) -> String:
	return ProjectSettings.globalize_path(dir).path_join(sub)


static func write(to: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var f := FileAccess.open(to, FileAccess.WRITE)
	f.store_string(text)


static func need() -> Dictionary:
	return {"packs": SceneryRegions.ids().map(func(r): return {"region": r, "id": ID, "count": 3, "bytes": BYTES[r][1],
		"files": [{"name": "libresim-scenery-%s-%s.tar.gz" % [r, ID], "size": BYTES[r][0], "sha256": str(r).sha256_text(), "url": UpdateFeed.REPO + "/releases/download/x/" + r}]})}


## Region `r` is installed, with these files (below data/).
func put(r: String, files := {}, id := ID) -> void:
	for rel in files:
		write(SceneryStore.data_dir().path_join(rel), files[rel])
	write(SceneryStore.root().path_join("packs/%s.json" % r), JSON.stringify({"region": r, "id": id, "bytes": BYTES[r][1], "files": files.keys()}))
	SceneryStore._infos = {}


## Region `r` is unpacked and waits to be moved in.
func put_staged(r: String, files := {}, id := ID) -> void:
	var to := SceneryStore.root().path_join("staged").path_join(r)
	for rel in files:
		write(to.path_join("data").path_join(rel), files[rel])
	write(to.path_join("packs/%s.json" % r), JSON.stringify({"region": r, "id": id, "bytes": 1, "files": files.keys()}))


## Nothing is installed again; the need.json stays.
func wipe_store() -> void:
	_wipe_tree(path("scenery"))
	SceneryStore._infos = {}


func wipe() -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in ["scenery", "elsewhere", "other"]:
		_wipe_tree(path(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(path("").trim_suffix("/"))


func _wipe_tree(at: String) -> void:  # only below this fixture's own scratch folder
	if not at.begins_with(ProjectSettings.globalize_path(dir)) or not DirAccess.dir_exists_absolute(at):
		return
	for sub in DirAccess.get_directories_at(at):
		_wipe_tree(at.path_join(sub))
	for f in DirAccess.get_files_at(at):
		DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)
