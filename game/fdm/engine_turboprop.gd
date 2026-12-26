class_name EngineTurboprop
extends Powerplant
## Free-turbine turboprop (PT6A-140 class) driving a PropellerGoverned. The gas generator (Ng) follows a schedule set by the
## condition lever (LOW / HIGH IDLE floor) and the power lever; the power turbine is not tied to Ng, so the propeller turns
## at the speed its governor holds.
##   Start (fdm/turboprop_start.gd): the starter spins Ng to ng_starter; fuel (condition >= LOW IDLE, fuel_ok) lights above
##   ng_light with the igniters on. Fuel below ng_fuel_ok, or sprayed in unlit (wet), adds start heat: ITT over 1,090 C is a
##   hot start. Below ng_self it hangs without the starter (or the ram air of an air start).
##   Gas power: thermo_shp * delta * sqrt(theta) * g(Ng corrected), g = ((Ngc - ng_zero) / (1 - ng_zero))^ng_power_exp. The lever
##   schedules g linearly from idle to the top: the lesser of Ng max (ng_max) and the flat rating (rated_shp), so full
##   lever is 867 shp low down and the thermodynamic limit higher up (a torque limiter; the real aircraft relies on the pilot).
##   Reverse (controls/reverse_1 past 0.5) raises the power toward rev_power x rated.
##   Power-turbine torque at the propeller: gas power / omega_ref * (2 - Np / Np_ref) (free-turbine torque rises as the
##   propeller slows), less friction; a fuel-topping governor cuts power above np_limit_rpm (rev_np_rpm in reverse).
##   ITT = T_amb (itt_b0 + itt_a Ngc^itt_n) + start heat; fuel flow = fuel_k_per_w * gas power + (fuel_core_kgs * Ngc + idle
##   and heat extras) * delta / sqrt(theta). Separator, cabin bleed heat and idle fuel: fdm/turboprop_bleed.gd (`bleed`).
## Config ("type": "turboprop", config.json engines[]): see game/aircraft/c208/config.json _doc.engine.
## Failures (oil loss, hot section, governor): fdm/turboprop_faults.gd (`faults`).
## Inputs (fdm/fdm_turboprop_props.gd): throttle (power lever 0..1), reverse 0..1, prop_lever 0..1, condition 0 / 1 / 2,
## starter, starter_motor, ignition, sep_bypass (inertial separator BYPASS), cabin_heat, fuel_ok, failed, partial.

const P0 := 101325.0
const T0 := 288.15
const HOT_START_K := 1363.15  # 1,090 C: start ITT limit
const PT_FRICTION_NM := 12.0  # power turbine, reduction gearbox at Np_ref

var rated_w: float
var thermo_w: float
var rpm_ref: float  # propeller rpm of the rating (1,900)
var ng_low_idle: float
var ng_high_idle: float
var ng_max: float
var ng_starter: float
var ng_light: float
var ng_fuel_ok: float
var ng_self: float
var ng_zero: float
var ng_exp: float
var starter_tau: float
var start_tau: float
var spool_up_s: float
var spool_down_s: float
var rundown_tau: float
var itt_b0: float
var itt_a: float
var itt_n: float
var itt_tau: float
var start_heat_k: float
var hot_k_per_ng: float
var wet_k_per_s: float
var fuel_k_per_w: float
var fuel_core_kgs: float
var rev_power: float
var np_limit_rpm: float
var rev_np_rpm: float
var oil_press_max: float
var bleed: TurbopropBleed

# pilot inputs
var prop_lever := 1.0  # 0 FEATHER, 0.1 MIN 1,600 rpm, 1 MAX 1,900 rpm
var condition := 1.0  # 0 CUTOFF, 1 LOW IDLE, 2 HIGH IDLE (float: saves round-trip through JSON)
var reverse := 0.0  # 0 idle .. 0.5 beta .. 1 full reverse
var starter_motor := false
var starter_volts := TurbopropStart.STARTER_VOLTS  # bus volts while cranking
var ignition := false
var sep_bypass := false
var cabin_heat := false
# state
var prop: PropellerGoverned:  # set and owned by PowerUnit; weak, as it holds this engine (a cycle would free neither)
	get:
		return _prop.get_ref() as PropellerGoverned if _prop != null else null
	set(v):
		_prop = weakref(v) if v != null else null
