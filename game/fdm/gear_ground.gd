class_name GearGround
extends RefCounted
## Spring-damper ground contacts (JSBSim c172p contact points). A wheel's oleo
## does not give the spring back while the leg extends, so a touchdown sits down
## instead of skipping. BOGEY contacts are wheels: rolling friction along the
## wheel heading (nosewheel steers with the rudder pedals), brakes up to static
## friction, saturated lateral friction.
## STRUCTURE contacts (skids, wingtips) scrape with dynamic friction.
## Works in NED (x north, y east, z down) with Basis r_bn = body -> NED.

const V_SAT_LONG := 0.25  # m/s, friction ramps linearly below this (avoids jitter)
const V_SAT_LAT := 0.12
const DAMP_RAMP := 0.03  # m: damping builds up over the first 3 cm of compression (tyre + leg), so
                         # first contact is not an instant c*v force step
const OLEO_GIVE := 0.82  # share of the spring a wheel does not return while the leg is extending
const OLEO_V := 0.35  # m/s of extension at which that give is complete; a slow rise (takeoff) keeps the spring
const BRAKE_MU := 0.45  # effective max braking friction, dry asphalt (tyre + anti-skid-free brakes)
# Static hold of a wheel that has stopped (the V_SAT ramp alone gives no force at zero speed, so a parked aircraft crept
# under slope, idle thrust or wind): the tyre is pinned by a spring-damper to where it stopped, up to the static limit
# mu * N (the spring reaches it after HOLD_D of displacement); beyond that it slips. Along the wheel mu is its braked
# friction, for an unbraked wheel its rolling resistance (mu_roll). A wheel latches once it is inside both friction ramps
# (|v_long| < V_SAT_LONG, |v_lat| < V_SAT_LAT): there the hold's damper gives the ramp's own force, so the switch is
# seamless, and a force below the limit then stops it dead (Coulomb friction). Before, an unbraked wheel never latched and
# a braked one only below 0.05 m/s, so a force a little under the limit balanced the ramp at a steady creep: an airliner at
# idle thrust rolled on at 0.2-0.4 m/s for minutes after stopping, its ground speed flickering between 0 and 1 kt.
const HOLD_BRAKE := 0.5  # brake demand above which the pushback tug stalls
const HOLD_D := 0.02  # m of tyre displacement at which the hold reaches the friction limit
const HOLD_C_MIN := 0.4  # least damping of a held tyre along the wheel, N per N of load per m/s (an unbraked one)


## Upward force of one contact. Compression is the published spring and damper (the damper eases in over
## DAMP_RAMP, so the first touch is not a c·v spike). A wheel that is extending gives only part of the
## spring back: the oleo oil has already turned the stroke into heat, so the leg sits down instead of
## throwing the aircraft up while the wing is still lifting. A skid has no oleo.
## `cq` (config damping_quad_n_s2_per_m2, 0 = none) adds an orifice term c·v|v|: an oil-and-gas strut damps with the
## square of its speed, so the extra load of a touchdown grows with sink speed squared (n - 1 = v^2 / (2 g eta stroke)),
## where a linear damper alone makes it grow with the sink speed itself (a 300 fpm touchdown peaking above 2 g).
static func normal_force(wheel: bool, k: float, c: float, depth: float, vz: float, cq := 0.0) -> float:
	var spring := k * depth
	if wheel:
		spring *= 1.0 - OLEO_GIVE * clampf(-vz / OLEO_V, 0.0, 1.0)
	return maxf(spring + (c * vz + cq * vz * absf(vz)) * clampf(depth / DAMP_RAMP, 0.0, 1.0), 0.0)


## How fast the ground's "down" coordinate changes under a contact moving at v_h (m/s, NED): rolling up a slope the surface
## rises to meet the wheel. The strut's damper must see the speed into the surface, not the vertical speed: Leh's runway
## climbs 3 %, and at 55 kt the wheels rise 0.9 m/s; read as a strut extending, the damper pulled the Cessna down until its
## propeller struck. The sample is GROUND_RATE_M ahead (exact: added in 64 bits to the contact's own position).
const GROUND_RATE_M := 2.0


static func ground_rate(ground_h: Callable, p: Vector3, gd: float, v_h: Vector2) -> float:
	var sp := v_h.length()
	if sp < 0.5:
		return 0.0
	var d := v_h / sp * GROUND_RATE_M
	var gd2: float = -ground_h.call(float(p.x) + d.x, float(p.y) + d.y)
	return (gd2 - gd) / GROUND_RATE_M * sp


