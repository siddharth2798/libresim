class_name Services
extends RefCounted
## How the UI and the other layers find a simulation node without knowing where it sits in the flight scene.
## The node adds itself to a group in _ready (`add_to_group(Services.REPLAY)`); callers ask for the role:
##   var replay := Services.find(get_tree(), Services.REPLAY) as Replay
## Moving a node in world/flight.tscn then breaks nothing, and a missing node (a unit test without the flight scene)
## gives null, so every caller keeps its own "no such node" branch. Tick-free: lookups happen on user actions, not per frame.

const REPLAY := &"svc_replay"
const FAILURES := &"svc_failures"
const NAV_RADIOS := &"svc_nav_radios"

const ALL: Array[StringName] = [REPLAY, FAILURES, NAV_RADIOS]


## The first node registered for `role`, or null (no tree, or the node is not in the scene).
static func find(tree: SceneTree, role: StringName) -> Node:
	if tree == null:
		return null
	return tree.get_first_node_in_group(role)
