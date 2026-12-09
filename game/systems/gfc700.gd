class_name Gfc700
extends Node
## Garmin GFC 700-style autopilot, flight director and yaw damper of the Cessna 208B (aircraft.json "autopilot": {"type":
## "gfc700"}, added by systems/aircraft_systems.gd). Modes: gfc700_modes.gd (+ _lateral, _vertical), servos: gfc700_servos.gd,
## disconnect tone: gfc700_tone.gd. Behaviour, limits and sources: docs/C208-AUTOPILOT.md.
## Runs at 120 Hz (its servos move the controls the flight model reads) and BEFORE the FDM (process_physics_priority -1), so
## the stick an input device wrote this frame is seen as the pilot's and the FDM gets pilot + servo on the same tick.
## In: Gfc700Inputs (sensors, controls/g1000/* selections, the CDI source); key requests controls/afcs/<key> (counters bumped by
## the keys, joystick buttons and the AFCS panel: ap fd yd hdg nav apr bc alt vs flc vnv nose_up nose_dn disc ga lvl bank
## hdg_sync), controls/afcs/crs_turn (a counter: the CRS knob, degrees), CWS held (key / button afcs_cws, or controls/afcs/cws).
## Out: ap/{ap1 (AP engaged), fd, yd, cws, lo_bank, fd_pitch_rad, fd_roll_rad, mistrim ("", UP, DN), disconnect (0.5 s pulse),
## disconnect_warning (AP flashing), disconnect_red, sel_vs_fpm, sel_ias_kt, sel_pitch_deg, sel_alt_ft}, ap/fma/{lateral,
## lateral_armed, vertical, vertical_ref, vertical_armed, lat_flash, vert_flash}; the servos write controls/{pitch, roll, yaw,
## pitch_trim}. Group saveable (core/situation_systems.gd).

const KEYS := ["ap", "fd", "yd", "hdg", "nav", "apr", "bc", "alt", "vs", "flc", "vnv", "nose_up", "nose_dn", "disc", "ga",
	"lvl", "bank", "hdg_sync"]
const PULSE_S := 0.5

var db: NavDatabase  # VOR / ILS geometry (the wiring passes the NavRadios' database; tests set it)
var modes := Gfc700Modes.new()
var servos := Gfc700Servos.new()
var inp := Gfc700Inputs.new()
var tone: Gfc700Tone
var _seen := {}  # request counter -> the value handled
var _crs_seen := 0.0
var _pulse := 0.0
var _cws_was := false
var _ap_was := false
var _keys := {}
var _shifted := {}
var _keys_rev := -1
var _out := {}  # prop -> last value written (write on change)


func _ready() -> void:
	add_to_group(SituationSystems.GROUP)
	process_physics_priority = -1
	for k in KEYS:  # a counter left from an earlier flight is not a press
		_seen[k] = int(Props.get_v("controls/afcs/" + k, 0))
	_crs_seen = Props.get_f("controls/afcs/crs_turn")
	tone = Gfc700Tone.new()
	tone.name = "Tone"
	add_child(tone)


func _physics_process(dt: float) -> void:
	if SimHold.active():
		return
	tick(dt)


func tick(dt: float) -> void:
	if db == null:
		_late_db()
	inp.read(dt, db)
	_seed_selections()
	_requests()
	_cws()
	var cmd := modes.update(inp)
	if modes.ap and not _ap_was:
		servos.engage_reset()
	_ap_was = modes.ap
	servos.update(inp, modes.ap, modes.yd, modes.cws, cmd[0], cmd[1])
	if servos.override and modes.ap:
		modes.drop_ap("normal")
	if modes.disc_kind != "":
		_pulse = PULSE_S
		if tone:
			tone.chime(modes.disc_kind == "abnormal")
		modes.disc_kind = ""
	if tone and modes.warn == 0.0:
		tone.stop_loop()
	_pulse = maxf(_pulse - dt, 0.0)
	_publish(cmd)


## Each counter bumped since the last tick is one press (a counter that jumped by 2 is two presses).
func _requests() -> void:
	for k in KEYS:
		var n := int(Props.get_v("controls/afcs/" + k, 0))
		var seen := int(_seen.get(k, 0))
		_seen[k] = n
		for c in clampi(n - seen, 0, 4):
			if k == "hdg_sync":
				Props.set_v("controls/g1000/hdg_bug_deg", float(roundi(fposmod(rad_to_deg(inp.heading) - Gfc700Inputs.VAR_DEG, 360.0))))
				inp.hdg_bug = inp.heading
			else:
				modes.press(k.to_upper(), inp)
	var crs := Props.get_f("controls/afcs/crs_turn")
	if crs != _crs_seen:
		var src := int(Props.get_v("controls/g1000/cdi_src", 0))
		if src > 0:
			var key := "controls/nav%d/obs_deg" % src
			Props.set_v(key, fposmod(roundf(Props.get_f(key) + crs - _crs_seen), 360.0))
		_crs_seen = crs


