extends Node
## The fast-time button (ui/sim_rate_button.gd): what it shows, where it stands. The rate itself: test_sim_rate.gd.

const TOUCHED := ["sim/rate_step", "fdm/wow", "fdm/agl_m", "damage/crashed", "replay/active"]

var _was := {}
var _training := ""


func _cruise() -> void:
	_training = Session.training
	for p in TOUCHED:
		_was[p] = Props.get_v(p) if Props.has(p) else null
		Props.erase(p)
	Session.training = ""
	Props.set_v("fdm/agl_m", 2000.0)


func teardown() -> void:
	for c in get_children():
		c.free()
	if _was.is_empty():
		return
	Session.training = _training
	for p in _was:
		if _was[p] == null:
			Props.erase(p)
		else:
			Props.set_v(p, _was[p])
	_was = {}


func test_sim_rate_button_shows_the_rate() -> String:
	_cruise()
	var b := SimRateButton.new()
	add_child(b)
	var data := PanelContainer.new()
	data.custom_minimum_size = Vector2(240, 34)
	add_child(data)
	data.size = Vector2(240, 34)
	var place := {"x": 0.5, "y": 0.009, "scale": 1.0}
	var vs := Vector2(1280, 720)
	b.update(data, place, vs)
	b.update(data, place, vs)  # placed by the first call: the pointer (0, 0 here) is off it now
	if not b.visible or not b.buttons[0].visible or b.buttons[3].visible:
		return "at 1x: not a closed pill"
	b.buttons[3].pressed.emit()
	if int(Props.get_v("sim/rate_step")) != 3:
		return "the 5x button does not ask for 5x"
	b.update(data, place, vs)
	if not b.buttons.all(func(x): return x.visible) or (b.buttons[3].get_theme_stylebox("normal") as StyleBoxFlat).bg_color != SimRateButton.AMBER:
		return "at 5x: not open, or 5x is not marked"
	b.update(null, place, vs)
	if not b.visible:
		return "flight data off hides a running 5x"
	Props.set_v("sim/rate_step", 0)
	b.update(null, place, vs)
	if b.visible:
		return "flight data off still shows the button at 1x"
	Props.set_v("fdm/wow", true)
	b.update(data, place, vs)
	if b.visible:
		return "shown on the ground"
	if b.buttons.any(func(x): return x.focus_mode != Control.FOCUS_NONE):
		return "a button takes the keyboard"
	return ""


func test_sim_rate_button_stays_on_the_screen_and_off_the_data() -> String:
	var sz := Vector2(190, 30)
	for vs in [Vector2(1280, 720), Vector2(960, 720), Vector2(1920, 1080)]:
		for x in [0.0, 0.5, 1.0]:
			for sc in [0.6, 1.0, 2.0]:
				var half: float = 150.0 * sc
				var r := Rect2(SimRateButton.spot({"x": x, "y": 0.0, "scale": sc}, half, sz * sc, vs, 20.0), sz * sc)
				if not Rect2(Vector2.ZERO, vs).encloses(r):
					return "%s off a %s screen" % [r, vs]
				var cx := clampf(x * vs.x, half, vs.x - half)
				if half * 2.0 + SimRateButton.GAP + r.size.x < vs.x * 0.5 and r.intersects(Rect2(cx - half, 0.0, half * 2.0, 60.0)):
					return "%s covers the data at x %.1f, scale %.1f, %s" % [r, x, sc, vs]
	return ""


func test_sim_rate_button_stays_beside_the_data() -> String:
	if SimRateButton.beside(100.0, 130.0, true) != 130.0:
		return "the data grew over the button"
	if SimRateButton.beside(130.0, 100.0, false) != 100.0:
		return "the data shrank and left a gap to the button"
	if SimRateButton.beside(130.0, 100.0, true) != 130.0:
		return "the buttons moved away under the pointer"
	return "" if SimRateButton.beside(104.0, 100.0, false) == 104.0 else "the button shakes with every digit"