## Braking friction in rain. Heavy rain (precip 1) stretches a stop to about 1.8 times the dry distance.
static func brake_mu(dry: float, precip: float) -> float:
	return dry / lerpf(1.0, 1.8, clampf(precip, 0.0, 1.0))

## Contact roles (config "role", else derived from the contact): nose / main / tail for wheels
## (tail = a tailwheel behind the mains), wingtip / tail_skid / skid for structure points.
## "brake_group" LEFT / RIGHT / BOTH picks which brake pedal slows a wheel.
var contacts: Array = []  # {name, wheel, role, pos, k, c, mu_s, mu_d, mu_roll, steer, brake}
var steer_cmd := 0.0  # -1..1 (right pedal positive)
var brake_left := 0.0  # toe brakes (pedals) 0..1
var brake_right := 0.0
var park_left := 0.0  # parking brake 0..1 on the left / right brake group: brakes the wheels, not the pedals
var park_right := 0.0
var wow := false  # weight on wheels
var compression := {}  # name -> m
var info := {}  # name -> {depth, vz (NED, + down), force, n, e} for the damage model
var step_dt := 0.0  # s, set by FDM.step before compute() (the static hold integrates the tyre displacement)
var _held := {}  # name -> Vector2 NED (n, e) displacement of a held wheel since it latched (m)


func _init(cfg: Dictionary) -> void:
	var main_x := _main_x(cfg)
	for g in cfg.gear:
		var wheel: bool = g.type == "BOGEY"
		contacts.append({
			"name": g.name, "wheel": wheel, "role": str(g.get("role", _role(g, wheel, main_x))),
			"pos": Vector3(g.pos_m[0], g.pos_m[1], g.pos_m[2]),
			"k": g.spring_n_per_m, "c": g.damping_n_s_per_m, "cq": float(g.get("damping_quad_n_s2_per_m2", 0.0)),
			"mu_s": g.static_friction, "mu_d": g.dynamic_friction, "mu_roll": g.rolling_friction,
			"steer": deg_to_rad(g.max_steer_deg), "steer_spec": g.get("steer", {}),
			"castor": deg_to_rad(float(g.get("castor_deg", 0.0))), "castor_bo": float(g.get("castor_breakout", 0.3)),
			"mu_brake": float(g.get("brake_mu", BRAKE_MU)), "retract": bool(g.get("retractable", false)),
			"brake": {"LEFT": 1, "RIGHT": 2, "BOTH": 3}.get(str(g.get("brake_group", "NONE")).to_upper(), 0),
		})


## Mean x (structural, aft positive) of the fixed wheels: the nose / tail split.
static func _main_x(cfg: Dictionary) -> float:
	var sum := 0.0
	var n := 0
	for g in cfg.gear:
		if g.type == "BOGEY" and float(g.max_steer_deg) == 0.0:
			sum += float(g.pos_m[0])
			n += 1
	return sum / n if n > 0 else 0.0


static func _role(g: Dictionary, wheel: bool, main_x: float) -> String:
	if wheel:
		if float(g.max_steer_deg) == 0.0:
			return "main"
		return "nose" if float(g.pos_m[0]) < main_x else "tail"
	var n := str(g.name).to_upper()
	if n.contains("TIP"):
		return "wingtip"
	if n.contains("TAIL"):
		return "tail_skid"
	return "skid"


## Wheels on the steered end (nose or tail) and on the fixed mains, for placing the aircraft.
## How far (m) the lowest wheel hangs below the CG at attitude r_bn (body -> NED); CG height minus this = wheel height.
func wheel_depth(mb: MassBalance, r_bn: Basis) -> float:
	var low := 0.0
	for c in contacts:
		if c.wheel:
			low = maxf(low, (r_bn * mb.body_of(c.pos)).z)
	return low


func steered_wheels() -> Array:
	return contacts.filter(func(c): return c.wheel and c.steer > 0.0)


func main_wheels() -> Array:
	return contacts.filter(func(c): return c.wheel and c.steer == 0.0)


## Called by FDM.step before compute(): `f` is the FDM (retractable gear, autobrake, nose wheel
## scheduling read the controls and speeds from it). Nothing to do for fixed gear.
func prepare(_dt: float, _f: Object) -> void:
	pass


## False: the contact is not there (a retracted leg).
func _active(_c: Dictionary) -> bool:
	return true


## Nose / tail wheel angle (rad) of a steered wheel.
func _steer_angle(c: Dictionary) -> float:
	return c.steer * steer_cmd