## Control wheel steering: held, the servos let go and the pilot flies; let go, the references take the new state.
func _cws() -> void:
	if int(Props.get_v("input/bindings_rev", 0)) != _keys_rev:
		_keys = KeyBindings.load_from() if is_inside_tree() else {}
		_shifted = KeyBindings.shifted_keys(_keys)
		_keys_rev = int(Props.get_v("input/bindings_rev", 0))
	var held := Props.get_b("controls/afcs/cws") or Props.get_b("input/held/afcs_cws")
	if not _keys.is_empty() and not Props.get_b("ui/pause_open"):
		held = held or KeyBindings.held(_keys, "afcs_cws", _shifted)
	modes.cws = held and modes.ap
	if _cws_was and not held and modes.ap:
		modes.cws_release(inp)
	_cws_was = held


## Seed the heading bug and the selected altitude once (the G1000 shows them; a fresh flight has neither).
func _seed_selections() -> void:
	if not Props.has("controls/g1000/hdg_bug_deg") and Props.has("fdm/heading_rad"):
		Props.set_v("controls/g1000/hdg_bug_deg", float(roundi(fposmod(rad_to_deg(inp.heading) - Gfc700Inputs.VAR_DEG, 360.0))))
	if not Props.has("controls/g1000/alt_sel_ft") and Props.has("fdm/heading_rad"):
		Props.set_v("controls/g1000/alt_sel_ft", roundf(Units.m_to_ft(inp.alt) / 100.0) * 100.0)


## The NavRadios' database (world/flight.tscn Avionics/Nav), once it exists.
func _late_db() -> void:
	if is_inside_tree() and get_tree().current_scene:
		var radios := get_tree().current_scene.get_node_or_null("Avionics/Nav")
		if radios is NavRadios:
			db = radios.db


func _publish(cmd: Array) -> void:
	var m := modes
	var v := m.vert
	_put("ap/ap1", m.ap)
	_put("ap/fd", m.fd)
	_put("ap/yd", m.yd)
	_put("ap/cws", m.cws)
	_put("ap/lo_bank", m.lo_bank)
	Props.set_v("ap/fd_pitch_rad", cmd[0] if m.fd else inp.pitch)
	Props.set_v("ap/fd_roll_rad", cmd[1] if m.fd else inp.roll)
	_put("ap/mistrim", servos.mistrim)
	_put("ap/disconnect", _pulse > 0.0)
	_put("ap/disconnect_warning", m.warn != 0.0)
	_put("ap/disconnect_red", m.warn < 0.0)
	_put("ap/fma/lateral", m.lat_mode)
	_put("ap/fma/lateral_armed", m.lat_armed)
	_put("ap/fma/vertical", m.vert_mode)
	_put("ap/fma/vertical_ref", vertical_ref(m))
	var armed := []
	if m.alts_armed:
		armed.append("ALTS")
	if m.gs_armed:
		armed.append("GS")
	_put("ap/fma/vertical_armed", " ".join(armed))
	_put("ap/fma/lat_flash", m.lat_flash > 0.0)
	_put("ap/fma/vert_flash", m.vert_flash > 0.0)
	_put("ap/sel_vs_fpm", roundf(Units.mps_to_fpm(v.vs_ref)))
	_put("ap/sel_ias_kt", roundf(Units.mps_to_kt(v.ias_ref)))
	_put("ap/sel_pitch_deg", snappedf(rad_to_deg(v.pitch_ref), 0.1))
	_put("ap/sel_alt_ft", roundf(Units.m_to_ft(v.alt_ref)))


## The reference shown next to the active vertical mode: VS 1200FPM, FLC 105KT, ALT 4500FT.
static func vertical_ref(m: Gfc700Modes) -> String:
	match m.vert_mode:
		"VS": return "%dFPM" % roundi(Units.mps_to_fpm(m.vert.vs_ref))
		"FLC": return "%dKT" % roundi(Units.mps_to_kt(m.vert.ias_ref))
		"ALT": return "%dFT" % roundi(Units.m_to_ft(m.vert.alt_ref))
	return ""


func _put(path: String, val: Variant) -> void:
	if not _out.has(path) or _out[path] != val or not Props.has(path):
		Props.set_v(path, val)
		_out[path] = val


func save_key() -> String:
	return "gfc700"


func save_state() -> Dictionary:
	return modes.save_state()


func load_state(d: Dictionary) -> void:
	modes.load_state(d)
	servos.engage_reset()
	_out.clear()
