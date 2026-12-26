class_name CameraRig
extends Camera3D
## All flight cameras. C / Shift+C cycle, or 1-8 jump directly:
##  1 cockpit (pilot eye; drag to look, scroll or pinch to zoom, or turn the knob under the pointer: CockpitWheel; V re-centre)
##  2 chase   3 orbit (outside views: drag orbits the aircraft, wheel / pinch distance, double-click or V back to
##            the start; in chase a right drag looks around instead; CameraOrbit)
##  4 free    (detached: WASD move, Q/E down/up, drag look, Shift fast, wheel speed)
##  5 tower   (nearest airport, auto zoom)   6 wing   7 tail (drag looks around)   8 fly-by

enum Mode { COCKPIT, CHASE, ORBIT, FREE, TOWER, WING, TAIL, FLYBY }
const NAMES := ["Cockpit", "Chase", "Orbit", "Free camera", "Tower", "Wing", "Tail", "Fly-by"]

var aircraft: AircraftModel
var airports: Array = []  # [{icao, enu Vector3}] for the tower view
var mode := Mode.CHASE
var _look := Vector2.ZERO
var _dist := 18.0
var _cams := {}  # view -> position (AircraftDef.camera)
var _fov_cockpit := 70.0
## Cockpit focus zoom (Ctrl+click an item / wheel toward the cursor): eased targets and the
## view to return to on a second Ctrl+click.
var _look_goal := Vector2.ZERO
var _fov_goal := 70.0
var _focus_back := []  # [look, fov] while focused
var _chase_pos := Vector3.ZERO
var _chase_back := Vector3.ZERO  # smoothed horizontal "behind" direction
var _chase_trail := 0.0  # extra metres behind, eased from ground speed / follow rate
var _eye := Vector3.ZERO
var _free_enu := Vector3.ZERO
var _free_speed := 40.0
var _flyby_enu := Vector3.ZERO
var _flyby_ahead := 0.0  # m ahead of the aircraft the camera was placed (FlybyPlacement.needs_replace)
var _flyby_par := {}  # FlybyPlacement.params of this aircraft
var _label: Label
var _label_t := 0.0
var _seat := Vector2.ZERO  # cockpit eye dip: metres up from the design eye (lags the vertical g), and its rate
var cockpit_local := Transform3D.IDENTITY  # cockpit eye in the aircraft frame this frame (read by CockpitPrecision)
var _grab := ""  # cockpit left button: "look", "glass", "lever", or ""
var _grab_item := {}  # lever item while _grab == "lever"
var _chase_zoom := 1.0  # chase distance factor (wheel; CameraOrbit)
var _chase_head := Vector2.ZERO  # chase look-around (yaw, pitch) away from the aircraft (right drag; CameraOrbit)
var _drag_out := false  # an outside view is being dragged (the press reached the 3D view)


func setup(model: AircraftModel) -> void:
	aircraft = model
	_eye = model.cockpit.eye
	var def: AircraftDef = model.fdm_node.fdm.def
	for v in ["chase", "wing", "tail"]:
		_cams[v] = def.camera(v)
	_dist = float(def.camera("orbit")[0])
	_flyby_par = FlybyPlacement.params(def)
	near = 0.05
	far = 160000.0
	FloatingOrigin.shifted.connect(func(d: Vector3): _chase_pos += d)
	var clouds := CloudLayer.new()
	clouds.name = "CloudLayer"
	add_child(clouds)
	var wisps := CloudWisps.new()
	wisps.name = "CloudWisps"
	add_child(wisps)
	var glare := SunGlare.new()
	glare.name = "SunGlare"
	add_child(glare)
	var data = Paths.load_json("airports.json")
	if data:
		for a in data:
			airports.append({"icao": a.icao if a.icao != "" else a.ident, "enu": Vector3(a.x, a.y, a.elev_m)})
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_stylebox_override("normal", Notifications.card_style(Notifications.COLORS[0]))
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_label)  # a brief pill above the hint line
	BottomText.join(_label, "view")


