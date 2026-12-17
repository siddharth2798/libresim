class_name RegionMark
extends RefCounted
## The download symbol of an airport whose scenery region is not installed: an arrow into a tray with the size under it; a
## ring that fills with the percentage while the region comes in. At the right of the airport in the drop-down list and in
## the field (airport_search.gd) and over the chosen airport on the map. Pure drawing from what the autoload Scenery says.

const W := 58.0  # the room it takes, px
const HEAD := 15.0  # the symbol's height; the text goes under it
const TEXT_PX := 11

static var _of := {}  # airport -> region (the runway list is long; which region an airport is in never changes)


## The region this airport needs and the game does not have, "" when it can be flown from.
static func lacks(icao: String) -> String:
	if not SceneryStore.managed() or icao == "":
		return ""
	var r: String = _of.get(icao, "")
	if r == "":
		r = SceneryRegions.of_airport(icao)
		_of[icao] = r
	return "" if r == "" or SceneryStore.has(r) else r


## "0.8 GB", "34 %", "next", "unpacking"
static func text(region: String) -> String:
	match Scenery.status(region):
		"waiting": return "next"
		"unpacking": return "unpacking"
		"loading": return "%d %%" % int(100.0 * Scenery.part(region))
	return UpdateFeed.size_text(SceneryStore.download_bytes(region))


## One line for tooltips and the Fly button's hint.
static func tip(region: String) -> String:
	var name := SceneryRegions.label(region)
	if Scenery.status(region) == "missing":
		return "The %s scenery is not installed (%s)" % [name, UpdateFeed.size_text(SceneryStore.download_bytes(region))]
	return "The %s scenery is on its way" % name


## The Fly button while the start's region is missing.
static func button_text(region: String) -> String:
	var name := SceneryRegions.label(region)
	match Scenery.status(region):
		"missing": return "Get %s" % name
		"loading": return "Getting %s, %d %%" % [name, int(100.0 * Scenery.part(region))]
	return "Getting %s" % name


## Draw it centred on `c`.
static func draw(ci: CanvasItem, c: Vector2, region: String, tone := ScenicTheme.ACCENT) -> void:
	var font := ScenicTheme.font("medium")
	var t := text(region)
	var top := c.y - (HEAD + 2.0 + TEXT_PX) * 0.5
	var mid := Vector2(c.x, top + HEAD * 0.5)
	if Scenery.status(region) in ["loading", "unpacking"]:
		ci.draw_arc(mid, 6.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 2.5, true)
		var p := clampf(Scenery.part(region), 0.02, 1.0)
		ci.draw_arc(mid, 6.0, -PI * 0.5, -PI * 0.5 + TAU * p, 24, tone, 2.5, true)
	else:
		ci.draw_line(mid + Vector2(0, -7.0), mid + Vector2(0, 2.5), tone, 2.0, true)
		ci.draw_polyline(PackedVector2Array([mid + Vector2(-4.0, -1.5), mid + Vector2(0, 2.5), mid + Vector2(4.0, -1.5)]), tone, 2.0, true)
		ci.draw_polyline(PackedVector2Array([mid + Vector2(-7.0, 3.0), mid + Vector2(-7.0, 6.5), mid + Vector2(7.0, 6.5), mid + Vector2(7.0, 3.0)]), tone, 2.0, true)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x
	ci.draw_string(font, Vector2(c.x - w * 0.5, top + HEAD + 1.0 + font.get_ascent(TEXT_PX)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX, ScenicTheme.TEXT)


## Over the chosen airport on the map: the same on a dark plate, so it reads on any imagery.
static func draw_on_map(ci: CanvasItem, over: Vector2, region: String) -> void:
	var plate := Rect2(over - Vector2(W * 0.5 + 4.0, 38.0), Vector2(W + 8.0, 36.0))
	ci.draw_style_box(MenuTheme.box(Color(0.04, 0.07, 0.11, 0.88), 8, Color(1, 1, 1, 0.2), 0.0), plate)
	draw(ci, plate.get_center(), region)


## On every row of the airport list whose region is missing. `ids`: the airport of each row.
static func draw_rows(list: ItemList, ids: Array) -> void:
	var down := list.get_v_scroll_bar().value
	for i in mini(ids.size(), list.item_count):
		var r := lacks(str(ids[i]))
		if r == "":
			continue
		var box := list.get_item_rect(i)
		var y := box.get_center().y - down
		if y > -40.0 and y < list.size.y + 40.0:
			draw(list, Vector2(list.size.x - W * 0.5 - 18.0, y), r)  # left of the scroll bar
