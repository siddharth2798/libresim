extends Node
## Cockpit zoom. A mouse wheel is a button. A trackpad scroll is a pan and sends no wheel event.
## Outside views: mouse orbit (ui/camera_orbit.gd).


func _press(button: MouseButton, pressed := true, double := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.double_click = double
	return e


## A drag of `screen_px` screen pixels; `canvas_px` is what a 200 % UI size makes of it (relative is in canvas units).
func _motion(screen_px: Vector2, canvas_px: Vector2, mask := MOUSE_BUTTON_MASK_LEFT) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.screen_relative = screen_px
	e.relative = canvas_px
	e.button_mask = mask
	return e


## With no drag the orbit placement is the old chase and orbit camera exactly (no jump for anyone who never drags).
func test_orbit_place_matches_the_old_cameras() -> String:
	var o := Vector3(10, 50, -30)
	var back := Vector3(0.6, 0, 0.8)
	var chase := CameraOrbit.place(o, back, atan2(4.0, 20.0), Vector2(20.0, 4.0).length(), Vector2.ZERO)
	if chase.distance_to(o + back * 20.0 + Vector3.UP * 4.0) > 1e-3:
		return "chase with no drag should sit 20 m behind, 4 m up: %s" % chase
	for look in [Vector2.ZERO, Vector2(0.7, -0.3), Vector2(-2.0, 0.2)]:
		var dir := Basis.from_euler(Vector3(look.y - 0.25, look.x + PI, 0.0)) * Vector3.FORWARD  # the old orbit view
		var p := CameraOrbit.place(o, Vector3.FORWARD, 0.25, 40.0, look)
		if p.distance_to(o - dir * 40.0) > 1e-3:
			return "orbit at %s moved from the old formula: %s vs %s" % [look, p, o - dir * 40.0]
	var high := CameraOrbit.place(o, back, 0.2, 30.0, Vector2(0.0, -5.0))
	var low := CameraOrbit.place(o, back, 0.2, 30.0, Vector2(0.0, 5.0))
	if (high - o).normalized().y > sin(CameraOrbit.ELEV_MAX) + 1e-3 or (low - o).normalized().y < sin(CameraOrbit.ELEV_MIN) - 1e-3:
		return "elevation should stay between ELEV_MIN and ELEV_MAX"
	return ""


## Chase view: a left drag that started in the 3D view turns the camera around the aircraft (it used to do nothing: only
## the orbit view, with the right button, could turn); the wheel sets the distance; a double-click resets. The turn is in
## screen pixels, so a 200 % UI size turns it the same. A drag that began on a panel (no press seen) does nothing.
func test_outside_drag_orbits_and_wheel_zooms() -> String:
	var cam := CameraRig.new()
	cam.mode = CameraRig.Mode.CHASE
	cam._cams["chase"] = [20.0, 4.0, 4.0]
	var err := ""
	cam._unhandled_input(_motion(Vector2(100, 0), Vector2(50, 0)))
	if cam._look != Vector2.ZERO:
		err = "a drag whose press went to a panel must not turn the camera"
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT))
	cam._unhandled_input(_motion(Vector2(100, -40), Vector2(50, -20)))
	if err == "" and (not is_equal_approx(cam._look.x, -0.5) or not is_equal_approx(cam._look.y, 0.2)):
		err = "100 x -40 screen px should turn 0.5 rad and tilt 0.2 rad (whatever the UI size), got %s" % cam._look
	cam._unhandled_input(_motion(Vector2(0, 5000), Vector2(0, 2500)))  # far down: the camera climbs to nearly overhead
	var top := CameraOrbit.place(Vector3.ZERO, Vector3.BACK, CameraOrbit.base_elev(cam), 20.0, cam._look)
	if err == "" and absf(top.normalized().y - sin(CameraOrbit.ELEV_MAX)) > 1e-3:
		err = "dragging far should stop at the top limit: %s" % cam._look
	cam._unhandled_input(_motion(Vector2(0, -9000), Vector2(0, -4500)))
	var under := CameraOrbit.place(Vector3.ZERO, Vector3.BACK, CameraOrbit.base_elev(cam), 20.0, cam._look)
	if err == "" and absf(under.normalized().y - sin(CameraOrbit.ELEV_MIN)) > 1e-3:
		err = "and at the bottom limit: %s" % cam._look
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT, false))
	var held := cam._look
	cam._unhandled_input(_motion(Vector2(80, 0), Vector2(80, 0), 0))
	if err == "" and cam._look != held:
		err = "after the release a move should not turn the camera"
	var wheel := _press(MOUSE_BUTTON_WHEEL_UP)
	cam._unhandled_input(wheel)
	if err == "" and not cam._chase_zoom < 0.9:
		err = "wheel up should bring the chase camera closer: %.2f" % cam._chase_zoom
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 0.5
	for i in 20:
		cam._unhandled_input(pinch)
	if err == "" and cam._chase_zoom > CameraOrbit.ZOOM_MAX + 1e-3:
		err = "zoom should stop at ZOOM_MAX: %.2f" % cam._chase_zoom
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT, true, true))
	if err == "" and (cam._look != Vector2.ZERO or cam._chase_zoom != 1.0):
		err = "a double-click should reset the orbit and the zoom"
	cam.mode = CameraRig.Mode.ORBIT
	cam._dist = 18.0
	cam._unhandled_input(_press(MOUSE_BUTTON_RIGHT))
	cam._unhandled_input(_motion(Vector2(-60, 0), Vector2(-60, 0), MOUSE_BUTTON_MASK_RIGHT))
	cam._unhandled_input(wheel)
	if err == "" and (not is_equal_approx(cam._look.x, 0.3) or cam._dist >= 18.0):
		err = "orbit view: right drag turns, wheel brings it closer (look %s, %.1f m)" % [cam._look, cam._dist]
	cam.mode = CameraRig.Mode.COCKPIT
	cam._drag_out = false
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT))
	if err == "" and cam._drag_out:
		err = "the cockpit's left button clicks switches and looks; the outside orbit must not take it"
	cam.free()
	return err


