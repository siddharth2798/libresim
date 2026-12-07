extends Node
## The controls inside the pages, UI plan C controls option A "Quiet rows" (ui/menu/control_style.gd): the segmented
## choice is one pill group with the chosen part filled in the accent and dark text; a switch row has its label on the
## left and the switch on the right; the page theme's sliders carry a white knob ringed in the accent and its fields take
## an accent border on focus; a side rail's chosen entry has an accent bar on its left.

var _nodes: Array[Node] = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func test_segmented_is_a_pill_group_with_a_filled_choice() -> String:
	var s: Segmented = _keep(Segmented.new())
	s.set_options(["Low", "Medium", "High"], "Medium")
	var b := s.button_of("Medium")
	var lit: StyleBoxFlat = b.get_theme_stylebox("pressed")
	if lit.bg_color != ScenicTheme.ACCENT or b.get_theme_color("font_pressed_color") != ScenicTheme.ACCENT_INK:
		return "the chosen part: accent fill, dark text"
	var idle: StyleBoxFlat = b.get_theme_stylebox("normal")
	if idle.bg_color.a != 0.0 or idle.corner_radius_top_left < 100:
		return "the other parts are clear and round inside the group's pill"
	return "" if ControlStyle.group_box().corner_radius_top_left >= 100 else "the group is a pill"


func test_switch_sits_right_of_its_label() -> String:
	var r: SwitchRow = _keep(SwitchRow.new().setup("Bloom", "Glow around bright lights", true))
	var body: HBoxContainer = r.get_child(0).get_child(0)
	return "" if body.get_child(body.get_child_count() - 1) == r._track else "the switch is the last thing in the row"


func test_theme_sliders_and_fields() -> String:
	var t := MenuTheme.make()
	if t.get_icon("grabber", "HSlider") != ControlStyle.knob() or ControlStyle.knob().get_width() != ControlStyle.KNOB:
		return "sliders: the round knob"
	var img := ControlStyle.knob().get_image()
	var mid := ControlStyle.KNOB / 2
	if img.get_pixel(mid, mid).r < 0.9 or absf(img.get_pixel(mid, 1).b - ScenicTheme.ACCENT.b) > 0.05:
		return "white in the middle, the accent ring at the edge"
	var field: StyleBoxFlat = t.get_stylebox("normal", "LineEdit")
	if field.bg_color != ControlStyle.FIELD_BG or field.corner_radius_top_left != 10 or t.get_stylebox("normal", "OptionButton") != field:
		return "fields and drop-downs: one soft rounded box"
	return "" if (t.get_stylebox("focus", "LineEdit") as StyleBoxFlat).draw_center == false else "focus stays the shared ring"


func test_rail_choice_has_an_accent_bar() -> String:
	var tabs: MenuTabs = _keep(MenuTabs.new().setup(true))
	tabs.add_tab("a", "Sound", Control.new())
	var on: StyleBoxFlat = tabs._btns["a"].get_theme_stylebox("pressed")
	return "" if on.border_width_left == 3 and on.border_color == ScenicTheme.ACCENT and on.border_width_top == 0 else "the chosen entry: a bar on its left only"
