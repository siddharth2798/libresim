class_name Gfc700Modes
extends RefCounted
## Mode logic of the GFC 700 (pure logic, no Props): AP / FD / YD state, the active and armed lateral and vertical modes, the
## key presses (press()), the automatic transitions (update(): ALTS arming and capture, course capture, glide slope capture,
## signal loss: gfc700_capture.gd) and the disconnects. Laws: gfc700_lateral.gd, gfc700_vertical.gd. Behaviour and sources: docs/C208-AUTOPILOT.md.
## Keys: AP FD YD HDG NAV APR BC ALT VS FLC VNV NOSE_UP NOSE_DN DISC GA LVL BANK; cws(held) is set by the node.
## Disconnect kinds: "normal" (AP key, AP DISC, GA, the pilot's manual trim; a force on the yoke does not disconnect) flashes AP amber for 5 s with a short tone;
## "abnormal" (power, AHRS, AP failure) flashes AP red with the tone until AP DISC is pressed.

const NAV := Gfc700Lateral.NAV_MODES
const ALTS_ARM_M := 15.0  # selected altitude this far away (50 ft) arms ALTS
const ALTS_DONE_M := 6.0  # ALTS becomes ALT within 20 ft
const ALTS_CANCEL_M := 15.0  # a selection moved by more than 50 ft while capturing reverts to PIT
const FLASH_S := 10.0  # a mode reversion / capture flashes this long
const WARN_S := 5.0  # a normal disconnect: AP flashes amber this long
const ENGAGE_KIAS := [80.0, 175.0]  # 208B POH section 2: minimum and maximum autopilot speed
const ENGAGE_BANK := deg_to_rad(45.0)
const ENGAGE_PITCH := [deg_to_rad(-20.0), deg_to_rad(25.0)]

var lat := Gfc700Lateral.new()
var vert := Gfc700Vertical.new()
var fd := false
var ap := false
var yd := false
var cws := false
var lo_bank := false
var lat_mode := ""  # "", ROL, HDG, GPS, VOR, VAPP, LOC, BC, GA, TO, LVL
var lat_armed := ""  # "", GPS, VOR, VAPP, LOC, BC
var vert_mode := ""  # "", PIT, ALT, ALTS, VS, FLC, GS, GA, TO, LVL
var alts_armed := false
var gs_armed := false
var lat_flash := 0.0  # s left
var vert_flash := 0.0
var warn := 0.0  # s left of the amber AP flash; < 0 = abnormal (red until acknowledged)
var disc_kind := ""  # the last disconnect this tick ("" none): the node pulses ap/disconnect and the tone
var disconnects := 0
var sel_seen := NAN  # selected altitude when ALTS captured (gfc700_capture.gd)


## A key press (the node passes them one by one before update()).
func press(key: String, i: Gfc700Inputs) -> void:
	match key:
		"AP":
			if ap:
				drop_ap("normal")
			elif can_engage(i):
				_fd_on(i)
				ap = true
				yd = true
				if warn < 0.0:
					warn = 0.0
		"FD":
			if fd and not ap:
				_fd_off()
			elif not fd:
				_fd_on(i)
		"YD":
			if yd:
				yd = false
				if ap:
					drop_ap("normal")
			elif i.powered and i.ahrs_ok and not i.ap_failed:
				yd = true
		"DISC":
			if ap:
				drop_ap("normal")
			yd = false
			warn = 0.0  # a second press silences the alert
		"HDG": _lateral(i, "ROL" if lat_mode == "HDG" else "HDG")
		"NAV": _nav_key(i, false)
		"APR": _nav_key(i, true)
		"BC": _bc_key(i)
		"ALT": _vertical(i, "PIT" if vert_mode == "ALT" else "ALT")
		"VS": _vertical(i, "PIT" if vert_mode == "VS" else "VS")
		"FLC": _vertical(i, "PIT" if vert_mode == "FLC" else "FLC")
		"VNV": pass  # no vertical profile in the sim: the key does nothing (the FD is not activated without a VNV flight plan)
		"NOSE_UP", "NOSE_DN": _nose(key == "NOSE_UP")
		"GA": _go_around(i)
		"LVL": _level(i)
		"BANK": lo_bank = not lo_bank


