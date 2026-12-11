extends Control
## Esc: the full-screen pause screen (UI plan C, 4.7). The flight model pauses and the frozen 3D scene stays visible behind a
## blurred, dimmed backdrop (nothing is reloaded; resuming is instant). "Paused" with a context line; a large text menu on
## the left (Resume, then This flight / Game / Leave, ui/pause_pages.gd ITEMS) and where the flight stands on the right
## (pause_summary.gd). A page item (Options, Weather & time, Controls & keys, Save or load, Failures, Edit route) opens its
## page as a sheet over the backdrop, with "◀ Back". Restart flight, Main menu and Quit game ask first (ConfirmCard).
## Keys: arrows move, Enter selects, Esc backs out one level (the question, a text field, a page, then resume); every
## other key is swallowed so flight hotkeys do nothing. Props ui/pause_open tells the keyboard controls to ignore held keys.
## While this screen is open the flight audio (engine, wind, cockpit, radio, spoken callouts) is silent. Menu
## volume is left as set. Resume, or leaving the flight, brings the sound back. The mute is not saved.

const Pages := preload("res://ui/pause_pages.gd")
const Summary := preload("res://ui/pause_summary.gd")
const BACKDROP := preload("res://ui/pause_backdrop.gdshader")
const Layout := preload("res://ui/pause_layout.gd")
const MENU := "res://ui/menu/start_screen.tscn"
const MAX_WIDTH := 1560.0  # UI units; a wider window centres the layout
## Keys the menu itself uses; every other key is swallowed while it is open (modifiers are harmless).
const PASS_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB,
		KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_BACKSPACE, KEY_DELETE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

var flight: Node  # world/flight.gd
var cur := "home"
var _nav := {}  # id -> Button
var _pages := {}  # id -> page root (built the first time it is shown)
var _menu: Control  # the text menu (home)
var _stats: Control  # where the flight stands (home)
var _sheet: PanelContainer  # a page's sheet
var _host: MarginContainer
var _margin: MarginContainer
var _title: Label
var _sub: Label
var _context: Label
var _esc_hint: Label
var _hidden: Array[CanvasItem] = []  # the HUD and other UI hidden while paused (they would show as a blurred ghost)
var _confirm: ConfirmCard  # the open question (Restart, Main menu, Quit game), or null
var _last := "resume"  # the menu item a page was opened from (focus goes back to it)


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # clicks never reach the HUD or the map underneath
	theme = MenuTheme.make()
	var bd := ColorRect.new()
	bd.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bd.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = BACKDROP
	bd.material = mat
	add_child(bd)
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	_margin.add_child(root)
	var head := Layout.header()
	_context = head.context
	root.add_child(head.root)
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 40)
	root.add_child(body)
	var nav := Layout.menu(Pages.ITEMS, _on_nav, _on_nav_focus)
	_nav = nav.buttons
	_menu = _scrolled(nav.root)
	body.add_child(_menu)
	_stats = MarginContainer.new()
	_stats.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(_stats)
	var sh := Layout.sheet()
	_sheet = sh.root
	_title = sh.title
	_sub = sh.sub
	_host = sh.host
	sh.back.pressed.connect(back)
	_sheet.visible = false
	body.add_child(_sheet)
	var foot := Layout.footer()
	_esc_hint = foot.esc_hint
	root.add_child(foot.root)
	resized.connect(_fit)
	_fit()
	_move_to_top.call_deferred()


## A short window scrolls the menu instead of cutting off its last group.
func _scrolled(c: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size = Vector2(Layout.MENU_W + 12.0, 0)
	sc.add_child(c)
	return sc


## Side margins keep the layout at most MAX_WIDTH units wide on ultrawide windows.
func _fit() -> void:
	var side := maxf(32.0, (size.x - MAX_WIDTH) * 0.5)  # the pages need ~930 units at 1280
	for s in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + s, int(side))
	_margin.add_theme_constant_override("margin_top", 28)
	_margin.add_theme_constant_override("margin_bottom", 20)


## Later siblings (the lesson card is added after this node) would draw over it.
func _move_to_top() -> void:
	if get_parent():
		get_parent().move_child(self, -1)


func open() -> void:
	if visible:
		return
	_move_to_top()
	for c in get_parent().get_children():
		if c is CanvasItem and c != self and c.visible:
			c.visible = false
			_hidden.append(c)
	visible = true
	flight.fdm_node.paused = true
	AudioSettings.hold_game(true)
	Props.set_v("ui/pause_open", true)
	_context.text = Summary.context(flight)
	show_page("home")
	_focus_nav("resume")


func close() -> void:
	if not visible:
		return
	_close_confirm()
	visible = false
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	_hidden.clear()
	flight.fdm_node.paused = false
	AudioSettings.hold_game(false)
	Props.set_v("ui/pause_open", false)
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()


