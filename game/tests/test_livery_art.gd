extends Node
## Art over whole regions (livery_view.gd, livery_art.gd) and the ready-made liveries: the skin is found on both sides from nose
## to tail, pictures fill their region and read the right way round, every design exists for every aircraft. The drawing
## itself needs a renderer: tests/debug_livery_thumbs.tscn.

const IDS := ["c172", "c208", "a320"]
const AIRLINES := ["indigo", "air india", "spicejet", "akasa", "vistara", "emirates", "lufthansa", "british", "singapore", "qatar",
	"cathay", "southwest", "delta", "united", "airasia", "etihad", "klm", "qantas"]


func _corners(id: String, atlas_id: String) -> Array:
	var def := AircraftDef.load_def(id)
	var lv := Livery.of(def)
	return LiveryView.split(lv.view, LiveryView.collect(def, lv.view, atlas_id, def.dir + "/" + str(lv.atlases[atlas_id])))


func test_livery_art_reaches_both_sides_from_nose_to_tail() -> String:
	for id in IDS:
		var view: Dictionary = Livery.of(AircraftDef.load_def(id)).view
		if view.is_empty():
			return "%s has no side view: a picture cannot cover its sides" % id
		var bins := [{}, {}]
		var fin := [0, 0]
		var a := LiveryView.to_view(view, view.root[0])
		for atlas_id in view.parts:
			var sides := _corners(id, atlas_id)
			for i in 2:
				for uv in sides[i].uv:
					bins[i][clampi(int(uv.x * 20.0), 0, 19)] = true
					fin[i] += 1 if uv.x > a.x and uv.y < a.y - 0.1 else 0
		for i in 2:
			if bins[i].size() < 20 or fin[i] < 20:
				return "%s side %d: skin in %d of 20 parts of the length, %d corners on the fin" % [id, i, bins[i].size(), fin[i]]
	return ""


## The tailplane is not part of the fin: its roots once took the picture's colour over the whole span (Caravan).
func test_livery_art_leaves_the_tailplane_alone() -> String:
	var def := AircraftDef.load_def("c208")
	var view: Dictionary = Livery.of(def).view
	for s in LiveryView.collect(def, view, "tail", def.dir + "/models/exterior_tail.png"):
		if s.half > 0.2:
			return "the fin of the Caravan is 0.1 m thick, taken %.2f m wide" % s.half
	return ""


func test_livery_picture_fills_the_region_and_never_leaves_the_picture() -> String:
	for part in [LiveryView.SIDE, LiveryView.FIN]:
		for id in IDS:
			var aspect := LiveryView.aspect(Livery.of(AircraftDef.load_def(id)).view, part)
			for size in [Vector2i(1600, 900), Vector2i(900, 1600), Vector2i(3000, 300)]:
				for l in [{"scale": 1.0, "dx": 0.0, "dy": 0.0}, {"scale": 2.0, "dx": 1.0, "dy": -1.0}, {"scale": 1.0, "dx": -1.0, "dy": 1.0}]:
					var c := LiveryArt.crop(size.x, size.y, aspect, l, false)
					var lo := c.position - c.size * 0.5
					var hi := c.position + c.size * 0.5
					if lo.x < -0.001 or lo.y < -0.001 or hi.x > 1.001 or hi.y > 1.001:
						return "%s %s %s shows past the edge of the picture: %s" % [id, size, l, c]
					var shown: float = c.size.x * size.x / (c.size.y * size.y)
					if absf(shown / aspect - 1.0) > 0.02:
						return "%s: the picture is stretched, %.2f in a region of %.2f" % [id, shown, aspect]
	var left := LiveryArt.crop(3000, 300, 2.0, {"scale": 1.0, "dx": 1.0, "dy": 0.0}, false).position.x
	var right := LiveryArt.crop(3000, 300, 2.0, {"scale": 1.0, "dx": 1.0, "dy": 0.0}, true).position.x
	return "" if left < 0.5 and right > 0.5 else "sliding right moves the picture right, and towards the same end on the other side: %.2f %.2f" % [left, right]


