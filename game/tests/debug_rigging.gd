extends Node
## Solve the C172's fixed aileron / rudder tabs (config.json controls.aileron_rigging / rudder_rigging, written by
## tools/06_jsbsim_to_json.py) for a neutral hands-off at a speed: trims at 3000 ft, flies 60 s with no input and no
## wings-level assist (as tests/test_fdm_handsoff.gd), and walks the tabs until bank and heading change are near zero.
##   godot --headless --audio-driver Dummy --path game res://tests/debug_rigging.tscn -- [--kcas=100]
## Prints each try and the result. Rerun after any change to yaw or roll terms (fdm/aero_extra.gd slipstream).

const DT := 1.0 / 120.0
const KT := 0.514444
const FT := 0.3048


func _ready() -> void:
	var kcas := 100.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kcas="):
			kcas = float(a.substr(7))
		if a == "--spin":  # trace the spin rig instead (tests/fdm_spin_rig.gd)
			FdmSpinRig.fly(true, 10.0, 8.0, true)
			get_tree().quit()
			return
	var ail := 0.033
	var rud := 0.004
	for it in 8:
		var r := fly(kcas, ail, rud)
		print("try %d  aileron %.4f rudder %.4f -> bank %+.1f deg, heading %+.0f deg" % [it, ail, rud, r.x, r.y])
		if absf(r.x) < 1.0 and absf(r.y) < 5.0:
			break
		# finite-difference Jacobian on (bank, heading) against (aileron, rudder)
		var h := 0.002
		var ra := fly(kcas, ail + h, rud)
		var rr := fly(kcas, ail, rud + h)
		var j := Transform2D((ra - r) / h, (rr - r) / h, Vector2.ZERO)
		var step := j.affine_inverse().basis_xform(-r)
		ail += clampf(step.x, -0.03, 0.03)
		rud += clampf(step.y, -0.03, 0.03)
	print("RESULT aileron_rigging %.4f rudder_rigging %.4f" % [ail, rud])
	get_tree().quit()


## (bank deg, heading change deg) after 60 s hands-off from a trim at `kcas`.
func fly(kcas: float, ail: float, rud: float) -> Vector2:
	var f := FDM.new(AircraftDef.load_def("c172"))
	f.fcs.roll_stability = 0.0
	f.fcs.aileron_rigging = ail
	f.fcs.rudder_rigging = rud
	f.engine.mixture = 1.0
	var tas := kcas * KT
	for i in 3:
		f.set_airborne(0, 0, 3000.0 * FT, 0.0, tas)
		f.prop.rpm = 2300.0
		f.trim_level(tas)
		f.step(1e-4)
		tas *= kcas * KT / f.cas
	for i in int(60.0 / DT):
		f.step(DT * 0.5)
		f.step(DT * 0.5)
	return Vector2(rad_to_deg(f.euler().x), rad_to_deg(wrapf(f.euler().z, -PI, PI)))
