class_name ControlPicture
extends RefCounted
## One frame of the controls lesson's picture (training/control_lesson.gd): the camera at the shown control's seat
## (control_camera.gd), what is drawn on the aircraft (control_fx.gd), the labels and the device picture (control_lesson_ui.gd).
## The shown control is the one being taught.

const WHEEL_RATE := 9.0  # rad/s of the wheels with the brakes off

var fx := ControlFx.new()
var view := ControlCamera.new()
var ui: ControlLessonUi
var model: AircraftModel
var shown := {}


func setup(aircraft: AircraftModel, panels: ControlLessonUi, low: bool) -> void:
	model = aircraft
	ui = panels
	model.add_child(fx)
	fx.setup(model, low)


func show_control(c: Dictionary) -> void:
	if c != shown:
		view.orbit = Vector2.ZERO
	shown = c
	fx.show_control(c)


## `dir`: the way the control was last moved; `plain`: the
## result, no labels or marks. The push and the reference line are named only while Why? is open.
func update(dt: float, held: HeldAircraft, dir: int, plain: bool) -> void:
	var v := held.value.duplicate()
	v.trim = clampf(float(v.trim) / float(held.tilt.trim_full), -1.0, 1.0)
	fx.signed = float(v[shown.axis])
	fx.power = float(v.power)
	fx.update(dt)
	model.spin_wheels(WHEEL_RATE * (1.0 - float(v.brake)))
	var vs := ui.get_viewport_rect().size
	ui.place(vs)
	var heading := Basis(Vector3.UP, -held.heading())
	var free := Rect2(Vector2.ZERO, vs * Vector2(1.0, 0.55)) if plain else ui.free_rect()
	var cam := model.get_viewport().get_camera_3d()
	view.update(cam, shown.look, model.global_position, heading, vs, free, dt)
	fx.place_line(model.global_position, heading)
	if plain:
		ui.hide_tags()
		return
	if ui.pad.visible:
		ui.pad.show_values(v)
	_labels(cam, dir, ui.card.why_open())


func _labels(cam: Camera3D, dir: int, why: bool) -> void:
	var look: Dictionary = shown.look
	var now := int(signf(fx.signed)) if absf(fx.signed) > 0.05 and not str(shown.axis) in ["power", "flaps"] else dir
	var tip: Variant = fx.arrow_tip(int(look.get("tag_arrow", {}).get(str(now), 0))) if why else null
	var text := ""
	for p in shown.parts:
		if int(p.dir) == now:
			text = p.force
	ui.pin("force", text if tip != null else "", cam.unproject_position(fx.to_global(tip)) if tip != null else Vector2.ZERO)
	var l: Array = look.label
	var off: Array = look.label_off
	ui.pin("part", shown.part, cam.unproject_position(fx.to_global(fx.at([l[0] + off[0], l[1] + off[1], l[2] + off[2]]))))
	var line: Variant = fx.line_end() if why else null
	ui.pin("level", ("Straight ahead" if shown.axis == "yaw" else "Level") if line != null else "",
		cam.unproject_position(line) if line != null else Vector2.ZERO)