## The badge on the other side is turned with the sheet: where the sheet runs upside down (A320) the picture must too.
func test_livery_badges_read_upright_on_the_other_side() -> String:
	for id in IDS:
		var lv := Livery.of(AircraftDef.load_def(id))
		for slot in lv.stickers:
			var atlas := (load("res://aircraft/%s/%s" % [id, lv.atlases[slot.atlas]]) as Texture2D).get_size()
			var side: Dictionary = _corners(id, slot.atlas)[1]
			var box := Rect2(Vector2(slot.mirror_box[0], slot.mirror_box[1]) / atlas, Vector2(slot.mirror_box[2], slot.mirror_box[3]) / atlas)
			var up := 0.0
			for t in range(0, side.pts.size(), 3):
				var mid: Vector2 = (side.pts[t] + side.pts[t + 1] + side.pts[t + 2]) / 3.0
				if not box.has_point(mid):
					continue
				for k in 3:
					up += (side.pts[t + k].y - mid.y) * (side.uv[t + k].y - (side.uv[t].y + side.uv[t + 1].y + side.uv[t + 2].y) / 3.0)
			if up == 0.0:
				return "%s %s: no skin under the box of the other side" % [id, slot.key]
			if (up < 0.0) != (slot.mirror_turn == 180):
				return "%s %s: the picture is upside down on the other side" % [id, slot.key]
	return ""


func test_livery_ready_designs_are_complete() -> String:
	if LiveryReady.designs().size() < 10:
		return "only %d ready-made liveries" % LiveryReady.designs().size()
	for id in IDS:
		var lv := Livery.of(AircraftDef.load_def(id))
		var keys: Array = lv.regions.map(func(r): return r.key)
		var want := LiveryView.aspect(lv.view, LiveryView.ALL)
		for d in LiveryReady.designs():
			for word in AIRLINES:
				if (str(d.name) + " " + str(d.note)).to_lower().contains(word):
					return "%s names an airline" % d.name
			if not LiveryReady.has(id, d.key) or not ResourceLoader.exists(LiveryReady.art_path(id, d.key)) or not ResourceLoader.exists(LiveryReady.thumb_path(id, d.key)):
				return "%s has no picture or thumbnail for %s (tools/39_ready_liveries.py, tests/debug_livery_thumbs.tscn)" % [d.name, id]
			var s := (load(LiveryReady.art_path(id, d.key)) as Texture2D).get_size()
			if absf(s.x / s.y / want - 1.0) > 0.01:
				return "%s %s: %s does not fit a side view of %.2f" % [id, d.key, s, want]
			for k in d.colors[id]:
				if not keys.has(k) or Livery.parse_hex(d.colors[id][k]) == null:
					return "%s %s: bad colour %s" % [id, d.key, k]
	return ""


func test_livery_ready_and_cover_survive_a_save() -> String:
	var kept := Livery.repair_setup({"a320": {"ready": "monsoon", "stickers": {"side": {"image": "a.png", "fit": "cover"}, "fin": {"image": "b.png", "fit": "bad"}}}, "c172": {"ready": "no-such"}})
	if kept.get("a320", {}).get("ready", "") != "monsoon" or kept.a320.stickers.side.get("fit", "") != "cover" or kept.a320.stickers.fin.has("fit"):
		return "kept: %s" % [kept]
	return "" if not kept.has("c172") else "an unknown design should be dropped: %s" % [kept]


func test_livery_plan_paints_art_and_keeps_badges_apart() -> String:
	var def := AircraftDef.load_def("a320")
	var plan := PaintPipeline.plan(def, "", {"stickers": {"side": {"image": "a.png", "fit": "cover"}, "fin": {"image": "b.png"}}})
	if plan.size() != 1 or plan[0].layers.size() != 1 or plan[0].stickers.size() != 1 or not plan[0].livery:
		return "one covering picture and one badge on one sheet: %s" % [plan]
	var a: Array = PaintPipeline.plan(def, "", {"ready": "monsoon"})
	var b: Array = PaintPipeline.plan(def, "", {"ready": "scarlet"})
	if a.is_empty() or b.is_empty() or a[0].key == b[0].key:
		return "two designs need two textures: %s %s" % [a, b]
	return "" if PaintPipeline.plan(def, "", {}).is_empty() else "factory paint plans nothing"