## A castoring nose wheel (config castor_deg, castor_breakout; the C172's): the pedals steer it through springs to
## `ang`; when the tyre's side force there would pass castor_breakout x its load (differential braking, a pivot turn), the
## springs give and the wheel swings toward its direction of travel, keeping that breakout side force, up to castor_deg
## (at the stop it takes full friction again). Rolling backwards it stays at the pedal angle. Stateless and continuous:
## the side force rises with the slip to the breakout and stays there. v_body: contact velocity, body axes; n: load (N).
func _castor_angle(c: Dictionary, ang: float, v_body: Vector3, n: float) -> float:
	var v := Vector2(v_body.x, v_body.y)
	if v.x <= 0.0 or n <= 0.0:
		return ang
	var travel := atan2(v.y, v.x)
	var slip_bo: float = c.castor_bo / maxf(c.mu_s, 1e-3) * V_SAT_LAT  # side slip speed of the breakout force
	if absf(v.length() * sin(travel - ang)) <= slip_bo:
		return ang
	var off := asin(clampf(slip_bo / v.length(), 0.0, 1.0)) * signf(travel - ang)
	return clampf(travel - off, -c.castor, c.castor)


## The pilot's brakes (FdmNode): toe brakes and the parking brake are separate inputs; a failed brake (failures/brake_*)
## gives nothing from either.
func set_brakes(pedal_l: float, pedal_r: float, park: float, fail_l := false, fail_r := false) -> void:
	brake_left = 0.0 if fail_l else pedal_l
	brake_right = 0.0 if fail_r else pedal_r
	park_left = 0.0 if fail_l else park
	park_right = 0.0 if fail_r else park


## Brake demand 0..1 of a wheel's brake group (1 = left, 2 = right, 3 = either): the pedal or the parking brake.
func _brake_input(group: int) -> float:
	match group:
		1: return maxf(brake_left, park_left)
		2: return maxf(brake_right, park_right)
		3: return maxf(maxf(brake_left, park_left), maxf(brake_right, park_right))
	return 0.0


## Brake demand of the left / right wheels whatever moves it (pedals, parking brake): the pushback tug stalls on it.
func brake_demand() -> float:
	return maxf(_brake_input(1), _brake_input(2))


## Braking friction coefficient of a wheel at demand b.
func _mu_braked(c: Dictionary, b: float, _v_long: float) -> float:
	var mu := brake_mu(c.mu_brake, Props.get_f("weather/precip", 0.0))
	return lerpf(c.mu_roll, mu, b)


## Returns [force_body, moment_body] about the CG.
## pos_ned: CG position; v_b, w_b: body velocity & rates; ground_h(n, e) -> height (m, up).
func compute(mb: MassBalance, r_bn: Basis, pos_ned: Vector3, v_b: Vector3, w_b: Vector3, ground_h: Callable) -> Array:
	var f_total := Vector3.ZERO
	var m_total := Vector3.ZERO
	var r_nb := r_bn.transposed()
	wow = false
	for c in contacts:
		if not _active(c):
			compression[c.name] = 0.0
			info[c.name] = {"depth": 0.0}
			_held.erase(c.name)
			continue
		var r_b := mb.body_of(c.pos)
		var p := pos_ned + r_bn * r_b
		var gd: float = -ground_h.call(p.x, p.y)  # ground "down" coordinate
		var depth := p.z - gd
		if depth <= 0.0:
			compression[c.name] = 0.0
			info[c.name] = {"depth": 0.0}
			_held.erase(c.name)
			continue
		compression[c.name] = depth
		if c.wheel:
			wow = true
		var v_c := r_bn * (v_b + w_b.cross(r_b))  # contact point velocity, NED
		var vz := v_c.z - ground_rate(ground_h, p, gd, Vector2(v_c.x, v_c.y))  # into the surface, not into the level
		var n := normal_force(c.wheel, c.k, c.c, depth, vz, c.cq)
		info[c.name] = {"depth": depth, "vz": vz, "force": n, "n": p.x, "e": p.y}
		# wheel heading in the horizontal plane
		var fwd := r_bn * Vector3(1, 0, 0)
		if c.wheel and c.steer > 0.0:
			var ang := _steer_angle(c)
			if c.castor > 0.0:
				ang = _castor_angle(c, ang, r_nb * v_c, n)
			info[c.name]["steer"] = ang
			fwd = r_bn * Vector3(cos(ang), sin(ang), 0.0)
		var f_h := Vector2(fwd.x, fwd.y)
		if not f_h.is_finite() or f_h.length_squared() < 1e-10:  # nose straight down (a crash): no "cannot be normalized" flood
			f_h = Vector2(1, 0)
		f_h = f_h.normalized()
		var s_h := Vector2(-f_h.y, f_h.x)
		var v_long := v_c.x * f_h.x + v_c.y * f_h.y
		var v_lat := v_c.x * s_h.x + v_c.y * s_h.y
		info[c.name]["vlat"] = v_lat  # sideways drift of the tyre (side load)
		info[c.name]["vlong"] = v_long  # its forward speed: the slip angle is vlat against vlong (damage.gd)
		var mu_long: float = c.mu_roll
		var mu_lat: float = lerpf(c.mu_s, c.mu_d, clampf(absf(v_lat) / 2.0, 0.0, 1.0))
		var b := 0.0
		if c.wheel:
			b = _brake_input(c.brake)
			mu_long = _mu_braked(c, b, v_long)
		else:
			mu_long = c.mu_d
			mu_lat = c.mu_d
		var fl := -clampf(v_long / V_SAT_LONG, -1.0, 1.0) * mu_long * n
		var fs := -clampf(v_lat / V_SAT_LAT, -1.0, 1.0) * mu_lat * n
		var hold := _hold(c, Vector2(v_c.x, v_c.y), f_h, s_h, v_long, v_lat, mu_long * n, mu_lat * n, n)
		if not hold.is_empty():
			fl = hold[0]
			fs = hold[1]
		var f_ned := Vector3(f_h.x * fl + s_h.x * fs, f_h.y * fl + s_h.y * fs, -n)
		var f_b := r_nb * f_ned
		f_total += f_b
		m_total += r_b.cross(f_b)
	return [f_total, m_total]


