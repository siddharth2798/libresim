class_name SceneGate
extends RefCounted
## The scene change behind a loading veil (BusyOverlay.load_scene): puts the veil up, paints it for two frames, waits for
## the flight scene and the aircraft to finish loading on threads (ScenePreload), then changes scene. The wait lives on the
## window root: the screen that asked is freed by the change, so it must not be the thing awaiting.


static func open(tree: SceneTree, path: String, text: String) -> void:
	if tree == null or tree.root == null:
		return
	var aircraft: String = ""
	var airport: String = ""
	var start: String = ""
	if path.ends_with("/flight.tscn"):
		aircraft = str(Session.setup.get("aircraft", ""))
		airport = str(Session.setup.get("airport", ""))
		start = str(Session.setup.get("start", ""))
	BusyOverlay.cover(tree, text, aircraft, airport, start)
	var gate := Node.new()
	gate.name = "SceneGate"
	gate.process_mode = Node.PROCESS_MODE_ALWAYS
	gate.set_meta("path", path)
	gate.set_meta("left", 2)
	tree.root.add_child(gate)
	if not gate.is_inside_tree():
		return
	tree.process_frame.connect(SceneGate._frame.bind(gate), CONNECT_ONE_SHOT)


static func _frame(gate: Node) -> void:
	if not is_instance_valid(gate):
		return
	var left := int(gate.get_meta("left")) - 1
	gate.set_meta("left", left)
	var tree := gate.get_tree()
	if tree == null:
		return
	if left > 0:
		tree.process_frame.connect(SceneGate._frame.bind(gate), CONNECT_ONE_SHOT)
		return
	var path := str(gate.get_meta("path"))
	if path == ScenePreload.FLIGHT:  # the flight scene and the aircraft load on threads while the film plays
		ScenePreload.begin(str(Session.setup.get("aircraft", "")))
		if ScenePreload.busy():
			tree.process_frame.connect(SceneGate._frame.bind(gate), CONNECT_ONE_SHOT)
			return
	gate.queue_free()
	var ps := ScenePreload.take(path) as PackedScene if path == ScenePreload.FLIGHT else null
	if ps != null:
		tree.change_scene_to_packed(ps)
	else:
		tree.change_scene_to_file(path)
