extends Control
## Start screen (main scene). Home asks one question, Free flight or Training?, and each choice shows only its own path:
##   Free flight  scenic_flow.gd: the region map with four tabs (Where, Aircraft, Conditions, Extras) and the Fly
##                bar. The choices go into the Session autoload and are remembered for next time.
##   Training,    the region map with the lessons (or challenges) pinned and listed beside it, and
##   Challenges   Start lesson / Start challenge (lesson_map_page.gd with training_page.gd / challenges_page.gd).
## Saved flights, Controls and Options open from the home screen and Credits from the top bar, each a sheet
## (sheet_frame.gd) with "◀ Main menu". Screens are built on first use. Command-line flight options skip all of
## this (Session.skip_menu); Esc is Back everywhere except on the home screen.

const FLIGHT := "res://world/flight.tscn"
const TopBar := preload("res://ui/menu/start_top_bar.gd")
const SceneryScreen := preload("res://ui/menu/scenery_screen.gd")
const ScenicFlow := preload("res://ui/menu/scenic_flow.gd")
const Home := preload("res://ui/menu/home_screen.gd")
## Single-page screens: name -> [title, page script, prompt]: Training and Challenges on the region map (LessonMapPage), the others sheets (SheetFrame).
const PAGES := {
	"training": ["Training", "res://ui/menu/training_page.gd", "Learn to take off, cruise and land, one lesson at a time."],
	"challenges": ["Challenges", "res://ui/menu/challenges_page.gd", "Hard situations, no help, a score to beat."],
	"saves": ["Saved flights", "res://ui/menu/saves_page.gd", "Pick up where you left off."],
	"controls": ["Controls", "res://ui/menu/controls_page.gd", "Keyboard, joystick and gamepad."],
	"options": ["Options", "res://ui/menu/options_page.gd", "Sound, graphics and flight-control feel."],
	"credits": ["Credits", "res://ui/menu/credits_page.gd", "The people, data and software libresim is built on, and their licences."],
}
const MAP_PAGES := ["training", "challenges"]  # on the region map (lesson_map_page.gd)

var _screens := {}  # name -> screen, built on first use
var cur := ""
var _body: VBoxContainer
var _brand: Control
var dry_run := false  # tests: count the flight but do not load the flight scene
var flights_started := 0
var lessons_started := 0  # tests: lessons started from the home screen's Continue (dry_run does not load the flight scene)
var _top_buttons: Array[Control] = []  # Handbook, Credits, Quit
var _confirm: FlyConfirm  # the open "Fly anyway?" question, or null
var _page_margin: MarginContainer  # kept above the attribution line; may already be gone when that line resizes on the way out
var captain_watch: CaptainWatch  # offers the Thrustmaster Captain Pack profile once per launch (captain_watch.gd)
var _scrim: Control  # the home screen's left-to-right shade (HomeScrim)
var top_bar: HBoxContainer  # start_top_bar.gd
var quit_pressed := 0  # tests: quits confirmed (dry_run does not quit)
var map_tiles: MapTiles  # a share of the start screen's imagery cache, taken on Home so Free flight opens on a drawn map
var scenery_gate: SceneryGate  # asks for a region a flight needs and this copy does not have (scenery_gate.gd)
var update_ui: UpdateUi  # the internet question and the new-version card (update_ui.gd)
var pilot_flow: PilotFlow  # which screen a launch opens on, the pilot tiles page and its New / Edit sheet (pilot_flow.gd)


