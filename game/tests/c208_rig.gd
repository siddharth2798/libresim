class_name C208Rig
extends RefCounted
## Test rig for the Cessna 208B (aircraft c208): an FDM at a chosen gross weight and CG, flown by FdmHarness's simple
## autopilot. Used by tests/test_c208_engine.gd, test_c208_performance.gd and the POH cards test_c208_cards_*.gd.
## Reference data and sources: docs/C208-DATA.md.

const KT := 0.514444
const FT := 0.3048
const LB := 0.45359237
const DT := 1.0 / 240.0
const MTOW_KG := 3995.0
const FTLB := 1.3558179  # N m per ft-lb
const LEMAC_X := 4.028  # structural x of the MAC leading edge (FS 177.57, docs/C208-DATA.md)
const MAC_M := 1.6866  # 66.40 in

var h: FdmHarness
var f: FDM


## gross_kg: half fuel, the pilot, the rest split between the forward and aft cabin zones so the CG sits at cg_mac
## (fraction of the MAC; the EX limits are 0.325..0.403 at 8,807 lb, the POH stall speeds are at the aft limit).
## poh_flaps: flap detents UP / 10 / 20 / FULL 30, the 675 shp 208B POH's, so its charts (stalls by flap, the
## short-field take-off at flaps 20) check the aero tables where they were measured; the EX itself has 0 / 15 / 30.
func _init(gross_kg := MTOW_KG, cg_frac := 0.37, poh_flaps := false) -> void:
	h = FdmHarness.new()
	f = FDM.new(poh_def() if poh_flaps else AircraftDef.load_def("c208"))
	h.f = f
	for t in f.mb.tanks:
		t.contents_kg = t.capacity_kg * 0.5
	for p in f.mb.point_masses:
		p.kg = 85.0 if p.name == "Pilot" else 0.0
	f.mb.update()
	var payload := maxf(gross_kg - f.mb.mass, 0.0)
	var x_rest := f.mb.cg.x
	var m_rest := f.mb.mass
	var xf := _station("Cabin Forward")
	var xa := _station("Cabin Aft")
	var want := LEMAC_X + cg_frac * MAC_M
	var aft := clampf(((want * (m_rest + payload)) - x_rest * m_rest - xf * payload) / (xa - xf), 0.0, payload)
	for p in f.mb.point_masses:
		if p.name == "Cabin Forward":
			p.kg = payload - aft
		elif p.name == "Cabin Aft":
			p.kg = aft
	f.mb.update()


## The c208 with the 675 shp POH's four flap detents (6 s per 10 deg), everything else as the EX.
static func poh_def() -> AircraftDef:
	var ex := AircraftDef.load_def("c208")
	var cfg: Dictionary = ex.config().duplicate(true)
	cfg.controls.flaps = [{"deg": 0.0, "time_s": 0.0}, {"deg": 10.0, "time_s": 6.0}, {"deg": 20.0, "time_s": 6.0},
		{"deg": 30.0, "time_s": 6.0}]
	return AircraftDef.make("c208", ex.data, ex.dir, cfg)


func _station(name: String) -> float:
	for p in f.mb.point_masses:
		if p.name == name:
			return p.pos.x
	return 0.0


## CG as a fraction of the MAC.
func cg_mac() -> float:
	return (f.mb.cg.x - LEMAC_X) / MAC_M


func engine() -> EngineTurboprop:
	return f.engine as EngineTurboprop


func prop() -> PropellerGoverned:
	return f.prop as PropellerGoverned


## ISA deviation (K) of the rig's atmosphere.
func isa_dev(dt_k: float) -> void:
	f.atmo.delta_t = dt_k


## Airborne, engine running, trimmed level at kias (flap detent `flaps`).
func airborne(alt_m: float, kias: float, flaps := 0) -> void:
	f.fcs.flap_cmd = flaps
	f.fcs.snap_flaps()
	f.set_airborne(0.0, 0.0, alt_m, 0.0, kias * KT)
	for u in f.units:
		u.warm_start(true)
	f.trim_level_cas(kias * KT)


## Flat ground at elevation elev_m (call before ground()).
func field(elev_m: float) -> void:
	f.ground_height = func(_n: float, _e: float) -> float: return elev_m


## On the ground at rest, engine at idle (a warm start).
func ground() -> void:
	f.set_on_ground(0.0, 0.0, 0.0)
	for u in f.units:
		u.warm_start(false)
	f.engine.throttle = 0.0


func shp() -> float:
	return engine().power_w / 745.7


func torque_ftlb() -> float:
	return engine().torque / FTLB


func itt_c() -> float:
	return engine().itt_k - 273.15


func fuel_pph() -> float:
	return engine().fuel_flow_kgs * 3600.0 / LB


## Power lever servo: moves the lever toward the torque `ftlb` without passing ITT `itt_max_c` or the lever stops.
## Called every step (the pilot setting torque on the gauge, as the POH tables do).
func hold_torque(ftlb: float, itt_max_c := 2000.0) -> void:
	var e := engine()
	var err := (ftlb - torque_ftlb()) / 2400.0
	err = minf(err, (itt_max_c - itt_c()) / 1500.0)  # gently: ITT cools 4x slower than it heats (no limit cycle)
	e.throttle = clampf(e.throttle + err * 0.4 * DT, 0.0, 1.0)


## Heading hold on the rudder for the ground roll; returns the rudder used (+ right).
func steer() -> float:
	var z := f.euler().z
	var err := z if z < PI else z - TAU
	f.fcs.yaw = clampf(-3.0 * err - 1.0 * f.w_b.z, -1.0, 1.0)
	return f.fcs.yaw
