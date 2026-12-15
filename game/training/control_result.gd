class_name ControlResult
extends RefCounted
## The result of the controls lesson in the shared result band (ui/result_band.gd): a button per control with how each of its
## actions went ("✓ Nose up", "Nose down, 2 tries", "○ Swing left"), which repeats just that check, and one thing to try next.
## With checks left it says so and leads back to the lesson. Static builders.


## `acts`: {repeat: Callable(id), next, again, menu: Callable}; `stars` 0 while checks are left.
static func build(checks: ControlChecks, title: String, stars: int, has_next: bool, acts: Dictionary) -> ResultBand:
	var left := checks.controls.size() - checks.checked_count()
	var band := ResultBand.new(ScenicTheme.OK if left == 0 else ScenicTheme.ACCENT)
	band.eyebrow("Lesson complete" if left == 0 else "Not finished yet")
	band.headline(title, 40)
	if left == 0:
		var s := ResultBand.line(band.left, "★".repeat(stars) + "☆".repeat(3 - stars) + "   %d of 3 stars" % stars, 18)
		s.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	else:
		ResultBand.line(band.left, "%d of %d checks done" % [checks.checked_count(), checks.controls.size()], 17, ScenicTheme.DIM)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	band.middle.add_child(grid)
	for c in checks.controls:
		grid.add_child(_tile(checks, c, acts.repeat))
	ResultBand.line(band.middle, next_line(checks), ScenicTheme.SIZE_BODY)
	var items := []
	if left > 0:
		items = [["Carry on", acts.again], ["Menu", acts.menu, "link"]]
	elif has_next:
		items = [["Next lesson ▶", acts.next], ["Practise again", acts.again], ["Menu", acts.menu, "link"]]
	else:
		items = [["Practise again", acts.again], ["Menu", acts.menu, "link"]]
	band.set_actions(items, 0)
	return band


static func next_line(checks: ControlChecks) -> String:
	var left := checks.controls.size() - checks.checked_count()
	if left > 0:
		return "%d check%s to go. Select a control to do its check." % [left, "" if left == 1 else "s"]
	var w := checks.weakest()
	if w.is_empty():
		return "Every action right first time. Try the next lesson without looking at the keys."
	return "Next time: %s took you longer. Select %s to repeat just that check." % [str(w[1].say).to_lower(), w[0].short]


## One action's line: [text, colour].
static func part_line(p: Dictionary, r: Dictionary) -> Array:
	if not bool(r.get("ok", false)):
		return ["○ %s" % p.say, ScenicTheme.DIM]
	if ControlChecks.first_time(r):
		return ["✓ %s" % p.say, ScenicTheme.OK]
	return ["%s, %s" % [p.say, ControlChecks.how(r)], ScenicTheme.WARN]


static func _tile(checks: ControlChecks, c: Dictionary, repeat: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "Check the %s" % c.short
	for st in [["normal", 0.06], ["hover", 0.14], ["pressed", 0.2]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, st[1])
		s.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
		b.add_theme_stylebox_override(st[0], s)
	b.add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	b.pressed.connect(func(): repeat.call(c.id))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	v.position = Vector2(12, 8)
	b.add_child(v)
	var lines := [[str(c.short).capitalize(), ScenicTheme.TEXT]]
	for p in c.parts:
		lines.append(part_line(p, checks.results.get(c.id, {}).get(int(p.dir), {})))
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i][0]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ScenicTheme.use_font(l, "medium" if i == 0 else "regular", ScenicTheme.SIZE_BODY if i == 0 else ScenicTheme.SIZE_HINT)
		l.add_theme_color_override("font_color", lines[i][1])
		v.add_child(l)
	var fit := func(): b.custom_minimum_size = v.get_combined_minimum_size() + Vector2(24, 16)
	v.minimum_size_changed.connect(fit)  # a Button does not lay out children; the labels know their size in the tree
	fit.call()
	return b
