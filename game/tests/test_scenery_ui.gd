extends Node
## The scenery cards and screens of a packaged game: the first start (ui/menu/scenery_first_card.gd, scenery_screen.gd), the
## download symbol and the Fly button (region_mark.gd, airport_search.gd, fly_bar.gd), what is asked before a flight
## (scenery_gate.gd, scenery_get_card.gd) and Options > Scenery (scenery_tab.gd). No network, scratch folders only.

const DIR := "user://scenery_ui_test"

var _fx: SceneryFixture
var _nodes: Array[Node] = []
var _keep := {}


func _begin(installed: Array = []) -> void:
	if _keep.is_empty():
		_keep = {"setup": Session.setup.duplicate(true), "skip": Session.skip_menu, "save": Session.save_path}
	Session.skip_menu = false
	Session.save_path = "user://_scenery_ui_test.json"
	if _fx != null:
		_fx.end()
	_fx = SceneryFixture.new(DIR, installed)


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if _fx != null:
		_fx.end()
		_fx = null
	if not _keep.is_empty():
		Session.end_lesson()
		Session.setup = _keep.setup
		Session.skip_menu = _keep.skip
		Session.save_path = _keep.save
		_keep = {}


func _add(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func _loader() -> SceneryInstall:
	return _add(SceneryFixture.Loader.new())


func _screen() -> Control:
	var s: Control = load("res://ui/menu/start_screen.tscn").instantiate()
	s.dry_run = true
	return _add(s)


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


static func _texts(n: Node) -> String:
	return "\n".join(n.find_children("*", "Label", true, false).map(func(l): return l.text))


func test_first_start_takes_the_starter_and_what_is_ticked() -> String:
	_begin()
	var l := _loader()
	var c: SceneryFirstCard = _add(SceneryFirstCard.new(l))
	if c.view != "pick" or c.rows.size() != 4 or c.rows.mumbai_pune.pickable or c.rows.mumbai_pune.mark != "on":
		return "four regions, the starter fixed and ticked: %s" % c.view
	if c.sum.text != "Download 680 MB · 966 MB on disk" or not _texts(c).contains("github.com, which sees your IP address"):
		return "sum: %s" % c.sum.text
	var press := InputEventAction.new()
	press.action = "ui_accept"
	press.pressed = true
	c.rows.kerala._gui_input(press)
	if c.picked != ["mumbai_pune", "kerala"] or not c.sum.text.begins_with("Download 1.4 GB") or c.map.states != {"mumbai_pune": "on", "kerala": "on"}:
		return "Kerala ticked: %s, %s" % [c.picked, c.sum.text]
	c.buttons[0].pressed.emit()
	return "" if l.queue == ["mumbai_pune", "kerala"] and c.view == "loading" else "Download: %s, %s" % [l.queue, c.view]


## The first start says where the scenery goes, the whole path, and Change… puts it in a folder inside the one picked.
func test_first_start_names_the_folder_and_changes_it() -> String:
	_begin()
	var c: SceneryFirstCard = _add(SceneryFirstCard.new(_loader()))
	if c.folder == null or c.folder.text != "Saves to " + SceneryStore.root() or c.change == null or c.change.text != "Change…":
		return "the pick step names the folder in full and offers Change…: %s" % (c.folder.text if c.folder != null else "no line")
	if c.buttons[0].text != "Download" or c.change.focus_next == NodePath():
		return "Download keeps the focus and Change… is in the Tab ring"
	c.use_folder(_fx.path("elsewhere"))
	var want := _fx.path("elsewhere").path_join(SceneryStore.FOLDER)
	if SceneryStore.root() != want or c.folder.text != "Saves to " + want or c.view != "pick":
		return "after Change…: root %s, line '%s', step %s" % [SceneryStore.root(), c.folder.text, c.view]
	return "" if DirAccess.dir_exists_absolute(want) else "the folder is made"


func test_start_is_there_as_soon_as_the_starter_is_in() -> String:
	_begin()
	var l := _loader()
	var c: SceneryFirstCard = _add(SceneryFirstCard.new(l))
	var gone := []
	c.go_on.connect(func(): gone.append(1))
	l.get_regions(["mumbai_pune", "kerala"])
	if c.buttons.any(func(b): return b.text == "Start"):
		return "nothing to fly over yet"
	_fx.put("mumbai_pune")
	l._next()
	if not gone.is_empty() or c.buttons[0].text != "Start" or not _texts(c).contains("Maharashtra is ready"):
		return "the starter is in: offer Start, do not jump: %s" % c.buttons[0].text
	_fx.put("kerala")
	l._next()
	return "" if gone == [1] else "everything is in: the game goes on by itself"


func test_every_step_of_the_first_start_has_a_way_out() -> String:
	for s in [["idle", "pick", "Download"], ["downloading", "loading", "Read the handbook while you wait"], ["paused", "loading", "Read the handbook while you wait"], ["failed", "failed", "Try again"], ["full", "full", "Check again"], ["wrong", "wrong", "Choose another file"]]:
		_begin()
		var l := _loader()
		var c: SceneryFirstCard = _add(SceneryFirstCard.new(l))
		if s[0] != "idle":
			l.queue = ["mumbai_pune"]
		l._set_state(s[0], "No connection.")
		if c.view != s[1] or c.buttons[0].text != s[2]:
			return "%s: %s, first button '%s'" % [s[0], c.view, c.buttons[0].text]
		var quits := []
		c.quit_pressed.connect(func(): quits.append(1))
		c._input(_esc())
		if quits.is_empty() != (s[0] == "wrong"):
			return "%s: Esc should %s" % [s[0], "go back" if s[0] == "wrong" else "quit (the download goes on next time)"]
	return ""


func test_the_file_step_names_what_to_bring() -> String:
	_begin(["mumbai_pune"])
	var l := _loader()
	var c: SceneryGetCard = _add(SceneryGetCard.make(["kerala"], "", "Back", l))
	c.to_file(true)
	if c.view != "file" or not _texts(c).contains("libresim-scenery-kerala-%s.tar.gz" % SceneryFixture.ID) or _texts(c).contains("konkan"):
		return "the card should name Kerala's file only: %s" % _texts(c)
	c._input(_esc())
	return "" if c.view == "ask" else "Back returns to the question: %s" % c.view


func test_the_screen_shows_the_credit_and_goes_on() -> String:
	_begin()
	var s: Control = load("res://ui/menu/scenery_screen.tscn").instantiate()
	s.dry_run = true
	s.loader = _loader()
	_add(s)
	if s.get_node_or_null("Credits") == null:
		return "the picture is licensed map imagery: its credit line must show"
	s.card.quit_pressed.emit()
	if s.quits != 1:
		return "Quit should quit"
	s.loader.get_regions(["mumbai_pune"])
	_fx.put("mumbai_pune")
	s.loader._next()
	return "" if s.went_on else "the first launch should go on by itself"


func test_symbol_says_size_then_how_far() -> String:
	_begin(["mumbai_pune"])
	if RegionMark.lacks("VABB") != "" or RegionMark.lacks("VOCI") != "kerala" or RegionMark.lacks("") != "":
		return "Mumbai is there, Kochi is not"
	if RegionMark.text("kerala") != "750 MB" or RegionMark.button_text("kerala") != "Get Kerala and Lakshadweep" or not RegionMark.tip("kerala").contains("not installed"):
		return "%s / %s" % [RegionMark.text("kerala"), RegionMark.button_text("kerala")]
	Scenery.queue = ["kerala", "karnataka"]
	Scenery.state = "downloading"
	Scenery.done = 300_000_000
	if RegionMark.text("kerala") != "40 %" or RegionMark.button_text("kerala") != "Getting Kerala and Lakshadweep, 40 %" or RegionMark.text("karnataka") != "next":
		return "%s / %s / %s" % [RegionMark.text("kerala"), RegionMark.button_text("kerala"), RegionMark.text("karnataka")]
	_fx.put("kerala")
	return "" if RegionMark.lacks("VOCI") == "" else "installed: no symbol"


func test_symbol_sits_at_the_right_of_the_field() -> String:
	var f := LineEdit.new()
	f.size = Vector2(440, 60)
	_add(f)
	var r := AirportFieldLook.mark_rect(f)
	return "" if r.end.x <= f.size.x - AirportFieldLook.PAD_R and r.position.x > f.size.x * 0.5 else "symbol at %s" % r


func test_fly_becomes_get_and_the_flight_waits() -> String:
	_begin(["mumbai_pune"])
	Session.setup.airport = "VOCI"
	Session.setup.route = {}
	var s := _screen()
	s.go("flight")
	var flow: Control = s.screen("flight")
	if not flow.fly_btn.text.ends_with("Get Kerala and Lakshadweep"):
		return "Fly bar: %s" % flow.fly_btn.text
	flow.fly_requested.emit()
	var card: SceneryGetCard = s.scenery_gate.card
	if s.flights_started != 0 or card == null or card.buttons[0].text != "Download Kerala and Lakshadweep" or not s.modal_open():
		return "the flight must wait for the scenery"
	if not _texts(card).contains("750 MB") or not _texts(card).contains("VOCI is in this region"):
		return "card: %s" % _texts(card)
	card._input(_esc())
	if s.scenery_gate.busy() or Session.setup.airport != "VOCI":
		return "Esc closes it and the setup is kept"
	_fx.put("kerala")
	Scenery.changed.emit()
	if not flow.fly_btn.text.begins_with("Fly"):
		return "installed: %s" % flow.fly_btn.text
	return ""


## The packs are named after their states, some of them long ("Gujarat with Daman and Diu"): the panel (PANEL_W) and the Fly bar must hold them.
func test_the_longest_pack_name_fits_its_buttons() -> String:
	_begin(["mumbai_pune"])
	var s := _screen()
	s.go("flight")
	var flow: Control = s.screen("flight")
	flow.show_tab(flow.panel.TABS[-1][0])
	for c in [["VASU", "missing"], ["VASU", "loading"], ["VOCI", "missing"], ["VOCI", "loading"]]:
		Session.setup.airport = c[0]
		Session.setup.route = {}
		var region := RegionMark.lacks(c[0])
		Scenery.queue = [region] if c[1] == "loading" else []
		Scenery.state = "downloading" if c[1] == "loading" else "idle"
		flow.refresh_chrome()
		var panel_w: float = flow.panel.get_combined_minimum_size().x
		var bar_w: float = flow.fly_bar.get_combined_minimum_size().x
		if panel_w > 500.0 or bar_w > 1280.0 - 500.0 - 48.0:
			return "%s %s: panel %d of 500, Fly bar %d of 732" % [c[0], c[1], panel_w, bar_w]
	return ""


func test_a_command_line_start_without_its_scenery_opens_the_menu() -> String:
	_begin(["mumbai_pune"])
	Session.skip_menu = true
	Session.setup.airport = "VOCI"
	var s := _screen()
	Session.skip_menu = false
	return "" if s.scenery_gate != null and s.cur != "" else "it must not start in land that is not there"


func test_a_route_over_missing_land_is_asked_once() -> String:
	_begin(["mumbai_pune", "kerala"])
	Session.setup = Session.DEFAULT.duplicate(true)
	Session.setup.airport = "VOCI"
	Session.setup.route = {"dest": "VABB", "wps": []}
	var s := _screen()
	s.go("flight")
	s._fly()
	var q: ConfirmCard = s.scenery_gate.question
	if q == null or q.lines.size() != 2 or q.extra_btn.text != "Download both, 610 MB" or s.flights_started != 0:
		return "Konkan and Karnataka are missing: ask before takeoff"
	q.cancelled.emit()
	if s.scenery_gate.busy():
		return "Go back closes it"
	s._fly()
	s.scenery_gate.question.extra.emit()
	if s.scenery_gate.card == null or s.scenery_gate.card.wanted != ["karnataka", "konkan_goa"]:
		return "Download opens the card for both"
	s.scenery_gate._close_card()
	s._fly()
	s.scenery_gate.question.confirmed.emit()
	if s.scenery_gate.busy() or (s.flights_started != 1 and s._confirm == null):
		return "Fly anyway flies (or goes on to the weight and runway check)"
	s._fly()
	return "" if not s.scenery_gate.busy() else "the same answer is not asked for twice"


func test_a_challenge_says_what_it_needs_and_keeps_the_setup() -> String:
	_begin(["mumbai_pune"])
	Session.setup.airport = "VAPO"
	var s := _screen()
	s.go("challenges")
	var lm: LessonMapPage = s.screen("challenges")
	var list: Array = lm.page.items()
	var at := -1
	for i in list.size():
		var chip: String = lm.page.cards()[i].chip_text
		if list[i].id == "valley_leh":  # the Konkan ones are in Maharashtra, which every install has
			at = i
			if chip != "Needs Ladakh":
				return "Leh chip: %s" % chip
		elif chip.begins_with("Needs"):
			return "%s is in the starter region: %s" % [list[i].id, chip]
	lm.page._select(at)
	if not lm.primary_btn.text.ends_with("Get the scenery"):
		return "button: %s" % lm.primary_btn.text
	lm.page.start()
	if s.scenery_gate.card == null or Session.training != "" or Session.setup.airport != "VAPO":
		return "the card opens, and the free-flight setup is back: %s" % Session.setup.airport
	return ""


func test_a_saved_flight_goes_on_when_its_scenery_is_in() -> String:
	_begin(["mumbai_pune"])
	var s := _screen()
	var went := []
	if s.scenery_gate.stops_at(0.0, 0.0, func(): went.append(1)):
		return "over Mumbai it goes on at once"
	if not s.scenery_gate.stops_at(0.0, -900000.0, func(): went.append(1)) or s.scenery_gate.card.buttons[0].text != "Download and continue":
		return "over Kerala it asks"
	_fx.put("kerala")
	Scenery.changed.emit()
	return "" if went == [1] and not s.scenery_gate.busy() else "the card was open: the flight continues, %s" % [went]


func test_options_list_every_region_with_its_button() -> String:
	_begin(["mumbai_pune", "kerala"])
	var t: SceneryTab = _add(SceneryTab.new())
	var of := func(r: String): return t.rows[r].find_children("*", "Button", true, false).map(func(b): return b.text)
	if of.call("mumbai_pune") != [] or of.call("kerala") != ["Remove"] or of.call("karnataka") != ["Download"] or of.call("leh") != ["Download"]:
		return "%s %s %s %s" % [of.call("mumbai_pune"), of.call("kerala"), of.call("karnataka"), of.call("leh")]
	# the Ladakh add-on has its own Download, but "everything" is the coast: 250 + 360 MB, not Ladakh's 120 MB too
	if t.all_btn.text != "Download everything, 610 MB" or t.map.states != {"mumbai_pune": "ok", "kerala": "ok"}:
		return "%s %s" % [t.all_btn.text, t.map.states]
	Scenery.queue = ["karnataka", "konkan_goa"]
	Scenery.state = "downloading"
	Scenery.changed.emit()
	if of.call("karnataka") != ["Pause", "Cancel"] or of.call("konkan_goa") != ["Cancel"] or t.all_btn.visible:
		return "while they come in: %s %s" % [of.call("karnataka"), of.call("konkan_goa")]
	Scenery.queue = []
	Scenery.state = "idle"
	t._ask_remove("kerala")
	if t.question == null or not _texts(t.question).contains("890 MB"):
		return "Remove asks first, with the size"
	t.question.confirmed.emit()
	return "" if not SceneryStore.has("kerala") and of.call("kerala") == ["Download"] else "removed: %s" % [of.call("kerala")]


func test_options_in_a_source_checkout_have_nothing_to_download() -> String:
	var t: SceneryTab = _add(SceneryTab.new())
	return "" if t.rows.is_empty() and t.find_children("*", "Button", true, false).is_empty() else "every region is there"
