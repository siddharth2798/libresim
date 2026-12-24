extends Node
## The stage of the controls lesson's tests (test_controls_lesson_flow.gd, test_controls_lesson_panel.gd extend it): a small
## stand-in for the flight scene (the nodes training/control_lesson.gd uses, with the real Cessna model) and the pilot's moves.
## Time is stepped by hand. Has no tests of its own.

const DT := 1.0 / 60.0
const STARS := "user://_test_controls_lesson_stars.json"
const BINDINGS := "user://_test_controls_lesson_pads.json"

var _flight: Node3D
var _fdm: FdmNode
var _ts: TrainingSession
var _l: ControlLesson
var _keep := {}


func teardown() -> void:
	if _flight != null:
		_flight.free()
		_flight = null
	if not _keep.is_empty():  # everything the held aircraft published goes, what was there before comes back
		for k in Props.dump():
			if not _keep.has(k):
				Props.erase(k)
		Props.restore(_keep)
		_keep = {}
	Session.end_lesson()
	TrainingLogic.save_path = ""
	CaptainDetect.pads_provider = Callable()
	CaptainDetect.bindings_path = ""
	for f in [STARS, BINDINGS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _start() -> void:
	_keep = Props.dump()
	TrainingLogic.save_path = STARS
	TrainingLogic.begin(TrainingLogic.find("controls"), "full")
	_flight = Node3D.new()
	_fdm = FdmNode.new()
	_fdm.name = "Fdm"
	_flight.add_child(_fdm)
	var model := AircraftModel.new()
	model.name = "Aircraft"
	_flight.add_child(model)
	var cam := CameraRig.new()
	cam.name = "Camera"
	_flight.add_child(cam)
	_ts = TrainingSession.new()
	_ts.name = "Training"
	_flight.add_child(_ts)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	for n in ["Hud", "Panel"]:
		var c := Control.new()
		c.name = n
		ui.add_child(c)
	_flight.add_child(ui)
	add_child(_flight)
	_fdm.set_physics_process(false)
	cam.make_current()
	_fdm.place_airborne(0.0, 0.0, 760.0, 80.0, 90.0)
	model.build(_fdm)
	_ts.setup(_fdm, null, null)
	_ts.restart()
	_l = _ts._held
	_l.set_process(false)


func _run(seconds: float) -> void:
	for i in int(round(seconds / DT)):
		_fdm._physics_process(DT)
		_l._process(DT)


func _press(prop: String, v: Variant, seconds := 1.2) -> void:
	Props.set_v("controls/" + prop, v)
	_run(seconds)


## Let go of everything that springs back.
func _release(seconds := 0.3) -> void:
	for p in ["pitch", "roll", "yaw", "brake_left", "brake_right"]:
		Props.set_v("controls/" + p, 0.0)
	_run(seconds)


## Wait out Show me, which starts each control the lesson moves on to.
func _quiet() -> void:
	for i in 900:
		if not _l.hand.showing():
			return
		_run(DT)


func _enter() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	_l._input(e)


func _drag(px: float) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	_l._unhandled_input(b)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(px, 0.0)
	_l._unhandled_input(m)
	b.pressed = false
	_l._unhandled_input(b)


const HOLD := {"nose": {1: ["pitch", 1.0], -1: ["pitch", -1.0]}, "bank": {1: ["roll", 1.0], -1: ["roll", -1.0]},
	"rudder": {1: ["yaw", 1.0], -1: ["yaw", -1.0]}, "power": {1: ["throttle", 0.9], -1: ["throttle", 0.2]},
	"flaps": {1: ["flaps", 1], -1: ["flaps", 0]}, "trim": {1: ["pitch_trim", 0.3], -1: ["pitch_trim", -0.3]}, "brakes": {1: ["brake_left", 1.0]}}
