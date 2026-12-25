class_name AirlinerHydraulics
extends Node
## Three hydraulic systems, GREEN / BLUE / YELLOW (A320-style), as pressures. GREEN has the engine 1 pump, YELLOW the engine 2
## pump and an electric pump (AC 2), BLUE an electric pump (AC 1) that runs once an engine runs (or with the override). Engine
## pumps follow N2 (nothing below edp_n2_lo percent, full from edp_n2_full). The PTU lifts the lower of GREEN / YELLOW to
## ptu_frac of the higher one when they differ by more than ptu_dp_psi. No reservoirs; a failed system
## (failures/hyd_G, hyd_B, hyd_Y) loses its pumps and the PTU does not feed it.
## Ram air turbine: comes out by itself in flight when AC 1 and AC 2 are both dead above rat_min_kt (NTSB AAR-10/03 1.6.5) and
## then stays out for the flight. It pressurises BLUE, which drives the emergency generator (airliner_electrical.gd).
## Numbers: aircraft.json "systems.hydraulics" over DEFAULTS: psi (normal), ok_psi (usable), lo_psi (LO PR below), edp_n2_lo /
## edp_n2_full (percent), build_psi_s / decay_psi_s / leak_psi_s (rates), ptu_dp_psi, ptu_frac, spoiler_sys (system of each
## spoiler panel), rat_min_kt (deploys above), and estimates, no source in docs/knowledge: rat_psi (BLUE on the RAT), rat_confirm_s (both
## buses dead this long first, so a bus transfer or the first ticks of a flight do not trip it), rat_extend_s, rat_none_kt (no
## output at or below; full from rat_min_kt).
## Switches (Props controls/hyd/*): green_edp, yellow_edp (default on), blue_epump (default on = AUTO), blue_ovrd (default off),
##   yellow_epump (default off), ptu (default on).
## Reads: engines/<n>/n2 (percent), systems/electrical/ac1_on / ac2_on (default on), failures/hyd_G|B|Y, fdm/cas_mps, fdm/wow.
## Publishes systems/hydraulics/{green, blue, yellow}_pa and hyd/{green, blue, yellow}_psi, hyd/low_{g, b, y}, hyd/ptu_active,
##   hyd/rat_pos (0 stowed .. 1 out), hyd/rat_out (fully out),
##   and for consumers: systems/hydraulics/{antiskid (GREEN or YELLOW), gear_ok (GREEN), flaps_ok (any of the three),
##   flaps_rate_factor (GREEN + YELLOW) and slats_rate_factor (GREEN + BLUE): 1 both, 0.5 one, 0 none; spoiler_ok (per panel, array), brake_normal (GREEN), brake_alt (YELLOW),
##   nws_ok (YELLOW), reverser_ok (per engine: GREEN, YELLOW)}.

const PSI := 6894.757
const SYS := ["green", "blue", "yellow"]
const DEFAULTS := {
	"psi": 3000.0, "ok_psi": 1500.0, "lo_psi": 1450.0, "edp_n2_lo": 8.0, "edp_n2_full": 40.0,
	"build_psi_s": 800.0, "decay_psi_s": 120.0, "leak_psi_s": 600.0, "ptu_dp_psi": 500.0, "ptu_frac": 0.8,
	"rat_min_kt": 100.0, "rat_none_kt": 60.0, "rat_psi": 2500.0, "rat_confirm_s": 1.0, "rat_extend_s": 3.0,
	"spoiler_sys": ["green", "yellow", "blue", "yellow", "green"],
}

const TICK_HZ := 60.0  # docs/USAGE.md "Tick rates"

var def: AircraftDef
var _tick := TickRate.new(TICK_HZ)
var psi := {"green": 0.0, "blue": 0.0, "yellow": 0.0}
var ptu_active := false
var rat := false  # released: latched for the flight
var rat_pos := 0.0
var _rat_t := 0.0  # s both AC buses have been dead
var _p := DEFAULTS.duplicate(true)


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	if def == null:
		def = AircraftDef.current()
	_p = def.section_or("hydraulics", DEFAULTS)
	for k in ["green_edp", "yellow_edp", "blue_epump", "ptu"]:
		if not Props.has("controls/hyd/" + k):
			Props.set_v("controls/hyd/" + k, true)
	for k in ["blue_ovrd", "yellow_epump"]:
		if not Props.has("controls/hyd/" + k):
			Props.set_v("controls/hyd/" + k, false)


func save_key() -> String:
	return "airliner_hydraulics"


func save_state() -> Dictionary:
	return {"psi": psi.duplicate(), "rat": rat, "rat_pos": rat_pos}


func load_state(d: Dictionary) -> void:
	var s = d.get("psi", {})
	if s is Dictionary:
		for k in SYS:
			psi[k] = maxf(float(s.get(k, psi[k])), 0.0)
	rat = bool(d.get("rat", false))
	rat_pos = clampf(float(d.get("rat_pos", 0.0)), 0.0, 1.0)
	_rat_t = 0.0


