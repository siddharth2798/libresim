class_name PipelineHold
extends Node
## A first flight (ShaderWarm.first_time): the flight scene is in, but its 3D view is not drawn until the driver has built
## the pipelines for what stands in it. Godot asks for those on worker threads as soon as a mesh is in the world; with the
## view on, the first frame waits for them on the main thread, and the film stands still. With it off the film plays on.
## SceneGate puts one on the window root with the scene change; the flight keeps the loading screen up while it is there
## (world/flight.gd, _airfield_wait: waits()).

const NAME := "PipelineHold"
const QUIET_S := 1.0  # no new pipeline asked for this long: that was all
const MAX_S := 300.0  # never longer, whatever the driver does
const SHOWN_FRAMES := 4  # drawn under the film before it lifts

var _shown := 0
var _world_in := false
var _settling := false
var _count := -1
var _quiet := 0.0
var _t := 0.0


static func begin(tree: SceneTree) -> void:
	if not ShaderWarm.first_time() or of(tree) != null:
		return
	var h := PipelineHold.new()
	h.name = NAME
	h.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(h)
	tree.root.disable_3d = true


## The hold that is on, or null.
static func of(tree: SceneTree) -> PipelineHold:
	var h := tree.root.get_node_or_null(NAME) as PipelineHold
	return h if h != null and not h.is_queued_for_deletion() else null


## Asked by the flight once its ground and airport are in, so no more meshes are expected: is the view still held?
static func waits(tree: SceneTree) -> bool:
	var h := of(tree)
	if h == null:
		return false
	h._world_in = true
	return true


static func asked_for() -> int:
	var n := 0
	for m in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW]:
		n += int(Performance.get_monitor(m))
	return n


func _process(dt: float) -> void:
	if _shown > 0:  # the view is back on, still under the film: what the first frames wait for is not seen as a stuck flight
		_shown += 1
		if _shown > SHOWN_FRAMES:
			queue_free()
		return
	_t += dt
	var n := asked_for()
	_quiet = _quiet + minf(dt, 0.1) if n == _count else 0.0  # one long frame is not a quiet second
	_count = n
	if _t < MAX_S:
		if not _world_in or _quiet < QUIET_S:
			return
		if not _settling:
			_settling = true
			ShaderWarm.settle()  # the driver takes its work in order: wait for what was asked
		if ShaderWarm.busy():
			return
	get_tree().root.disable_3d = false
	_shown = 1


## Every way out gives the view back (the window closes, the menu returns).
func _exit_tree() -> void:
	get_tree().root.disable_3d = false
