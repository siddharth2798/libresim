class_name C208ApRig
extends RefCounted
## Closed-loop rig of the GFC 700 tests (tests/test_c208_autopilot*.gd): the real Cessna 208B (aircraft.json, the turboprop) in
## the FDM run by a real FdmNode, the Gfc700 node (systems/gfc700.gd) moving the controls the FdmNode reads, NavRadios and a Gps
## on the NavDatabase. Ground at `ground_m` (flat). Wind and turbulence are put in the Props like world/weather.gd does (the
## Dryden filters of the game, Turbulence). The pilot's part is scripted by the tests: the keys (press()), the selections and
## the power lever. The nodes are never in the tree; free_all() frees them and puts the Props back.

const KT := 0.514444
const FT := 0.3048
const NM := 1852.0
const DT := 1.0 / 120.0

var node: FdmNode
var f: FDM
var ap: Gfc700
var radios: NavRadios
var gps: Gps
var db: NavDatabase
var t := 0.0
var ground_m := 0.0
var wind := Vector3.ZERO
var turb_level := 0.0
var turb := Turbulence.new()
var crashed := false
var _snap := {}


## Airborne at east / north (m), alt_m MSL, heading (true deg), kias, flaps detent; trimmed level with the power it needs.
func _init(nav_db: NavDatabase, east: float, north: float, alt_m: float, heading_deg: float, kias: float, o := {}) -> void:
	_snap = Props._p.duplicate(true)
	db = nav_db
	ground_m = float(o.get("ground_m", 0.0))
	turb_level = float(o.get("turb", 0.0))
	turb.rng.seed = int(o.get("seed", 1))
	var def := AircraftDef.load_def("c208")
	var rig := C208Rig.new(float(o.get("mass_kg", 3600.0)))
	f = rig.f
	var h := ground_m  # a local: a callback that reads a member holds this rig, which holds f (never freed)
	f.ground_height = func(_n: float, _e: float) -> float: return h
	node = FdmNode.new()
	node.fdm = f
	var defaults: Dictionary = def.section("controls").get("defaults", {})
	for k in defaults:
		Props.set_v(k, defaults[k])
	f.atmo.update(alt_m)
	f.fcs.flap_cmd = int(o.get("flaps", 0))
	f.fcs.snap_flaps()
	f.set_airborne(north, east, alt_m, deg_to_rad(heading_deg), kias * KT)
	for u in f.units:
		u.warm_start(true)
	f.trim_level_cas(kias * KT)
	Props.set_v("controls/throttle", f.engine.throttle)
	Props.set_v("controls/reverse_1", 0.0)
	Props.set_v("controls/pitch_trim", f.fcs.pitch_trim)
	for a in ["pitch", "roll", "yaw"]:
		Props.set_v("controls/" + a, 0.0)
	Props.set_v("controls/flaps", f.fcs.flap_cmd)
	Props.set_v("systems/electrical/avionics_powered", true)
	Props.set_v("systems/electrical/powered", true)
	Props.set_v("instruments/altimeter/kollsman_inhg", 29.92)
	for k in ["failures/ap", "failures/ahrs", "failures/trim"]:
		Props.set_v(k, false)
	Props.set_v("controls/g1000/cdi_src", int(o.get("cdi_src", 0)))
	Props.set_v("controls/g1000/hdg_bug_deg", MagField.mag_from_grid(heading_deg, Vector2(east, north)))
	Props.set_v("controls/g1000/alt_sel_ft", roundf(alt_m / FT / 100.0) * 100.0)
	Props.set_v("controls/gps/target", "")
	Props.set_v("controls/gps/route_next", [])
	radios = NavRadios.new()
	radios.db = db
	gps = Gps.new()
	gps.db = db
	ap = Gfc700.new()
	ap.db = db
	for k in Gfc700.KEYS:
		Props.set_v("controls/afcs/" + k, 0)
	Props.set_v("controls/afcs/crs_turn", 0.0)
	Props.set_v("controls/afcs/cws", false)
	node._snap()
	_publish_wind(DT)
	node._publish()
	radios.update(0.1)
	gps.update()


func free_all() -> void:
	for n in [node, ap, radios, gps]:
		if is_instance_valid(n):
			n.free()
	Props._p = _snap


## One press of an AFCS key ("ap", "hdg", "nose_up", ...), as the key or the panel button does.
func press(key: String, times := 1) -> void:
	for n in times:
		Props.set_v("controls/afcs/" + key, int(Props.get_v("controls/afcs/" + key, 0)) + 1)
		step()


func _publish_wind(dt: float) -> void:
	var w := wind
	var pqr := Vector3.ZERO
	if turb_level > 0.0:
		var tw := turb.step(dt, f.agl, f.vt, Turbulence.sigma_w(turb_level, f.agl), wind, f.euler().z, 15.9)
		w += tw
		pqr = turb.pqr
	Props.set_v("environment/wind_ned", w)
	Props.set_v("environment/gust_pqr", pqr)


func step() -> void:
	_publish_wind(DT)
	radios.update(DT)
	gps.update()
	ap.tick(DT)
	node._physics_process(DT)
	t += DT
	crashed = f.damage.crashed


## Run `seconds` (tests that watch each tick loop over ticks() and call step(): a lambda cannot change the caller's locals).
func run(seconds: float) -> void:
	for k in ticks(seconds):
		step()
		if crashed:
			return


func ticks(seconds: float) -> int:
	return int(seconds / DT)


func alt_ft() -> float:
	return Gfc700Inputs.indicated_alt_m() / FT


func hdg_deg() -> float:
	return fposmod(rad_to_deg(f.euler().z), 360.0)


func bank_deg() -> float:
	return rad_to_deg(f.euler().x)


func kias() -> float:
	return f.cas / KT


func fma() -> String:
	return "[%s %s | %s | %s %s %s]" % [Props.get_v("ap/fma/lateral_armed", ""), Props.get_v("ap/fma/lateral", ""),
		"AP" if Props.get_b("ap/ap1") else ("FD" if Props.get_b("ap/fd") else "-"), Props.get_v("ap/fma/vertical", ""),
		Props.get_v("ap/fma/vertical_ref", ""), Props.get_v("ap/fma/vertical_armed", "")]
