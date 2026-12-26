extends "res://ui/menu/livery_regions.gd"
## The colour of the tail number on the livery page: Automatic (readable on any paint, RegistrationInk) or the pilot's own.

signal chosen(ink: Variant)  # Color, or null for Automatic

const KEY := "number"

var _auto: Button
var _own := Color.WHITE  # the aircraft's colour, on the colour button while Automatic is on


func _init() -> void:
	picked.connect(func(_key: String, c: Color):
		_auto.set_pressed_no_signal(false)
		chosen.emit(c))


## `ink`: the pilot's colour or null; `own`: the aircraft's, shown on the button while Automatic is on.
func bind_number(ink: Variant, own: Color) -> void:
	_guard = true
	_own = own
	for c in get_children():
		c.free()
	var card := _card({"key": KEY, "label": "Tail number"}, ink if ink is Color else own)
	add_child(card)
	_auto = Button.new()
	_auto.name = "Automatic"
	_auto.text = "Automatic"
	_auto.toggle_mode = true
	_auto.button_pressed = not ink is Color
	_auto.tooltip_text = "A colour that reads on the paint behind it"
	_auto.pressed.connect(_on_auto)
	var pick := card.find_child("Current", true, false)
	pick.add_sibling(_auto)
	pick.get_parent().move_child(_auto, pick.get_index())
	if _auto.button_pressed:
		_clear_swatches()
	_guard = false


## Automatic: the colour button shows the colour that was painted.
func show_painted(ink: Color) -> void:
	if _auto != null and _auto.button_pressed:
		_show(KEY, ink)
		_clear_swatches()


func _on_auto() -> void:
	_auto.set_pressed_no_signal(true)  # a second press leaves it on: picking a colour is the way out
	_show(KEY, _own)
	_clear_swatches()
	chosen.emit(null)


func _clear_swatches() -> void:
	for wrap in find_child("Swatches", true, false).get_children():
		_paint(wrap, wrap.get_meta("color"), false)
