extends Control
## Switch row of the Cessna 208B panel (2D overlay and panel texture; the C172 one is switch_row.gd): rocker switches
## (click to toggle), rotary selectors (click left / right half, or wheel) and the panel-light dimmer. Props of the
## C208 contract (docs/C208-PLAN.md): the electrical masters (GEN = controls/electrical/master_alt), the starter
## switch OFF / START / MOTOR (controls/starter, controls/starter_motor), ignition NORM / ON (controls/ignition), the
## fuel tank selectors and firewall shutoff, the inertial separator, cabin bleed heat, lights and pitot heat.

const ITEMS := [
	# [label, prop, kind ("sw" | "rot" | "dim"), options for rot]
	["BAT", "controls/electrical/master_bat", "sw", []],
	["GEN", "controls/electrical/master_alt", "sw", []],
	["AVN", "controls/electrical/avionics", "sw", []],
	["STARTER", "controls/starter", "rot", ["OFF", "START", "MOTOR"]],
	["IGN", "controls/ignition", "rot", ["NORM", "ON"]],
	["L TANK", "controls/fuel/left_tank", "sw", []],
	["R TANK", "controls/fuel/right_tank", "sw", []],
	["FW SHUT", "controls/fuel/firewall_shutoff", "sw", []],
	["INRT SEP", "controls/inertial_separator", "sw", []],
	["CABIN HT", "controls/cabin_heat", "sw", []],
	["BCN", "controls/lights/beacon", "sw", []],
	["LAND", "controls/lights/landing", "sw", []],
	["TAXI", "controls/lights/taxi", "sw", []],
	["NAV", "controls/lights/nav", "sw", []],
	["STRB", "controls/lights/strobe", "sw", []],
	["PITOT HT", "controls/electrical/pitot_heat", "sw", []],
	["PANEL", "controls/lights/panel", "dim", []],
]
const RED_SWITCHES := ["BAT", "GEN", "FW SHUT"]

var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	mouse_filter = MOUSE_FILTER_STOP


func _cell(i: int) -> Rect2:
	var w := size.x / ITEMS.size()
	return Rect2(Vector2(i * w, 0), Vector2(w, size.y))


## Dial position of a rotary from its props.
static func rot_index(it: Array) -> int:
	if it[0] == "STARTER":
		return 2 if Props.get_b("controls/starter_motor") else (1 if Props.get_b("controls/starter") else 0)
	return 1 if Props.get_b(it[1]) else 0


## Set a rotary to dial position idx.
static func set_rot(it: Array, idx: int) -> void:
	if it[0] == "STARTER":
		Props.set_v("controls/starter", idx == 1)
		Props.set_v("controls/starter_motor", idx == 2)
	else:
		Props.set_v(it[1], idx == 1)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.12, 0.13))
	var fs := maxi(int(size.y * 0.14), 8)
	for i in ITEMS.size():
		var it: Array = ITEMS[i]
		var r := _cell(i).grow(-3)
		var c := r.get_center() + Vector2(0, -fs * 0.4)
		if it[2] == "sw":
			var on := Props.get_b(it[1])
			var sw := Rect2(c - Vector2(9, 15), Vector2(18, 30))
			draw_rect(sw, Color(0.05, 0.05, 0.05))
			draw_rect(Rect2(sw.position + (Vector2.ZERO if on else Vector2(0, 15)), Vector2(18, 15)),
				Color(0.85, 0.2, 0.15) if it[0] in RED_SWITCHES else Color(0.85, 0.85, 0.8))
		elif it[2] == "dim":
			var v := Props.get_f(it[1])
			draw_arc(c, 13, PI * 0.75, PI * 2.25, 24, Color(0.3, 0.3, 0.3), 2)
			draw_arc(c, 13, PI * 0.75, PI * (0.75 + 1.5 * v), 24, Color(1, 0.85, 0.4), 2)
			draw_circle(c, 9, Color(0.05, 0.05, 0.05))
		else:
			var opts: Array = it[3]
			var idx := rot_index(it)
			draw_circle(c, 13, Color(0.05, 0.05, 0.05))
			var a := lerpf(-1.0, 1.0, float(idx) / (opts.size() - 1))
			draw_line(c, c + Vector2(sin(a), -cos(a)) * 12, Color.WHITE, 3)
			_text(Vector2(c.x, r.position.y + fs), opts[idx], fs, Color(1, 0.85, 0.4))
		_text(Vector2(r.get_center().x, r.end.y - 3), it[0], fs, Color(0.85, 0.85, 0.8))


func _text(p: Vector2, t: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed):
		return
	var i := int(e.position.x / (size.x / ITEMS.size()))
	if i < 0 or i >= ITEMS.size():
		return
	var it: Array = ITEMS[i]
	var d := 0
	match e.button_index:
		MOUSE_BUTTON_LEFT: d = -1 if e.position.x < _cell(i).get_center().x else 1
		MOUSE_BUTTON_WHEEL_UP: d = 1
		MOUSE_BUTTON_WHEEL_DOWN: d = -1
	if it[2] == "sw":
		if e.button_index == MOUSE_BUTTON_LEFT:
			Props.set_v(it[1], not Props.get_b(it[1]))
	elif it[2] == "dim":
		Props.set_v(it[1], LightLogic.step_panel(Props.get_f(it[1]), d))
	else:
		set_rot(it, clampi(rot_index(it) + d, 0, (it[3] as Array).size() - 1))
	queue_redraw()
	accept_event()
