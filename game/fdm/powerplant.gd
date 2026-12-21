class_name Powerplant
extends RefCounted
## What the FDM and the systems need from an engine, whatever it is: the pilot's levers in,
## engine state out. EnginePiston (with a Propeller) and EngineTurbine (with a TurbineThruster)
## implement it; PowerUnit pairs an engine with its thruster. config.json "type" picks the class
## (PowerUnit.create).

# inputs, set by FdmNode every tick
var throttle := 0.0  # power / thrust lever 0..1
var mixture := 1.0  # piston only
var magnetos := 3  # piston only: bit 1 = L, bit 2 = R
var starter := false
var fuel_ok := true
var failed := false  # catastrophic engine failure
var partial := false  # partial power loss: rough running at ~55 % power
var on_ground := false  # weight on wheels (set by FDM.step; turbofan FADEC idle / reverser)
var ground_v := 0.0  # m/s over the ground along the body x axis, + forward (set by FDM.step; reverse_share)
# environment effects (fdm/environment_effects.gd: inlet ice, bleed air, rain); neutral = 1 / 0 and changes nothing
var power_scale := 1.0  # power (piston) or thrust (turbine) multiplier
var n1_scale := 1.0  # turbine: scales the N1 the FADEC commands
var egt_add_k := 0.0  # turbine: EGT rise at a running engine, K
# outputs
var max_power := 1.0  # W (piston: rated shaft power; turbine: equivalent, for display scales)
var max_rpm := 1.0
var idle_rpm := 0.0
var running := false
var map_pa := 101325.0
var fuel_flow_kgs := 0.0
var power_w := 0.0
var egt_k := 288.0
var cht_k := 288.0
var oil_temp_k := 288.0
var oil_press_pa := 0.0
var torque := 0.0  # N*m on the shaft the thruster absorbs (0 for a jet)
var breakaway_nm := 0.0  # N*m of static friction a stopped shaft must be driven past (0 = none; piston: see EnginePiston)


## Advance one step. rpm: the thruster's speed (the propeller); pressure (Pa), temperature (K)
## and airspeed (m/s) are the ambient values at the engine.
func update(_dt: float, _rpm: float, _pressure: float, _temperature: float, _airspeed: float) -> void:
	pass


## Put the engine in a running state at this fraction of its max speed (airborne and ground starts).
func warm_start(_fraction: float) -> void:
	pass


## Cold and dark (world/flight.gd): whatever the engine keeps besides `running` and the temperatures (a turboprop's Ng).
func cold_stop() -> void:
	pass


## Jump to the steady state of the current levers (Trim): turbofans with spool tables settle at once.
func snap(_pressure: float, _temperature: float, _airspeed: float) -> void:
	pass


## Share 0..1 of the reverse thrust that still pushes the aircraft back on the ground at forward ground speed v_fwd (m/s),
## from the engine config's reverse_speed_table (a 1-D Table over ground speed; 1 without one, and in the air). A reverser
## or a reversed propeller loses its push as the aircraft slows: the reversed flow is blown forward along the ground into
## the inlet (re-ingestion), and once it rolls backwards it is the propeller's own inflow; so reverse stops an aircraft but
## does not drive it backwards beyond a slow walking pace (a 2 kt powerback at most).
static func reverse_share(table: Dictionary, on_gnd: bool, v_fwd: float) -> float:
	return clampf(Table.eval2(table, v_fwd), 0.0, 1.0) if on_gnd and not table.is_empty() else 1.0


## Extra state keys a saved situation must carry for this engine (core/situation_fdm.gd).
func extra_state_keys() -> Array:
	return []
