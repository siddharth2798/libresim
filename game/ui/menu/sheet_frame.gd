class_name SheetFrame
extends Control
## Saved flights, Options, Controls and Credits on the start screen (UI plan C, 4.4): a full-screen sheet over the dimmed
## home backdrop. "◀ Main menu" top left, then the title (condensed) and one line saying what the sheet is for, then the
## page in one centred column of at most MAX_W units (Options and Controls keep their own tab rail or bar inside it) in a
## glass panel that scrolls up and down, never sideways. Pages are the ui/menu/*_page.gd scripts (make_page).
## It replaced page_frame.gd (retired in C8); make_page() also builds the Free-flight setup's pages (scenic_flow.gd).

signal back_pressed

const MAX_W := 1100.0  # Options: its 190-unit tab rail and a content column of about 880
const MARGIN := 24.0
const GAP := 14.0
const BOTTOM := 12.0  # air above the attribution line under the sheet

var title: Label
var prompt: Label
var back_btn: Button
var panel: PanelContainer
var scroll: ScrollContainer
var pages: Array[Control] = []
var _dim: ColorRect
var _stack: MarginContainer


## A page script instance: the ui/menu/*_page.gd scripts extend HBoxContainer.
static func make_page(path: String) -> Control:
	var p := HBoxContainer.new()
	p.set_script(load(path))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	return p


func _init(title_text := "", prompt_text := "") -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	_dim = ColorRect.new()
	_dim.color = ScenicTheme.GLASS_SOFT  # the home backdrop stays, dimmed: you are still on the start screen
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	title = Label.new()
	title.text = title_text
	title.add_theme_font_override("font", ScenicTheme.condensed())
	title.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BIG)
	add_child(title)
	prompt = Label.new()
	prompt.text = prompt_text
	prompt.clip_text = true
	prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prompt.add_theme_color_override("font_color", ScenicTheme.DIM)
	prompt.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
	add_child(prompt)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ScenicTheme.glass(false, ScenicTheme.RADIUS_PANEL, 20.0))
	add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # Tab to a control below the fold scrolls it into view
	panel.add_child(scroll)
	_stack = MarginContainer.new()
	_stack.size_flags_horizontal = SIZE_EXPAND_FILL
	_stack.size_flags_vertical = SIZE_EXPAND_FILL
	_stack.add_theme_constant_override("margin_right", 12)  # room for the scroll bar
	scroll.add_child(_stack)
	back_btn = HomeScrim.top_link("◀  Main menu")  # last in the tree: Tab reaches it after the page
	back_btn.pressed.connect(go_back)
	add_child(back_btn)
	resized.connect(_layout)


func add_page(p: Control) -> void:
	_stack.add_child(p)
	pages.append(p)


## The column: MAX_W wide, centred, or the whole width less the margins on a narrower screen.
static func column(width: float) -> Vector2:
	var w := minf(MAX_W, width - 2.0 * MARGIN)
	return Vector2((width - w) * 0.5, w)


func _layout() -> void:
	if size.x < 10.0:
		return
	_dim.position = Vector2.ZERO
	_dim.size = size
	var col := column(size.x)
	back_btn.position = Vector2(MARGIN, 0.0)
	var y := back_btn.get_combined_minimum_size().y + GAP
	var x := maxf(col.x, MARGIN)
	title.position = Vector2(x, y)
	title.size = Vector2(col.y, 0.0)
	y += title.get_combined_minimum_size().y
	prompt.position = Vector2(x, y)
	prompt.size = Vector2(col.y, 0.0)
	y += prompt.get_combined_minimum_size().y + GAP
	panel.position = Vector2(x, y)
	panel.size = Vector2(col.y, maxf(size.y - y - BOTTOM, 120.0))
	_dim.size = Vector2(size.x, size.y - BOTTOM + 4.0)


## Back link / Esc.
func go_back() -> void:
	back_pressed.emit()
