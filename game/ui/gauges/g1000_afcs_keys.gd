class_name G1000AfcsKeys
extends Display
## The GFC 700 mode keys as a 2D strip (aircraft/c208/panel.json item "afcs"; on the real G1000 they sit on the MFD bezel):
## AP FD YD HDG NAV APR BC / ALT VS FLC VNV NOSE UP NOSE DN BANK, plus the HDG / CRS / ALT SEL knobs (click left / right half,
## wheel; right click on HDG syncs the bug). A click bumps the key's counter controls/afcs/<key>, as the keyboard and the
## joystick do (input/control_actions.gd AFCS PULSES); systems/gfc700.gd acts on it. A key whose mode is active has a green
## bar, armed a white one (a sim aid, the real keys have no lamps). 640 x 96 design px. Reads Props only.

const ROWS := [
	[["AP", "ap"], ["FD", "fd"], ["YD", "yd"], ["HDG", "hdg"], ["NAV", "nav"], ["APR", "apr"], ["BC", "bc"]],
	[["ALT", "alt"], ["VS", "vs"], ["FLC", "flc"], ["VNV", "vnv"], ["NOSE UP", "nose_up"], ["NOSE DN", "nose_dn"], ["BANK", "bank"]],
]
const KEY_W := 62.0
const KEY_H := 34.0
const KNOBS := [["HDG", "k_hdg"], ["CRS", "k_crs"], ["ALT SEL", "k_alt"]]


func _init() -> void:
	design = Vector2(640, 96)


func _paint() -> void:
	fill(Rect2(Vector2.ZERO, design), PANEL)
	var lit := Props.get_b("systems/electrical/avionics_powered", true)
	for r in ROWS.size():
		for k in ROWS[r].size():
			var rect := Rect2(8 + k * (KEY_W + 4), 8 + r * (KEY_H + 6), KEY_W, KEY_H)
			var key: Array = ROWS[r][k]
			fill(rect, Color(0.16, 0.17, 0.2))
			frame(rect, GREY, 1.0)
			txt_fit(rect.get_center() - Vector2(0, 3), key[0], 13, KEY_W - 6, WHITE if lit else GREY, 0, 9)
			var st := state(key[1])
			if st != 0:
				fill(Rect2(rect.position.x + 10, rect.end.y - 6, KEY_W - 20, 3), GREEN if st == 2 else WHITE)
			hot(rect, key[1])
	for i in KNOBS.size():
		var c := Vector2(512 + i * 44, 48)
		var rect := Rect2(c - Vector2(20, 30), Vector2(40, 60))
		arc(c, 15.0, 0.0, TAU, GREY, 3.0)
		txt(c + Vector2(0, 30), KNOBS[i][0], 10, WHITE, 0)
		txt(c - Vector2(0, 30), _knob_value(KNOBS[i][1]), 11, CYAN, 0)
		hot(rect, KNOBS[i][1])


## 2 = the key's mode is active (or the function on), 1 = armed, 0 = neither.
static func state(key: String) -> int:
	var lat := str(Props.get_v("ap/fma/lateral", ""))
	var lat_a := str(Props.get_v("ap/fma/lateral_armed", ""))
	var vert := str(Props.get_v("ap/fma/vertical", ""))
	match key:
		"ap": return 2 if Props.get_b("ap/ap1") else 0
		"fd": return 2 if Props.get_b("ap/fd") else 0
		"yd": return 2 if Props.get_b("ap/yd") else 0
		"bank": return 2 if Props.get_b("ap/lo_bank") else 0
		"hdg": return 2 if lat == "HDG" else 0
		"nav": return 2 if lat in ["GPS", "VOR"] else (1 if lat_a in ["GPS", "VOR"] else 0)
		"apr": return 2 if lat in ["LOC", "VAPP"] else (1 if lat_a in ["LOC", "VAPP"] else 0)
		"bc": return 2 if lat == "BC" else (1 if lat_a == "BC" else 0)
		"alt": return 2 if vert in ["ALT", "ALTS"] else 0
		"vs": return 2 if vert == "VS" else 0
		"flc": return 2 if vert == "FLC" else 0
	return 0


func _knob_value(id: String) -> String:
	match id:
		"k_hdg": return "%03d" % posmod(roundi(Props.get_f("controls/g1000/hdg_bug_deg")), 360)
		"k_alt": return "%d" % roundi(Props.get_f("controls/g1000/alt_sel_ft"))
		"k_crs":
			var src := int(Props.get_v("controls/g1000/cdi_src", 0))
			return "%03d" % posmod(roundi(Props.get_f("controls/nav%d/obs_deg" % src)), 360) if src > 0 else "GPS"
	return ""


func _press(id: String, button: int, p: Vector2) -> void:
	if id.begins_with("k_"):
		if button == MOUSE_BUTTON_RIGHT and id == "k_hdg":
			bump("hdg_sync")
		else:
			var zone := Rect2()
			for h in _hot:
				if h[1] == id:
					zone = h[0]
			_wheel(id, -1.0 if p.x < zone.get_center().x else 1.0)
		return
	if button == MOUSE_BUTTON_LEFT:
		bump(id)


func _wheel(id: String, dir: float) -> void:
	var k := 10.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	match id:
		"k_hdg":
			Props.set_v("controls/g1000/hdg_bug_deg", fposmod(roundf(Props.get_f("controls/g1000/hdg_bug_deg")) + dir * k, 360.0))
		"k_alt":
			var a := roundf(Props.get_f("controls/g1000/alt_sel_ft") / 100.0) * 100.0
			Props.set_v("controls/g1000/alt_sel_ft", clampf(a + dir * k * 100.0, 0.0, 30000.0))
		"k_crs":
			Props.set_v("controls/afcs/crs_turn", Props.get_f("controls/afcs/crs_turn") + dir * k)


## One press of an AFCS key (the same counter the key bindings bump).
static func bump(key: String) -> void:
	Props.set_v("controls/afcs/" + key, int(Props.get_v("controls/afcs/" + key, 0)) + 1)
