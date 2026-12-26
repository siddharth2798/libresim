extends Node
## The internet question, the update pill and card, and Options > Internet (ui/menu/internet_offer.gd, update_pill.gd,
## update_card.gd, update_ui.gd, internet_tab.gd). No network; the player's options are put back.

const DIR := "user://update_ui_test"

var _keep := {}
var _nodes: Array[Node] = []


func _begin(internet := "") -> void:
	if _keep.is_empty():
		UserOptions.get_v("internet")
		_keep = {"dir": Updates.dir, "pem": Updates.pem, "install": Updates.install, "internet": UserOptions._v.get("internet", ""),
			"skip": Session.skip_menu, "save": Session.save_path, "setup": Session.setup.duplicate(true)}
	Session.skip_menu = false
	Session.save_path = "user://_update_ui_test.json"
	Updates.dir = DIR
	Updates.pem = "a key"
	Updates.install = {"kind": "source", "target": "", "moved": false, "scenery": {}}
	UserOptions._v["internet"] = internet


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if _keep.is_empty():
		return
	Updates.dir = _keep.dir
	Updates.pem = _keep.pem
	Updates.install = _keep.install
	Updates.release = {}
	Updates.plan = {}
	Updates.state = "idle"
	Updates.on_quit = false  # Esc on the "ready" card is "When I quit"
	Updates.rolled_back = ""
	UserOptions._v["internet"] = _keep.internet
	Session.skip_menu = _keep.skip
	Session.save_path = _keep.save
	Session.setup = _keep.setup
	_keep = {}
	Session.end_lesson()
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


func _add(n: Node) -> Node:
	add_child(n)
	_nodes.append(n)
	return n


func _screen() -> Control:
	return _add(load("res://ui/menu/start_screen.tscn").instantiate())


func _new_version(state := "available") -> void:
	Updates.release = {"version": "9.9.9", "notes": ["One", "Two"], "page": UpdateFeed.REPO + "/releases"}
	Updates.plan = {"files": [], "bytes": 410_000_000, "packs": []}
	Updates.state = state
	Updates.changed.emit()


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func test_the_question_says_who_sees_what_and_esc_stays_offline() -> String:
	_begin()
	var m: InternetOffer = _add(InternetOffer.new())
	var got := []
	m.chosen.connect(func(on): got.append(on))
	if m.allow_btn.text != "Allow internet" or m.stay_btn.text != "Stay offline":
		return "buttons: %s / %s" % [m.allow_btn.text, m.stay_btn.text]
	if not InternetOffer.BODY.contains("github.com") or not InternetOffer.PRIVACY.contains("IP address"):
		return "it must name the site and what it sees"
	m._input(_esc())
	m.allow_btn.pressed.emit()
	return "" if got == [false] and Internet.blocked() else "Esc = stay offline, and only the first answer counts: %s" % [got]


func test_the_question_is_asked_once_on_the_home_screen() -> String:
	_begin()
	var s := _screen()
	if s.update_ui.busy():
		return "a test run must not be asked by itself"
	s.go("options")
	if s.update_ui.ask():
		return "only the home screen asks"
	s.go("home")
	if not s.update_ui.ask() or not s.modal_open():
		return "unanswered: ask, as the one open question"
	s.update_ui.offer.allow_btn.pressed.emit()
	if not Internet.allowed() or s.modal_open() or s.update_ui.ask():
		return "answered: closed, kept, never asked again"
	UserOptions._v["internet"] = ""
	Updates.pem = ""
	return "" if not s.update_ui.ask() else "a build that cannot update has nothing to ask"


func test_pill_shows_on_home_only_and_joins_the_tab_ring() -> String:
	_begin("on")
	var s := _screen()
	s.go("home")
	var pill: UpdatePill = s.top_bar.update_pill
	if pill.visible or pill in s.top_bar.ring:
		return "nothing new, no pill"
	_new_version()
	if not pill.visible or pill.text != "●  Version 9.9.9 is out" or s.top_bar.ring[0] != pill:
		return "pill: %s '%s'" % [pill.visible, pill.text]
	if pill.get_node(pill.focus_next) != s.top_bar.pilot_chip:
		return "Tab goes from the pill to the pilot chip"
	s.go("options")
	if pill.visible:
		return "the pill belongs to the home screen"
	s.go("home")
	pill.pressed.emit()
	if not s.modal_open() or s.update_ui.card.view != "source":
		return "pressing it opens the card"
	s.update_ui.card._input(_esc())
	return "" if not s.modal_open() else "Esc closes the card"


