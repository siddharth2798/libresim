class_name DialView
extends TextureRect
## A live copy of one dial, or of a block of them, cut from the instrument panel's own picture (Cockpit.viewport): beside the
## coach's words (coach_subtitle.gd), on a New idea card and in the dial check. So the dial a lesson talks about is always on
## screen, whatever the view and the panel layout (Tab) show. The panel is drawn once for everybody: it is asked for here only
## while nobody else does (outside views with the 2D panel off), at 30 Hz.

var model: AircraftModel  # its cockpit comes later than the lesson (world/flight.gd builds it after Training.setup)
var overlay: Control  # the 2D panel (ui/panel_overlay.gd), which keeps the picture fresh while it shows
var items: Array = []
var _region := Rect2()
var _tick := TickRate.new(30.0)


func _init(m: AircraftModel = null, panel: Control = null) -> void:
	model = m
	overlay = panel
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = MOUSE_FILTER_IGNORE


func cockpit() -> Cockpit:
	return model.cockpit if model != null else null


## Show these panel items (InstrumentPanel.rects() names), `height` units high; nothing shown when the aircraft has none of them.
func show_items(names: Array, height: float) -> void:
	items = names
	_region = region_of(names)
	visible = cockpit() != null and _region.has_area()
	if not visible:
		return
	var t := AtlasTexture.new()
	t.atlas = cockpit().viewport.get_texture()
	t.region = _region
	texture = t
	set_height(height)
	_tick.due_now()


func set_height(height: float) -> void:
	if _region.has_area():
		custom_minimum_size = Vector2(height * _region.size.x / _region.size.y, height)


## The panel pixels around all of `names`.
static func region_of(names: Array) -> Rect2:
	var rects := InstrumentPanel.rects()
	var out := Rect2()
	for n in names:
		if rects.has(n):
			out = rects[n] if not out.has_area() else out.merge(rects[n])
	return out


## Where item `n` is inside this picture (local units).
func rect_of(n: String) -> Rect2:
	var r: Rect2 = InstrumentPanel.rects().get(n, Rect2())
	if not _region.has_area() or not r.has_area():
		return Rect2()
	var k := minf(size.x / _region.size.x, size.y / _region.size.y)
	var off := (size - _region.size * k) * 0.5
	return Rect2(off + (r.position - _region.position) * k, r.size * k)


## The shown item under a local point, "" for none.
func item_at(p: Vector2) -> String:
	for n in items:
		if rect_of(n).has_point(p):
			return n
	return ""


func _process(dt: float) -> void:
	if not is_visible_in_tree() or _tick.step(dt) <= 0.0:
		return
	if str(Props.get_v("view/mode", "")) == "Cockpit" or (overlay != null and overlay.visible):
		return
	cockpit().panel_ui.refresh()
	cockpit().viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
