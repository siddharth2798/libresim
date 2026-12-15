extends Node
## In flight, UI plan C phase C7: the data pill (ui/data_pill.gd) and the three flight data styles of ui/hud.gd (H cycles
## Pill, Strip, Off), the lesson coaching as subtitles (training/coach_subtitle.gd: one line, step dots, side cues, placed
## above the 2D panel) with the card on F4, and the options behind them (UserOptions flight_data_style, coaching_style,
## the old "bar off at start" carried over). Options are changed in memory only and put back.

var _nodes: Array[Node] = []
var _keep := {}


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	for k in _keep:
		UserOptions.set_v(k, _keep[k])
	_keep = {}


func _opt(key: String, v: Variant) -> void:
	if not _keep.has(key):
		_keep[key] = UserOptions.get_v(key)
	UserOptions.set_v(key, v)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func test_data_pill_text() -> String:
	var cruise := DataPill.text(108.4, 4512.0, 274.0, -120.0, 3800.0, false)
	if cruise != "108 kt  ·  4,510 ft  ·  274°":
		return "cruise: '%s' (no VS inside ±300 fpm, no height above 1,000 ft)" % cruise
	var final := DataPill.text(61.0, 2370.0, 4.0, -470.0, 620.0, false)
	if final != "61 kt  ·  2,370 ft  ·  004°  ·  −470 fpm  ·  620 ft AGL":
		return "final: '%s'" % final
	var ground := DataPill.text(0.0, 1840.0, 280.0, 0.0, 0.0, true)
	return "" if ground == "0 kt  ·  1,840 ft  ·  280°" else "on the ground no height: '%s'" % ground


func test_hud_styles_cycle_with_h_and_are_kept() -> String:
	_opt("flight_data_style", "Pill")
	_opt("seen_hud_tip", true)
	var h := Control.new()
	h.set_script(load("res://ui/hud.gd"))
	add_child(h)
	_nodes.append(h)
	if h.style != "Pill" or not h.pill.visible or h._bar.visible:
		return "the default is the pill"
	var seen := []
	for i in 3:
		h._unhandled_key_input(_key(KEY_H))
		seen.append([h.style, h.pill.visible, h._bar.visible, UserOptions.get_v("flight_data_style")])
	var want := [["Strip", false, true, "Strip"], ["Off", false, false, "Off"], ["Pill", true, false, "Pill"]]
	return "" if seen == want else "H: %s, want %s" % [seen, want]


func test_old_bar_off_carries_over() -> String:
	var cf := ConfigFile.new()
	cf.set_value("options", "hud_at_start", false)
	if UserOptions.read(cf).flight_data_style != "Off":
		return "a player who had the bar off at start gets no flight data"
	cf.set_value("options", "flight_data_style", "Strip")
	if UserOptions.read(cf).flight_data_style != "Strip":
		return "a choice made since is kept"
	return "" if UserOptions.read(null).flight_data_style == "Pill" and UserOptions.read(null).coaching_style == "Subtitles" else "defaults: pill, subtitles"


func test_cues_say_on_or_how_far() -> String:
	var g := {"label": "Airspeed", "target": 65.0, "tol": 5.0, "min": 40.0, "max": 90.0, "unit": "kt"}
	var on := CoachSubtitle.cue(g, 67.0)
	var slow := CoachSubtitle.cue(g, 57.0)
	var fast := CoachSubtitle.cue(g, 85.0)
	if on.text != "Airspeed on" or on.level != "ok":
		return "on: %s" % [on]
	if slow.text != "Airspeed 8 kt low" or slow.level != "warn":
		return "slow: %s" % [slow]
	if fast.text != "Airspeed 20 kt high" or fast.level != "bad":
		return "fast: %s" % [fast]
	var bank := CoachSubtitle.cue({"label": "Bank", "target": -20.0, "tol": 5.0, "min": -45.0, "max": 45.0, "unit": "°", "above": "more left", "below": "more right"}, -5.0)
	if bank.text != "Bank 15° more left":
		return "a gauge's own words: %s" % bank.text
	return "" if CoachSubtitle.step_dots(1, 4) == "● ▶ ○ ○" else "dots: " + CoachSubtitle.step_dots(1, 4)