## Chase view look-around: a right drag turns the camera's head (drag right looks right, drag up looks up) and leaves the
## orbit alone; it used to orbit like the left button. The tilt stops short of straight up; a left drag still orbits; a
## double-click puts the head back on the aircraft. With no look-around the chase camera points as before.
func test_chase_right_drag_looks_around() -> String:
	var cam := CameraRig.new()
	cam.mode = CameraRig.Mode.CHASE
	cam._cams["chase"] = [20.0, 4.0, 4.0]
	var err := ""
	cam._unhandled_input(_press(MOUSE_BUTTON_RIGHT))
	cam._unhandled_input(_motion(Vector2(100, -50), Vector2(50, -25), MOUSE_BUTTON_MASK_RIGHT))
	if cam._look != Vector2.ZERO:
		err = "a right drag in chase view should look around, not orbit: look %s" % cam._look
	if err == "" and (not is_equal_approx(cam._chase_head.x, -0.4) or not is_equal_approx(cam._chase_head.y, 0.2)):
		err = "100 x -50 screen px should turn the head 0.4 rad right and 0.2 rad up, got %s" % cam._chase_head
	var b := Basis.looking_at(Vector3(0, -0.2, -1))  # a chase camera's aim at the aircraft
	var fwd := CameraOrbit.turn_head(b, cam._chase_head) * Vector3.FORWARD
	if err == "" and (fwd.dot(b.x) <= 0.0 or fwd.dot(Vector3.UP) <= (b * Vector3.FORWARD).dot(Vector3.UP)):
		err = "the turned view should point right of and above the aircraft: %s" % fwd
	if err == "" and not CameraOrbit.turn_head(b, Vector2.ZERO).is_equal_approx(b):
		err = "with no look-around the chase camera should point as before"
	cam._unhandled_input(_motion(Vector2(0, -9000), Vector2(0, -4500), MOUSE_BUTTON_MASK_RIGHT))
	if err == "" and absf(cam._chase_head.y - CameraOrbit.HEAD_PITCH) > 1e-6:
		err = "the tilt should stop at HEAD_PITCH: %s" % cam._chase_head
	cam._unhandled_input(_press(MOUSE_BUTTON_RIGHT, false))
	var head := cam._chase_head
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT))
	cam._unhandled_input(_motion(Vector2(60, 0), Vector2(60, 0)))
	if err == "" and (cam._chase_head != head or is_zero_approx(cam._look.x)):
		err = "a left drag should still orbit and keep the look-around: look %s head %s" % [cam._look, cam._chase_head]
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT, false))
	cam._unhandled_input(_press(MOUSE_BUTTON_LEFT, true, true))
	if err == "" and cam._chase_head != Vector2.ZERO:
		err = "a double-click should bring the view back to the aircraft"
	cam.free()
	return err


func test_trackpad_scroll_and_pinch_zoom_the_cockpit() -> String:
	var cam := CameraRig.new()
	cam.mode = CameraRig.Mode.COCKPIT
	cam._fov_goal = 70.0
	var up := InputEventPanGesture.new()
	up.delta = Vector2(0, -12)
	cam._unhandled_input(up)
	if cam._fov_goal > 60.0:
		return "scroll up should narrow the field, got %.1f" % cam._fov_goal
	var wide := cam._fov_goal
	var down := InputEventPanGesture.new()
	down.delta = Vector2(0, 12)
	cam._unhandled_input(down)
	if cam._fov_goal <= wide:
		return "scroll down should widen it, %.1f from %.1f" % [cam._fov_goal, wide]
	var before := cam._fov_goal
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.4
	cam._unhandled_input(pinch)
	if cam._fov_goal >= before - 0.5:
		return "pinch apart should zoom in, %.1f from %.1f" % [cam._fov_goal, before]
	cam._fov_goal = 70.0
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	cam._unhandled_input(wheel)
	if absf(cam._fov_goal - 59.5) > 0.05:
		return "wheel up should be 59.5, got %.2f" % cam._fov_goal
	cam.free()
	return ""
