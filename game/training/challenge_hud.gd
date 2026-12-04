class_name ChallengeHud
extends TrainingHud
## Challenge overlay: the lesson card becomes a goal card (title, clock, goal, current phase; no hints or gauges) and the
## result card shows the score out of 1000, the stars, each scored item and the best. The "not completed" and crash
## endings are the lesson ones (TrainingHud.show_incomplete / show_ended).

var _time := 0.0
var _step_idx := 0


func setup(lesson: Dictionary, _assist: String) -> void:
	super.setup(lesson, "off")


func set_time(t: float) -> void:
	if int(t) != int(_time):
		_time = t
		_title.text = _head()
	_time = t


func _head() -> String:
	return "CHALLENGE  ·  %s  ·  %d:%02d" % [str(_lesson.title).to_upper(), int(_time) / 60, int(_time) % 60]


func show_step(idx: int) -> void:
	super.show_step(idx)
	_step_idx = idx
	_title.text = _head()
	_instr.text = str(_lesson.get("goal", _lesson.get("summary", "")))
	_hint.text = str(_lesson.steps[idx].text)
	_hint.visible = _hint.text != ""


func reset() -> void:
	super.reset()
	_time = 0.0


## `s`: ChallengeScore.score() merged with save_best(): {total, stars, items, best, new_best, attempts}.
func show_score(s: Dictionary) -> void:
	var vb := _result_panel(GOOD)
	_title_label(vb, "%s complete" % _lesson.title)
	var total := Label.new()
	total.text = "%d" % int(s.total)
	total.add_theme_font_size_override("font_size", 52)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(total)
	var stars := Label.new()
	stars.text = "★".repeat(int(s.stars)) + "☆".repeat(3 - int(s.stars))
	stars.add_theme_font_size_override("font_size", 30)
	stars.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(stars)
	var best := Label.new()
	best.text = "New best!" if bool(s.get("new_best", false)) else "Best: %d" % int(s.get("best", 0))
	best.add_theme_color_override("font_color", GOOD if bool(s.get("new_best", false)) else DIM)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(best)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	vb.add_child(grid)
	for it in s.items:
		var a := Label.new()
		a.text = str(it.label)
		grid.add_child(a)
		var b := Label.new()
		b.text = "—" if is_nan(it.value) else ("%s %s" % [_num(float(it.value)), it.unit])
		b.add_theme_color_override("font_color", DIM)
		grid.add_child(b)
		var c := Label.new()
		var f := float(it.frac)
		c.text = "%d %%" % roundi(f * 100.0)
		c.add_theme_color_override("font_color", GOOD if f >= 0.95 else (WARN if f > 0.0 else BAD))
		grid.add_child(c)
	_buttons(vb, false)


static func _num(v: float) -> String:
	return "%.1f" % v if absf(v) < 10.0 else "%.0f" % v
