class_name FirstLessonRig
extends RefCounted
## A small stand-in for the flight scene for lessons 2 to 4: the real flight model, keyboard controls, Cessna model (its panel and
## cockpit) and training session, with time stepped by hand. It is also the "probe" the scripted beginner flies
## (tests/lesson_pilots_first.gd reads ts, pl, f, args, t, st). Props are put back by end().

const STARS := "user://_test_first_lessons_stars.json"
const FDM_DT := 1.0 / 120.0


class AttitudePilot extends Node:  # landing_probe's autopilot; the beginner switches it off
	var active := false


var fdm: FdmNode
var ts: TrainingSession
var model: AircraftModel
var keys: KeyboardControls
var f: Node3D  # the flight
var pl := AttitudePilot.new()
var args := {}
var t := 0.0
var st := {}
var worst_pitch := 0.0
var _keep := {}
var _pilot: GDScript


func begin(host: Node, id: String, assist: String) -> void:
	_keep = Props.dump()
	TrainingLogic.save_path = STARS
	TrainingLogic.begin(TrainingLogic.find(id), assist)
	f = Node3D.new()
	fdm = FdmNode.new()
	fdm.name = "Fdm"
	f.add_child(fdm)
	model = AircraftModel.new()
	model.name = "Aircraft"
	f.add_child(model)
	keys = KeyboardControls.new()
	keys.name = "Controls"
	f.add_child(keys)
	ts = TrainingSession.new()
	ts.name = "Training"
	f.add_child(ts)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	f.add_child(ui)
	host.add_child(f)
	for n in [fdm, keys, ts]:
		n.set_physics_process(false)
		n.set_process(false)
	fdm.place_airborne(0.0, 0.0, 1500.0, 280.0, 90.0)
	Props.set_v("controls/mixture", 1.0)
	ts.setup(fdm, null, null)  # before the aircraft is built, as in world/flight.gd
	model.build(fdm)
	ts.restart()
	ts.set_physics_process(false)
	ts.guide.set_process(false)


## Fly on for `secs`, the pilot (if one is set) at the keys.
func fly(secs: float) -> void:
	for i in int(round(secs / FDM_DT)):
		step()


func step() -> void:
	t += FDM_DT
	if _pilot != null:
		_pilot.tick(self, FDM_DT)
	keys._process(FDM_DT)
	fdm._physics_process(FDM_DT)
	ts._physics_process(FDM_DT)
	ts.guide._process(FDM_DT)
	if ts.guide.card is DialQuiz:
		ts.guide.card._process(FDM_DT)
	worst_pitch = maxf(worst_pitch, absf(rad_to_deg(Props.get_f("fdm/pitch_rad"))))


## The scripted beginner takes the keys: "good", "clumsy" or "idle".
func seat(kind: String) -> void:
	_pilot = load("res://tests/lesson_pilots_first.gd")
	args = {"pilot": kind}


func end() -> void:
	if f != null:
		f.free()
		f = null
	pl.free()
	for k in Props.dump():
		if not _keep.has(k):
			Props.erase(k)
	Props.restore(_keep)
	Session.end_lesson()
	TrainingLogic.save_path = ""
	if FileAccess.file_exists(STARS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(STARS))
