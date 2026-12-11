class_name JetwayRig
extends Node3D
## One movable jetway of an airport, hinged at its rotunda (tools/airport/jetway_net.py: the OSM network node where the apron-drive bridge
## starts; a fixed link, JetwayLinks, joins it to the terminal), in two layouts: rest (straight toward the drawn cab end, hood
## REST_BACK_M short of it) and docked (hood face on the door of the aircraft parked at a gate it serves, JetwayDocks), and the
## move between them, with the cab's closure (JetwayCanopy) lowered onto the skin only once the bridge has stopped, and the
## cabin door requested open once it is on; leaving runs backwards (door shut, canopy folded, then the bridge moves).
## Tunnel sections stretch; drum / girder / cab move rigidly (the cab turns about the drum to face the
## fuselage); the bridge tilts about the rotunda to put the cab floor at the door sill. The rotunda stays put, and the wheel
## support stands upright on the apron under the girder (JetwayLegs). Retracted it is solid (OpsSolids); extended it is not.
## Poses: JetwayPose.

const TUNNELS := ["Tunnel1", "Tunnel2", "Tunnel3", "Tunnel4", "Scissors"]
const WITH_DRUM := ["Rotunda2", "SupportGirder"]
const CAB := ["Hood", "Entrance", "GateSign"]
const SIGN_SHARE := 0.59  # the airline sign sits this far along the tunnel
const CAB_Z := -0.04
const DOCK_S := 6.0  # seconds to extend or retract
const CANOPY_S := 2.0  # seconds to lower or fold the canopy
const CHECK_S := 0.25

var terminal := Vector2.ZERO  # the rotunda (ENU), where the rig stands
var rest := {}
var cands: Array = []
var pose := {}  # the pose now applied
var progress := 0.0  # 0 rest .. 1 docked
var canopy_k := 0.0  # 0 folded .. 1 on the skin (only moves while progress is 1)
var docked_stand := ""  # ref of the gate the cab is (or is going) at, "" at rest
var ground_at := Callable()  # (east, north) -> ground height (m); unset: flat at the rotunda's ground
var _solids: OpsSolids
var _key := ""
var _ground := 0.0
var _pitch := Node3D.new()
var _cab := Node3D.new()
var _rotunda := Node3D.new()
var _legs: JetwayLegs
var _canopy: JetwayCanopy  # bellows and floor plate round the hood face
var _back_yaw := 0.0  # ENU angle the fixed rotunda (model +x) points along
var _model: Node3D
var _parts := {}
var _last := -1
var _check := 0.0
var _solid_on := false
var _first := true
var _door_requested := false
var _attached := false


## model: the instanced jetway scene; rot / way_cab: rotunda and drawn cab end (ENU); cands: JetwayDocks.candidates;
## back: unit vector from the rotunda toward the building (ZERO: opposite the tunnel); own_rot: false when another
## bridge of the same rotunda draws it.
func setup(model: Node3D, rot: Vector2, way_cab: Vector2, p_cands: Array, back := Vector2.ZERO, own_rot := true) -> void:
	terminal = rot
	rest = JetwayPose.rest(rot, way_cab)
	cands = p_cands
	_model = model
	JetwayNight.apply(model)  # night look (jetway.gdshader) before the parts are regrouped
	_back_yaw = atan2(-back.y, -back.x) if back.length() > 0.5 else float(rest.yaw)
	_pitch.position = Vector3(0.0, JetwayPose.FLOOR_Y, 0.0)
	model.position = Vector3(-JetwayPose.PIVOT_X, -JetwayPose.FLOOR_Y, 0.0)
	add_child(_pitch)
	_pitch.add_child(model)
	model.add_child(_cab)
	add_child(_rotunda)
	for n in TUNNELS + WITH_DRUM + ["AirlineSign"]:
		_parts[n] = model.find_child(n, true, false)
	for n in CAB:
		var m := _take(model, n, _cab)
		if m:
			m.position = Vector3(-JetwayPose.DRUM_X, 0.0, -CAB_Z)
	JetwayNight.door_glow(_cab.find_child("Hood", false, false) as Node3D)
	_canopy = JetwayCanopy.build(_cab.find_child("Hood", false, false) as Node3D, GroundParams.ground())
	JetwaySound.attach(self, _cab)  # drive motor and beeper while it moves
	var r := _take(model, "Rotunda1", _rotunda)
	if r:
		r.position = Vector3(-JetwayPose.PIVOT_X, 0.0, 0.0)
		if not own_rot:
			r.queue_free()
	var s := model.find_child("Support", true, false) as MeshInstance3D
	if s:
		_legs = JetwayLegs.new()
		_legs.take(s, self)
	apply(rest)


func _take(model: Node3D, n: String, to: Node3D) -> Node3D:
	var m := model.find_child(n, true, false) as Node3D
	if m:
		m.get_parent().remove_child(m)
		m.owner = null  # the glb's own scene owns it: adding it elsewhere would warn
		to.add_child(m)
	return m


## Call once the rig is in the tree (and its position is set): solids, and docked at once when the aircraft is there.
func start(solids: OpsSolids, key: String, ground: float) -> void:
	_solids = solids
	_key = key
	_ground = ground
	set_process(not cands.is_empty())
	_evaluate()
	if _last >= 0 and docked_stand != "":
		progress = 1.0
		apply(cands[_last].pose)
	else:
		apply(pose)  # the support's wheels onto the ground now that it is known
	_first = false
	_set_canopy(0.0)  # lowered by _process, once the aircraft is in the scene to measure
	_sync_door_request()
	_sync_solid()
	_sync_attached()


