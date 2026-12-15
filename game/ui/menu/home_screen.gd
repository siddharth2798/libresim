extends VBoxContainer
## Start screen, first page (UI plan C, 4.1; docs/UI-PLAN-C.md): three large words on the left over the scenery, Free
## flight, Training and Challenges, the selected one lit with a line about it (progress, best score); Saved flights,
## Controls and Options as quiet links under them; and, bottom right, the Continue card with "Fly again" (the last
## Free-flight setup) and "Next lesson" (data and rules in home_shortcuts.gd), hidden when there is nothing to continue.
## Up / Down or 1 / 2 / 3 pick a word, Enter opens it, R and C use the shortcuts; the last choice is remembered
## (UserOptions start_mode) and focused next time. A pilot who is new to flying (PilotFlown) finds Training focused and "Start
## here: lesson 1" on the card until they have flown. Focus order (Tab): the words, the shortcuts shown, the links, the top bar.

signal choose(mode: String)  # "flight" | "training" | "challenges"
signal open_page(page: String)  # "saves" | "controls" | "options"
signal fly_again  # start the last Free-flight setup (start_screen runs the readiness check)
signal continue_lesson(id: String)  # start this lesson (the one after the last one flown)

const Word := preload("res://ui/menu/menu_word.gd")
const Continue := preload("res://ui/menu/home_continue.gd")
## [id, title, line beside it when there is no progress to show]
const MODES := [
	["flight", "Free flight", "Anywhere from Mumbai to Kochi"],
	["training", "Training", "Guided lessons, one step at a time"],
	["challenges", "Challenges", "Hard landings, scored out of 1,000"],
]
## [title, page]
const LINKS := [["Saved flights", "saves"], ["Controls", "controls"], ["Options", "options"]]
const MIN_K := 0.5
const MAX_K := 1.4
const MARGIN_X := 56.0  # the start screen's side margins (start_screen.gd)
const DESIGN_W := 1180.0  # words with their line, the gap and the Continue card, at scale 1.0
const PAD_LEFT := 68.0  # with the start screen's margin, the plan's 96-unit screen margin
const HINT := "↑ ↓ or 1 / 2 / 3 to choose  ·  Enter to open"

var _words: Array[Button] = []
var _links: Array[Button] = []
var _card: PanelContainer  # home_continue.gd
var _hint: Label
var _pad: Control
var _gap_links: Control
var _gap_hint: Control
## Controls outside the home screen that belong to its Tab ring (the top bar's Handbook / Credits / Quit, set by start_screen.gd):
## Tab continues from the last link into them and Shift+Tab from the first word goes back to them.
var outer: Array[Control] = []
var _next_lesson := {}  # the lesson "Next lesson" starts, {} = no shortcut
var _first := false  # that lesson is a new pilot's first one


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var main := HBoxContainer.new()
	main.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(main)
	_pad = Control.new()
	main.add_child(_pad)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 0)
	main.add_child(left)
	for m in MODES:
		var w: Button = Word.new()
		w.setup(m[0], m[1], m[2])
		w.pressed.connect(func(): choose.emit(m[0]))
		left.add_child(w)
		_words.append(w)
	_gap_links = Control.new()
	left.add_child(_gap_links)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 8)
	left.add_child(links)
	for item in LINKS:
		var b := _link(item[0])
		b.pressed.connect(func(): open_page.emit(item[1]))
		links.add_child(b)
		_links.append(b)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	main.add_child(right)
	_card = Continue.new()
	right.add_child(_card)
	_card.fly_btn.pressed.connect(_on_fly_again)
	_card.next_btn.pressed.connect(_on_continue)
	_gap_hint = Control.new()
	left.add_child(_gap_hint)
	_hint = Label.new()  # under the links, aligned with the words; the bottom edge stays free for the credit line
	_hint.text = HINT
	_hint.add_theme_color_override("font_color", Color(ScenicTheme.TEXT, 0.7))
	left.add_child(_hint)
	get_viewport().size_changed.connect(_apply_scale)
	refresh()
	_apply_scale()


## A quiet text link: dim text, a light fill under the mouse, the scenic focus ring.
func _link(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.12)
	hover.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	for s in ["normal", "pressed", "disabled"]:
		var e := StyleBoxEmpty.new()
		b.add_theme_stylebox_override(s, e)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	b.add_theme_font_override("font", ScenicTheme.font("medium"))
	b.add_theme_color_override("font_color", ScenicTheme.DIM)
	for k in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ScenicTheme.TEXT)
	return b


## Read the history again: the lines beside the words and the Continue card (on every visit: a flight or lesson changes them).
func refresh() -> void:
	var last := HomeShortcuts.last_flight()
	var stars := TrainingLogic.load_stars()
	var list := HomeShortcuts.lessons(str(last.get("aircraft", Session.setup.get("aircraft", AircraftDef.DEFAULT_ID))))
	var prog := HomeShortcuts.progress_info(list, stars)
	_next_lesson = HomeShortcuts.start_here(Pilots.flown(), stars)
	_first = not _next_lesson.is_empty()
	if not _first:
		_next_lesson = HomeShortcuts.next_lesson(list, stars)
	_words[1].set_desc(MODES[1][2] if prog.is_empty() else str(prog.detail) + ("  ·  next: %s" % _next_lesson.title if not _next_lesson.is_empty() else ""))
	if _first:
		_words[1].set_desc("Start here: lesson 1, %s" % _next_lesson.title)
	var cp := HomeShortcuts.challenge_info(ChallengeCatalog.load_all(), ChallengeScore.load_bests())
	_words[2].set_desc(MODES[2][2] if cp.is_empty() else str(cp.title))
	_card.show_info(HomeShortcuts.fly_again_info(last), _next_lesson, prog, _first)
	_links[0].tooltip_text = HomeShortcuts.saves_line(Situation.list_saves())
	_hint.text = HINT + ("  ·  R fly again" if _card.fly_btn.visible else "") + ("  ·  C %s" % ("lesson 1" if _first else "next lesson") if _card.next_btn.visible else "")
	_link_focus()
	_apply_scale()


