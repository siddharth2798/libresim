class_name G1000Mfd
extends Display
## Multi-function display in the style of a Garmin G1000 NXi (original drawing, generic look, no maker marks):
## NAV / COM bar on top (g1000_bars.gd), the engine indication strip down the left (g1000_eis.gd, ranges from
## aircraft.json limits.gauges) and the moving map page filling the rest (g1000_map.gd, a child Control that reuses the
## in-flight map's imagery and symbols, with the GS / TRK / ETE fields), the page title and a softkey row.
## 800 x 600 design px. Used from panel.json with "kind": "display". Reads Props only; the EIS is on whenever the bus
## is (systems/electrical/powered), the map and data fields need systems/electrical/avionics_powered.
## Wheel over the map = range (controls/g1000/map_range_nm, G1000Map.RANGES).

const MAP_R := Rect2(160, 40, 640, 536)  # design px; the map child draws over this, the softkeys sit below it
const KEYS := ["ENGINE", "", "MAP", "DCLTR", "", "", "", "", "", "", "", "CHKLIST"]

var map: G1000Map


func _init() -> void:
	design = Vector2(800, 600)


func _ready() -> void:
	super._ready()
	map = G1000Map.new()
	map.name = "Map"
	add_child(map)
	resized.connect(_place_map)
	_place_map()


func _place_map() -> void:
	if map == null:
		return
	var s := minf(size.x / design.x, size.y / design.y)
	map.position = MAP_R.position * s
	map.size = MAP_R.size * s


func _paint() -> void:
	var bus := Props.get_b("systems/electrical/powered", true)
	var avn := bus and Props.get_b("systems/electrical/avionics_powered", true)
	if map != null:
		map.visible = avn
		if avn and not _dry:
			map.queue_redraw()
	if not bus:
		return
	G1000Bars.top(self, false)
	if avn:
		txt(Vector2(480, 20), "MAP - NAVIGATION MAP", 15, WHITE, 0)
		hot(MAP_R, "map")
	G1000Eis.draw(self)
	_softkeys()


func _softkeys() -> void:
	var y := 576.0
	fill(Rect2(MAP_R.position.x, y, MAP_R.size.x, 24), G1000Bars.BAR)
	var w := MAP_R.size.x / KEYS.size()
	for i in KEYS.size():
		var r := Rect2(MAP_R.position.x + i * w + 2, y + 2, w - 4, 20)
		frame(r, G1000Bars.EDGE, 1.0)
		if KEYS[i] != "":
			txt_fit(r.get_center(), KEYS[i], 11, w - 6, WHITE, 0, 8)


func _wheel(id: String, dir: float) -> void:
	if id == "map":
		Props.set_v("controls/g1000/map_range_nm", G1000Map.step_range(G1000Map.range_nm(), -dir))


func _press(id: String, button: int, _p: Vector2) -> void:
	if id == "map":
		_wheel(id, 1.0 if button == MOUSE_BUTTON_LEFT else -1.0)
