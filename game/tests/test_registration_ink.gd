extends Node
## The tail number reads on every paint (aircraft/common/registration_ink.gd), and the pilot can choose its colour on the livery
## page. The paint of the ready-made designs is worked out on the CPU (number_paint.gd); the letters are plain bars.

const NumberPaint := preload("res://tests/number_paint.gd")


## White bars on nothing, about the shape of six letters.
func _bars() -> Image:
	var g := Image.create(226, 50, false, Image.FORMAT_RGBA8)
	g.fill(Color(1, 1, 1, 0))
	for i in 6:
		g.fill_rect(Rect2i(i * 40, 0, 26, 50), Color.WHITE)
	return g


## Share of the outer edge of the bars where the paint next to them is too close to the number's colour.
func _lost_edge(img: Image, at: Rect2i, g: Image) -> float:
	var n := 0
	var lost := 0
	for y in range(3, at.size.y - 3):
		for x in range(1, at.size.x - 1):
			var left := g.get_pixel(x - 1, y).a < 0.5
			if g.get_pixel(x, y).a < 0.5 or not (left or g.get_pixel(x + 1, y).a < 0.5):
				continue
			var out := -1 if left else 1
			var p := at.position + Vector2i(x, y)
			var ink := Livery.luma(img.get_pixelv(p - Vector2i(out * 3, 0)))  # well inside the bar
			n += 1
			var step := 0.0
			for d in range(1, 5):  # the edge itself is a few soft pixels wide
				step = maxf(step, absf(ink - Livery.luma(img.get_pixelv(p + Vector2i(out * d, 0)))))
			lost += int(step < 0.3)
	return float(lost) / maxi(n, 1)


func _designs(id: String) -> String:
	var def := AircraftDef.load_def(id)
	var looks := {"factory": {}}
	for d in LiveryReady.for_aircraft(id):
		looks[d.key] = {"ready": d.key, "colors": d.colors[id]}
	var own := str(def.section("registration").texture)
	var steps := RegistrationPaint.plan(def.section("registration"), "X").filter(func(s): return s.texture == own)
	var g := _bars()
	for k in looks:
		for s in steps:
			var w := NumberPaint.window(def, looks[k], s)
			RegistrationPaint.stamp_steps(w.img, [w.step], {true: g, false: g}, w.layers)
			var at := RegistrationPaint.fit(w.step.box, w.step.align, g.get_size())
			var fitted := g.duplicate() as Image
			fitted.resize(at.size.x, at.size.y, Image.INTERPOLATE_LANCZOS)
			var lost := _lost_edge(w.img, at, fitted)
			if lost > 0.03:
				return "%s, %s: %d %% of the number's edge is lost in the paint" % [id, k, roundi(lost * 100.0)]
	return ""


func test_number_reads_on_every_design_c172() -> String:
	return _designs("c172")


func test_number_reads_on_every_design_c208() -> String:
	return _designs("c208")


func test_number_reads_on_every_design_a320() -> String:
	return _designs("a320")


