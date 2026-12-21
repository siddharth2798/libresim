extends Node
## Scratch probe (not in the suite): where the C172's climb and glide come from. Holds a speed at full throttle
## (or idle) and prints the rate, the propeller thrust and power, and each drag term of aero.json; then the level
## full-throttle speed. Overrides for trying values without editing the data:
##   --idle  --cd0=0.032  --kscale=0.74 (CDwbh, every flap column)  --ctf=0:1.26,0.42:1.26,0.5:1.17,0.6:1.05,0.85:0.95
##   ~/.local/bin/godot --headless --audio-driver Dummy --path game res://tests/debug_c172_polar.tscn -- --cd0=0.032

const KT := 0.514444
const FT := 0.3048
const LBF := 4.448222
const DT := FdmHarness.DT
const TERMS := ["aero/coefficient/CDo", "aero/coefficient/CDwbh", "aero/coefficient/CDDe", "aero/coefficient/CDbeta",
	"aero/coefficient/CDDf"]

var _opt := {}


func _ready() -> void:
	Session.setup = Session.DEFAULT.duplicate(true)  # the default C172, not the user's last flight
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var idle := _opt.has("idle") or _opt.has("off")
	print("POLAR %s, SL ISA, 2,550 lb, flaps up, %s" % ["idle glide" if idle else "full throttle climb", _opt])
	print(" KCAS   fpm  grad%  L/D   RPM    hp  thrustN   J    eta  alpha  elev   CL    CDo   CDa   CDe  CDb   D_N   T-D_N")
	for v in [56.0, 62.0, 68.0, 74.0, 80.0, 86.0, 92.0, 100.0, 110.0]:
		_point(v, 0.0 if idle else 1.0)
	if not idle:
		_level()
	print("POLAR done")
	GameQuit.quit(get_tree())


func _harness() -> FdmHarness:
	var h := FdmHarness.new(2550.0)
	var f := h.f
	f.ground_height = func(_n: float, _e: float) -> float: return -30000.0
	for term in f.aero._axes.DRAG:
		if term.name == "aero/coefficient/CDo" and _opt.has("cd0"):
			term.f.args[2] = float(_opt.cd0)
		if term.name == "aero/coefficient/CDwbh" and _opt.has("kscale"):
			for row in term.f.args[3].table.data:
				for i in row.size():
					row[i] *= float(_opt.kscale)
	if _opt.has("ctf"):
		var rows := []
		var data := []
		for p in str(_opt.ctf).split(","):
			rows.append(float(p.split(":")[0]))
			data.append([float(p.split(":")[1])])
		f.prop._ct_factor = {"rows": rows, "cols": null, "data": data}
	return h


func _point(kcas: float, throttle: float) -> void:
	var h := _harness()
	var f := h.f
	f.atmo.update(150.0)
	f.set_airborne(0, 0, 150.0, 0, kcas * KT, 0.12)
	f.prop.rpm = 2400.0 if throttle > 0.5 else 1200.0
	f.engine.throttle = throttle
	if _opt.has("off"):  # engine failed: magnetos off, the propeller windmills (the book's glide)
		f.engine.magnetos = 0
	h.mode = "speed"
	h.target_cas = kcas * KT
	for i in int(50.0 / DT):
		h._autopilot()
		f.step(DT)
	var a0 := f.altitude()
	var acc := {}
	for k in TERMS:
		acc[k] = 0.0
	var thr := 0.0
	var n := int(20.0 / DT)
	for i in n:
		h._autopilot()
		f.step(DT)
		thr += f.prop.thrust / n
		for k in TERMS:
			acc[k] += float(f.aero.coeffs.get(k, 0.0)) / n
	var fpm := (f.altitude() - a0) / FT * 3.0
	var qs := float(f.aero.ctx["aero/qbar-psf"]) * float(f.aero.ctx["metrics/Sw-sqft"])
	var cl := float(f.aero.coeffs.get("aero/coefficient/CLwbh", 0.0)) / qs
	var d := 0.0
	for k in TERMS:
		d += acc[k] * LBF
	var vz := fpm * FT / 60.0
	var eta := thr * f.vt / f.engine.power_w if f.engine.power_w > 1000.0 else 0.0
	print("%5.1f %5.0f %5.1f %5.1f %5.0f %5.0f %7.0f %5.2f %4.2f %6.1f %5.1f %5.2f %6.4f %5.4f %5.4f %4.4f %5.0f %6.0f" % [
		h.kcas(), fpm, vz / f.vt * 100.0, f.vt / -vz if vz < 0.0 else 0.0, f.prop.rpm, f.engine.power_w / 745.7, thr,
		f.prop.advance_ratio, eta, rad_to_deg(f.alpha), rad_to_deg(float(f.aero.ctx["fcs/elevator-pos-rad"])), cl,
		acc["aero/coefficient/CDo"] / qs, acc["aero/coefficient/CDwbh"] / qs, acc["aero/coefficient/CDDe"] / qs,
		acc["aero/coefficient/CDbeta"] / qs, d, thr - d])


## Level at 1,000 ft (ISA), full throttle, full rich: the top speed and its RPM (book: 126 KTAS at SL, red line 2,700).
func _level() -> void:
	var h := _harness()
	var f := h.f
	f.atmo.update(305.0)
	f.set_airborne(0, 0, 305.0, 0, 60.0, 0.03)
	f.prop.rpm = 2600.0
	f.engine.throttle = 1.0
	h.mode = "alt"
	h.target_alt = 305.0
	for i in int(150.0 / DT):
		h._autopilot()
		f.step(DT)
	print("LEVEL full throttle 1,000 ft: %.1f KTAS, %.0f RPM, %.0f hp, %.0f fpm" % [h.ktas(), f.prop.rpm, f.engine.power_w / 745.7, h.fpm()])
