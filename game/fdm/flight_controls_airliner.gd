class_name AirlinerControls
extends FlightControls
## Controls of an aircraft whose config.controls.flaps is a Dictionary (A320): per-surface actuators (config.controls.surfaces:
## aileron-l/r, elevator-l/r, stabilizer, rudder), flap + slat detents, spoiler panels, speedbrake, and mirrors of the gear /
## thrust lever state. Pilot inputs as the C172's (pitch +1 = stick aft, roll +1 = right, yaw +1 = right pedal, pitch_trim like pitch).
## Direct control (law == null):
##   elevator-l/r = -pitch * max, aileron-l = +roll * max, aileron-r = -roll * max, rudder = +yaw * max,
##   stabilizer = trim wheel (nose up = toward clip[0]), flaps / slats by lever detent index flap_cmd,
##   spoilers by the speedbrake lever (config lever_input_table) and the ground spoilers (on the ground, above
##   GROUND_SPOILER_MPS, every thrust lever at idle or reverse, and the lever at ARM or reverse selected). Once out, the ground spoilers stay out through a
##   bounce and retract only when a thrust lever leaves idle.
##   Speedbrake inhibition (config spoilers.inhibit, see speedbrake_inhibit_cause): the speedbrake panels pull in and
##   stay in (speedbrake_inhibited) until the cause has gone and the lever is back below reset_lever_below.
## The Airbus law calls _direct() itself, then overwrites pitch, roll and yaw. Actuators, flaps and slats stay here.
## Slats lead an extension and flaps lead a retraction, by LEAD_DEG, on a detent that moves both.
## Fields saved / replayed: slat_deg slat_cmd spoiler spoiler_cmd speedbrake speedbrake_cmd gear_pos gear_cmd thrust_lever
## ground_spoilers speedbrake_inhibited (and the base flap_deg / flap_cmd = lever index). elevator / aileron / rudder (rad): rudder + = nose LEFT.

const GROUND_SPOILER_MPS := 37.04  # 72 kt: the ground spoilers extend on the ground only above it (a take-off rejected slower
# keeps them in, and so the RTO autobrake does not fire; Airbus FCOM ground spoiler logic). Touchdowns are always faster.
const LEAD_DEG := 2.0  # the trailing surface waits until the leading one is this close to the detent

var slat_deg := 0.0
var slat_cmd := 0.0
var spoiler: Array = []  # deg per panel: left wing panels 0..n-1, right wing n..2n-1
var spoiler_cmd: Array = []  # deg per panel
var speedbrake := 0.0  # 0..1 extension the speedbrake panels reach
var speedbrake_cmd := 0.0  # lever 0..1
var gear_pos := 1.0  # 0 up .. 1 down (mirror of the gear, set by FDM)
var gear_cmd := 1  # lever: 1 = down
var thrust_lever: Array = []  # per engine -1 (reverse max) .. 1 (TOGA), set by FDM
var stabilizer_deg := 0.0
var cmd := {}  # surface name -> commanded deg
var ground_speed := 0.0  # set by FDM
var thrust_idle := true  # set by FDM: every thrust lever at idle or reverse
var spoilers_armed := true  # set by FDM from controls/spoilers_armed (the speedbrake lever at ARM); true = standalone tests
var ap_engaged := false  # set by FDM from ap/ap1, ap/ap2: the speedbrake panels stop at config spoilers.speedbrake_ap_max_deg
var reverse_selected := false  # set by FDM: every thrust lever in reverse; deploys the ground spoilers without ARM (FCOM)
var ground_spoilers := false  # latched full deployment; cleared only by a thrust lever off idle
var speedbrake_inhibited := false  # latched: speedbrake panels held in until the cause has gone and the lever is reset
var alpha_prot := false  # set by the control law: alpha protection or alpha floor active (last step)
var landing_light_l := 0.0  # 0..1 extension (drag input), set by FdmNode
var landing_light_r := 0.0
var flap_rate_factor := 1.0  # set by FDM from the hydraulics: flaps GREEN + YELLOW, slats GREEN + BLUE; 0.5 on one system
var slat_rate_factor := 1.0

var _acts := {}  # name -> SurfaceActuator
var _panels: Array[SurfaceActuator] = []
var _dets: Array = []
var _fl: Dictionary
var _sp: Dictionary
var _ctx := {}
var _n_panels := 5
var _sb_panels: Array = [1, 2, 3]


