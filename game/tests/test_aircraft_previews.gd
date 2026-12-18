extends Node
## The aircraft pictures on the Aircraft tab (preview.jpg, ui/menu/aircraft_chip.gd and aircraft_hero.gd) all come from
## tests/render_aircraft_previews.gd, so they share one size, sky, angle and light. The Grand Caravan EX once had a Blender
## render on a flat grey background that looked out of place beside the others.

const RENDER := preload("res://tests/render_aircraft_previews.gd")


func _picture(id: String) -> Image:
	var p := AircraftDef.load_def(id).path("preview")
	if not FileAccess.file_exists(p):
		return null
	var img := Image.new()
	return img if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(p)) == OK else null


## Mean colour of the top rows of the picture: the render tool's sky.
func _sky(img: Image) -> Color:
	var sum := Color(0, 0, 0, 0)
	var n := 0
	for y in range(0, 24, 4):
		for x in range(0, img.get_width(), 40):
			sum += img.get_pixel(x, y)
			n += 1
	return sum / float(n)


func test_aircraft_previews_come_from_the_render_tool() -> String:
	var first := Color()
	var first_id := ""
	for id in AircraftDef.list_ids():
		var img := _picture(id)
		if img == null:
			return "'%s' has no readable preview.jpg (render it with tests/render_aircraft_previews.tscn)" % id
		if img.get_size() != RENDER.SIZE:
			return "'%s' picture is %s, the render tool makes %s" % [id, img.get_size(), RENDER.SIZE]
		var sky := _sky(img)
		if sky.b - sky.r < 0.08:
			return "'%s' picture has no blue sky at the top (%s): not made by tests/render_aircraft_previews.gd" % [id, sky]
		if first_id == "":
			first = sky
			first_id = id
		elif absf(sky.r - first.r) + absf(sky.g - first.g) + absf(sky.b - first.b) > 0.08:
			return "'%s' sky %s differs from '%s' sky %s: render every aircraft with the same tool" % [id, sky, first_id, first]
	return ""
