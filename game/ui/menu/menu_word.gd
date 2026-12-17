extends Button
## One large selectable word of the home menu (UI plan C, 4.1): "Free flight", "Training", "Challenges" in Fira Sans
## Condensed. The selected word (focused, or under the mouse, which moves the focus here so only one is ever lit) is full
## white with an accent bar on its left and a one-line description beside it; the others are dimmed. The bar is the
## focus mark, so no ring is drawn. The description keeps its width when hidden, so nothing moves as the focus moves.
## Call setup() before adding it to the tree.

const TITLE := 56  # UI units at scale 1.0 (ScenicTheme.SIZE_MENU_HOME)
const DESC := 17
const DESC_W := 340.0  # the description column, so the layout never depends on its text
const BAR_W := 6.0
const BAR_GAP := 18.0  # between the bar, the word and its line
const DIM_ALPHA := 0.55  # an unselected word (large text: at least 3:1 on the home scrim, test_home_screen)

var id := ""
## The welcome tour is pointing at this word: full white without the focus.
var marked := false:
	set(v):
		marked = v
		_restyle()
var _bar: ColorRect
var _title: Label
var _desc: Label
var _row: HBoxContainer
var _k := 1.0


func setup(word_id: String, title: String, desc: String) -> void:
	id = word_id
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 18)
	add_child(_row)
	_bar = ColorRect.new()
	_bar.color = ScenicTheme.ACCENT
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(_bar)
	_title = Label.new()
	_title.text = title
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", ScenicTheme.condensed())
	_row.add_child(_title)
	_desc = Label.new()
	_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_desc.clip_text = true
	_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc.add_theme_font_override("font", ScenicTheme.font("regular"))
	_desc.add_theme_color_override("font_color", ScenicTheme.DIM)
	_row.add_child(_desc)
	set_desc(desc)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	_row.minimum_size_changed.connect(_fit)
	set_scale_k(1.0)


## The line beside the word when it is selected ("2 of 3 lessons flown · next: Landing").
func set_desc(text: String) -> void:
	_desc.text = text
	tooltip_text = text


func desc() -> String:
	return _desc.text


func title() -> String:
	return _title.text


## Is this the selected word (accent bar shown, full white)?
func lit() -> bool:
	return has_focus()


## Where the bar and the word are on the screen (the button itself runs across the page).
func word_rect() -> Rect2:
	return _bar.get_global_rect().merge(_title.get_global_rect())


func _restyle() -> void:
	var on := lit()
	_bar.modulate.a = 1.0 if on else 0.0
	_desc.modulate.a = 1.0 if on else 0.0
	_title.add_theme_color_override("font_color", ScenicTheme.TEXT if on or marked else Color(ScenicTheme.TEXT, DIM_ALPHA))


## 1.0 at 1280x720 (HomeScreen.scale_for).
func set_scale_k(k: float) -> void:
	_k = k
	_title.add_theme_font_size_override("font_size", int(TITLE * k))
	_desc.add_theme_font_size_override("font_size", int(DESC * k))
	_desc.custom_minimum_size.x = DESC_W * k
	_bar.custom_minimum_size = Vector2(BAR_W * k, TITLE * 0.78 * k)
	_row.add_theme_constant_override("separation", int(BAR_GAP * k))
	_restyle()
	_fit()


## How far right of the button's edge the word itself starts (the bar and the gap after it): what sits under the words on
## the home screen lines up with this.
static func text_indent(k: float) -> int:
	return int(BAR_W * k) + int(BAR_GAP * k)


## A Button is not a Container: its size is what the row needs.
func _fit() -> void:
	if _row != null:
		custom_minimum_size = _row.get_combined_minimum_size()
		_row.size = custom_minimum_size