func test_number_outline_only_where_it_is_needed() -> String:
	var g := _bars()
	var r := Rect2i(20, 20, 226, 50)
	var img := Image.create(270, 90, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	RegistrationInk.draw(img, g, r, Color(0.05, 0.16, 0.38), null)
	if img.get_pixel(18, 45) != Color.WHITE:
		return "a number that reads gets no outline: %s" % img.get_pixel(18, 45)
	img.fill(Color.WHITE)
	RegistrationInk.draw(img, g, r, Color(0.05, 0.16, 0.38), Color("#f0f0f0"))
	if Livery.luma(img.get_pixel(30, 45)) < 0.9 or Livery.luma(img.get_pixel(18, 45)) > 0.3:
		return "a chosen white number on white stays white with a dark outline: %s %s" % [img.get_pixel(30, 45), img.get_pixel(18, 45)]
	return ""


func test_number_colour_is_saved_checked_and_read_from_the_command_line() -> String:
	var ok := Livery.repair_setup({"c172": {"number": "#C8102E"}, "c208": {"number": "red"}, "a320": {"number": 5}})
	if ok != {"c172": {"number": "#c8102e"}}:
		return "a colour is kept, anything else is dropped: %s" % [ok]
	var cli := Livery.repair_setup(Livery.parse_cli("c208:number=#ffffff", "c172"))
	return "" if cli == {"c208": {"number": "#ffffff"}} else "--livery=c208:number=#ffffff: %s" % [cli]


## The number the atlas carries sits in a box no colour mask touches: on new paint that box stayed white.
func test_baked_number_is_painted_again_on_new_paint() -> String:
	var def := AircraftDef.load_def("c172")
	for a in PaintPipeline.plan(def, "4X-CHV", {"colors": {"body": "#aa0000"}}):
		if a.steps.size() != (0 if a.atlas == "tail" else 2):
			return "%s: the old number and its white box stay on red paint (%d steps)" % [a.rel, a.steps.size()]
	return ""


func test_number_colour_reaches_the_paint_plan() -> String:
	var def := AircraftDef.load_def("c172")
	var own := PaintPipeline.plan(def, "VT-ABC", {"number": "#c8102e"})
	var auto := PaintPipeline.plan(def, "VT-ABC", {})
	if own.size() != 2 or own[0].steps[0].ink != Color("#c8102e") or auto[0].steps[0].ink != null:
		return "the step carries the chosen colour, null for automatic: %s" % [own]
	if own[0].key == auto[0].key:
		return "another number colour needs another texture: %s" % own[0].key
	if PaintPipeline.plan(def, "4X-CHV", {"number": "#c8102e"}).size() != 2:
		return "the baked number is painted again in the chosen colour"
	return ""


func test_livery_page_sets_the_number_colour() -> String:
	var keep: Dictionary = Session.setup.duplicate(true)
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.aircraft = "c208"
	var page: Control = SheetFrame.make_page("res://ui/menu/livery_page.gd")
	add_child(page)
	page._sync()
	var err := _use(page)
	page.queue_free()
	Session.setup = keep
	return err


func _use(page: Control) -> String:
	var auto := page._number.find_child("Automatic", true, false) as Button
	if auto == null or not page._number.visible or not auto.button_pressed:
		return "the page starts with an Automatic tail number"
	var chip: Control = page._number.find_child("Swatches", true, false).get_child(5)
	(chip.get_child(0) as Button).pressed.emit()
	var want := Livery.to_hex(chip.get_meta("color"))
	if Livery.entry(Session.setup.livery, "c208") != {"number": want} or auto.button_pressed:
		return "a swatch should store the colour and end Automatic: %s" % [Session.setup.livery]
	if FlowValues.rail_value("livery", Session.setup) != "number colour":
		return "the menu says what changed: %s" % FlowValues.rail_value("livery", Session.setup)
	page.pick_ready("scarlet")
	if Livery.entry(Session.setup.livery, "c208").get("number", "") != want:
		return "the pilot's number colour stays with another design"
	auto = page._number.find_child("Automatic", true, false) as Button
	auto.pressed.emit()
	if Livery.entry(Session.setup.livery, "c208").has("number") or not auto.button_pressed:
		return "Automatic takes the colour out again: %s" % [Session.setup.livery]
	var shown := (page._number.find_child("Current", true, false) as ColorPickerButton).color
	if Livery.to_hex(shown) == want:
		return "the colour button still shows the old choice after Automatic"
	page._preview.inked.emit(Color("#141a24"))
	shown = (page._number.find_child("Current", true, false) as ColorPickerButton).color
	if Livery.to_hex(shown) != "#141a24" or not auto.button_pressed:
		return "in Automatic the colour button shows the colour that was painted: %s" % shown
	var edge := page._number.find_child("Edge", true, false) as ReferenceRect
	if edge == null or edge.editor_only or edge.mouse_filter != Control.MOUSE_FILTER_IGNORE or edge.get_index() == 0:
		return "a dark colour needs an edge over the fill of its button, and it takes no clicks"
	page.set_number(Color.RED)
	page.reset_livery()
	return "" if Livery.entry(Session.setup.livery, "c208").is_empty() else "Reset leaves nothing: %s" % [Session.setup.livery]


## The turntable is a stretched SubViewportContainer: it resized the letters' viewport to its panel and cut the number short.
func test_number_is_drawn_whole_on_the_turntable() -> String:
	var host := SubViewportContainer.new()
	host.stretch = true
	host.size = Vector2(300, 200)
	add_child(host)
	RegistrationPaint.render_glyphs(host, "VT-CVN", false)
	var views := host.find_children("*", "SubViewport", true, false)
	var wide := 0 if views.is_empty() else (views[0] as SubViewport).size.x
	var need := 0.0 if views.is_empty() else (views[0].get_child(0) as Label).get_combined_minimum_size().x
	host.queue_free()
	return "" if need > 300.0 and wide >= need else "the letters need %d px, their picture has %d" % [need, wide]


func test_turntable_centres_the_next_aircraft() -> String:
	var view: Control = preload("res://ui/menu/livery_preview.gd").new()
	var holder := Node3D.new()
	add_child(holder)
	var model := MeshInstance3D.new()
	model.mesh = BoxMesh.new()
	model.position = Vector3(2, 1, 0)
	holder.add_child(model)
	holder.position = Vector3(50, 0, 7)  # where the last aircraft left it
	view._holder = holder
	view._root = holder
	view._frame()
	var at := model.global_position
	holder.queue_free()
	view.free()
	return "" if at.length() < 0.01 else "the aircraft stands %s m from the middle" % at
