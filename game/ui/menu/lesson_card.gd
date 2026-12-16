class_name LessonCard
extends Button
## One lesson of the Training page's list: its number and title, and under it the stars you earned (amber) or
## "not flown yet" with the time. A toggle Button (the page puts the cards in one ButtonGroup). The two lines are
## Labels laid over the button (a Button does not lay out children), so the card has a fixed height.

var _stars := Label.new()
var _rest := Label.new()
var _chip: HBoxContainer  # a challenge's rank chip (set_standing)
var chip_text := ""  # what the chip says (tests)


func setup(index: int, lesson: Dictionary, stars: int) -> LessonCard:
	custom_minimum_size = Vector2(0, 60)
	PageStyles.card_item(self, 14.0, 8.0)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 14.0
	col.offset_right = -10.0
	col.offset_top = 6.0
	col.offset_bottom = -6.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var title := Label.new()
	title.text = "%d   %s" % [index + 1, lesson.title]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.use_font(title, "semibold", 18)
	col.add_child(title)
	var sub := HBoxContainer.new()
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_theme_constant_override("separation", 6)
	col.add_child(sub)
	var pad := Control.new()  # under the title, past the number
	pad.custom_minimum_size = Vector2(26, 0)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_child(pad)
	for l in [_stars, _rest]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", MenuTheme.SIZE_NOTE)
		sub.add_child(l)
	_rest.add_theme_color_override("font_color", MenuTheme.DIM)
	set_stars(stars, int(lesson.get("minutes", 5)))
	return self


func set_stars(stars: int, minutes: int) -> void:
	_stars.text = PageStyles.stars_text(stars)
	_stars.add_theme_color_override("font_color", MenuTheme.WARN if stars > 0 else MenuTheme.DIM)
	_rest.text = "·  about %d min" % minutes


## A challenge's card: the stars, the pilot's best ("best 912", or the minutes when not flown) and, at the right, a chip with the
## rank among the pilots ("2nd of 3", green when first) or how many scores there are ("No scores yet"). `tile` is
## Leaderboard.tile() ({} = the pilot has not flown it), `count` the scores of everybody in this aircraft. `needs`: the
## scenery region it starts in when that is not installed; the chip then says so instead.
func set_standing(tile: Dictionary, count: int, minutes: int, needs := "") -> void:
	set_stars(int(tile.get("stars", 0)), minutes)
	if not tile.is_empty():
		_rest.text = "·  best %d" % int(tile.best)
	if _chip == null:
		_chip = HBoxContainer.new()
		_chip.set_anchors_preset(Control.PRESET_FULL_RECT)
		_chip.offset_right = -12.0
		_chip.alignment = BoxContainer.ALIGNMENT_END
		_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_chip)
	for c in _chip.get_children():
		_chip.remove_child(c)
		c.free()
	var first := needs == "" and not tile.is_empty() and int(tile.rank) == 1
	var text := Leaderboard.rank_text(int(tile.rank), int(tile.of)) if not tile.is_empty() else ("No scores yet" if count == 0 else "%d score%s" % [count, "" if count == 1 else "s"])
	if needs != "":
		text = "Needs " + needs
	var p := LessonMapPage.chip(text)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := p.get_child(0) as Label
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if first:
		var sb := p.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		sb.bg_color = Color(MenuTheme.OK, 0.2)
		p.add_theme_stylebox_override("panel", sb)
		l.add_theme_color_override("font_color", MenuTheme.OK)
	_chip.add_child(p)
	chip_text = text
