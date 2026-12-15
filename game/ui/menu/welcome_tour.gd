class_name WelcomeTour
extends Control
## The tour of the start screen a new pilot gets once (welcome_flow.gd): one thing lit at a time with a card beside it, in the
## order it will be needed: Free flight, Challenges, where help is, Training, then lesson 1 on the Training screen, where the
## tour ends. Everything behind is dimmed and cannot be reached. Steps are data; the thing to light is found by its role on the
## real screen (targets()), and its place is read every frame, so a resize, a fade or another layout moves the light along.
## Keys: Enter = the filled button, Tab = the other one, Esc = Skip.

signal go_requested(screen: String)  # show this start-screen page for the next step
signal ended(start_lesson: bool)

## [screen, role, title ({name} = the pilot), words, button]
const STEPS := [
	["home", "flight", "Welcome, {name}", "This is the start screen. Free flight is where you are headed: pick an airport, an aircraft and the weather, then go anywhere from Mumbai to Kochi.", "Next"],
	["home", "challenges", "Challenges", "Hard landings with a score. Leave these until you can land.", "Next"],
	["home", "links", "Help is down here", "Controls shows what every key does and lets you change it. Options has sound, graphics and text size. The Handbook, at the top right, explains the rest.", "Next"],
	["home", "training", "Start with Training", "Short lessons that begin with what each control does. Everything else will make more sense after them.", "Open Training"],
	["training", "lesson", "Your first lesson", "The aircraft hangs still in the sky while you move one control at a time and watch what it does. That is all there is to know for now. Enjoy the flight.", "Start lesson 1"],
]
## The same steps for a pilot who has flown before (PilotFlown): role -> [title, words].
const FLOWN := {
	"flight": ["Welcome, {name}", "This is the start screen. In Free flight you pick an airport, an aircraft and the weather, then go anywhere from Mumbai to Kochi."],
	"challenges": ["Challenges", "Hard landings with a score, and a leaderboard for the pilots on this computer."],
	"training": ["Training", "Short lessons. The first shows which key moves each control, which is worth a few minutes even if you have flown before."],
	"lesson": ["Lesson 1: The controls", "The aircraft hangs still in the sky while you try each control and its keys. That is all there is to know for now. Enjoy the flight."],
}
const DIM := Color(0.015, 0.035, 0.055, 0.76)
const PAD := 6.0  # the light's margin round the thing
const GAP := 18.0  # between the light and the card
const EDGE := 12.0
const CARD_W := 380.0
const FLAT_W := 640.0  # in a low window, beside something as wide as the page: above or below it
const LOW := 560.0

var host: Control  # start_screen.gd: screen(id)
var at := -1
var card: PanelContainer
var title: Label
var next_btn: Button
var skip_btn: Button
var hole := Rect2()
var _count: Label
var _words: Label
var _ring := StyleBoxFlat.new()


func _init(start_screen: Control = null) -> void:
	host = start_screen


