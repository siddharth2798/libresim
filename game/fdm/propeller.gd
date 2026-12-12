class_name Propeller
extends Thruster
## Fixed-pitch propeller from tables C_THRUST(J), C_POWER(J) with tip-Mach corrections. Owns the engine/prop RPM state:
## I * dω/dt = Q_engine - Q_prop. Above the zero-thrust advance ratio the power coefficient goes negative (the airstream
## drives the shaft: windmilling; tools/prop_windmill.py makes that part of the C172's tables, JSBSim's was a mirror
## image that always took power). Beyond the table's last J both coefficients grow as J^2, so a stopped or very slow
## propeller keeps the finite drag and torque a blade in an airstream has (forces go with V^2, not with n^2).
## A propeller below STICTION_RPM only starts turning when the net torque beats `breakaway_nm` (the engine's static
## friction), so a parked aircraft in wind does not creep or flicker.

const ENGINE_INERTIA := 0.6  # kg*m^2 crankshaft + accessories
const N_FLOOR := 0.05  # rev/s: slower propellers take their coefficients at this speed (the J^2 scaling keeps them finite)
const STICTION_RPM := 5.0

var breakaway_nm := 0.0  # N*m a stopped propeller needs, net, to start turning (set from the engine)
var inertia: float
var p_factor: float  # JSBSim p_factor (inches of thrust-line offset per radian)
var _ct: Dictionary
var _cp: Dictionary
var _ct_mach: Dictionary
var _cp_mach: Dictionary
var _cp_factor := 1.0
var _ct_factor: Dictionary = {"rows": [0.0], "cols": null, "data": [[1.0]]}


func _init(cfg: Dictionary, engine_cfg: Dictionary) -> void:
	diameter = cfg.diameter_m
	inertia = cfg.ixx_kgm2 + ENGINE_INERTIA
	sense = engine_cfg.sense
	p_factor = engine_cfg.p_factor
	_ct = cfg.C_THRUST
	_cp = cfg.C_POWER
	_ct_mach = cfg.CT_MACH
	_cp_mach = cfg.CP_MACH
	_cp_factor = cfg.get("cp_factor", 1.0)
	_ct_factor = cfg.get("ct_factor_vs_j", _ct_factor)


## v_axial: airspeed along the prop axis (m/s). Integrates RPM with engine torque.
func update(dt: float, engine_torque: float, v_axial: float, rho: float, sound_speed: float) -> void:
	var n := rpm / 60.0
	var ne := maxf(n, N_FLOOR)
	var d := diameter
	var vv := maxf(v_axial, 0.0)
	var j := vv / (ne * d)
	var j_max: float = _cp.rows[-1]
	advance_ratio = minf(j, j_max)
	var beyond := 1.0 if j <= j_max else (j / j_max) * (j / j_max)  # blade forces go with V^2 past the table
	var tip_mach := sqrt(pow(PI * d * n, 2.0) + vv * vv) / sound_speed
	var ct := Table.eval2(_ct, advance_ratio) * Table.eval2(_ct_mach, tip_mach) * Table.eval2(_ct_factor, advance_ratio) * beyond
	var cp := Table.eval2(_cp, advance_ratio) * Table.eval2(_cp_mach, tip_mach) * _cp_factor * beyond
	thrust = ct * rho * ne * ne * pow(d, 4.0)
	torque = cp * rho * ne * ne * pow(d, 5.0) / TAU  # power / (TAU n)
	var area := PI * d * d / 4.0
	v_induced = 0.5 * (-vv + sqrt(maxf(vv * vv + 2.0 * maxf(thrust, 0.0) / (rho * area), 0.0)))
	if rpm < STICTION_RPM and absf(engine_torque - torque) < breakaway_nm:
		rpm = 0.0
		return
	var omega := rpm * TAU / 60.0
	omega = maxf(omega + (engine_torque - torque) / inertia * dt, 0.0)
	rpm = omega * 60.0 / TAU


## Angular momentum along body +x (for gyroscopic moments).
func angular_momentum() -> float:
	return sense * inertia * rpm * TAU / 60.0


## Thrust-line offset (m) from P-factor, JSBSim style, as (body y, body z). JSBSim (FGPropeller) moves the acting point
## by factor w along structural Y (right, = body y) and by factor v along structural Z, which is up: body z (down) is
## the negative. A right sideslip (v > 0) on a clockwise propeller loads the rising top blade: the thrust moves up.
func p_factor_offset(u: float, v: float, w: float) -> Vector2:
	var tv := sqrt(v * v + w * w)
	if p_factor < 1e-4 or tv < 1e-4:
		return Vector2.ZERO
	var f := sense * p_factor * atan2(tv, u) / tv * 0.0254
	return Vector2(f * w, -f * v)
