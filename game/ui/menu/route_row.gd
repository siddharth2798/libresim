extends HBoxContainer
## The Where tab's route line in the scenic setup (UI plan C, C3d): "Route  → VOMM · 220 nm  [Edit route]" (or "No route
## [Plan a route]") under the airport; while the route is being edited it reads "Route  [◀ Back to start]". It only
## shows and asks (toggled); scenic_flow.gd swaps the panel's page and the map.

signal toggled(open: bool)

var button: Button
var _value: Label
var _open := false


func _init() -> void:
	add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = "Route"
	ScenicTheme.use_font(l, "semibold", 15)
	add_child(l)
	_value = Label.new()
	_value.size_flags_horizontal = SIZE_EXPAND_FILL
	_value.clip_text = true
	_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_value.add_theme_color_override("font_color", ScenicTheme.DIM)
	add_child(_value)
	button = Button.new()
	button.custom_minimum_size = Vector2(130, 40)
	ScenicTheme.style_pill(button, false)
	button.pressed.connect(func(): toggled.emit(not _open))
	add_child(button)
	refresh({}, false)


## Show the route of this setup; `open`: the route is being edited now.
func refresh(setup: Dictionary, open: bool) -> void:
	_open = open
	var planned := not setup.is_empty() and RouteEdit.planned(RouteEdit.route_of(setup))
	_value.text = "" if open else (RouteEdit.chip_text(setup) if planned else "No route")
	_value.visible = not open
	button.text = "◀  Back to start" if open else ("Edit route" if planned else "Plan a route")
	button.tooltip_text = "Back to the airport and how the flight starts" if open \
		else "Waypoints to fly from here, edited on the map (optional)"


func is_open() -> bool:
	return _open