func can_engage(i: Gfc700Inputs) -> bool:
	return i.powered and i.ahrs_ok and not i.ap_failed and absf(i.roll) <= ENGAGE_BANK and _speed_ok(i.cas) and not i.stall \
		and i.pitch >= ENGAGE_PITCH[0] and i.pitch <= ENGAGE_PITCH[1]


## In the autopilot's speed range (half a knot of slack for the needle).
static func _speed_ok(cas: float) -> bool:
	var kt := cas / 0.514444
	return kt >= ENGAGE_KIAS[0] - 0.5 and kt <= ENGAGE_KIAS[1] + 0.5


func drop_ap(kind: String) -> void:
	if not ap:
		return
	ap = false
	cws = false
	disc_kind = kind
	disconnects += 1
	warn = -1.0 if kind == "abnormal" else WARN_S


## Automatic transitions, then the guidance; returns [pitch_cmd, bank_cmd] (rad).
func update(i: Gfc700Inputs) -> Array:
	lat_flash = maxf(lat_flash - i.dt, 0.0)
	vert_flash = maxf(vert_flash - i.dt, 0.0)
	if warn > 0.0:
		warn = maxf(warn - i.dt, 0.0)
	if not (i.powered and i.ahrs_ok) or i.ap_failed:  # the attitude or the computer is gone: AP off, FD and YD with it
		drop_ap("abnormal")
		yd = yd and i.powered and i.ahrs_ok and not i.ap_failed
		if not i.powered or not i.ahrs_ok:
			_fd_off()
	if i.stall:  # the vane trips the servos (208B POH 3-77)
		drop_ap("abnormal")
	if not fd:
		return [i.pitch, i.roll]
	Gfc700Capture.lateral(self, i)
	Gfc700Capture.vertical(self, i)
	var law_lat := "ROL" if lat_mode == "TO" else lat_mode
	var law_vert := "GA" if vert_mode == "TO" else vert_mode
	if lat_mode in ["GA", "LVL"]:
		law_lat = "ROL"
		lat.bank_ref = 0.0
	return [vert.update(i, law_vert), lat.update(i, law_lat, lo_bank)]


## CWS let go: the references take the present state (pitch, vertical speed, altitude, speed, bank).
func cws_release(i: Gfc700Inputs) -> void:
	vert.sync(i)
	match vert_mode:
		"PIT": vert.set_pitch_ref(i.pitch)
		"VS": vert.set_vs_ref(roundf(Units.mps_to_fpm(i.vs) / 100.0) * 100.0 * Units.FPM)
		"ALT": vert.alt_ref = Units.ft_to_m(roundf(Units.m_to_ft(i.alt) / 10.0) * 10.0)
		"FLC": vert.set_ias_ref(Units.kt_to_mps(roundf(Units.mps_to_kt(i.cas))))
	lat.bank_cmd = i.roll
	if lat_mode == "ROL":
		lat.sync_rol(i.roll)


# --- keys ----------------------------------------------------------------------------------------------------------

func _fd_on(i: Gfc700Inputs) -> void:
	if fd:
		return
	fd = true
	lat.reset(i.roll)
	vert.sync(i)
	lat_mode = "ROL"
	vert_mode = "PIT"
	vert.set_pitch_ref(i.pitch)
	lat_armed = ""
	alts_armed = false
	gs_armed = false


func _fd_off() -> void:
	fd = false
	lat_mode = ""
	vert_mode = ""
	lat_armed = ""
	alts_armed = false
	gs_armed = false


func _lateral(i: Gfc700Inputs, mode: String) -> void:
	_fd_on(i)
	lat_mode = mode
	if mode == "ROL":
		lat.sync_rol(i.roll)
	if mode in ["HDG", "ROL"]:
		lat_armed = ""