func apply(p: Dictionary) -> void:
	pose = p
	rotation.y = p.yaw
	_pitch.rotation.z = p.pitch
	_rotunda.rotation.y = JetwayPose.angle_diff(_back_yaw, p.yaw)
	var dx: float = p.len - JetwayPose.LEN0
	var s := maxf((JetwayPose.TUN_X1 + dx - JetwayPose.TUN_X0) / (JetwayPose.TUN_X1 - JetwayPose.TUN_X0), 0.1)
	for n in TUNNELS:
		_set_x(n, JetwayPose.TUN_X0 * (1.0 - s), s)
	_set_x("AirlineSign", dx * SIGN_SHARE)
	for n in WITH_DRUM:
		_set_x(n, dx)
	_cab.position = Vector3(JetwayPose.DRUM_X + dx, 0.0, CAB_Z)
	_cab.rotation.y = JetwayPose.angle_diff(p.cab_yaw, p.yaw)
	if _legs:
		var xp := JetwayPose.SUPPORT_X + dx - JetwayPose.PIVOT_X  # along the tilted tunnel from the rotunda
		var c := cos(float(p.pitch))
		var sn := sin(float(p.pitch))
		var x := xp * c
		var top := JetwayPose.FLOOR_Y + xp * sn + (JetwayPose.TOP_Y - JetwayPose.FLOOR_Y) * c
		var foot := 0.0
		if ground_at.is_valid() and is_inside_tree():
			var at := terminal + Vector2.from_angle(p.yaw) * x
			foot = float(ground_at.call(at.x, at.y)) - _ground
		_legs.place(x, foot, top)


func _set_x(name: String, x: float, sx := 1.0) -> void:
	var n: Node3D = _parts.get(name)
	if n:
		n.position.x = x
		n.scale.x = sx


## Is the aircraft parked at a gate this jetway serves? Sets docked_stand / _last.
func _evaluate() -> void:
	var at := -1
	if not cands.is_empty():
		var p: Vector3 = Props.get_v("fdm/position_enu", Vector3.ZERO)
		at = JetwayDocks.occupied(cands, Vector2(p.x, p.y), Props.get_f("fdm/groundspeed_mps"), docked_stand != "")
	if at >= 0:
		if at != _last and progress > 0.0 and not _first:
			progress = 0.0  # a different gate: retract first
			_set_canopy(0.0)
			_sync_attached()
		_last = at
		docked_stand = str(cands[at].stand)
	else:
		docked_stand = ""


func _process(dt: float) -> void:
	_check -= dt
	if _check <= 0.0:
		_check = CHECK_S
		_evaluate()
	var dock := docked_stand != "" and not Props.get_b("controls/ground/jetway_stowed")
	if dock and progress < 1.0:
		_move(move_toward(progress, 1.0, dt / DOCK_S))
	elif dock and canopy_k < 1.0:
		if _canopy != null and not _canopy.fitted:  # the cab is at the door: measure the skin (again while the aircraft loads)
			_canopy.fit(JetwayCanopy.aircraft_exterior(get_tree()))
		_set_canopy(move_toward(canopy_k, 1.0, dt / CANOPY_S))
	elif not dock and canopy_k > 0.0:
		if docked_stand == "" or Props.get_f("systems/door_pos") <= 0.02:  # the door shuts before the canopy lifts off
			_set_canopy(move_toward(canopy_k, 0.0, dt / CANOPY_S))
	elif not dock and progress > 0.0:
		_move(move_toward(progress, 0.0, dt / DOCK_S))
	_sync_door_request()


func _move(p: float) -> void:
	progress = p
	apply(JetwayPose.mix(rest, cands[_last].pose, smoothstep(0.0, 1.0, progress)))
	_sync_solid()
	_sync_attached()


## systems/jetway_attached: this bridge is out at the aircraft (pushback waits, world/ground_ops.gd). Only the rig that set
## it clears it.
func _sync_attached() -> void:
	var on := progress > 0.0
	if on != _attached:
		Props.set_v("systems/jetway_attached", on)
		_attached = on
		VisRanges.pin(self, on)  # out at the aircraft: always drawn in full (JetwayStandin)


func _set_canopy(k: float) -> void:
	canopy_k = k
	JetwayCanopy.set_open(_canopy, k)


## The cabin door is requested open once the canopy is on the skin, and shut first when leaving. Only the rig that asked
## closes it again, so a door the player opened at a stand without a bridge is left alone.
func _sync_door_request() -> void:
	var want := docked_stand != "" and progress >= 1.0 and canopy_k >= 1.0 and not Props.get_b("controls/ground/jetway_stowed")
	if want == _door_requested:
		return
	Props.set_v("controls/door_open", want)
	_door_requested = want


func _sync_solid() -> void:
	if _solids == null:
		return
	var want := progress <= 0.0
	if want and not _solid_on:
		_solids.add_jetway(self, _ground, _key)
	elif not want and _solid_on:
		_solids.remove_jetway(_key)
	_solid_on = want