func test_registration_stays_readable_on_any_paint() -> String:
	var img := Image.create(80, 40, false, Image.FORMAT_RGBA8)
	var navy := Color(0.05, 0.16, 0.38)
	for paint in [Color("#0c1c3d"), Color("#4b1f4f"), Color("#1f2f86")]:
		img.fill(paint)
		var c := RegistrationPaint.readable(img, Rect2i(5, 5, 60, 20), navy)
		if c.get_luminance() < 0.8:
			return "navy number on %s should turn white, got %s" % [paint, c]
	img.fill(Color("#1b3f94"))  # Monsoon on the C172, whose own number is grey: it was hard to read
	if RegistrationPaint.readable(img, Rect2i(5, 5, 60, 20), Color(0.64, 0.647, 0.625)).get_luminance() < 0.8:
		return "a grey number on deep blue should turn white"
	img.fill(Color.WHITE)
	return "" if RegistrationPaint.readable(img, Rect2i(5, 5, 60, 20), navy) == navy else "a number that reads well keeps its colour"


func test_livery_page_picks_a_design_and_goes_back() -> String:
	var keep: Dictionary = Session.setup.duplicate(true)
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.aircraft = "a320"
	Session.setup.livery = {"a320": {"stickers": {"side": {"image": "a.png", "fit": "cover"}, "fin": {"image": "b.png"}}}}
	var page: Control = SheetFrame.make_page("res://ui/menu/livery_page.gd")
	add_child(page)
	page._sync()
	page.pick_ready("scarlet")
	var e := Livery.entry(Session.setup.livery, "a320")
	var err := ""
	if e.get("ready", "") != "scarlet" or e.get("colors", {}).get("engines", "") != "#d5121e":
		err = "picking a design should store it with its colours: %s" % [e]
	elif e.stickers.has("side") or not e.stickers.has("fin"):
		err = "a picture that hides the design goes, a badge stays: %s" % [e]
	elif not FlowValues.rail_value("livery", Session.setup).begins_with("Scarlet"):
		err = "the menu should name the design: %s" % FlowValues.rail_value("livery", Session.setup)
	elif page._regions.get_child_count() != 2:
		err = "only wings and engines are left to colour under a design, got %d" % page._regions.get_child_count()
	else:
		page.pick_ready("")
		page.reset_livery()
		if not Livery.entry(Session.setup.livery, "a320").is_empty():
			err = "factory should leave nothing: %s" % [Session.setup.livery]
	page.queue_free()
	Session.setup = keep
	return err


## "Up" moved a picture down: the sheet's rows run downwards.
func test_livery_up_slider_moves_a_picture_up() -> String:
	var slots: Control = preload("res://ui/menu/livery_slots.gd").new()
	add_child(slots)
	slots.bind([{"key": "side", "label": "Side", "box": [0, 0, 100, 100]}], {"side": {"image": "a.png", "scale": 0.5}}, true)
	var got := []
	slots.edited.connect(func(_k: String, f: Dictionary) -> void: got.append(f))
	var sliders := slots.find_children("*", "HSlider", true, false)
	(sliders[2] as HSlider).value = 1.0
	slots.queue_free()
	if got.is_empty():
		return "the slider sent nothing"
	var r: Dictionary = LiveryStickers.fit(10, 10, {"box": [0, 0, 100, 100], "scale": 0.5, "dx": 0.0, "dy": got[0].dy})
	return "" if r.rect.position.y < 1.0 else "Up put the picture at row %.0f" % r.rect.position.y