func _ready() -> void:
	_warm_shaders.call_deferred()
	if SceneryScreen.detour(get_tree()) or _resume_after_restart():  # a packaged game gets its scenery first
		return
	if Session.skip_menu and RegionMark.lacks(str(Session.setup.get("airport", ""))) == "":  # else the menu: it offers the scenery
		_boot_flight()
		return
	BusyOverlay.dismiss(get_tree())
	AudioSettings.apply()
	MenuMusic.play_in(get_tree())
	set_anchors_preset(PRESET_FULL_RECT)
	theme = MenuTheme.make()
	MenuBackdrop.add(self)
	_scrim = HomeScrim.make()  # Home only: darker on the left under the big words (UI plan C, 3.1)
	add_child(_scrim)
	var guard := ScrollContainer.new()  # a window (or UI scale) too small for a page scrolls instead of pushing Fly and Quit off-screen
	guard.set_anchors_preset(PRESET_FULL_RECT)
	guard.follow_focus = true
	add_child(guard)
	var m := MarginContainer.new()
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	m.size_flags_vertical = SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 28)
	_page_margin = m
	guard.add_child(m)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	m.add_child(root)
	root.add_child(_top_bar())
	_body = VBoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(_body)
	MenuBackdrop.credits(self).connect("attribution_resized", _fit_credits)
	Session.end_lesson()  # coming back from a lesson: restore the free-flight setup
	scenery_gate = SceneryGate.attach(self)
	update_ui = UpdateUi.attach(self)
	pilot_flow = PilotFlow.attach(self)
	Pilots.switched.connect(_drop_screens)  # another pilot: screens built from the previous pilot's files are built again
	pilot_flow.start()  # "Who's flying?" at the start of a launch, else home
	captain_watch = CaptainWatch.new()
	captain_watch.host = self
	add_child(captain_watch)
	if DisplayServer.get_name() != "headless" and FileAccess.file_exists(Paths.data("terrain/meta.json")):
		map_tiles = MapTiles.acquire()  # the setup map's imagery starts loading (worker threads) while Home is open


## The flight's shaders compile while the menu (or the first start's scenery screen) is open. Not for a renderer that is
## about to change: the restart needs the other set.
func _warm_shaders() -> void:
	if not Graphics.restart_needed():
		ShaderWarm.start()


## Hand the shared imagery cache back (the setup and route maps hold their own share while they exist).
func _exit_tree() -> void:
	if map_tiles != null:
		map_tiles = null
		MapTiles.release()


## The attribution line wraps on a narrow window, and resizes while the screen is freed, after the margin it pushes has gone.
func _fit_credits(h: float) -> void:
	if is_instance_valid(_page_margin):
		_page_margin.add_theme_constant_override("margin_bottom", maxi(28, int(h) + 6))


## Top bar (start_top_bar.gd): the brand, and Handbook / Credits / Quit as quiet links, on every screen. Quit asks twice.
func _top_bar() -> Control:
	top_bar = TopBar.new()
	_brand = top_bar.brand
	_top_buttons = top_bar.buttons
	top_bar.quit_confirmed.connect(_quit)
	top_bar.credits_pressed.connect(go.bind("credits"))
	top_bar.pilots_pressed.connect(go.bind("pilots"))
	return top_bar


func _quit() -> void:
	quit_pressed += 1
	if not dry_run:
		GameQuit.quit(get_tree())


## Show one screen ("home", "flight" or a PAGES key), building it the first time.
func go(id: String) -> void:
	if not _screens.has(id):
		_screens[id] = _build(id)
		_body.add_child(_screens[id])
	cur = id
	for k in _screens:
		_screens[k].visible = k == id
	_scrim.visible = id == "home"  # the brand stays in the top bar on every screen; Home adds the shade under its words
	top_bar.set_home(id == "home")  # the update pill, the pilot chip and the Logbook link
	update_ui.shown()
	if _screens[id].has_method("enter"):
		_screens[id].enter()
	Motion.appear(_screens[id])  # fades in (Options > Display > Reduce motion: at once)


## Another modal is up ("Fly anyway?", live weather, the Route step's plan dialog, the pilot sheet, updates) or a flight is loading: nothing else may open.
func modal_open() -> bool:
	return _confirm != null or BusyOverlay.root_veil(get_tree()) != null or get_node_or_null("LiveWeatherNotice") != null \
		or get_node_or_null("RoutePlanDialog") != null or pilot_flow.busy() or update_ui.busy() or scenery_gate.busy()  # the Route step's Save / Load plan; New pilot, Delete pilot


## The pilot changed (Pilots.switched): free every screen but the tiles; each is built again from the new pilot's files.
func _drop_screens() -> void:
	for k in _screens.keys().filter(func(s): return s != "pilots"):
		_screens[k].free()
		_screens.erase(k)


func screen(id: String) -> Control:
	return _screens.get(id)