func _init(cfg: Dictionary) -> void:
	super(cfg)
	for n in cfg.controls.surfaces:
		_acts[n] = SurfaceActuator.new(n, cfg.controls.surfaces[n])
		cmd[n] = 0.0
	_fl = cfg.controls.flaps
	_dets = _fl.detents
	_sp = cfg.controls.get("spoilers", {})
	_n_panels = int(_sp.get("panels_per_wing", 5))
	_sb_panels = _sp.get("speedbrake_panels", _sb_panels)
	for i in 2 * _n_panels:
		var a := SurfaceActuator.new("spoiler%d" % i, {"lag_rad_s": _sp.get("lag_rad_s", 26.5),
			"rate_deg_s": _sp.get("rate_deg_s", 35.0), "max_deg": _sp.get("max_deg", 50.0), "clip_deg": [0.0, _sp.get("max_deg", 50.0)]})
		_panels.append(a)
		spoiler.append(0.0)
		spoiler_cmd.append(0.0)
	thrust_lever.resize((cfg.engines as Array).size() if cfg.has("engines") else 1)
	thrust_lever.fill(0.0)


func flap_detents() -> int:
	return _dets.size()


## The lever detent after the flap auto-retraction: config controls.flaps.auto_retract {from, to, above_kt} (A320: 1+F
## goes to CONF 1 above 210 kt in flight). cmd unchanged otherwise, and always on the ground.
static func auto_retract(rule: Dictionary, cmd: int, cas_kt: float, wow: bool) -> int:
	if rule.is_empty() or wow or cmd != int(rule.get("from", -1)) or cas_kt <= float(rule.get("above_kt", INF)):
		return cmd
	return int(rule.to)


func auto_retract_rule() -> Dictionary:
	return _fl.get("auto_retract", {})


func snap_flaps() -> void:
	var d: Dictionary = _dets[clampi(flap_cmd, 0, _dets.size() - 1)]
	flap_deg = d.flap_deg
	slat_deg = d.slat_deg
	slat_cmd = slat_deg


func surface(name: String) -> float:
	return _acts[name].pos if _acts.has(name) else 0.0


func settle() -> void:
	super()
	if law == null:
		_direct()
	for a: SurfaceActuator in _acts.values():
		a.cmd = cmd.get(a.name, 0.0)
		a.settle()
	snap_flaps()
	for i in _panels.size():
		_panels[i].cmd = spoiler_cmd[i]
		_panels[i].settle()
		spoiler[i] = _panels[i].pos
	_publish_state()


func update(dt: float) -> void:
	if law == null:
		_direct()
	for a: SurfaceActuator in _acts.values():
		a.cmd = cmd.get(a.name, 0.0)
		a.update(dt)
	_flaps(dt)
	for i in _panels.size():
		_panels[i].cmd = spoiler_cmd[i]
		_panels[i].update(dt)
		spoiler[i] = _panels[i].pos
	_publish_state()


## Stick -> surface commands (direct law), spoiler commands.
func _direct() -> void:
	cmd["elevator-l"] = -pitch * _max("elevator-l")
	cmd["elevator-r"] = -pitch * _max("elevator-r")
	cmd["aileron-l"] = roll * _max("aileron-l")
	cmd["aileron-r"] = -roll * _max("aileron-r")
	cmd["rudder"] = yaw * _max("rudder")
	if _acts.has("stabilizer"):  # trim wheel: nose up = negative deflection, travel differs per side
		var st: SurfaceActuator = _acts.stabilizer
		cmd["stabilizer"] = pitch_trim * st.lo if pitch_trim >= 0.0 else -pitch_trim * st.hi
	speedbrake_cmd = clampf(speedbrake_cmd, 0.0, 1.0)
	var sb := 0.0
	var lever: Dictionary = _sp.get("lever_input_table", {})
	if not lever.is_empty():
		sb = clampf(Table.eval2(lever, speedbrake_cmd), 0.0, 1.0)
	var rule: Dictionary = _sp.get("inhibit", {})
	var cause := speedbrake_inhibit_cause(rule, flap_cmd, thrust_lever, alpha_prot)
	speedbrake_inhibited = cause != "" or (speedbrake_inhibited and speedbrake_cmd >= float(rule.get("reset_lever_below", 0.1)))
	if speedbrake_inhibited:
		sb = 0.0
	if not thrust_idle:
		ground_spoilers = false
	elif not airborne and ground_speed > GROUND_SPOILER_MPS and (spoilers_armed or reverse_selected):
		ground_spoilers = true
	var max_deg: float = _sp.get("max_deg", 50.0)
	for i in _panels.size():
		var local := i % _n_panels
		if ground_spoilers:
			spoiler_cmd[i] = max_deg
		elif local in _sb_panels:
			spoiler_cmd[i] = speedbrake_deg(_sp, _sb_panels.find(local), sb, ap_engaged)
		else:
			spoiler_cmd[i] = 0.0


