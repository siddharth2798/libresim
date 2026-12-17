extends PanelContainer
## The Free-flight setup's side panel (UI plan C, 4.2): four tabs as numbered steps, Where, Aircraft, Conditions and Extras
## (SetupStepTab: the step number, a tick once the player has been past it, ▲ on a problem), "Step N of 4" above them,
## the selected tab's content in a vertical scroll area, and a footer: Back, a hint, and the filled "Next: <tab>  →"
## (on the last step "Fly", which emits fly_pressed). Fly in the Fly bar works at every step; the steps only guide.
## A tab holds one or more setup pages (ui/menu/*_page.gd) stacked; the panel holds no setup itself.

signal tab_changed(id: String)
signal map_toggled  # the "Map" button, shown on narrow screens where the panel covers the map
signal fly_pressed  # the footer's Fly, on the last step

## [id, title]
const TABS := [["where", "Where"], ["aircraft", "Aircraft"], ["conditions", "Conditions"], ["extras", "Extras"]]
const HINT := "You can fly at any step."
const HINT_LAST := "All set."

var cur := "where"
var seen := 0  # the furthest step the player has opened (its index): the steps before it show a tick
var tab_btns := {}  # id -> SetupStepTab
var bodies := {}  # id -> VBoxContainer holding the pages
var map_btn: Button
var step_label: Label  # "Step 2 of 4"
var footer: HBoxContainer
var back_btn: Button  # the footer's Back (disabled on step 1)
var next_btn: Button  # the footer's "Next: Aircraft  →", "Fly" on the last step
var hint: Label
var fly_text := "Fly  ▶":  # "Get Kerala" while the departure's scenery is not installed
	set(v):
		fly_text = v
		_refresh_steps()
var _scrolls := {}  # id -> ScrollContainer
var _levels := {}  # id -> "ok" | "warn" | "bad" | "none"


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := Label.new()
	title.text = "Free flight"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	ScenicTheme.use_font(title, "semibold", 20)
	top.add_child(title)
	step_label = Label.new()
	step_label.add_theme_color_override("font_color", ScenicTheme.DIM)
	step_label.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	step_label.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(step_label)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var strip := HBoxContainer.new()
	strip.size_flags_horizontal = SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation", 6)
	head.add_child(strip)
	var group := ButtonGroup.new()
	for t in TABS:
		var b := SetupStepTab.new()
		b.title = t[1]
		b.text = t[1]
		b.button_group = group
		b.pressed.connect(show_tab.bind(t[0]))
		strip.add_child(b)
		tab_btns[t[0]] = b
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = SIZE_EXPAND_FILL
		sc.follow_focus = true
		col.add_child(sc)
		var body := VBoxContainer.new()
		body.size_flags_horizontal = SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 18)
		sc.add_child(body)
		bodies[t[0]] = body
		_scrolls[t[0]] = sc
	map_btn = Button.new()
	map_btn.text = "Map"
	map_btn.visible = false
	map_btn.tooltip_text = "Show the map (the panel covers it on a small screen)"
	ScenicTheme.style_pill(map_btn, false)
	map_btn.pressed.connect(func(): map_toggled.emit())
	head.add_child(map_btn)
	_build_footer(col)
	show_tab("where")


## Back, the hint and Next / Fly, under the scroll area (so it stays in view however long the tab is).
func _build_footer(col: VBoxContainer) -> void:
	col.add_child(HSeparator.new())
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	col.add_child(footer)
	back_btn = Button.new()
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(0, 48)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ScenicTheme.style_pill(back_btn, false)
	back_btn.add_theme_color_override("font_disabled_color", Color(ScenicTheme.TEXT, 0.35))
	back_btn.pressed.connect(step_back)
	footer.add_child(back_btn)
	hint = Label.new()
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 60.0
	hint.add_theme_color_override("font_color", ScenicTheme.DIM)
	hint.add_theme_font_size_override("font_size", ScenicTheme.SIZE_HINT)
	footer.add_child(hint)
	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(0, 48)
	next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ScenicTheme.style_pill(next_btn, true)
	next_btn.pressed.connect(step_next)
	footer.add_child(next_btn)


## Put a page into a tab (in order).
func add_page(tab: String, page: Control) -> void:
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	bodies[tab].add_child(page)


func show_tab(id: String) -> void:
	if not bodies.has(id):
		return
	cur = id
	seen = maxi(seen, index())
	for t in bodies:
		_scrolls[t].visible = t == id
		(tab_btns[t] as Button).set_pressed_no_signal(t == id)
	_refresh_steps()
	tab_changed.emit(id)


func next_tab(step: int) -> void:
	var ids: Array = TABS.map(func(t): return t[0])
	show_tab(ids[posmod(ids.find(cur) + step, ids.size())])


## The current step's index (0 = Where).
func index() -> int:
	return TABS.map(func(t): return t[0]).find(cur)


func is_last() -> bool:
	return index() == TABS.size() - 1


## The footer's Back: the step before (nothing on the first).
func step_back() -> void:
	if index() > 0:
		show_tab(TABS[index() - 1][0])


## The footer's Next: the next step, or on the last one Fly.
func step_next() -> void:
	if is_last():
		fly_pressed.emit()
	else:
		show_tab(TABS[index() + 1][0])


func _refresh_steps() -> void:
	var i := index()
	for n in TABS.size():
		var id: String = TABS[n][0]
		(tab_btns[id] as SetupStepTab).set_step(n + 1, n == i, n <= seen and n != i, level(id))
	step_label.text = "Step %d of %d" % [i + 1, TABS.size()]
	back_btn.disabled = i == 0
	back_btn.focus_mode = Control.FOCUS_NONE if i == 0 else Control.FOCUS_ALL
	next_btn.text = fly_text if is_last() else "Next: %s  →" % TABS[i + 1][1]
	next_btn.tooltip_text = "Start flying with this setup (Ctrl+Enter)" if is_last() else "Go to step %d (Page Down)" % (i + 2)
	hint.text = HINT_LAST if is_last() else HINT


## A tab's status: ▲ after its title on a problem; the tooltip says ready, check, or nothing chosen.
func set_level(id: String, lvl: String) -> void:
	_levels[id] = lvl
	_refresh_steps()


func level(id: String) -> String:
	return _levels.get(id, "none")


func set_scale_k(k: float) -> void:
	for id in tab_btns:
		(tab_btns[id] as Button).add_theme_font_size_override("font_size", int(15 * k))