func _edp(n: int) -> float:  # engine-driven pump output, 0..1
	var n2 := Props.get_f("engines/%d/n2" % n)
	return clampf((n2 - _p.edp_n2_lo) / (_p.edp_n2_full - _p.edp_n2_lo), 0.0, 1.0)


func _dead(k: String) -> bool:
	return Props.get_b("failures/hyd_" + k[0].to_upper())


## Releases the RAT (see the header) and moves it out over rat_extend_s.
func _update_rat(dt: float) -> void:
	var dead := not Props.get_b("systems/electrical/ac1_on", true) and not Props.get_b("systems/electrical/ac2_on", true)
	var fast: bool = Units.mps_to_kt(Props.get_f("fdm/cas_mps")) > _p.rat_min_kt and not Props.get_b("fdm/wow", true)
	_rat_t = _rat_t + dt if dead and fast else 0.0
	rat = rat or _rat_t >= _p.rat_confirm_s
	if rat:
		rat_pos = move_toward(rat_pos, 1.0, dt / _p.rat_extend_s)


## BLUE pressure the RAT gives (psi): none until it is out, fading with airspeed below rat_min_kt.
func _rat_psi() -> float:
	if rat_pos < 1.0:
		return 0.0
	return _p.rat_psi * clampf(inverse_lerp(_p.rat_none_kt, _p.rat_min_kt, Units.mps_to_kt(Props.get_f("fdm/cas_mps"))), 0.0, 1.0)


## Pressure each system is pushed towards (psi), before the PTU.
func _targets() -> Dictionary:
	var full: float = _p.psi
	var ac1 := Props.get_b("systems/electrical/ac1_on", true)
	var ac2 := Props.get_b("systems/electrical/ac2_on", true)
	var run := _edp(1) > 0.5 or _edp(2) > 0.5
	var blue_ep := Props.get_b("controls/hyd/blue_epump") and (run or Props.get_b("controls/hyd/blue_ovrd")) and ac1
	var yel_ep := Props.get_b("controls/hyd/yellow_epump") and ac2
	var t := {
		"green": full * _edp(1) if Props.get_b("controls/hyd/green_edp") else 0.0,
		"blue": maxf(full if blue_ep else 0.0, _rat_psi()),
		"yellow": maxf(full * _edp(2) if Props.get_b("controls/hyd/yellow_edp") else 0.0, full if yel_ep else 0.0),
	}
	for k in SYS:
		if _dead(k):
			t[k] = 0.0
	return t


func _physics_process(dt: float) -> void:
	if SimHold.paused():  # pressures hold while paused
		return
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## Pressures for `dt`, the true time since the last run (they build and decay at psi per second).
func update(dt: float) -> void:
	_update_rat(dt)
	var t := _targets()
	ptu_active = false
	if Props.get_b("controls/hyd/ptu", true) and not _dead("green") and not _dead("yellow"):
		var g: float = psi.green
		var y: float = psi.yellow
		if absf(g - y) > _p.ptu_dp_psi:
			var hi := maxf(g, y)
			if hi >= _p.ok_psi:
				ptu_active = true
				var low := "yellow" if g > y else "green"
				t[low] = maxf(t[low], hi * _p.ptu_frac)
	for k in SYS:
		var rate: float = _p.leak_psi_s if _dead(k) else (_p.build_psi_s if t[k] > psi[k] else _p.decay_psi_s)
		psi[k] = move_toward(psi[k], t[k], rate * dt)
	_publish()


func _ok(k: String) -> bool:
	return psi[k] >= _p.ok_psi


func _publish() -> void:
	var h := "systems/hydraulics/"
	for k in SYS:
		Props.set_v(h + k + "_pa", psi[k] * PSI)
		Props.set_v("hyd/%s_psi" % k, psi[k])
		Props.set_v("hyd/low_" + k[0], psi[k] < _p.lo_psi)
	Props.set_v("hyd/ptu_active", ptu_active)
	Props.set_v("hyd/rat_pos", rat_pos)
	Props.set_v("hyd/rat_out", rat_pos >= 1.0)
	var g := _ok("green")
	var b := _ok("blue")
	var y := _ok("yellow")
	Props.set_v(h + "antiskid", g or y)
	Props.set_v(h + "gear_ok", g)
	# slats GREEN + BLUE, flaps GREEN + YELLOW, each at half speed on one system (NTSB AAR-10/03 §1.6.5)
	var slat_f := 1.0 if g and b else (0.5 if g or b else 0.0)
	var flap_f := 1.0 if g and y else (0.5 if g or y else 0.0)
	Props.set_v(h + "flaps_ok", slat_f > 0.0 or flap_f > 0.0)
	Props.set_v(h + "flaps_rate_factor", flap_f)
	Props.set_v(h + "slats_rate_factor", slat_f)
	Props.set_v(h + "brake_normal", g)
	Props.set_v(h + "brake_alt", y)
	Props.set_v(h + "nws_ok", y)
	Props.set_v(h + "reverser_ok", [g, y])
	var sp := []
	for k in _p.spoiler_sys:
		sp.append(_ok(str(k)))
	Props.set_v(h + "spoiler_ok", sp)
