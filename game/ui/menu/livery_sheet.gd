extends Control
## The livery editor as a sheet over the scenic setup (UI plan C, C3b): the Aircraft tab shows one row, "Livery  Factory
## [Paint]" (`row`); Paint opens this sheet, a solid panel over the dimmed setup holding the livery page (livery_page.gd)
## at full size, with Done (and Esc, through scenic_flow.go_back) to close it. The page itself is unchanged.

signal closed

const MAX_W := 1180.0
const MARGIN := 24.0

var row: HBoxContainer  # the Aircraft tab's line: label, current paint, Paint button
var paint_btn: Button
var done_btn: Button
var page: Control  # livery_page.gd
var _value: Label
var _box: PanelContainer
var _body: VBoxContainer


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP  # the setup under the sheet takes no clicks while it is open
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	add_child(_box)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	_box.add_child(_body)
	var head := HBoxContainer.new()
	_body.add_child(head)
	var title := Label.new()
	title.text = "Paint the aircraft"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	ScenicTheme.use_font(title, "semibold", ScenicTheme.SIZE_PANEL_TITLE)
	head.add_child(title)
	done_btn = Button.new()
	done_btn.text = "Done"
	done_btn.custom_minimum_size = Vector2(120, 44)
	ScenicTheme.style_pill(done_btn, true)
	done_btn.pressed.connect(close)
	head.add_child(done_btn)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = "Livery"
	ScenicTheme.use_font(l, "semibold", 15)
	row.add_child(l)
	_value = Label.new()
	_value.size_flags_horizontal = SIZE_EXPAND_FILL
	_value.add_theme_color_override("font_color", ScenicTheme.DIM)
	row.add_child(_value)
	paint_btn = Button.new()
	paint_btn.text = "Paint"
	paint_btn.custom_minimum_size = Vector2(110, 40)
	paint_btn.tooltip_text = "Colours and pictures for this aircraft (optional)"
	ScenicTheme.style_pill(paint_btn, false)
	paint_btn.pressed.connect(open)
	row.add_child(paint_btn)
	resized.connect(_fit)


## The livery page this sheet shows (added once).
func set_page(p: Control) -> void:
	page = p
	p.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(p)


## The row's text: what is painted now (FlowValues), and whether this aircraft has anything to paint.
func refresh(setup: Dictionary) -> void:
	_value.text = FlowValues.rail_value("livery", setup)
	paint_btn.disabled = _value.text == "Nothing to paint"


func open() -> void:
	visible = true
	_fit()
	done_btn.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	paint_btn.grab_focus()
	closed.emit()


func is_open() -> bool:
	return visible


func _fit() -> void:
	var w := minf(MAX_W, size.x - 2.0 * MARGIN)
	_box.position = Vector2((size.x - w) * 0.5, MARGIN)
	_box.size = Vector2(w, size.y - 2.0 * MARGIN)
