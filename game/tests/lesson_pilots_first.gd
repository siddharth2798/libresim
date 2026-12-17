extends RefCounted
## A beginner at the keyboard for lessons 2 to 4 (dials, level, turns), for tests/landing_probe.gd: unlike the other scripted pilots
## it presses keys, through input/keyboard_controls.gd (Props input/held/<action>, what a joystick button sets), in short presses
## with a look at the dials only a few times a second. Reads a New idea card for 2 s, answers the dial check.
##   --pilot=good | clumsy (looks half as often, presses nearly twice as long, lets go when the coach calls a big swing, answers wrong first) |
##   idle (touches nothing)

const PITCH := ["pitch_down", "pitch_up"]
const ROLL := ["roll_left", "roll_right"]
const POWER := ["throttle_down", "throttle_up"]
const TRIM := ["trim_down", "trim_up"]
const PAIRS := [PITCH, ROLL, POWER, TRIM]


## `p`: the probe (tests/landing_probe.gd) or a test's stand-in for it (tests/first_lesson_rig.gd).
static func tick(p: Object, dt: float) -> void:
	var st: Dictionary = p.st
	var kind := str(p.args.get("pilot", "good"))
	var clumsy := kind == "clumsy"
	if not st.has("press"):
		st.press = {}
		st.look_t = 0.0
		st.card_t = 0.0
	if p.pl.active:  # the probe hands over a moment after its first ticks: the keyboard flies
		p.pl.active = false
		p.f.get_node("Controls").set_process(true)
	for a in st.press.keys():  # let go of what has been held long enough
		st.press[a] -= dt
		if st.press[a] <= 0.0:
			Props.set_v("input/held/" + a, false)
			st.press.erase(a)
	if kind == "idle":
		return
	var g: LessonGuide = p.ts.guide
	if g.card != null:
		_read(g, st, clumsy, dt)
		return
	st.look_t -= dt
	if st.look_t > 0.0 or p.ts.run.done:
		return
	st.look_t = 0.9 if clumsy else 0.5
	var s: Dictionary = p.ts._snapshot()
	if clumsy and (absf(float(s.pitch)) > 17.0 or (absf(float(s.pitch)) > 8.0 and absf(float(s.vs)) > 600.0 and int(p.ts.run.step) not in _swings())):  # "Let go"
		st.look_t = 3.0
		return
	var run: Dictionary = p.ts.run
	var d := func(m: String) -> float: return TrainingLogic.value(s, run.s0, "d_" + m)
	if st.get("step", -1) != run.step:  # a new step: what it starts from
		st.step = run.step
		st.alt = s.alt
		st.step_t = p.t
	match [Session.training, int(run.step)]:
		["dials", 0], ["dials", 1], ["dials", 3]: _pitch(st, s, 8.0, clumsy)
		["dials", 2]: _pitch(st, s, -5.0, clumsy)
		["dials", 5]: _bank(st, s, -20.0, clumsy)
		["level", 0]: _pitch(st, s, 7.0, clumsy)
		["level", 3]:
			_height(st, s, st.alt, clumsy)
			_rpm(st, s, 2300.0)
		["level", 4]: _trim(p, s)
		["turns", 0]: _bank(st, s, -25.0, clumsy)
		["turns", 1]:
			_bank(st, s, -25.0, clumsy)
			_height(st, s, st.alt, clumsy, 1.5)
		["turns", 3]:
			_press(st, "throttle_up", 0.5)
			_bank(st, s, 0.0, clumsy)
			_pitch(st, s, clampf(8.0 + 0.4 * (s.ias - 74.0), 1.0, 13.0), clumsy)
		["turns", 5]:
			_rpm(st, s, 1900.0)
			_bank(st, s, 0.0, clumsy)
			_pitch(st, s, clampf(-1.5 - 0.004 * (s.vs + 500.0), -6.0, 4.0), clumsy)
		["turns", 4], ["turns", 6]:
			_rpm(st, s, 2300.0)
			_bank(st, s, 0.0, clumsy)
			_height(st, s, st.alt, clumsy)
		["turns", 7]:
			var left: float = 90.0 - d.call("hdg")
			_bank(st, s, clampf(left * 1.2, -25.0, 25.0) if absf(left) > 6.0 else 0.0, clumsy)
			_height(st, s, st.alt, clumsy, 1.5)
		_:
			_bank(st, s, 0.0, clumsy)
			_height(st, s, st.alt, clumsy)


## The steps that want the nose away from level: only the call for a big swing counts there.
static func _swings() -> Array:
	return {"dials": [0, 1, 2, 3], "level": [0], "turns": [3, 5]}.get(Session.training, [])


static func _read(g: LessonGuide, st: Dictionary, clumsy: bool, dt: float) -> void:
	st.card_t += dt
	if st.card_t < 2.0:
		return
	st.card_t = 0.0
	if g.card is IdeaCard:
		g.card.got_it.emit()
	elif g.card is DialQuiz:
		var q: DialQuiz = g.card
		if clumsy and not q._missed and q.at == 0:
			q.answer("tc")
		else:
			q.answer(str(q.data.ask[q.at].a))


static func _press(st: Dictionary, action: String, secs: float) -> void:
	for pair in PAIRS:
		if action in pair:
			for a in pair:  # one finger: not both ways at once
				if a != action and st.press.has(a):
					Props.set_v("input/held/" + a, false)
					st.press.erase(a)
	Props.set_v("input/held/" + action, true)
	st.press[action] = secs


static func _toward(st: Dictionary, pair: Array, err: float, dead: float, gain: float, most: float, clumsy: bool) -> void:
	if absf(err) > dead:
		_press(st, pair[1] if err > 0.0 else pair[0], clampf(absf(err) * gain, 0.05, most) * (1.7 if clumsy else 1.0))


static func _pitch(st: Dictionary, s: Dictionary, want: float, clumsy: bool) -> void:
	_toward(st, PITCH, want - float(s.pitch), 1.2, 0.035, 0.28, clumsy)


static func _bank(st: Dictionary, s: Dictionary, want: float, clumsy: bool) -> void:
	_toward(st, ROLL, want - float(s.bank), 4.0, 0.024, 0.35, clumsy)


## The nose for a height: a person looks at the climb needle and the long hand.
static func _height(st: Dictionary, s: Dictionary, alt: float, clumsy: bool, more := 0.0) -> void:
	_pitch(st, s, clampf(1.5 + more + 0.02 * (alt - float(s.alt)) - 0.004 * float(s.vs), -5.0, 7.0), clumsy)


static func _rpm(st: Dictionary, s: Dictionary, want: float) -> void:
	_toward(st, POWER, want - float(s.rpm), 40.0, 0.0012, 0.44, false)


## Hands off the yoke; a short tap of trim, then a wait.
static func _trim(p: Object, s: Dictionary) -> void:
	_bank(p.st, s, 0.0, false)
	if p.t - float(p.st.get("trim_t", -9.0)) < 3.0 or absf(float(s.vs)) < 80.0:
		return
	p.st.trim_t = p.t
	_press(p.st, "trim_down" if float(s.vs) > 0.0 else "trim_up", clampf(absf(float(s.vs)) * 0.0004, 0.05, 0.4))
