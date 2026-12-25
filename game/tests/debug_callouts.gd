extends Node
## Debug: runs another flight probe scene and prints every A320 callout and warning tone with the state it came in
## (common/callout_feed.gd). Headless; the other options go to the probe:
##   godot --headless --audio-driver Dummy --fixed-fps 120 --path game res://tests/debug_callouts.tscn -- --scene=probe_a320_flight --final --to=VAPO --arr=28
## --upset=gear (gear up from the start) | push (autopilot off, nose down below 1,500 ft) | storm (storm cells at full strength) | turn (heading +90 deg, level) | slow (A/THR off, levers idle)
var _upset := ""
var _t := 0.0
var _count := 0
var _alert := ""
var _shear := ""


func _ready() -> void:
	process_physics_priority = 1000
	Props.set_v("view/mode", "Cockpit")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--upset="):
			_upset = a.substr(8)
		if a.begins_with("--scene="):
			add_child.call_deferred(load("res://tests/%s.tscn" % a.substr(8)).instantiate())


func _physics_process(dt: float) -> void:
	_t += dt
	if _t > 3.0:
		_do_upset()
	var n := int(Props.get_v("gpws/count", 0))
	if n != _count:
		_count = n
		_line("SAY " + VoiceArbiter.words(str(Props.get_v("gpws/said", ""))))
	var a := str(Props.get_v("gpws/alert", ""))
	var s := str(Props.get_v("gpws/windshear", ""))
	if a != _alert or s != _shear:
		_alert = a
		_shear = s
		_line("ON  [%s] [%s]" % [a, s])


func _do_upset() -> void:
	match _upset:
		"gear": Props.set_v("controls/gear", 0)
		"storm": Props.set_v("weather/storms", 1.0)
		"slow":
			for k in ["controls/throttle", "controls/throttle_1", "controls/throttle_2"]:
				Props.set_v(k, 0.0)
		"push":
			if Props.get_f("instruments/pfd/ra_ft", -1.0) < 1500.0 and Props.get_f("instruments/pfd/ra_ft", -1.0) > 0.0:
				Props.set_v("controls/pitch", -0.35)
		"turn":
			if _t < 3.1:
				Props.set_v("controls/fcu/loc", false)
				Props.set_v("controls/fcu/appr", false)
				Props.set_v("controls/fcu/hdg_managed", false)
			Props.set_v("controls/fcu/hdg_deg", 160.0)
			Props.set_v("controls/fcu/vs_fpm", 0.0)


func _line(what: String) -> void:
	print("CALL %-34s ra %5.0f ft alt %5.0f vs %5.0f cas %3.0f flaps %s gear %.0f | %s | lever %.2f gs %.2f F" % [what,
		Units.m_to_ft(Props.get_f("fdm/agl_m") - Props.get_f("fdm/wheel_depth_m")), Props.get_f("instruments/pfd/alt_ft"),
		Units.mps_to_fpm(Props.get_f("fdm/vs_mps")), Units.mps_to_kt(Props.get_f("fdm/cas_mps")), Props.get_v("fdm/flap_lever"),
		float(str(Props.get_v("controls/gear", 1))), str(Props.get_v("ap/fma/vertical", "")).replace("\n", "/"), Props.get_f("controls/throttle"),
		2.0 * Props.get_f("avionics/nav2/gs_raw")])