func _build(id: String) -> Control:
	if id in ["pilots", "logbook", "leaderboard"]:
		return pilot_flow.make_page(id)
	if id == "home":
		var h: Control = Home.new()
		h.choose.connect(_choose)
		h.open_page.connect(go)
		h.outer = top_bar.ring
		top_bar.ring_changed.connect(h._link_focus)
		h.fly_again.connect(_fly_again)
		h.continue_lesson.connect(_continue_lesson)
		return h
	if id == "flight":
		var f: Control = ScenicFlow.new()
		f.back_pressed.connect(go.bind("home"))
		f.fly_requested.connect(_fly)
		return f
	var info: Array = PAGES[id]
	if id in MAP_PAGES:  # Training, Challenges: the region map with the list beside it (UI plan C, 4.3)
		var lm := LessonMapPage.new(info[1], info[0], info[2])
		lm.back_pressed.connect(go.bind("home"))
		lm.primary_pressed.connect(lm.page.start)
		lm.page.start_requested.connect(_start_lesson)
		if lm.page.has_signal("leaderboard_requested"):  # the Challenges page's Leaderboard button
			lm.page.leaderboard_requested.connect(pilot_flow.open_leaderboard)
		return lm
	var sh := SheetFrame.new(info[0], info[2])
	sh.add_page(SheetFrame.make_page(info[1]))
	sh.back_pressed.connect(go.bind("home"))
	return sh


func _choose(mode: String) -> void:
	UserOptions.set_v("start_mode", mode)
	go(mode)


func _start_lesson() -> void:  # the Training page has already written the lesson into Session.setup (start_requested)
	if not scenery_gate.stops_lesson():
		_load_flight("Loading lesson…")


## Home "Continue: next lesson": start that lesson with full guidance (the Training page's default help level).
func _continue_lesson(id: String) -> void:
	var lesson := TrainingLogic.find(id)
	if lesson.is_empty():
		return
	TrainingLogic.begin(lesson, PilotFlown.help(Pilots.flown()))
	lessons_started += 1
	if not dry_run:
		await _start_lesson()


## Home "Fly again": the last saved Free-flight setup goes through the same _fly as Fly now (readiness check,
## "Fly anyway?"). The live setup is replaced in place for it and put back if the pilot goes back.
func _fly_again() -> void:
	var saved := HomeShortcuts.last_flight()
	if _confirm != null or saved.is_empty():
		return
	var before := Session.setup.duplicate(true)
	_set_setup(saved)
	await _fly(_fly_again)
	if scenery_gate.busy():
		_set_setup(before)
	if _confirm != null:
		_confirm.cancelled.connect(_set_setup.bind(before))


func _set_setup(d: Dictionary) -> void:
	Session.setup.clear()
	Session.setup.merge(d.duplicate(true))


## Free flight (Fly now, the FLY button, Ctrl+Enter): a ready setup flies at once; one with a "bad" check
## (SetupChecks: weight, CG, short runway, tailwind, crosswind) first asks "Fly anyway?". Only a start without its scenery
## region waits (scenery_gate.gd). `again`: what to call when the pilot flies a route over a missing region anyway.
func _fly(again := Callable()) -> void:
	if _confirm != null or scenery_gate.stops(Session.setup, again if again.is_valid() else _fly):
		return  # a question is open
	var bad := SetupChecks.reasons(SetupChecks.checks(Session.setup))
	if bad.is_empty():
		await _fly_now()
		return
	_confirm = FlyConfirm.make(bad)
	_confirm.cancelled.connect(_close_confirm)
	_confirm.confirmed.connect(func():
		_close_confirm()
		_fly_now())
	add_child(_confirm)


func _close_confirm() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null


func _fly_now() -> void:
	Session.training = ""  # a free flight, not a lesson
	Session.save()
	flights_started += 1
	if dry_run:
		return
	_load_flight("Loading scenery…")


## Started again by RendererRestart with a flight to carry on: straight back into it (same as Fly from this save).
func _resume_after_restart() -> bool:
	if not RendererRestart.resume_into_session(OS.get_cmdline_user_args()):
		return false
	_load_flight.call_deferred("Loading scenery…")
	return true


func _boot_flight() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file.call_deferred(FLIGHT)
		return
	_load_flight("Loading scenery…")


func _load_flight(text: String) -> void:
	Pilots.mark_flown()  # the pilot's tile says "Last flown <date>"
	BusyOverlay.load_scene(get_tree(), FLIGHT, text)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or e.keycode != KEY_ESCAPE or cur in ["", "home"]:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:  # Esc leaves the text box first
		get_viewport().gui_release_focus()
	else:
		_screens[cur].go_back()
	get_viewport().set_input_as_handled()
