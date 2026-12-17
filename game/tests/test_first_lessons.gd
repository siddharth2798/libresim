extends Node
## Lessons 2 to 4 (The dials, Straight and level, Turns, climbs and descents): their data, and what they need of the guide
## (training/lesson_guide.gd): the pilot's own keys in the texts, New idea cards and the dial check that hold the flight, the ring
## and the live dial, the hint when a step takes long. Flown by a scripted beginner in test_first_lessons_flown.gd.

const IDS := ["dials", "level", "turns"]
const DT := 1.0 / 60.0

var _rig: FirstLessonRig


func teardown() -> void:
	if _rig != null:
		_rig.end()
		_rig = null


func _start(id: String, assist := "full") -> void:
	_rig = FirstLessonRig.new()
	_rig.begin(self, id, assist)


func _texts(v: Variant, out: Array) -> Array:
	if v is Dictionary:
		for k in v:
			if v[k] is String and k in LessonGuide.TEXTS:
				out.append(v[k])
			else:
				_texts(v[k], out)
	elif v is Array:
		for x in v:
			_texts(x, out)
	return out


# ---- the data -----------------------------------------------------------------------------------

func test_the_course_starts_with_them_in_order() -> String:
	var ids := TrainingLogic.lessons_for("c172").map(func(l): return l.id)
	return "" if ids == ["controls", "dials", "level", "turns", "cruise", "takeoff", "landing"] else "order: %s" % [ids]


func test_texts_name_actions_not_keys() -> String:
	var keys := KeyBindings.load_from()
	var typed := RegEx.create_from_string("[↑↓←→]|PgUp|PgDn|Home|\\bEnd\\b|Shift\\+")
	for id in IDS:
		for t in _texts(TrainingLogic.find(id), []):
			if typed.search(t) != null:
				return "%s: a typed-in key name: '%s'" % [id, t]
			for a in KeyText.actions(t):
				if not keys.has(a):
					return "%s: no such action {%s}" % [id, a]
	return ""


func test_steps_point_at_dials_the_cessna_has() -> String:
	var rects := InstrumentPanel.rects_of(InstrumentPanel.normalize(AircraftDef.load_def("c172").json("panel")))
	for id in IDS:
		var l := TrainingLogic.find(id)
		for st in l.steps:
			if st.has("quiz"):
				for ask in st.quiz.ask:
					if not ask.a in st.quiz.items or str(st.quiz.names.get(ask.a, "")) == "":
						return "the check asks for a dial it does not show or name: %s" % ask.a
				if st.quiz.items.any(func(n): return not rects.has(n) or not st.quiz.names.has(n)):
					return "every dial in the check is on the panel and has a name"
				continue
			if not rects.has(st.get("look", "")) or str(st.get("why", "")) == "" or str(st.get("hint", "")) == "":
				return "%s '%s': a dial to look at, a reason and a hint" % [id, st.title]
			if st.text.length() > 130 or st.why.length() > 110:
				return "%s '%s': short enough to read while flying" % [id, st.title]
		for r in l.abort:
			if int(r.steps[1]) != l.steps.size() - 1:
				return "%s: the low and on-the-ground rules cover every step" % id
	return ""


func test_keys_are_filled_in_and_abort_placeholders_stay() -> String:
	var keys := KeyBindings.load_from().duplicate(true)
	keys.pitch_up = [KeyBindings.spec(KEY_M)]
	var l := LessonGuide.with_keys({"abort": [{"reason": "During step {n}, {step}."}], "steps": [{"text": "Tap {pitch_up}.", "warn": [{"say": "Tap {pitch_up}"}]}]}, keys)
	if l.steps[0].text != "Tap [M]." or l.steps[0].warn[0].say != "Tap [M]" or l.abort[0].reason != "During step {n}, {step}.":
		return "filled: %s" % l
	return "" if KeyText.fill("{n} {step} {pitch_up}", keys) == "{n} {step} M" else "a {word} that is no action stays"


# ---- cards that hold the flight -----------------------------------------------------------------