func test_pill_words() -> String:
	for c in [["available", "", "●  Version 9.9.9 is out"], ["downloading", "", "●  Downloading 62 %"], ["held", "", "●  Download paused"],
			["ready", "", "●  9.9.9 is ready"], ["idle", "9.9.8", "●  9.9.8 did not start"]]:
		if UpdatePill.words(c[0], "9.9.9", 62, c[1]) != c[2]:
			return "%s: %s" % [c[0], UpdatePill.words(c[0], "9.9.9", 62, c[1])]
	return ""


func test_the_card_fits_the_install() -> String:
	for c in [["available", "macos", true, "", "news"], ["available", "tar", false, "", "by_hand"], ["available", "source", false, "", "source"],
			["available", "flatpak", false, "", "flatpak"], ["available", "rpm", false, "", "rpm"], ["downloading", "appimage", true, "", "downloading"], ["ready", "macos", true, "", "ready"],
			["idle", "macos", true, "9.9.8", "rolled_back"]]:
		if UpdateCard.view_for(c[0], c[1], c[2], c[3]) != c[4]:
			return "%s" % [c]
	if UpdateCard.left_text(100_000, 1e4) != "less than a minute left" or UpdateCard.left_text(6_000_000, 1e4) != "about 10 min left" or UpdateCard.left_text(5, 0.0) != "":
		return "time left"
	return ""


## A Fedora package belongs to dnf: the card gives the one command, with the address of the new .rpm in our releases.
func test_a_fedora_package_gets_the_dnf_command() -> String:
	_begin("on")
	Updates.install.kind = "rpm"
	_new_version("available")
	Updates.plan = {"files": [{"name": "libresim-9.9.9-1.x86_64.rpm"}], "bytes": 1, "packs": []}
	var c: UpdateCard = _add(UpdateCard.new())
	var want := "sudo dnf install " + UpdateFeed.REPO + "/releases/download/v9.9.9/libresim-9.9.9-1.x86_64.rpm"
	var texts := c.find_children("*", "Label", true, false).map(func(l): return l.text)
	c.free()
	return "" if want in texts else "the card should say '%s': %s" % [want, texts]


func test_every_card_builds_with_a_quiet_way_out() -> String:
	_begin("on")
	for st in ["available", "downloading", "held", "unpacking", "ready", "failed"]:
		for kind in ["macos", "source", "flatpak", "rpm"]:
			Updates.install.kind = kind
			_new_version(st)
			var c: UpdateCard = _add(UpdateCard.new())
			var closed := []
			c.closed.connect(func(): closed.append(1))
			if c.buttons.is_empty() or not c.find_children("*", "Label", true, false).any(func(l): return l.text.contains("9.9.9") or c.view == "failed"):
				return "%s on %s: no buttons or no version" % [st, kind]
			c._input(_esc())
			if closed.is_empty():
				return "%s on %s: Esc must close" % [st, kind]
			c.free()
	return ""


func test_options_internet_tab() -> String:
	_begin("on")
	var t: InternetTab = _add(InternetTab.new())
	if not t.net.is_on() or t.check_btn.disabled or t.daily.disabled:
		return "allowed: the switches and Check now work"
	Session.setup.live_weather = true
	t.net.toggled.emit(false)
	if not Internet.blocked() or not t.check_btn.disabled or not t.daily.disabled or Session.setup.live_weather:
		return "off blocks the check and live weather"
	for c in [[false, true, "idle", "", "This build cannot look for updates."], [true, false, "idle", "", "Internet is off: new versions are not looked for."],
			[true, true, "idle", "Up to date.", "Up to date."], [true, true, "checking", "", "Asking GitHub…"]]:
		if InternetTab.line(c[0], c[1], c[2], "9.9.9", c[3]) != c[4]:
			return "line: %s" % InternetTab.line(c[0], c[1], c[2], "9.9.9", c[3])
	return ""


func test_stay_offline_blocks_live_weather() -> String:
	_begin("off")
	Session.setup.live_weather = true
	if LiveRun.wanted():
		return "a flight must not fetch weather with the internet off"
	var bar: LiveWeatherBar = _add(LiveWeatherBar.new())
	bar._live.set_pressed(true)
	if bar._live.button_pressed or bar._status.text != LiveWeatherBar.OFFLINE or get_node_or_null("LiveWeatherNotice") != null:
		return "the switch stays off and says why: '%s'" % bar._status.text
	if not bar._status.visible or bar._metar.visible:
		return "only a note with text takes a line (an empty one left a gap under the switches)"
	UserOptions._v["internet"] = ""
	Session.setup.live_weather = true
	return "" if LiveRun.wanted() or Situation.pending_load != "" else "unanswered: live weather keeps its own question"