## The shortcuts that are shown, in card order (Fly again, Next lesson).
func shortcuts() -> Array[Button]:
	var out: Array[Button] = []
	for b in [_card.fly_btn, _card.next_btn]:
		if b.visible:
			out.append(b)
	return out


## Tab: words, shortcuts, links, top bar, round. Arrows: Up / Down through the words and on to the links; Right from a
## word to the Continue card; Left from the card back to the words; Up from a link to the last word.
func _link_focus() -> void:
	var sc := shortcuts()
	var order: Array[Control] = []
	order.append_array(_words)
	order.append_array(sc)
	order.append_array(_links)
	order.append_array(outer)
	for i in order.size():
		order[i].focus_next = order[i].get_path_to(order[(i + 1) % order.size()])
		order[i].focus_previous = order[i].get_path_to(order[(i - 1 + order.size()) % order.size()])
	var n := _words.size()
	for i in n:
		var w := _words[i]
		w.focus_neighbor_top = w.get_path_to(_words[maxi(i - 1, 0)])
		w.focus_neighbor_bottom = w.get_path_to(_words[i + 1] if i + 1 < n else _links[0])
		w.focus_neighbor_left = w.get_path_to(w)
		w.focus_neighbor_right = w.get_path_to(sc[0] if not sc.is_empty() else w)
	for i in sc.size():
		var s := sc[i]
		s.focus_neighbor_left = s.get_path_to(sc[i - 1] if i > 0 else _words[0])
		s.focus_neighbor_right = s.get_path_to(sc[mini(i + 1, sc.size() - 1)])
		s.focus_neighbor_top = s.get_path_to(s)
		s.focus_neighbor_bottom = s.get_path_to(s)
	for i in _links.size():
		var b := _links[i]
		b.focus_neighbor_left = b.get_path_to(_links[maxi(i - 1, 0)])
		b.focus_neighbor_right = b.get_path_to(_links[mini(i + 1, _links.size() - 1)])
		b.focus_neighbor_top = b.get_path_to(_words[n - 1])
		b.focus_neighbor_bottom = b.get_path_to(b)


## The home screen follows the room it has, in UI units (the window divided by the UI scale): 1.0 at 1280x720, up to
## 1.4 in a bigger window, down to 0.5 when a large UI scale or a small window leaves less than the design size.
func _apply_scale() -> void:
	var k := scale_for(get_viewport_rect().size)
	_pad.custom_minimum_size.x = PAD_LEFT * k
	_gap_links.custom_minimum_size.y = 28.0 * k
	_gap_hint.custom_minimum_size.y = 18.0 * k
	for w in _words:
		w.set_scale_k(k)
	for b in _links:
		b.add_theme_font_size_override("font_size", int(18 * k))
		b.custom_minimum_size = Vector2(0, 40.0 * k)
	_card.set_scale_k(k)
	_hint.add_theme_font_size_override("font_size", int(14 * k))


## The scale for a viewport of this many UI units: the height sets it (720 = 1.0), the width caps it so the words, their
## line and the Continue card fit beside each other within the screen margins. Clamped to MIN_K .. MAX_K.
static func scale_for(units: Vector2) -> float:
	return clampf(minf(units.y / 720.0, (units.x - MARGIN_X) / DESIGN_W), MIN_K, MAX_K)


## The big word of `mode` ("flight" | "training" | "challenges") and the quiet links, for the welcome tour.
func word(mode: String) -> Button:
	return _words[maxi(MODES.map(func(m): return m[0]).find(mode), 0)]


func links() -> Array[Button]:
	return _links


## Called each time the home screen is shown: refresh, focus the word chosen last time (Training for a new pilot who has not
## flown anything yet: the last choice is shared by the pilots, so it may be somebody else's).
func enter() -> void:
	refresh()
	var mode := "training" if _first and not _card.fly_btn.visible else str(UserOptions.get_v("start_mode"))
	_pick(maxi(MODES.map(func(m): return m[0]).find(mode), 0))


func _pick(i: int) -> void:
	_words[i].grab_focus()


func _on_fly_again() -> void:
	fly_again.emit()


func _on_continue() -> void:
	if not _next_lesson.is_empty():
		continue_lesson.emit(str(_next_lesson.id))


func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
		return
	match e.keycode:
		KEY_1, KEY_KP_1:
			_pick(0)
		KEY_2, KEY_KP_2:
			_pick(1)
		KEY_3, KEY_KP_3:
			_pick(2)
		KEY_R:
			if not _card.fly_btn.visible:
				return
			_on_fly_again()
		KEY_C:
			if not _card.next_btn.visible:
				return
			_on_continue()
		KEY_UP, KEY_DOWN:
			if get_viewport().gui_get_focus_owner() == null:  # a focused control moves the focus itself
				_pick(0 if e.keycode == KEY_UP else _words.size() - 1)
		KEY_ENTER, KEY_KP_ENTER:
			if get_viewport().gui_get_focus_owner() == null:  # a focused button presses itself
				enter()
		_:
			return
	get_viewport().set_input_as_handled()