func test_an_idea_holds_the_flight_until_it_is_read() -> String:
	_start("dials")
	var g := _rig.ts.guide
	if g.card != null or not g.holding() or _rig.fdm.paused:
		return "not on the first frame: the dials have read nothing yet"
	_rig.fly(1.2)
	if not g.card is IdeaCard or not _rig.fdm.paused or _rig.ts._hud._sub.visible or not g.card.dial.visible:
		return "then the card, alone, with its dial and with the flight held"
	var alt := Props.get_f("fdm/alt_m")
	_rig.fly(2.0)
	if _rig.ts.run.step != 0 or Props.get_f("fdm/alt_m") != alt:
		return "nothing moves while it is read"
	_rig.fdm.paused = false  # what closing the pause screen does
	_rig.fly(0.1)
	if not _rig.fdm.paused:
		return "the pause screen closed over a card: still held"
	if not g.card.key(KEY_ENTER) or g.card != null or _rig.fdm.paused or Props.get_b(LessonGuide.HOLD) or not _rig.ts._hud._sub.visible:
		return "Enter: the flight goes on and the step's words show"
	_rig.ts.restart()
	_rig.fly(1.2)
	return "" if g.card is IdeaCard and _rig.ts.run.step == 0 else "a restart begins with the card again"


func test_held_keys_do_nothing_while_a_card_is_open() -> String:
	_start("dials")
	_rig.fly(1.2)
	Props.set_v("input/held/throttle_up", true)
	var before := Props.get_f("controls/throttle")
	_rig.fly(0.5)
	if Props.get_f("controls/throttle") != before:
		return "a key held over the card must not move the throttle"
	_rig.ts.guide.card.got_it.emit()
	_rig.fly(0.5)
	Props.erase("input/held/throttle_up")
	return "" if Props.get_f("controls/throttle") > before else "after it the key works"


func test_help_levels() -> String:
	_start("dials", "light")
	_rig.fly(1.2)
	var sub := _rig.ts._hud._sub
	if _rig.ts.guide.holding() or _rig.ts.guide.marker.look != "" or sub.dial.visible or not sub.why.visible:
		return "Hints only: the reason, no cards, no ring and no dial"
	_rig.end()
	_start("dials", "off")
	_rig.fly(1.2)
	sub = _rig.ts._hud._sub
	if _rig.ts.guide.holding() or sub.why.visible:
		return "Minimal: the instruction only"
	_rig.ts.run.step = 7
	_rig.ts._enter_step(7)
	return "" if _rig.ts.guide.card is DialQuiz else "the check is part of the lesson at every level"


func test_the_hint_comes_when_a_step_takes_long() -> String:
	_start("level")
	var st: Dictionary = _rig.ts._lesson.steps[0]
	var sub := _rig.ts._hud._sub
	_rig.fly(0.5)
	if not sub.dial.visible or _rig.ts.guide.marker.look != "ai":
		return "Full guidance: the dial beside the words, and the ring"
	if sub.why.text != str(st.why) or sub.line.text.contains("{"):
		return "first the reason, keys filled in: '%s'" % sub.line.text
	_rig.ts.run.step_t = LessonGuide.STUCK_S + 1.0
	_rig.fly(0.1)
	return "" if sub.why.text == str(st.hint) else "then the hint: '%s'" % sub.why.text


func test_a_changed_key_shows_at_once() -> String:
	_start("level")
	_rig.fly(0.3)
	_rig.ts.guide._raw = {"title": "L", "steps": [{"title": "S", "text": "New {pitch_up}", "done": [["ias", ">=", 999]]}]}
	Props.set_v("input/bindings_rev", int(Props.get_v("input/bindings_rev", 0)) + 1)
	_rig.fly(0.1)
	return "" if _rig.ts._hud._sub.line.text == "New [%s]" % KeyText.of("pitch_up") else "'%s'" % _rig.ts._hud._sub.line.text


func test_the_dial_check() -> String:
	_start("dials")
	_rig.fly(1.2)
	_rig.ts.run.step = 7
	_rig.ts._enter_step(7)
	var q: DialQuiz = _rig.ts.guide.card
	if not q.dial.visible or q.dial.item_at(q.dial.rect_of("vsi").get_center()) != "vsi":
		return "the dials are there to click"
	if not _rig.fdm.paused or not q.question.text.contains("how fast you fly"):
		return "the flight is held and the first question is up"
	q.answer("alt")
	if q.at != 0 or not q.reply.text.contains("how high you are"):
		return "a wrong dial says what it shows: '%s'" % q.reply.text
	for i in q.data.ask.size():
		if not q.key((KEY_1 + q.data.items.find(q.data.ask[q.at].a)) as Key) or not q.reply.text.begins_with("✓"):
			return "question %d: the number of the right dial" % (i + 1)
		q.answer("tc")  # ignored while the answer shows
		q._process(DialQuiz.ANSWER_S + 0.1)
	_rig.fly(0.2)
	if _rig.fdm.paused or not _rig.ts.run.done or _rig.ts.result_kind != "complete":
		return "the last answer ends the lesson: %s" % _rig.ts.result_kind
	return "" if _rig.ts.run.rec.quiz_pct == 80.0 and _rig.ts.stars == 3 else "four of five right the first time: %s, %d stars" % [_rig.ts.run.rec.quiz_pct, _rig.ts.stars]


