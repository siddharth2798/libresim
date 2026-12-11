extends RefCounted
## core/services.gd: the UI and the other layers find the replay, the failure manager and the nav radios by role (a group the
## node joins in _ready), not by their path in world/flight.tscn. Three guards:
##  - the lookup returns the registered node and null when there is none (a unit test without the flight scene);
##  - each provider script really registers its role (a renamed or dropped add_to_group would leave the UI with null);
##  - no script under ui/ or systems/ reaches those nodes by path or by name any more (the old way broke silently when a node moved).

const PROVIDERS := {
	"svc_replay": "res://systems/replay.gd",
	"svc_failures": "res://systems/failure_manager.gd",
	"svc_nav_radios": "res://avionics/nav_radios.gd",
}

## Path reaches that were replaced; any of these in ui/ or systems/ is the coupling coming back.
const BANNED := [
	'get_node("Replay")', 'get_node_or_null("Replay")', '"Systems/Failures"', '"Avionics/Nav"', 'find_child("Nav"',
]


func test_find_returns_the_registered_node_and_null_otherwise() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var role := &"svc_test_role"
	var err := ""
	if Services.find(tree, role) != null:
		err = "nothing is registered for the test role yet"
	if Services.find(null, role) != null:
		err = "no tree gives null"
	var n := Node.new()
	n.add_to_group(role)
	tree.root.add_child(n)
	if Services.find(tree, role) != n:
		err = "the registered node is found"
	tree.root.remove_child(n)
	n.free()
	if Services.find(tree, role) != null:
		err = "a freed node is no longer found"
	return err


func test_the_failure_manager_registers_itself() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fm := FailureManager.new()
	tree.root.add_child(fm)
	var found := Services.find(tree, Services.FAILURES)
	tree.root.remove_child(fm)
	fm.free()
	if found != fm:
		return "FailureManager should join Services.FAILURES in _ready"
	return ""


func test_every_role_has_a_provider_that_registers_it() -> String:
	if PROVIDERS.size() != Services.ALL.size():
		return "PROVIDERS lists %d roles, Services.ALL has %d" % [PROVIDERS.size(), Services.ALL.size()]
	for role in Services.ALL:
		if not PROVIDERS.has(String(role)):
			return "role %s has no provider in this test" % role
		var src := FileAccess.get_file_as_string(PROVIDERS[String(role)])
		var names := {"svc_replay": "REPLAY", "svc_failures": "FAILURES", "svc_nav_radios": "NAV_RADIOS"}
		if not src.contains("add_to_group(Services.%s)" % names[String(role)]):
			return "%s does not call add_to_group(Services.%s)" % [PROVIDERS[String(role)], names[String(role)]]
	return ""


func test_ui_and_systems_do_not_reach_those_nodes_by_path() -> String:
	var hits: Array[String] = []
	for dir in ["res://ui/", "res://systems/"]:
		_scan(dir, hits)
	if not hits.is_empty():
		return "reach by path or name instead of Services.find: %s" % [hits]
	return ""


static func _scan(dir: String, hits: Array[String]) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_scan(dir + d + "/", hits)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var n := 0
		for line in FileAccess.get_file_as_string(dir + f).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#"):
				continue
			for b in BANNED:
				if line.contains(b):
					hits.append("%s%s:%d %s" % [dir, f, n, b])
