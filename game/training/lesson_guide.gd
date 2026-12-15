class_name LessonGuide
extends Node
## What the first lessons need beside the coach's line (training_session.gd owns one per lesson; a lesson whose steps have none of
## these keys is as it always was):
##   look   a panel item ("asi"): a ring round that dial (look_marker.gd) and a live copy beside the words (Full guidance)
##   why    the reason, a second line under the instruction (not at Minimal); the step's hint takes its place after STUCK_S
##   idea   {title, text}: a New idea card before the step, with the flight held while it is read (Full guidance; idea_card.gd)
##   quiz   a dial check, with the flight held, at every help level (dial_quiz.gd); metric "quiz" = 1 once it is done and the
##          recorded number quiz_pct = % right the first time
## Key names: "{pitch_up}" in the texts is the pilot's own key (key_text.gd), also after a rebind in the middle of a lesson.
## Holding is FdmNode.paused, as in the pause screen, which may open and close over a card; Props ui/lesson_hold tells the
## keyboard controls that held keys count for nothing meanwhile.

const HOLD := "ui/lesson_hold"
const SETTLE_S := 0.8  # s of flight before the first card: the dials have read the air by then, and hold their reading
const STUCK_S := 25.0  # s in one step before its hint takes the place of the reason
const TEXTS := ["text", "hint", "why", "say", "tip", "title"]

var session: TrainingSession
var hud: TrainingHud
var marker: LookMarker
var card: Control  # the open IdeaCard or DialQuiz, null = flying
var _next: Control  # a card about to open
var _raw: Dictionary  # the lesson with its {action} names
var _model: AircraftModel
var _overlay: Control
var _step := -1
var _hinted := false
var _rev := 0
var _tick := TickRate.new(30.0)


static func attach(s: TrainingSession, h: TrainingHud, raw: Dictionary) -> LessonGuide:
	var g := LessonGuide.new()
	g.name = "Guide"
	g.session = s
	g.hud = h
	g._raw = raw
	g._rev = int(Props.get_v("input/bindings_rev", 0))
	var flight := s.get_parent()
	g._model = flight.get_node_or_null("Aircraft") as AircraftModel
	g._overlay = flight.get_node_or_null("UI/Panel") as Control
	g.marker = LookMarker.new(g._model, g._overlay)
	h.add_child(g.marker)
	h.set_dial(DialView.new(g._model, g._overlay))
	s.add_child(g)
	return g


## `lesson` with the pilot's keys in its texts (a copy). Only texts that name an action change: {step} and {n} of an abort
## reason stay.
static func with_keys(lesson: Dictionary, table := {}) -> Dictionary:
	var t: Dictionary = table if not table.is_empty() else KeyBindings.load_from()
	return _fill(lesson.duplicate(true), t)


static func _fill(v: Variant, table: Dictionary) -> Variant:
	if v is Dictionary:
		for k in v:
			if v[k] is String and k in TEXTS:
				v[k] = KeyText.fill(v[k], table, "[%s]")
			elif v[k] is Dictionary or v[k] is Array:
				_fill(v[k], table)
	elif v is Array:
		for x in v:
			if x is Dictionary or x is Array:
				_fill(x, table)
	return v


func holding() -> bool:
	return card != null or _next != null


## Step `i` begins (or begins again).
func enter(i: int) -> void:
	_close()
	_step = i
	_hinted = false
	if i == 0:
		session._shot.quiz = 0.0
	var st: Dictionary = session.run.lesson.steps[i]
	var full := Session.assist == "full"
	var look := str(st.get("look", "")) if full else ""
	marker.point_at(look)
	hud.show_look(look)
	if st.has("quiz"):
		var q := DialQuiz.new(st.quiz, DialView.new(_model, _overlay))
		q.finished.connect(_quiz_done)
		_queue(q)
	elif full and st.has("idea"):
		var c := IdeaCard.new(st.idea, DialView.new(_model, _overlay))
		c.got_it.connect(_release)
		_queue(c)


func _queue(c: Control) -> void:
	_next = c
	hud.set_held(true)
	if session.run.t >= SETTLE_S:
		_open()


func _open() -> void:
	card = _next
	_next = null
	hud.add_child(card)
	card.show_dials(_look())
	_place()
	_hold(true)


func _look() -> String:
	return str(session.run.lesson.steps[_step].get("look", ""))


func _place() -> void:
	card.place(hud.get_viewport_rect().size)


func _hold(on: bool) -> void:
	Props.set_v(HOLD, on)
	if on or not Props.get_b("ui/pause_open"):
		session.fdm_node.paused = on


## The card is read, or the check done: fly on.
func _release() -> void:
	if card == null:
		return
	_close()
	session._speak(str(session.run.lesson.steps[_step].text))


func _close() -> void:
	if not holding():
		return
	hud.set_held(false)
	if _next != null:
		_next.free()
		_next = null
	if card != null:
		card.queue_free()
		card = null
		_hold(false)


func _quiz_done(pct: float) -> void:
	session.run.rec["quiz_pct"] = pct
	session._shot.quiz = 1.0
	_close()


func _process(dt: float) -> void:
	if _tick.step(dt) <= 0.0:
		return
	if marker.look != "" and not hud._sub.dial.visible:
		hud.show_look(marker.look)  # the cockpit has been built since the step began
	if session.run.is_empty() or session.run.done:
		if marker.look != "":
			marker.point_at("")
		_close()
		return
	if _next != null and session.run.t >= SETTLE_S:
		_open()
	elif card != null:
		if not Props.get_b("ui/pause_open"):
			session.fdm_node.paused = true  # the pause screen lets go of the flight when it closes
		_place()
	elif not _hinted and session.run.step_t > STUCK_S:
		_hinted = true
		hud.show_hint(session.run.step)
	var rev := int(Props.get_v("input/bindings_rev", 0))
	if rev != _rev:
		_rev = rev
		session.use_lesson(with_keys(_raw))


func _input(e: InputEvent) -> void:
	if card == null or not card.is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo or Props.get_b("ui/pause_open"):
		return
	if get_viewport().gui_get_focus_owner() == null and card.key(e.keycode):
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _next != null:
		_next.free()
		_next = null
	Props.set_v(HOLD, false)