func _vertical(i: Gfc700Inputs, mode: String) -> void:
	_fd_on(i)
	vert.sync(i)
	vert_mode = mode
	match mode:
		"PIT": vert.set_pitch_ref(i.pitch)
		"ALT": vert.alt_ref = Units.ft_to_m(roundf(Units.m_to_ft(i.alt) / 10.0) * 10.0)
		"VS": vert.set_vs_ref(roundf(Units.mps_to_fpm(i.vs) / 100.0) * 100.0 * Units.FPM)
		"FLC": vert.set_ias_ref(Units.kt_to_mps(roundf(Units.mps_to_kt(i.cas))))
	if mode in ["ALT", "GS"]:
		alts_armed = false


## NAV / APR: arm (or capture) the CDI source; a second press cancels. Without a signal the key does nothing.
func _nav_key(i: Gfc700Inputs, apr: bool) -> void:
	if lat_mode in NAV or lat_armed != "":
		var was_active := lat_mode in NAV
		lat_armed = ""
		gs_armed = false
		if was_active:
			_lateral(i, "ROL")
		return
	if i.nav.is_empty():
		return
	var kind: String = i.nav.kind
	if apr and kind == "VOR":
		kind = "VAPP"
	_fd_on(i)
	lat_armed = kind
	gs_armed = apr and kind == "LOC" and vert_mode != "GS"
	if lat_mode in ["GA", "TO", "LVL"]:
		lat_mode = "ROL"
		lat.sync_rol(i.roll)


func _bc_key(i: Gfc700Inputs) -> void:
	if lat_mode == "BC" or lat_armed == "BC":
		_nav_key(i, false)
	elif not i.nav.is_empty() and i.nav.kind == "LOC":
		_fd_on(i)
		lat_armed = "BC"
		gs_armed = false


func _nose(up: bool) -> void:
	var s := 1.0 if up else -1.0
	match vert_mode:
		"PIT": vert.set_pitch_ref(vert.pitch_ref + s * deg_to_rad(0.5))
		"VS": vert.set_vs_ref(vert.vs_ref + s * 100.0 * Units.FPM)
		"FLC": vert.set_ias_ref(vert.ias_ref - s * Units.KT)  # nose up = slower


func _go_around(i: Gfc700Inputs) -> void:
	drop_ap("normal")
	_fd_on(i)
	vert.sync(i)
	lat_mode = "TO" if i.wow else "GA"
	vert_mode = "TO" if i.wow else "GA"
	lat_armed = ""
	gs_armed = false
	lo_bank = false


func _level(i: Gfc700Inputs) -> void:
	if not can_engage(i):
		return
	_fd_on(i)
	vert.sync(i)
	lat_mode = "LVL"
	vert_mode = "LVL"
	lat_armed = ""
	gs_armed = false
	ap = true
	yd = true


func save_state() -> Dictionary:
	return {"fd": fd, "ap": ap, "yd": yd, "lo_bank": lo_bank, "lat": lat_mode, "lat_armed": lat_armed, "vert": vert_mode,
		"alts_armed": alts_armed, "gs_armed": gs_armed, "bank_ref": lat.bank_ref, "refs": vert.save_state()}


func load_state(d: Dictionary) -> void:
	fd = bool(d.get("fd", false))
	ap = bool(d.get("ap", false))
	yd = bool(d.get("yd", false))
	lo_bank = bool(d.get("lo_bank", false))
	lat_mode = str(d.get("lat", ""))
	lat_armed = str(d.get("lat_armed", ""))
	vert_mode = str(d.get("vert", ""))
	alts_armed = bool(d.get("alts_armed", false))
	gs_armed = bool(d.get("gs_armed", false))
	lat.bank_ref = float(d.get("bank_ref", 0.0))
	vert.load_state(d.get("refs", {}))
	sel_seen = vert.alt_ref
