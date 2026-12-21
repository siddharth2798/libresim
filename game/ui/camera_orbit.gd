class_name CameraOrbit
extends RefCounted
## Mouse orbit for the outside views (CameraRig). Kept off CameraRig so that script stays under 300 lines.
##   Chase, Orbit   drag (Orbit: either button; Chase: the left one): turn around the aircraft (yaw) and up / down
##                  (elevation); wheel, trackpad scroll or pinch: closer / further. Double-click, V or a view change: back
##                  to the start.
##   Chase          right drag: look around from where the camera is (the head turns away from the aircraft; the camera
##                  keeps following it). Reset as above.
##   Wing, Tail, Free   the same drag turns the head (CameraLook), as the right button always did.
##   Tower, Fly-by  fixed cameras: a drag does nothing (they keep the aircraft framed).
## Only a press that reached the 3D view starts a drag (a click on a panel or the HUD never turns the camera); the drag then
## keeps the mouse until the button is let go. The drag uses screen pixels (InputEventMouseMotion.screen_relative), so it
## turns the same at every UI size.
## The cockpit is not handled here: its left button clicks switches and its drag looks around (CameraRig).

const SENS := 0.005  # rad per screen pixel
const ELEV_MIN := -0.35  # rad: a little below the aircraft, looking up at it (the terrain floor still holds)
const ELEV_MAX := 1.45  # nearly overhead
const ZOOM_MIN := 0.35  # chase distance factor range (the orbit view keeps metres, 6..600)
const ZOOM_MAX := 8.0
const GROUND_CLEAR := 1.5  # m: the camera stays this far above the terrain
const HEAD_PITCH := 1.4  # rad: the chase look-around tilts at most this far up or down (short of straight up / down)
const HEAD_SENS := 0.004  # rad per screen pixel, as the cockpit look (CameraLook.SENS)


## The orbit offset (yaw, pitch) after a drag of `px` screen pixels. Elevation = base_elev - pitch stays in
## [ELEV_MIN, ELEV_MAX], so the stored pitch never runs past what the camera can show.
static func drag(look: Vector2, px: Vector2, base_elev: float) -> Vector2:
	var n := look - px * SENS
	n.y = clampf(n.y, base_elev - ELEV_MAX, base_elev - ELEV_MIN)
	return n


## The chase look-around offset (yaw, pitch) after a right drag of `px` screen pixels: drag right looks right, drag up
## looks up (as the cockpit look).
static func head_drag(head: Vector2, px: Vector2) -> Vector2:
	var n := head - px * HEAD_SENS
	n.y = clampf(n.y, -HEAD_PITCH, HEAD_PITCH)
	return n


## A camera basis turned by the look-around offset: yaw about the world up, then pitch about the camera's own right axis.
## (0, 0) leaves it as it is.
static func turn_head(b: Basis, head: Vector2) -> Basis:
	return Basis(Vector3.UP, head.x) * b * Basis(Vector3.RIGHT, head.y)


## Camera position around `target` (render frame). `base`: horizontal direction from the target to the camera with no
## orbit; `base_elev`: its elevation (rad); `r`: distance (m); `look`: the drag offset (yaw, pitch).
## look = (0, 0) gives back target + base * r cos(base_elev) + up * r sin(base_elev).
static func place(target: Vector3, base: Vector3, base_elev: float, r: float, look: Vector2) -> Vector3:
	var h := Vector3(base.x, 0.0, base.z)
	h = h.normalized() if h.length() > 1e-4 else Vector3.BACK
	h = h.rotated(Vector3.UP, look.x)
	var e := clampf(base_elev - look.y, ELEV_MIN, ELEV_MAX)
	return target + (h * cos(e) + Vector3.UP * sin(e)) * r


## A wheel notch, trackpad scroll or pinch as a distance factor (< 1 closer), the same steps as the cockpit zoom.
static func zoom_factor(e: InputEvent) -> float:
	return CameraLook.zoom_fov(60.0, e) / 60.0


## Raise a render-frame position to GROUND_CLEAR above the terrain under it (no terrain: unchanged).
static func above_ground(p: Vector3, tq: TerrainQuadtree) -> Vector3:
	if tq == null:
		return p
	var w := FloatingOrigin.to_world(p)
	var floor_m := tq.height_at(w.x, w.y) + GROUND_CLEAR
	return p + Vector3.UP * (floor_m - w.z) if w.z < floor_m else p


## The rig's view back to its start (double-click, V): no look / orbit offset, chase zoom 1, the orbit's own distance.
static func reset(rig: CameraRig) -> void:
	rig._look = Vector2.ZERO
	rig._look_goal = Vector2.ZERO
	rig._chase_zoom = 1.0
	rig._chase_head = Vector2.ZERO
	if rig.mode == CameraRig.Mode.ORBIT and rig.aircraft != null:
		rig._dist = float(rig.aircraft.fdm_node.fdm.def.camera("orbit")[0])


## Elevation (rad) of the undragged chase / orbit camera above the aircraft: the drag is clamped around it.
static func base_elev(rig: CameraRig) -> float:
	if rig.mode == CameraRig.Mode.CHASE and rig._cams.has("chase"):
		return atan2(float(rig._cams.chase[1]), float(rig._cams.chase[0]))
	return 0.25


## Mouse input of an outside view (the rig's mode is not the cockpit). Returns true when it used the event (the caller
## marks it handled). Changes the rig's _look (orbit or head offset), _chase_head, _dist (orbit m), _chase_zoom and
## _drag_out.
static func input(rig: CameraRig, e: InputEvent) -> bool:
	var orbits: bool = rig.mode in [CameraRig.Mode.CHASE, CameraRig.Mode.ORBIT]
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if e.pressed and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
			reset(rig)
			return true
		rig._drag_out = e.pressed
		return true
	if e is InputEventMouseMotion and rig._drag_out:
		if not (e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)):
			rig._drag_out = false  # the release went elsewhere (another window)
			return false
		if rig.mode == CameraRig.Mode.CHASE and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT) and not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			rig._chase_head = head_drag(rig._chase_head, e.screen_relative)
		elif orbits:
			rig._look = drag(rig._look, e.screen_relative, base_elev(rig))
		elif rig.mode in [CameraRig.Mode.WING, CameraRig.Mode.TAIL, CameraRig.Mode.FREE]:
			rig._apply_look(e.screen_relative)
		return true
	if orbits and CameraLook.is_zoom(e):
		if rig.mode == CameraRig.Mode.ORBIT:
			rig._dist = clampf(rig._dist * zoom_factor(e), 6.0, 600.0)
		else:
			rig._chase_zoom = clampf(rig._chase_zoom * zoom_factor(e), ZOOM_MIN, ZOOM_MAX)
		return true
	return false