## A speedbrake panel's angle (deg) for the lever's extension `sb` (0..1): config spoilers.speedbrake_max_deg (per speedbrake panel,
## the angle at full lever; absent: max_deg, the ground spoiler angle) and, with the autopilot engaged, no more than
## speedbrake_ap_max_deg (the A320 gives about half the speedbrake under the AP).
static func speedbrake_deg(sp: Dictionary, k: int, sb: float, ap: bool) -> float:
	var full: Array = sp.get("speedbrake_max_deg", [])
	var deg := sb * (float(full[k]) if k >= 0 and k < full.size() else float(sp.get("max_deg", 50.0)))
	var cap: Array = sp.get("speedbrake_ap_max_deg", [])
	if ap and k >= 0 and k < cap.size():
		deg = minf(deg, float(cap[k]))
	return deg


## Why the speedbrake is inhibited now ("" = it is not), from config spoilers.inhibit {flap_lever_min (flap detent
## index), thrust_lever_above (any lever, -1..1), alpha_prot (bool)}. A missing key inhibits nothing.
static func speedbrake_inhibit_cause(rule: Dictionary, flap: int, levers: Array, alpha: bool) -> String:
	if rule.is_empty():
		return ""
	if flap >= int(rule.get("flap_lever_min", 1 << 30)):
		return "flaps"
	for x in levers:
		if float(x) > float(rule.get("thrust_lever_above", INF)):
			return "thrust"
	if alpha and bool(rule.get("alpha_prot", false)):
		return "alpha"
	return ""


func _max(n: String) -> float:
	return _acts[n].max_deg if _acts.has(n) else 0.0


## Flaps and slats move to the detent of the lever (flap_cmd). On extension the slats lead; on retraction the flaps lead.
## Each moves at its hydraulic rate factor: a surface with no supply stays where it is, and the other one moves on its
## own (the lead waits only for a surface that can move).
func _flaps(dt: float) -> void:
	var d: Dictionary = _dets[clampi(flap_cmd, 0, _dets.size() - 1)]
	var flap_target: float = d.flap_deg
	var slat_target: float = d.slat_deg
	slat_cmd = slat_target
	var flap_moves := flap_rate_factor > 0.0 and not is_equal_approx(flap_deg, flap_target)
	var slat_moves := slat_rate_factor > 0.0 and not is_equal_approx(slat_deg, slat_target)
	flap_motor_running = flaps_powered and (flap_moves or slat_moves)
	if not flap_motor_running:
		return
	var extending := flap_target > flap_deg + 0.01 or slat_target > slat_deg + 0.01
	var retracting := flap_target < flap_deg - 0.01 or slat_target < slat_deg - 0.01
	if flap_moves and not (extending and slat_moves and slat_target > slat_deg + LEAD_DEG):
		flap_deg = move_toward(flap_deg, flap_target, _fl.flap_rate_deg_s * flap_rate_factor * dt)
	if slat_moves and not (retracting and flap_moves and flap_deg > flap_target + LEAD_DEG):
		slat_deg = move_toward(slat_deg, slat_target, _fl.slat_rate_deg_s * slat_rate_factor * dt)


func _publish_state() -> void:
	var e: float = deg_to_rad(surface("elevator-l") + surface("elevator-r")) * 0.5
	elevator = e
	aileron = deg_to_rad(surface("aileron-l"))
	rudder = -deg_to_rad(surface("rudder"))
	stabilizer_deg = surface("stabilizer")
	var l := 0.0
	var r := 0.0
	var mx := 0.0
	for i in _n_panels:
		l = maxf(l, spoiler[i])
		r = maxf(r, spoiler[_n_panels + i])
	for i in _sb_panels:
		mx = maxf(mx, maxf(spoiler[i], spoiler[_n_panels + i]))
	speedbrake = mx / float(_sp.get("max_deg", 50.0))
	var o: Dictionary = _sp.get("outputs", {})
	for a: SurfaceActuator in _acts.values():
		_ctx[a.output] = a.pos
	_ctx[o.get("left", "fcs/spoiler-left-deg")] = l
	_ctx[o.get("right", "fcs/spoiler-right-deg")] = r
	_ctx[o.get("symmetrical", "fcs/spoiler-symmetrical-deg")] = (l + r) * 0.5
	_ctx["fcs/slat-pos-deg"] = slat_deg
	_ctx["fcs/slat-pos-norm"] = slat_deg / float(_fl.slat_max_deg)
	_ctx["/systems/gear/all-norm"] = gear_pos
	_ctx["/controls/lighting/landing-light-pos-l"] = landing_light_l
	_ctx["/controls/lighting/landing-light-pos-r"] = landing_light_r


func aero_ctx() -> Dictionary:
	return _ctx
