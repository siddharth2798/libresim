extends Node
## The scenic home screen (UI plan C, phase C1: home_screen.gd, menu_word.gd, home_continue.gd, home_scrim.gd,
## start_screen.gd): text stays readable over the photo even with a white sky behind it, only the selected word is lit,
## the shade belongs to Home only, the top bar's Quit asks for a second press, and the words use the condensed face.
## Looks themselves are judged by windowed screenshots (tests/debug_home.tscn).

const Home := preload("res://ui/menu/home_screen.gd")
const Word := preload("res://ui/menu/menu_word.gd")
const SKY := Color(1, 1, 1)

var _nodes: Array[Node] = []
var _was_skip := false


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	Session.skip_menu = _was_skip


## What the eye sees behind text at this fraction of the screen width: the photo (white, the worst case), the base shade,
## then Home's left shade.
func _back(x: float) -> Color:
	var photo := ScenicTheme.over(HomeScrim.BASE, SKY)
	return ScenicTheme.over(Color(HomeScrim.SHADE, HomeScrim.alpha_at(x)), photo)


func test_text_over_the_photo_is_readable() -> String:
	# the words start about 7 % in, their line ends near 60 %, the hint sits under them
	var dim_word := ScenicTheme.over(Color(ScenicTheme.TEXT, Word.DIM_ALPHA), _back(0.25))
	var r_word := ScenicTheme.contrast(dim_word, _back(0.25))
	if r_word < 3.0:
		return "an unselected word (large text) is only %.2f:1 over a white sky" % r_word
	var r_desc := ScenicTheme.contrast(ScenicTheme.DIM, _back(0.6))
	if r_desc < 4.5:
		return "the selected word's line is only %.2f:1 at the end of its column" % r_desc
	var hint := ScenicTheme.over(Color(ScenicTheme.TEXT, 0.7), _back(0.5))
	var r_hint := ScenicTheme.contrast(hint, _back(0.5))
	if r_hint < 4.5:
		return "the key hint is only %.2f:1" % r_hint
	if HomeScrim.alpha_at(0.9) > 0.01:
		return "the right of the screen stays clear so the scenery shows"
	return ""


func test_only_the_focused_word_is_lit_and_it_has_a_bar_not_a_ring() -> String:
	var h: Control = Home.new()
	add_child(h)
	_nodes.append(h)
	h._words[1].grab_focus()
	var err := ""
	for i in 3:
		var w: Button = h._words[i]
		if w.lit() != (i == 1):
			err = "word %d lit is %s" % [i, w.lit()]
		elif (w._bar.modulate.a > 0.5) != (i == 1) or (w._desc.modulate.a > 0.5) != (i == 1):
			err = "the accent bar and the line show on the selected word only (word %d)" % i
		elif not w.get_theme_stylebox("focus") is StyleBoxEmpty:
			err = "the word draws no focus ring: the bar is its focus mark"
		elif w._title.get_theme_font("font") != ScenicTheme.condensed():
			err = "the words are set in Fira Sans Condensed"
	if err == "" and not h._words[1]._bar.color.is_equal_approx(ScenicTheme.ACCENT):
		err = "the bar is the scenic accent"
	return err


func test_description_keeps_its_width_so_nothing_moves() -> String:
	var w: Button = Word.new()
	w.setup("x", "Training", "short")
	var before := w.custom_minimum_size.x
	w.set_desc("a much longer line that would push things around if the column grew with its text")
	w._fit()
	var after := w.custom_minimum_size.x
	w.free()
	return "" if is_equal_approx(before, after) else "the word's width follows its line: %.0f -> %.0f" % [before, after]


## Saved flights, Controls and Options look like buttons (a fill, an outline and room around the text) without taking the one
## filled button's place, and they and the key hint start where the big words start, at every scale of the screen.
func test_the_buttons_under_the_words_look_like_buttons_and_line_up() -> String:
	var h: Control = Home.new()
	add_child(h)
	_nodes.append(h)
	for b in h._links:
		var s := b.get_theme_stylebox("normal") as StyleBoxFlat
		if s == null or s.bg_color.a < 0.05 or s.border_width_left < 1 or s.border_color.a < 0.1:
			return "%s needs a visible fill and outline" % b.text
		if s.get_margin(SIDE_LEFT) < 12.0 or s.get_margin(SIDE_RIGHT) < 12.0:
			return "%s needs room between its text and its edge" % b.text
		if ScenicTheme.is_filled(b):
			return "%s must stay quieter than the filled Fly again" % b.text
	for k in [Home.MIN_K, 0.67, 1.0, Home.MAX_K]:
		h._set_k(k)
		h.size = Vector2(1180, 620)
		h.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)  # lay out now, parents first
		var x: float = h._words[0]._title.global_position.x
		for c in [h._links[0], h._hint]:
			if absf(c.global_position.x - x) > 1.0:
				return "scale %.2f: '%s' starts at %.0f, the words at %.0f" % [k, c.text, c.global_position.x, x]
		for i in range(1, h._links.size()):
			var gap: float = h._links[i].get_global_rect().position.x - h._links[i - 1].get_global_rect().end.x
			if gap < 6.0:
				return "scale %.2f: only %.0f units between the buttons" % [k, gap]
	return ""


func _screen() -> Control:
	_was_skip = Session.skip_menu
	Session.skip_menu = false
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	add_child(s)
	s.dry_run = true
	_nodes.append(s)
	return s


func test_quit_asks_for_a_second_press() -> String:
	var s := _screen()
	var bar: HBoxContainer = s.top_bar
	var quit: Button = s._top_buttons[2]
	quit.pressed.emit()
	if s.quit_pressed != 0 or not bar.quit_armed or quit.text != bar.QUIT_AGAIN:
		return "the first press only asks (pressed %d, text '%s')" % [s.quit_pressed, quit.text]
	quit.pressed.emit()
	if s.quit_pressed != 1:
		return "the second press quits"
	bar.disarm_quit()
	return "" if quit.text == "Quit" and not bar.quit_armed else "after a while the link goes back to Quit"


func test_top_bar_links_are_quiet_and_the_shade_is_home_only() -> String:
	var s := _screen()
	for b in s._top_buttons:
		var n := (b as Button).get_theme_stylebox("normal") as StyleBoxFlat
		if n == null or n.bg_color.a > 0.01:
			return "%s should be a quiet text link (no fill until hovered)" % (b as Button).text
	if not s._scrim.visible or s._scrim.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return "Home shows its shade, and the shade never takes the mouse"
	s.go("options")
	if s._scrim.visible:
		return "other pages keep the plain shade"
	s.go("home")
	return "" if s._scrim.visible else "back home, the shade returns"