var _prop: WeakRef
var ng := 0.0  # gas generator speed, fraction of 100 %
var itt_k := 288.15
var gas_w := 0.0  # gas power to the power turbine, W
var igniters := false
var hot_start := false  # ITT passed the start limit (latched until the next start)
var _start_heat := 0.0  # K over steady ITT after light-off
var _wet_s := 0.0  # s of fuel sprayed in without light-off
var faults := TurbopropFaults.new()  # oil loss, hot section, governor failures (fdm/turboprop_faults.gd)
var fault_starved_s: float:
	get: return faults.starved_s
	set(v): faults.starved_s = v
var fault_seized: bool:
	get: return faults.seized
	set(v): faults.seized = v

## Propeller governor state saved with the engine's (core/situation_fdm.gd: extra keys, plain values only).
var prop_blade_deg: float:
	get:
		return prop.blade_deg if prop != null else 0.0
	set(v):
		if prop != null:
			prop.blade_deg = v
var prop_rpm_prev: float:
	get:
		return prop._rpm_prev if prop != null else 0.0
	set(v):
		if prop != null:
			prop._rpm_prev = v
var prop_rpm_dot: float:
	get:
		return prop._rpm_dot if prop != null else 0.0
	set(v):
		if prop != null:
			prop._rpm_dot = v


func _init(cfg: Dictionary) -> void:
	rated_w = float(cfg.rated_shp) * 745.7
	thermo_w = float(cfg.thermo_shp) * 745.7
	rpm_ref = cfg.get("rpm_ref", 1900.0)
	max_power = rated_w
	max_rpm = cfg.get("max_rpm", rpm_ref)
	idle_rpm = cfg.get("idle_rpm", 0.5 * rpm_ref)
	ng_low_idle = cfg.get("ng_low_idle", 0.52)
	ng_high_idle = cfg.get("ng_high_idle", 0.65)
	ng_max = cfg.get("ng_max", 1.016)
	ng_starter = cfg.get("ng_starter", 0.24)
	ng_light = cfg.get("ng_light", 0.08)
	ng_fuel_ok = cfg.get("ng_fuel_ok", 0.12)
	ng_self = cfg.get("ng_self", 0.35)
	ng_zero = cfg.get("ng_zero", 0.40)
	ng_exp = cfg.get("ng_power_exp", 2.0)
	starter_tau = cfg.get("starter_tau_s", 4.0)
	start_tau = cfg.get("start_tau_s", 5.0)
	spool_up_s = cfg.get("spool_up_s", 1.3)
	spool_down_s = cfg.get("spool_down_s", 1.6)
	rundown_tau = cfg.get("rundown_tau_s", 8.0)
	itt_b0 = cfg.get("itt_b0", 1.0)
	itt_a = cfg.get("itt_a", 2.644)
	itt_n = cfg.get("itt_n", 0.405)
	itt_tau = cfg.get("itt_tau_s", 0.8)
	start_heat_k = cfg.get("start_heat_k", 430.0)
	hot_k_per_ng = cfg.get("hot_k_per_ng", 9000.0)
	wet_k_per_s = cfg.get("wet_k_per_s", 250.0)
	fuel_k_per_w = cfg.get("fuel_kg_per_ws", 7.4e-8)
	fuel_core_kgs = cfg.get("fuel_core_kgs", 0.0196)
	rev_power = cfg.get("rev_power", 0.5)
	np_limit_rpm = cfg.get("np_limit_rpm", 1950.0)
	rev_np_rpm = cfg.get("rev_np_rpm", 1825.0)
	oil_press_max = cfg.get("oil_press_pa", 6.2e5)
	bleed = TurbopropBleed.new(cfg, rated_w, rpm_ref, ng_low_idle)


func extra_state_keys() -> Array:
	return ["prop_lever", "condition", "reverse", "starter_motor", "ignition", "sep_bypass", "cabin_heat", "ng", "itt_k", "gas_w",
		"igniters", "hot_start", "_start_heat", "_wet_s", "prop_blade_deg", "prop_rpm_prev", "prop_rpm_dot", "fault_starved_s",
		"fault_seized"]