## Static hold of a slow wheel, braked or not: [long, lat] friction (N) from a spring-damper on the tyre's displacement
## since it latched, or [] when it is not held (outside the friction ramps: rolling or sliding). Each force is capped at its
## limit (lim_long braked friction or rolling resistance, lim_lat side grip: what the ramp gives at full slip); beyond it the
## tyre slips and its anchor slides along, so a push above the limit moves it against that friction and out of the ramp.
## A castoring wheel (the C172's nose wheel) is held along its heading only: sideways it swivels, so it keeps the ramp
## (pinned sideways, it stopped the pivot turn on one brake).
## The displacement is integrated from the contact velocity (64-bit-safe, unaffected by teleports or the floating origin).
## Stiffness mu N / HOLD_D; damping mu N / V_SAT, at least HOLD_C_MIN x N along the wheel: braked about 15 rad/s with
## damping ratio 0.6, rolling (mu 0.02) about 3 rad/s, ratio 0.6; whatever the aircraft's weight, inside the stability
## limit of the 240 Hz sub-step. `n`: the wheel's load (N).
func _hold(c: Dictionary, v_h: Vector2, f_h: Vector2, s_h: Vector2, v_long: float, v_lat: float,
		lim_long: float, lim_lat: float, n: float) -> Array:
	if not c.wheel or step_dt <= 0.0 or absf(v_long) >= V_SAT_LONG or absf(v_lat) >= V_SAT_LAT:
		_held.erase(c.name)
		return []
	var d: Vector2 = _held.get(c.name, -v_h * step_dt) + v_h * step_dt  # latching: no spring yet, the damper is the ramp
	var k_long := lim_long / HOLD_D
	var k_lat := lim_lat / HOLD_D
	var c_long := maxf(lim_long / V_SAT_LONG, HOLD_C_MIN * n)
	var c_lat := lim_lat / V_SAT_LAT
	var dl := d.dot(f_h)
	var ds := d.dot(s_h) if c.get("castor", 0.0) <= 0.0 else 0.0  # a castoring wheel swivels: no side anchor, the ramp
	var fl := -(k_long * dl + c_long * v_long)
	var fs := -(k_lat * ds + c_lat * v_lat)
	if absf(fl) > lim_long:  # slipping along the wheel: the limit, the anchor follows
		fl = signf(fl) * lim_long
		dl = (-fl - c_long * v_long) / k_long if k_long > 0.0 else 0.0
	if absf(fs) > lim_lat:
		fs = signf(fs) * lim_lat
		ds = (-fs - c_lat * v_lat) / k_lat if k_lat > 0.0 else 0.0
	_held[c.name] = f_h * dl + s_h * ds
	return [fl, fs]