func set_mode(m: int) -> void:
	mode = posmod(m, NAMES.size()) as Mode
	_look = Vector2.ZERO
	if mode == Mode.FREE:
		_free_enu = FloatingOrigin.to_world(global_position)
		var r := global_transform.basis.get_euler()
		_look = Vector2(r.y, r.x)
	elif mode == Mode.FLYBY:
		_place_flyby(FloatingOrigin.to_world(aircraft.global_position))
	_look_goal = _look  # focus-zoom targets follow the new view
	_fov_goal = _fov_cockpit
	_chase_back = Vector3.ZERO  # a view change snaps the chase camera behind the aircraft
	_chase_trail = 0.0
	_chase_zoom = 1.0
	_chase_head = Vector2.ZERO
	_drag_out = false
	_focus_back = []
	_grab = ""
	_grab_item = {}
	Props.set_v("view/free_cam", mode == Mode.FREE)
	Props.set_v("view/mode", NAMES[mode])
	_label.text = "%s view" % String(NAMES[mode]).capitalize()
	if mode == Mode.COCKPIT:
		_label.text += "\nDrag to look · scroll to zoom · hover a control · V recentre"
	elif mode in [Mode.CHASE, Mode.ORBIT]:
		_label.text += "\n%s · scroll to zoom · double-click or V resets" % ("Drag to orbit · right-drag to look around" if mode == Mode.CHASE else "Drag to orbit")
	_label_t = 2.5


## The camera moves with the aircraft (cockpit, chase, orbit, wing, tail), unlike the free, tower and fly-by ones.
func rides_aircraft() -> bool:
	return mode in [Mode.COCKPIT, Mode.CHASE, Mode.ORBIT, Mode.WING, Mode.TAIL]


func _place_flyby(w: Vector3) -> void:
	var v: Vector3 = aircraft.fdm_node.fdm.velocity_ned()
	var fwd := -aircraft.transform.basis.z
	var r := FlybyPlacement.place(w, Vector3(v.y, v.x, -v.z), Vector2(fwd.x, -fwd.z), _flyby_par, FlybyPlacement.env_for(aircraft.fdm_node))
	_flyby_enu = r.pos
	_flyby_ahead = r.ahead_m