## Power fraction of the gas generator at corrected speed ngc.
func _g(ngc: float) -> float:
	return pow(maxf((ngc - ng_zero) / (1.0 - ng_zero), 0.0), ng_exp)


func _ngc_of(g: float) -> float:
	return ng_zero + (1.0 - ng_zero) * pow(maxf(g, 0.0), 1.0 / ng_exp)


func idle_ng() -> float:
	return ng_high_idle if condition >= 1.5 else ng_low_idle


## Ng the fuel control aims for (running engine), from the levers, at delta = p / p0, theta = T / T0.
func ng_command(delta: float, theta: float, airspeed := 0.0) -> float:
	var sq := sqrt(theta)
	var idle := idle_ng()
	var g_idle := _g(idle / sq)
	var makeup := TurbopropStart.separator_makeup(throttle)
	var scale := power_scale * (lerpf(1.0, bleed.sep_power, makeup) if sep_bypass else 1.0)
	var g_top := minf(_g(ng_max / sq), (rated_w + bleed.heat_makeup(cabin_heat, airspeed) * makeup) / maxf(thermo_w * delta * sq * maxf(scale, 0.05), 1.0))
	var p := lerpf(g_idle, g_top, clampf(throttle, 0.0, 1.0))
	if reverse > 0.5:
		p = maxf(p, lerpf(g_idle, rev_power * g_top, (reverse - 0.5) / 0.5))
	return clampf(_ngc_of(maxf(p, g_idle)) * sq, idle, ng_max)


func update(dt: float, rpm: float, p_amb: float, t_amb: float, airspeed: float) -> void:
	var delta := p_amb / P0
	var theta := t_amb / T0
	var sq := sqrt(theta)
	var fuel_on := condition >= 0.5 and fuel_ok and not failed
	igniters = ignition or starter
	if running and (not fuel_on or faults.seized):
		running = false  # cut-off, starvation, failure: flame-out; or the gas generator seized
	elif not running and fuel_on and ng >= ng_light and igniters and not faults.seized:
		running = true  # light-off
		hot_start = false
		var cold_ng := 0.0 if TurbopropStart.airstart_ok(airspeed) else maxf(ng_fuel_ok - ng, 0.0)  # ram air cools an air start
		_start_heat = start_heat_k * (TurbopropStart.weak_heat(starter_volts) if starter else 1.0) + hot_k_per_ng * cold_ng + wet_k_per_s * _wet_s + bleed.start_k(cabin_heat)
		_wet_s = 0.0
	if not running and fuel_on and ng > 0.04:
		_wet_s += dt  # the fuel control sprays fuel in, nothing lights it
	elif not fuel_on:
		_wet_s = maxf(_wet_s - 0.2 * dt, 0.0)  # drains
	_spool(dt, delta, theta, starter or starter_motor, airspeed)
	var ngc := ng / sq
	gas_w = 0.0
	if running:
		gas_w = bleed.net(thermo_w * delta * sq * _g(ngc) * power_scale, sep_bypass, cabin_heat, airspeed) * faults.power_factor()
		if partial:
			gas_w *= 0.55
		if reverse > 0.5:  # the reverse governor holds Np at or under its limit (1,825 rpm, PT6A-140 TCDS): power is gone at it
			gas_w *= clampf((rev_np_rpm - rpm) / 40.0, 0.0, 1.0)
		else:
			gas_w *= clampf(1.0 - (rpm - np_limit_rpm) / 60.0, 0.0, 1.0)  # fuel-topping governor
	var nr := clampf(rpm / rpm_ref, 0.0, 2.0)
	torque = gas_w / (rpm_ref * TAU / 60.0) * (2.0 - nr) - PT_FRICTION_NM * nr
	power_w = torque * rpm * TAU / 60.0
	fuel_flow_kgs = (fuel_k_per_w * gas_w + (fuel_core_kgs * ngc + bleed.extra_fuel(ngc, gas_w, cabin_heat)) * delta / sq) * (0.55 if partial else 1.0) if running else 0.0
	_temps(dt, t_amb, ngc)
	faults.update(dt, running, oil_press_pa, gas_w / rated_w)
	map_pa = p_amb