# ---- where things are ---------------------------------------------------------------------------

func test_dial_pictures_and_the_ring() -> String:
	_start("level")
	var v := DialView.new(_rig.model, null)
	add_child(v)
	v.show_items(["asi", "ai", "alt", "tc", "hi", "vsi"], 300.0)
	v.size = v.custom_minimum_size
	var bad := ""
	for n in v.items:
		if v.item_at(v.rect_of(n).get_center()) != n:
			bad = "a click on the middle of %s finds it: '%s'" % [n, v.item_at(v.rect_of(n).get_center())]
	v.show_items(["no_such_dial"], 300.0)
	if v.visible:
		bad = "a dial the aircraft does not have: no picture"
	v.free()
	if bad != "":
		return bad
	var piece := Control.new()
	add_child(piece)
	piece.position = Vector2(100, 50)
	piece.size = Vector2(300, 200)
	var pieces := [[piece, Rect2(0, 0, 600, 400)]]
	var on := LookMarker.on_panel(pieces, Rect2(200, 100, 190, 190))
	var off := LookMarker.on_panel(pieces, Rect2(580, 100, 190, 190))
	piece.free()
	if on != Rect2(200, 100, 95, 95) or off.has_area():
		return "the ring goes where the panel piece shows the dial: %s, %s" % [on, off]
	var c := _rig.model.cockpit.item_corners("asi")
	if c.size() != 4 or c[0].distance_to(c[2]) < 0.05 or c[0].distance_to(c[2]) > 0.2 or not _rig.model.cockpit.item_corners("pfd").is_empty():
		return "the real dial in the 3D cockpit is about 8 cm wide: %s" % [c]
	var cam := Camera3D.new()
	_rig.f.add_child(cam)
	cam.global_transform = _rig.model.global_transform.translated_local(_rig.model.cockpit.eye)
	var m := LookMarker.new(_rig.model, null)
	add_child(m)
	m.look = "asi"
	var asi := m.in_cockpit(cam)
	m.look = "alt"
	var alt := m.in_cockpit(cam)
	var later := m.process_priority
	m.free()
	if not asi.has_area() or asi.get_center().x >= alt.get_center().x or absf(asi.size.x / asi.size.y - 1.0) > 0.35:
		return "from the pilot's seat the speed is left of the height, and round: %s, %s" % [asi, alt]
	return "" if later > 11 else "looked up after the camera has moved, or the ring lags a frame of flight behind"


func test_cards_fit_small_windows() -> String:
	_start("dials")
	var ideas := []
	var quiz := {}
	for id in IDS:
		for st in _rig.ts.guide.with_keys(TrainingLogic.find(id)).steps:
			if st.has("idea"):
				ideas.append([st.idea, str(st.look)])
			if st.has("quiz"):
				quiz = st.quiz
	for vs: Vector2 in [Vector2(853, 480), Vector2(1280, 720), Vector2(1920, 1080)]:
		for it in ideas:
			var c := IdeaCard.new(it[0], DialView.new(_rig.model, null))
			c.show_dials(it[1])
			var bad := _fits(c, vs)
			if bad != "":
				return "'%s': %s" % [it[0].title, bad]
		var q := DialQuiz.new(quiz, DialView.new(_rig.model, null))
		q.show_dials("")
		var bad := _fits(q, vs)
		if bad != "":
			return "the dial check: %s" % bad
	return ""


func _fits(c: Control, vs: Vector2) -> String:
	add_child(c)
	for i in 4:  # wrapped labels know their height once they have their width
		c.place(vs)
		c.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		for l in c.find_children("*", "Label", true, false):
			(l as Label).get_line_count()
			(l as Label).update_minimum_size()
	c.place(vs)
	var ok := Rect2(Vector2.ZERO, vs).encloses(Rect2(c.position, c.size))
	var out := "" if ok else "%s does not fit %s" % [c.size, vs]
	c.free()
	return out