func _unhandled_input(e: InputEvent) -> void:
	if mode == Mode.COCKPIT and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.ctrl_pressed:
		_focus_toggle(e.position)
		get_viewport().set_input_as_handled()
		return
	if mode == Mode.COCKPIT and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if _cockpit_left(e):
			get_viewport().set_input_as_handled()
		return
	if mode == Mode.COCKPIT and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE:
		if aircraft.cockpit.forward_mouse(e, self):
			get_viewport().set_input_as_handled()
		return
	if mode == Mode.COCKPIT and e is InputEventKey and aircraft.cockpit.forward_key(e, self):
		get_viewport().set_input_as_handled()
		return
	if mode != Mode.COCKPIT and CameraOrbit.input(self, e):  # drag orbits / looks, wheel zooms, double-click resets
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_C:
			set_mode(mode + (-1 if e.shift_pressed else 1))
		elif e.keycode >= KEY_1 and e.keycode <= KEY_8 and not e.ctrl_pressed and not get_viewport().is_input_handled():
			set_mode(e.keycode - KEY_1)
		elif e.keycode == KEY_V:
			CameraOrbit.reset(self)
			_fov_cockpit = 70.0
			_fov_goal = _fov_cockpit
			_focus_back = []
	elif e is InputEventMouseMotion and mode == Mode.COCKPIT and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
			or (_grab == "look" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
		_apply_look(e.relative)
	elif e is InputEventMouseMotion and _grab == "lever" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		CockpitPick.apply_motion(_grab_item, aircraft.cockpit.lever_items(), e.relative)
	elif e is InputEventMouseMotion and _grab == "glass":
		aircraft.cockpit.forward_mouse(e, self)
	elif CameraLook.is_zoom(e):
		if mode == Mode.COCKPIT:
			if CockpitWheel.turn(e, self, aircraft.cockpit if aircraft != null else null): return  # over a knob: it turns, the view stays
			var next := CameraLook.zoom_fov(_fov_goal, e)
			if next < _fov_goal and aircraft != null and is_inside_tree():
				var at: Vector2 = e.position if e is InputEventMouse or e is InputEventGesture else get_viewport().get_mouse_position()
				_look_goal = _look_goal.lerp(_look_at_screen(at), 0.25)
			_fov_goal = next
		elif e is InputEventMouseButton and mode == Mode.FREE:
			_free_speed = clampf(_free_speed * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 2.0, 3000.0)


func _process(dt: float) -> void:
	if aircraft == null:
		return
	var real := SimRate.real(dt)  # the view is the player's: only the chase lag follows the aircraft's time
	_label_t -= real
	_label.visible = _label_t > 0.0
	if _label.visible:
		BottomText.settle(_label, "view", 76.0)
	var t := aircraft.transform
	var w := FloatingOrigin.to_world(t.origin)
	match mode:
		Mode.COCKPIT:
			var k := 1.0 - exp(-10.0 * real)  # ease toward the focus targets
			_fov_cockpit = lerpf(_fov_cockpit, _fov_goal, k)
			if _grab != "" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_grab = ""
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and _grab != "look":
				_look = _look.lerp(_look_goal, k)
			fov = _fov_cockpit
			_seat = seat_step(_seat.x, _seat.y, Props.get_f("fdm/load_factor", 1.0), real)
			cockpit_local = CameraMotion.cockpit_eye(_eye, _look, _seat.x, fov)
			global_transform = t * cockpit_local
		Mode.CHASE:
			fov = 60.0
			var back := t.basis.z
			back.y = 0.0
			back = back.normalized() if back.length() > 0.1 else Vector3.BACK
			var dist := float(_cams.chase[0])
			var height := float(_cams.chase[1])
			var follow := float(_cams.chase[2]) if _cams.chase.size() > 2 else 4.0
			var vn: Vector3 = aircraft.fdm_node.fdm.velocity_ned()
			var step := chase_step(_chase_back, _chase_trail, back, Vector2(vn.x, vn.y).length(), follow, dt)
			_chase_back = step.back
			_chase_trail = step.trail
			var horiz := (dist + _chase_trail) * _chase_zoom  # with no drag: behind by this, `height` up (as before the orbit)
			var r := Vector2(horiz, height * _chase_zoom)
			_chase_pos = CameraOrbit.place(t.origin, _chase_back, atan2(r.y, r.x), r.length(), _look)
			_chase_pos = CameraOrbit.above_ground(_chase_pos, aircraft.fdm_node._terrain)
			look_at_from_position(_chase_pos, t.origin + Vector3.UP)
			global_basis = CameraOrbit.turn_head(global_basis, _chase_head)  # right drag: look around from here
		Mode.ORBIT:
			fov = 55.0  # world-fixed: starts north of the aircraft, 0.25 rad up (showcase shots rely on it)
			var op := CameraOrbit.place(t.origin, Vector3.FORWARD, 0.25, _dist, _look)
			look_at_from_position(CameraOrbit.above_ground(op, aircraft.fdm_node._terrain), t.origin)
		Mode.FREE:
			fov = 65.0
			var b := Basis.from_euler(Vector3(_look.y, _look.x, 0.0))
			_free_enu = CameraMotion.free_step(_free_enu, b, _free_speed, real, aircraft.fdm_node._terrain)
			global_transform = Transform3D(b, FloatingOrigin.to_render(_free_enu))
		Mode.TOWER:
			var p := FloatingOrigin.to_render(CameraMotion.nearest_tower(airports, w))
			var d := p.distance_to(t.origin)
			fov = clampf(rad_to_deg(2.0 * atan(30.0 / maxf(d, 1.0))), 1.5, 60.0)  # keep ~60 m framed
			look_at_from_position(p, t.origin)
		Mode.WING:
			fov = 75.0
			var wc: Array = _cams.wing  # [x, y, z, (yaw_deg, pitch_deg)]; the optional pair aims the view (default: 20 deg left, 8.6 deg down)
			var aim := Vector2(deg_to_rad(float(wc[3])), deg_to_rad(float(wc[4]))) if wc.size() > 4 else Vector2(0.35, -0.15)
			global_transform = Transform3D(t.basis * Basis.from_euler(Vector3(aim.y + _look.y, aim.x + _look.x, 0.0)), t * Vector3(wc[0], wc[1], wc[2]))
		Mode.TAIL:
			fov = 70.0
			global_transform = Transform3D(t.basis * Basis.from_euler(Vector3(-0.08 + _look.y, _look.x, 0.0)), t * Vector3(_cams.tail[0], _cams.tail[1], _cams.tail[2]))
		Mode.FLYBY:
			var v: Vector3 = aircraft.fdm_node.fdm.velocity_ned()
			if FlybyPlacement.needs_replace(_flyby_enu, w, Vector3(v.y, v.x, -v.z), _flyby_ahead, _flyby_par):
				_place_flyby(w)
			var p2 := FloatingOrigin.to_render(_flyby_enu)
			fov = FlybyPlacement.fov_deg(p2.distance_to(t.origin), _flyby_par)  # zoom: the aircraft keeps its share of the frame
			look_at_from_position(p2, t.origin)


static func seat_step(offset: float, vel: float, nz: float, dt: float) -> Vector2:
	return CameraMotion.seat_step(offset, vel, nz, dt)


static func chase_step(back_s: Vector3, trail: float, back: Vector3, speed: float, follow: float, dt: float) -> Dictionary:
	return CameraMotion.chase_step(back_s, trail, back, speed, follow, dt)


func _look_at_screen(p: Vector2) -> Vector2:
	return CameraLook.aim_at(aircraft.transform.basis.inverse() * project_ray_normal(p))


func _apply_look(relative: Vector2) -> void:
	var scale := _fov_cockpit / 70.0 if mode == Mode.COCKPIT else 1.0
	_look = CameraLook.drag(_look, relative, scale)
	_look_goal = _look


## Left press picks glass, else a lever, else the head. The drag keeps that choice.
func _cockpit_left(e: InputEventMouseButton) -> bool:
	if aircraft == null or aircraft.cockpit == null:
		return false
	if not e.pressed:
		var was := _grab
		if was == "lever":
			CockpitPick.release(_grab_item, e.shift_pressed)  # a knob clicked, not turned: push / pull
		_grab = ""
		_grab_item = {}
		if was == "glass":
			return aircraft.cockpit.forward_mouse(e, self)
		return was != ""
	if aircraft.cockpit.hits_glass(self, e.position):
		_grab = "glass"
		aircraft.cockpit.forward_mouse(e, self)
		return true
	if not CockpitPick.gui_blocks(get_viewport()):
		var it := CockpitPick.pick(aircraft.cockpit.lever_items(), project_ray_origin(e.position), project_ray_normal(e.position))
		if not it.is_empty():
			_grab = "lever"
			_grab_item = it
			if not CockpitPick.item_drags(it):
				CockpitPick.commit(it, 0.0, e.shift_pressed)  # Shift+click steps a selector back (CockpitPickStep)
			return true
	_grab = "look"
	return true


## Ctrl+click: zoom in on the item under the cursor; Ctrl+click again returns to the old view.
func _focus_toggle(p: Vector2) -> void:
	if _focus_back.is_empty():
		_focus_back = [_look_goal, _fov_goal]
		_look_goal = _look_at_screen(p)
		_fov_goal = 18.0
	else:
		_look_goal = _focus_back[0]
		_fov_goal = _focus_back[1]
		_focus_back = []
