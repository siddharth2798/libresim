class_name ChallengeScoreList
extends VBoxContainer
## "TO SCORE WELL" on the Challenges page's briefing (challenges_page.gd): one short goal line (the goal's first sentence:
## the 3°, the bar, the red line that the labels do not say), then the scored items as a numbered list (the grade labels of
## the chosen aircraft's version, ChallengeBrief.score_items).

var goal_line: Label
var rows: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 8)
	add_child(LessonMapPage.heading("To score well"))
	goal_line = LessonMapPage.note("")
	add_child(goal_line)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)


func show_items(goal: String, items: Array) -> void:
	goal_line.text = goal
	goal_line.visible = goal != ""
	for n in rows.get_children():
		rows.remove_child(n)
		n.queue_free()
	for i in items.size():
		rows.add_child(_row(i + 1, str(items[i])))


## The item texts in order (tests).
func items() -> Array:
	return rows.get_children().map(func(r): return (r.get_child(1) as Label).text)


static func _row(n: int, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var num := Label.new()
	num.text = str(n)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.custom_minimum_size = Vector2(22, 22)
	num.size_flags_vertical = SIZE_SHRINK_BEGIN
	num.add_theme_color_override("font_color", ScenicTheme.ACCENT)
	ScenicTheme.use_font(num, "bold", 11)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = ScenicTheme.ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(999)
	num.add_theme_stylebox_override("normal", sb)
	row.add_child(num)
	var l := LessonMapPage.wrapped(row, text)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return row