func _exit_tree() -> void:
	Props.set_v("ui/pause_open", false)
	AudioSettings.hold_game(false)


## "home": the menu and the flight's numbers; a page id: that page in the sheet.
func show_page(id: String) -> void:
	if not _pages.has(id):
		var n := Pages.build(id, flight, self)
		(_stats if id == "home" else _host).add_child(n)
		_pages[id] = n
		var p: Control = n.get_meta("page") if n.has_meta("page") else n
		if p.has_signal("closed"):  # a load from the saves page resumes the flight (so does Apply on Edit route)
			p.connect("closed", close)
		if p.has_signal("back"):  # Cancel on Edit route
			p.connect("back", back)
	cur = id
	var home := id == "home"
	_menu.visible = home
	_stats.visible = home
	_sheet.visible = not home
	for k in _pages:
		if k != "home":
			_pages[k].visible = k == id
	var it := Pages.item(id)
	_title.text = it.get("title", "")
	_sub.text = it.get("sub", "")
	Pages.refresh(id, _pages[id], flight)
	_esc_hint.text = "Resume" if home else "Back"
	Motion.appear(_menu if home else _sheet)


func _focus_nav(id: String) -> void:
	if _nav.has(id):
		_nav[id].grab_focus()


func _on_nav_focus(id: String) -> void:
	_last = id


func _on_nav(id: String) -> void:
	_last = id
	if Pages.item(id).kind == "page":
		show_page(id)
		_focus_into(_pages[id])
	else:
		await _act(id)


## First focusable control inside `n` (depth first), so opening a page puts the keyboard in it.
func _focus_into(n: Node) -> bool:
	if n is Control and n.focus_mode == Control.FOCUS_ALL and n.is_visible_in_tree() \
			and not (n is BaseButton and n.disabled):
		n.grab_focus()
		return true
	for c in n.get_children():
		if _focus_into(c):
			return true
	return false


## An action item; one with a question (ITEMS confirm) asks first and acts on "yes".
func _act(id: String) -> void:
	var q: Array = Pages.item(id).get("confirm", [])
	if not q.is_empty() and _confirm == null:
		_confirm = ConfirmCard.ask(q[0], q[1], q[2], ScenicTheme.WARN if id == "restart" else ScenicTheme.BAD, [],
			{"restart": "restart", "quit": "power"}.get(id, "warn"))
		_confirm.name = "PauseConfirm"
		_confirm.cancelled.connect(func():
			_close_confirm()
			_focus_nav(id))
		_confirm.confirmed.connect(func():
			_close_confirm()
			_do(id))
		add_child(_confirm)
		return
	_do(id)


func _do(id: String) -> void:
	match id:
		"resume": close()
		"checklists":
			close()
			_press(KEY_F2)
		"replay":
			close()
			var replay := Services.find(get_tree(), Services.REPLAY) as Replay
			if replay:
				replay.start_replay(60.0)
		"restart":
			close()
			flight._reset()
		"menu":
			close()
			Session.skip_menu = false
			BusyOverlay.load_scene(get_tree(), MENU, "Loading the menu…")
		"quit": GameQuit.quit(get_tree())  # a running recording finishes first (core/game_quit.gd)


func _close_confirm() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null


func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	Input.parse_input_event(e)


## One level back: an open question is answered "Go back", a text field gives up the focus, a page returns to the
## menu, then the flight resumes.
func back() -> void:
	if _confirm != null:
		var id := _last
		_close_confirm()
		_focus_nav(id)
	elif get_viewport().gui_get_focus_owner() is LineEdit:
		_focus_into(_sheet)
	elif cur != "home":
		show_page("home")
		_focus_nav(_last)
	else:
		close()


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


## While open: Esc goes back, the keys the menu uses reach it, everything else is swallowed.
func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed:
		return
	var k: InputEventKey = e
	if k.keycode == KEY_ESCAPE:
		if not k.echo and not _route_modal():  # an open plan or file dialog closes on its own Esc
			back()
	elif k.keycode in PASS_KEYS or _typing():
		return
	get_viewport().set_input_as_handled()


## Something modal is over the pause screen: its own question, or the Edit route page's Save / Load plan dialog.
func modal_open() -> bool:
	return _confirm != null or _route_modal()


## The Edit route page's Save / Load plan dialog (RoutePlanDialog, put under this screen by RoutePlansBox) or one of its
## file dialogs is open.
func _route_modal() -> bool:
	return get_node_or_null("RoutePlanDialog") != null \
		or get_tree().get_nodes_in_group(RoutePlansBox.FILE_GROUP).any(func(d): return (d as Window).visible)


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		open()
		get_viewport().set_input_as_handled()