func _spool(dt: float, delta: float, theta: float, cranking: bool, airspeed: float) -> void:
	var target := 0.0
	var tau := rundown_tau
	if running:
		var cmd := ng_command(delta, theta, airspeed)
		if ng < ng_self:
			var ram := not cranking and TurbopropStart.airstart_ok(airspeed)
			target = idle_ng() if cranking or ram else ng - 0.02
			tau = start_tau * (TurbopropStart.AIRSTART_SLOWER if ram else 1.0)
		elif ng < idle_ng() - 0.01:
			target = cmd
			tau = start_tau
		else:
			target = cmd
			tau = spool_up_s if cmd > ng else spool_down_s
	else:
		var wind := TurbopropStart.windmill_ng(airspeed)
		target = 0.0 if faults.seized else maxf(TurbopropStart.starter_ng(ng_starter, starter_volts) if cranking else 0.0, wind)
		tau = 0.5 if faults.seized else (starter_tau if target > ng else rundown_tau)
	ng = clampf(ng + (target - ng) * minf(dt / tau, 1.0), 0.0, ng_max + 0.01)


func _temps(dt: float, t_amb: float, ngc: float) -> void:
	var ss := t_amb
	if running:
		ss = t_amb * (itt_b0 + itt_a * pow(maxf(ngc, 0.0), itt_n)) + _start_heat + egt_add_k + bleed.itt_k(sep_bypass, cabin_heat) \
			+ faults.itt_add_k()
		_start_heat = maxf(_start_heat * (1.0 - dt / 5.0), 0.0)
	itt_k = lerpf(itt_k, ss, clampf(dt / (itt_tau if ss > itt_k else 4.0 * itt_tau), 0.0, 1.0))
	if running and itt_k > HOT_START_K:
		hot_start = true
	egt_k = itt_k
	cht_k = itt_k
	var press := oil_press_max * pow(clampf(ng / 0.72, 0.0, 1.0), 0.8) * clampf(1.1 - (oil_temp_k - 330.0) / 500.0, 0.85, 1.2) \
		* faults.oil_factor()
	var k_oil := dt / TurbopropFaults.OIL_TAU_S if faults.oil_pressure else dt * 2.0
	oil_press_pa = lerpf(oil_press_pa, press, clampf(k_oil, 0.0, 1.0))
	var load := clampf(gas_w / rated_w, 0.0, 1.2)
	oil_temp_k = lerpf(oil_temp_k, TurbopropStart.oil_target(t_amb, load, ng), clampf(dt * 0.01, 0.0, 1.0))


## A running engine (airborne and ground starts): idle, or near cruise Ng for fraction 1 (= cruise rpm / max rpm).
func warm_start(fraction: float) -> void:
	running = true
	hot_start = false
	_start_heat = 0.0
	_wet_s = 0.0
	ng = lerpf(ng_low_idle, 0.92, clampf((fraction - 0.5) / 0.5, 0.0, 1.0))
	itt_k = T0 + 320.0
	egt_k = itt_k
	oil_temp_k = 345.0
	oil_press_pa = oil_press_max
	if prop != null:
		prop.unfeather()


## Cold and dark: gas generator stopped, cold, propeller feathered and still.
func cold_stop() -> void:
	running = false
	ng = 0.0
	gas_w = 0.0
	itt_k = 300.0
	_start_heat = 0.0
	_wet_s = 0.0
	hot_start = false
	if prop != null:
		prop.feather_now()


## Steady state of the levers (Trim): Ng at its command, ITT settled, the propeller's blade at the governed rpm.
func snap(p_amb: float, t_amb: float, airspeed: float) -> void:
	if not running:
		return
	var theta := t_amb / T0
	ng = ng_command(p_amb / P0, theta, airspeed)
	var ngc := ng / sqrt(theta)
	gas_w = bleed.net(thermo_w * p_amb / P0 * sqrt(theta) * _g(ngc) * power_scale, sep_bypass, cabin_heat, airspeed)
	itt_k = t_amb * (itt_b0 + itt_a * pow(ngc, itt_n)) + egt_add_k
	_start_heat = 0.0
	if prop != null:
		prop.settle(gas_w, airspeed, p_amb / (287.053 * t_amb), self)