func _ready() -> void:
	name = "WelcomeTour"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_ring.draw_center = false
	_ring.border_color = ScenicTheme.ACCENT
	_ring.set_border_width_all(3)
	_ring.set_corner_radius_all(6)
	card = PanelContainer.new()
	var s := ConfirmCard.card_style()
	s.content_margin_left = 24.0
	s.content_margin_right = 24.0
	s.content_margin_top = 18.0
	s.content_margin_bottom = 18.0
	card.add_theme_stylebox_override("panel", s)
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	_count = _label(v, ScenicTheme.SIZE_HINT, ScenicTheme.DIM)
	title = ResultCard.headline("", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	_words = _label(v, 17, ScenicTheme.TEXT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	skip_btn = _button(row, "Skip the tour", false)
	skip_btn.pressed.connect(func(): ended.emit(false))
	next_btn = _button(row, "Next", true)
	next_btn.pressed.connect(next)
	ConfirmCard.trap_focus([next_btn, skip_btn])
	show_step(0)


static func _label(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScenicTheme.use_font(l, "regular", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


static func _button(parent: Control, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	ScenicTheme.style_pill(b, primary)
	parent.add_child(b)
	return b


func show_step(i: int) -> void:
	at = i
	var st: Array = STEPS[i]
	go_requested.emit(st[0])
	_count.text = "%d of %d" % [i + 1, STEPS.size()]
	var say: Array = st.slice(2, 4) if Pilots.flown() == PilotFlown.NEW else FLOWN.get(st[1], st.slice(2, 4))
	title.text = str(say[0]).replace("{name}", str(Pilots.current().get("name", "pilot")))
	_words.text = say[1]
	next_btn.text = st[4]
	skip_btn.text = "Skip the tour" if i + 1 < STEPS.size() else "Look round first"
	_mark(st[1])
	_track()
	Motion.appear(card, false)
	next_btn.grab_focus.call_deferred()


func next() -> void:
	if at + 1 < STEPS.size():
		show_step(at + 1)
	else:
		ended.emit(true)


## The controls on the start screen that play `role`, [] when the screen does not have it.
static func targets(start: Control, role: String) -> Array[Control]:
	var out: Array[Control] = []
	var home: Control = start.screen("home")
	var training: Control = start.screen("training")
	match role:
		"flight", "training", "challenges":
			if home != null:
				out.append(home.word(role))
		"links":
			if home != null:
				out.append_array(home.links())
		"lesson":
			if training != null and not training.page.cards().is_empty():
				out.append(training.page.cards()[0])
	return out


## Only the home word of this step is bright ("" = none).
func _mark(role: String) -> void:
	for r in ["flight", "training", "challenges"]:
		for w in targets(host, r):
			w.marked = r == role


func _exit_tree() -> void:
	_mark("")


## Scroll `c` into view when part of it is outside (a page lays itself out a few frames after it opens).
func _scroll_to(c: Control) -> void:
	var p := c.get_parent()
	while p != null and p != host:
		if p is ScrollContainer:
			var view := (p as ScrollContainer).get_global_rect()
			var r := c.get_global_rect()
			if r.position.y < view.position.y - 1.0 or r.end.y > view.end.y + 1.0:
				(p as ScrollContainer).ensure_control_visible(c)
		p = p.get_parent()


func _process(_dt: float) -> void:
	_track()


## Light the step's thing where it is now and put the card beside it.
func _track() -> void:
	var r := Rect2()
	for c in targets(host, STEPS[at][1]):
		_scroll_to(c)
		var g: Rect2 = c.word_rect() if c.has_method("word_rect") else c.get_global_rect()
		r = g if r.size == Vector2.ZERO else r.merge(g)
	r = r.intersection(_view_of(targets(host, STEPS[at][1])))
	r = Rect2(r.position - global_position, r.size).grow(PAD).intersection(Rect2(Vector2.ZERO, size))
	card.custom_minimum_size.x = card_width(size, r)
	var want := card.get_combined_minimum_size()
	if not card.size.is_equal_approx(want):
		card.size = want
	card.position = beside(size, r, card.size)
	if not r.is_equal_approx(hole):
		hole = r
		queue_redraw()


## What can be seen of the things: the page they scroll in, else the whole screen.
func _view_of(list: Array[Control]) -> Rect2:
	var p: Node = list[0].get_parent() if not list.is_empty() else null
	while p != null and p != host:
		if p is ScrollContainer and (p as ScrollContainer).get_v_scroll_bar().visible:
			return (p as ScrollContainer).get_global_rect()
		p = p.get_parent()
	return get_global_rect()


static func card_width(vs: Vector2, light: Rect2) -> float:
	var flat := vs.y < LOW and light.size.x > vs.x * 0.6
	return minf(FLAT_W if flat else CARD_W, vs.x - 2.0 * EDGE)


## Where a card of `box` goes on a `vs` screen next to `light`: right of it, left, below, above, the first with room for it; with
## room on no side, the one that covers least of the light. Always inside the window and off the credit line at the bottom.
static func beside(vs: Vector2, light: Rect2, box: Vector2) -> Vector2:
	var low := Vector2(EDGE, EDGE)
	var high := (vs - box - Vector2(EDGE, maxf(EDGE, ScenicTheme.ATTRIBUTION_BAND))).max(low)
	var mid := light.get_center() - box * 0.5
	var best := low
	var least := INF
	for p: Vector2 in [Vector2(light.end.x + GAP, mid.y), Vector2(light.position.x - GAP - box.x, mid.y),
			Vector2(light.position.x, light.end.y + GAP), Vector2(light.position.x, light.position.y - GAP - box.y)]:
		var at_side := p.clamp(low, high)
		var covered := Rect2(at_side, box).grow(GAP - 1.0).intersection(light).get_area()  # too close counts a little
		covered += Rect2(at_side, box).intersection(light).get_area() * 100.0
		if covered < least:
			least = covered
			best = at_side
	return best


## Everything but the light is dimmed: four rectangles round it, no shader.
func _draw() -> void:
	var h := hole
	draw_rect(Rect2(0, 0, size.x, h.position.y), DIM)
	draw_rect(Rect2(0, h.end.y, size.x, size.y - h.end.y), DIM)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), DIM)
	draw_rect(Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y), DIM)
	if h.has_area():
		draw_style_box(_ring, h)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		ended.emit(false)


func _unhandled_key_input(_e: InputEvent) -> void:
	if is_visible_in_tree():
		get_viewport().set_input_as_handled()  # nothing behind it reacts