## The subtitle sits at the top under the flight data in every view (screenshot review: above the 2D panel it covered the
## aircraft in the chase view), centred, and never on a 2D panel piece: one up there pushes it below.
func test_subtitle_sits_under_the_data_and_off_the_panel() -> String:
	var vs := Vector2(1920, 1080)
	var box := Vector2(600, 70)
	var low := [Rect2(0, 760, 600, 320), Rect2(1300, 700, 620, 380), Rect2(40, 20, 200, 120)]  # panel stacks, a mini map up left
	var p := CoachSubtitle.place_rect(vs, low, box)
	if p.y != CoachSubtitle.TOP or absf(p.x - (vs.x - box.x) * 0.5) > 0.5:
		return "centred at the top whatever is low or to the side: %s" % p
	var corner := [Rect2(1560, 40, 340, 340)]  # screenshot review: a mini map top right pushed it mid-screen
	var c := CoachSubtitle.place_rect(vs, corner, Vector2(1200, 70))
	if c.y != CoachSubtitle.TOP or Rect2(c, Vector2(1200, 70)).intersects(corner[0]):
		return "a piece in a top corner: still at the top, beside it: %s" % c
	var top_piece := [Rect2(600, 40, 700, 200)]  # a custom layout with a piece in the top centre
	var q := CoachSubtitle.place_rect(vs, top_piece, box)
	if Rect2(q, box).intersects(top_piece[0]) or q.y < 240.0:
		return "a piece up top pushes it below: %s" % q
	var small := Vector2(853, 480)  # 150 % text: the box fits beside the mini map, so it stays up there and off the aircraft
	var sub := CoachSubtitle.new()
	add_child(sub)
	_nodes.append(sub)
	var dial := DialView.new()
	sub.set_dial(dial)
	dial._region = Rect2(0, 0, 190, 190)
	dial.visible = true
	sub.show_step(0, TrainingLogic.find("dials").steps)
	sub.place(small, [Rect2(696, 13, 154, 154)])
	return "" if sub._box.position.y == CoachSubtitle.TOP else "150 %% text: at the top, got y %.0f, %.0f wide" % [sub._box.position.y, sub._box.size.x]


## C8: things that appear fade in (and rise into place outside a container); Reduce motion shows them at once.
func test_motion_and_reduce_motion() -> String:
	var c := Control.new()
	add_child(c)
	_nodes.append(c)
	c.position = Vector2(100, 100)
	_opt("reduce_motion", false)
	var t := Motion.appear(c)
	if t == null or c.modulate.a != 0.0 or c.position.y != 100.0 + Motion.SLIDE:
		return "with motion: a fade from 0 and a rise of %.0f units" % Motion.SLIDE
	t.kill()
	c.position = Vector2(100, 100)
	_opt("reduce_motion", true)
	if Motion.appear(c) != null or c.modulate.a != 1.0 or c.position.y != 100.0:
		return "Reduce motion: shown at once, in place"
	return ""


## Notifications keep their colours and add a symbol to cautions and warnings (colour is never the only sign).
func test_cautions_carry_a_symbol() -> String:
	var n := Notifications.new()
	add_child(n)
	_nodes.append(n)
	n.post("Carb ice", "", Notifications.CAUTION)
	n.post("Flaps 20", "", Notifications.INFO)
	var marks: Array = n._cards.map(func(c): return (c.panel as Control).find_children("*", "Label", true, false).any(func(l): return l.text == "▲"))
	return "" if marks == [true, false] else "a triangle on the caution only: %s" % [marks]


## The coach's calls came up as notifications under the subtitle's box, where nobody could read them.
func test_the_coachs_calls_show_in_the_subtitle() -> String:
	_opt("coaching_style", "Subtitles")
	var hud := TrainingHud.new()
	add_child(hud)
	_nodes.append(hud)
	hud.setup(TrainingLogic.find("turns"), "full")
	hud.show_step(0)
	var reason: String = hud._sub.why.text
	if reason == "" or not hud.say("Too much bank", true) or hud._sub.why.text != "▲  Too much bank":
		return "a call takes the second line: '%s'" % hud._sub.why.text
	hud.show_step(1)
	if hud._sub.why.text != "▲  Too much bank":
		return "and stays for its time when the step changes"
	hud._sub.pass_time(5.1)
	if hud._sub.why.text != str(hud._lesson.steps[1].why):
		return "then the reason is back: '%s'" % hud._sub.why.text
	var old := TrainingHud.new()
	add_child(old)
	_nodes.append(old)
	old.setup(TrainingLogic.find("landing"), "full")
	old.show_step(0)
	old.say("Slow", true)
	if not old._sub.why.visible:
		return "also in a lesson without reasons"
	old._sub.pass_time(5.1)
	if old._sub.why.visible:
		return "where the second line goes again"
	old._unhandled_key_input(_key(KEY_F4))
	return "" if not old.say("Slow", true) else "with the card up it is a notification, as before"


func test_lesson_uses_subtitles_and_f4_shows_the_card() -> String:
	_opt("coaching_style", "Subtitles")
	var hud := TrainingHud.new()
	add_child(hud)
	_nodes.append(hud)
	var lesson := TrainingLogic.find("landing")
	hud.setup(lesson, "full")
	hud.show_step(1)
	if hud._card.visible or not hud._sub.visible or hud._sub.line.text != str(lesson.steps[1].text):
		return "subtitles: the card hidden, the step's instruction shown"
	hud._unhandled_key_input(_key(KEY_F4))
	if not hud._card.visible or hud._sub.visible:
		return "F4 shows the full card instead"
	hud._unhandled_key_input(_key(KEY_F4))
	hud.show_result({"stars": 1, "items": []}, false)
	if hud._card.visible or hud._sub.visible:
		return "a result card hides the coaching"
	hud.reset()
	if hud._card.visible or not hud._sub.visible:
		return "Try again brings the subtitle back"
	var ch := ChallengeHud.new()
	add_child(ch)
	_nodes.append(ch)
	ch.setup(ChallengeCatalog.find("spot_juhu"), "off")
	ch._unhandled_key_input(_key(KEY_F4))
	return "" if not ch._card.visible and not ch._sub.visible else "a challenge shows no coaching, F4 included"
