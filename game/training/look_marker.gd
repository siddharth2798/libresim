class_name LookMarker
extends Control
## The ring round the dial a lesson step talks about ("look" in lessons.json): on the 2D panel in the outside views, on the real
## dial in the 3D cockpit. Where the dial is comes from the panel pieces (ui/panel_overlay.gd) or the cockpit's own gauge
## quads seen by the camera (there every frame, after the aircraft and the camera have moved: a frame's flight is most of a
## metre), and it is drawn again only when it moved. Plain 2D lines, so every renderer shows the same.
## No ring when the dial is not on screen: the coach shows a copy of it (dial_view.gd).

const WIDTH := 4.0
const GROW := 5.0

var model: AircraftModel
var overlay: Control
var look := ""
var at := Rect2()  # where the ring is, no area = not on screen
var _tick := TickRate.new(30.0)


func _init(m: AircraftModel = null, panel: Control = null) -> void:
	model = m
	overlay = panel
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_priority = 12  # after the aircraft and the camera rig


func point_at(item: String) -> void:
	look = item
	_tick.due_now()
	if item == "":
		_set_at(Rect2())


func _process(dt: float) -> void:
	if look != "" and is_visible_in_tree() and (_tick.step(dt) > 0.0 or _inside()):
		_set_at(find())


static func _inside() -> bool:
	return str(Props.get_v("view/mode", "")) == "Cockpit"


func find() -> Rect2:
	if _inside():
		return in_cockpit(get_viewport().get_camera_3d())
	if overlay == null or not overlay.visible or overlay.get("_pieces") == null:
		return Rect2()
	return on_panel(overlay._pieces, InstrumentPanel.rects().get(look, Rect2()))


## The dial `r` (panel pixels) on the 2D panel's pieces [[TextureRect, region], ...]; no area when no piece shows it.
static func on_panel(pieces: Array, r: Rect2) -> Rect2:
	for p in pieces:
		var reg: Rect2 = p[1]
		if reg.has_area() and r.has_area() and reg.grow(1.0).encloses(r):
			var on: Rect2 = p[0].get_global_rect()
			var k := on.size / reg.size
			return Rect2(on.position + (r.position - reg.position) * k, r.size * k)
	return Rect2()


func in_cockpit(cam: Camera3D) -> Rect2:
	if cam == null or model == null or model.cockpit == null:
		return Rect2()
	var out := Rect2()
	for c in model.cockpit.item_corners(look):
		if cam.is_position_behind(c):
			return Rect2()
		var p := cam.unproject_position(c)
		out = Rect2(p, Vector2(0.01, 0.01)) if not out.has_area() else out.expand(p)
	return out if out.has_area() and out.intersects(Rect2(Vector2.ZERO, size)) else Rect2()


func _set_at(r: Rect2) -> void:
	if r.position.distance_to(at.position) > 0.5 or r.size.distance_to(at.size) > 0.5:
		at = r
		queue_redraw()


func _draw() -> void:
	if not at.has_area():
		return
	var c := at.get_center()
	var r := maxf(at.size.x, at.size.y) * 0.5 + GROW
	draw_arc(c, r, 0.0, TAU, 64, Color(0, 0, 0, 0.65), WIDTH + 4.0, true)
	draw_arc(c, r, 0.0, TAU, 64, ScenicTheme.ACCENT, WIDTH, true)
