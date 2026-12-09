class_name C208Rig
extends RefCounted
## Test rig for the Cessna 208B (aircraft c208): an FDM at a chosen gross weight, flown by FdmHarness's simple autopilot.
## tests/test_c208_engine.gd, tests/test_c208_performance.gd.

const KT := 0.514444
const FT := 0.3048
const DT := 1.0 / 240.0
const MTOW_KG := 3995.0

var h: FdmHarness
var f: FDM


## gross_kg: half fuel, the pilot, the rest spread over the cabin stations.
func _init(gross_kg := MTOW_KG) -> void:
	h = FdmHarness.new()
	f = FDM.new(AircraftDef.load_def("c208"))
	h.f = f
	for t in f.mb.tanks:
		t.contents_kg = t.capacity_kg * 0.5
	for p in f.mb.point_masses:
		p.kg = 85.0 if p.name == "Pilot" else 0.0
	f.mb.update()
	var cabin := ["Cabin Forward", "Cabin Middle", "Cabin Aft", "Cargo Pod"]
	var each := maxf(gross_kg - f.mb.mass, 0.0) / cabin.size()
	for p in f.mb.point_masses:
		if p.name in cabin:
			p.kg = each
	f.mb.update()


func engine() -> EngineTurboprop:
	return f.engine as EngineTurboprop


func prop() -> PropellerGoverned:
	return f.prop as PropellerGoverned


## Airborne, engine running, trimmed level at kias (flap detent `flaps`).
func airborne(alt_m: float, kias: float, flaps := 0) -> void:
	f.fcs.flap_cmd = flaps
	f.fcs.snap_flaps()
	f.set_airborne(0.0, 0.0, alt_m, 0.0, kias * KT)
	for u in f.units:
		u.warm_start(true)
	f.trim_level_cas(kias * KT)


## On the ground at rest, engine at idle (a warm start).
func ground() -> void:
	f.set_on_ground(0.0, 0.0, 0.0)
	for u in f.units:
		u.warm_start(false)
	f.engine.throttle = 0.0


func shp() -> float:
	return engine().power_w / 745.7


func torque_ftlb() -> float:
	return engine().torque / 1.3558179
