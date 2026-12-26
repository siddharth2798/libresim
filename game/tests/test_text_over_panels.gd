extends Node
## No text over the flight covers a piece of the 2D panel, or another text: the map credits once ran over the Caravan's right
## display, the "Engine stopped" line over the C172's dials and the credits over the replay bar's buttons. The real controls
## are placed on every aircraft, layout and screen size (ui/bottom_text.gd). Uses a throw-away ui.cfg.

const CFG := "user://test_text_over_panels.cfg"
const SCREENS := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(960, 540), Vector2i(640, 360)]
const LAYOUTS := ["Full", "Split", "Compact", "Minimal", "Off"]
const HINT := "Engine stopped: mixture rich, fuel on, then hold the starter. Keep the nose down and the speed at the best glide."

const AIRCRAFT := {"c172": 0.61, "c208": 0.59, "a320": 0.67}  # its lowest point in the chase view, seen on screen: fraction of the height

var _bar_top := 0.0
var _made: Array = []
var _old_cfg := ""
var _old_setup := {}


func _begin() -> void:
	if _old_cfg == "":
		_old_cfg = ScreenLayout.cfg_path
		_old_setup = Session.setup.duplicate()
	ScreenLayout.cfg_path = CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func teardown() -> void:  # run_tests.gd calls this after every test
	for n in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if _old_cfg == "":
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	ScreenLayout.cfg_path = _old_cfg
	Session.setup = _old_setup.duplicate()
	InstrumentPanel.clear_cache()


## A screen with the panel's pieces and every text in it; {credits, bar, hint, view, callout: Control}.
func _screen(size: Vector2i, pieces: Array) -> Dictionary:
	var sv := SubViewport.new()
	sv.size = size
	add_child(sv)
	_made.append(sv)
	for r: Rect2 in pieces:
		var p := Control.new()
		p.position = r.position
		p.size = r.size
		sv.add_child(p)
		BottomText.join(p, "panel")
	var credits := Control.new()
	credits.set_script(load("res://ui/credits_screen.gd"))
	sv.add_child(credits)
	var bar := ReplayBar.new()
	sv.add_child(bar)
	bar.visible = true
	bar._layout()
	var notes := Notifications.new()
	sv.add_child(notes)
	notes._show_hint(HINT)
	var view := Label.new()
	view.text = "Chase view\nDrag to orbit · right-drag to look around · scroll to zoom · double-click or V resets"
	sv.add_child(view)
	BottomText.join(view, "view")
	BottomText.settle(view, "view", 76.0)
	var calls: Callouts = notes.get_children().filter(func(n: Node) -> bool: return n is Callouts)[0]
	calls._show("Glideslope", 1)
	calls._label.visible = true
	BottomText.settle(calls._label, "callout", Callouts.LIFT)
	return {"credits": credits._attr, "replay bar": bar._bar, "status line": notes._hint, "view name": view, "callout": calls._label}


func _overlap(size: Vector2i, pieces: Array) -> String:
	var seen := {}
	for i in pieces.size():
		seen["panel piece %d" % i] = pieces[i]
	var s := _screen(size, pieces)
	_bar_top = s["replay bar"].get_global_rect().position.y
	for k: String in s:
		var r: Rect2 = s[k].get_global_rect()
		if r.size.x < 60.0 or r.size.y < 5.0:
			return "%s: the %s has no room (%s)" % [size, k, r]
		if not Rect2(Vector2.ZERO, size).grow(0.1).encloses(r):
			return "%s: the %s is off screen (%s)" % [size, k, r]
		for o: String in seen:
			if r.grow(-0.1).intersects(seen[o]):
				return "%s: the %s %s covers the %s %s" % [size, k, r, o, seen[o]]
		seen[k] = r
	for n in _made:
		n.free()
	_made.clear()
	return ""


func _sweep(id: String) -> String:
	_begin()
	var ov: Control = load("res://ui/panel_overlay.gd").new()
	Session.setup.aircraft = id
	InstrumentPanel.clear_cache()
	for live in [false, true]:  # live weather adds a credit, so the line is longer
		Session.setup.live_weather = live
		for l: String in LAYOUTS:
			ov.layout = ov.LAYOUTS.find(l)
			for size: Vector2i in SCREENS:
				var bad := _overlap(size, ov.placements(Vector2(size)).map(func(p: Array) -> Rect2: return p[1]))
				if bad == "" and _bar_top < size.y * AIRCRAFT[id]:
					bad = "%s: the replay bar crosses the aircraft in the chase view (from %.2f of the height)" % [size, _bar_top / size.y]
				if bad != "":
					ov.free()
					return "%s %s%s on %s" % [id, l, " with live weather" if live else "", bad]
	ov.free()
	return ""


func test_no_text_covers_the_c172_panel() -> String:
	return _sweep("c172")


func test_no_text_covers_the_c208_panel() -> String:
	return _sweep("c208")


func test_no_text_covers_the_a320_panel() -> String:
	return _sweep("a320")


## The player's own layout can put pieces anywhere, also across the bottom centre.
func test_no_text_covers_a_custom_layout() -> String:
	_begin()
	for pieces in [[Rect2(0.2, 0.75, 0.6, 0.25)], [Rect2(0.0, 0.7, 1.0, 0.3)], [Rect2(0.1, 0.8, 0.25, 0.2), Rect2(0.4, 0.8, 0.25, 0.2), Rect2(0.7, 0.8, 0.25, 0.2)], [Rect2(0.5, 0.6, 0.5, 0.4)]]:
		for size: Vector2i in SCREENS:
			var bad := _overlap(size, pieces.map(func(r: Rect2) -> Rect2: return Rect2(r.position * Vector2(size), r.size * Vector2(size))))
			if bad != "":
				return "custom %s on %s" % [pieces, bad]
	return ""


## The licences ask for the whole credit: every line of it fits the place it gets, in letters that stay readable.
func test_the_whole_credit_shows() -> String:
	_begin()
	for size: Vector2i in SCREENS:
		for w in [0.2, 0.3, 0.36]:
			var s := _screen(size, [Rect2(0, size.y * 0.6, size.x * w, size.y * 0.4), Rect2(size.x * (1.0 - w), size.y * 0.6, size.x * w, size.y * 0.4)])
			for k in ["credits", "status line"]:
				var l: Label = s[k]
				var need := l.get_line_count() * l.get_line_height()
				if l.get_line_count() < 1 or need > l.size.y + 1.0:
					return "%s, side pieces %s: the %s needs %d px and has %.0f" % [size, w, k, need, l.size.y]
			if size.y >= 720 and s.credits.get_theme_font_size("font_size") < 9:
				return "%s: the credits shrank to %d px" % [size, s.credits.get_theme_font_size("font_size")]
	return ""


## The placed pieces and the texts join the groups in the flight itself, so a layout change moves the texts.
func test_the_credits_follow_the_panel() -> String:
	_begin()
	var s := _screen(Vector2i(1280, 720), [])
	var line: Label = s.credits
	var before := line.get_global_rect()
	var p := Control.new()
	p.position = Vector2(640, 400)
	p.size = Vector2(640, 320)
	line.get_parent().get_parent().add_child(p)
	BottomText.join(p, "panel")
	line.get_parent()._process(0.2)
	if line.get_global_rect().intersects(p.get_global_rect()) or not before.intersects(p.get_global_rect()):
		return "the credits stayed under a new piece: %s" % line.get_global_rect()
	p.visible = false  # the cockpit view hides the panel
	line.get_parent()._process(0.2)
	return "" if line.get_global_rect().is_equal_approx(before) else "the credits did not come back: %s" % line.get_global_rect()
