class_name LeaderboardPage
extends HBoxContainer
## The Leaderboard (docs/USAGE.md "Leaderboard and result card"): the scores of the pilots on this computer. Left, the challenges
## (read from the challenge catalog) with how many scores each has; right, the chosen one: an aircraft toggle (an aircraft the
## challenge is not written for is disabled, "(not offered)"), a view toggle ("Best per pilot", or "Every attempt": the top
## attempts of everybody), and the ranked rows (rank, the pilot's colour and name with "you" on the viewer's own, stars, tries or
## attempt number, date, score). Stars: 3 from ChallengeScore.STAR3, 2 from STAR2. Local only: every pilot's challenges.json is read
## when the page opens or is shown (Leaderboard.load_all), never per frame; nothing is sent anywhere and there is no export.
## A sheet of the start screen (opened from the Challenges page, pilot_flow.gd) and, over the result card, LeaderboardOverlay.
## Under NARROW_W units wide (UI scale 200 % of a small window) the list stacks above the panel and the date column goes.
## Set challenge_id / aircraft / view / viewer / store before adding it (all optional); `refresh()` reads the files again.

const NARROW_W := 760.0
const COMPACT_W := 560.0  # panel narrower than this: no tries / date columns
const LIST_W := 300.0

var challenge_id := ""
var aircraft := ""
var view := "best"  # "best" | "all"
var viewer := ""  # pilot id marked "you"; "" = the current pilot
var store: PilotStore  # null = the game's (Pilots.store)
var boards: Array = []
var challenges: Array = []
var challenge_btns: Dictionary = {}  # challenge id -> Button
var aircraft_btns: Dictionary = {}  # aircraft id -> Button
var view_btns: Dictionary = {}  # "best" | "all" -> Button
var rows: Array[Control] = []  # the ranked rows shown (not the head)
var empty_label: Label
var title_label: Label
var foot_label: Label
var _root: BoxContainer
var _list: VBoxContainer
var _panel: PanelContainer
var _rows_box: VBoxContainer
var _head_slot: VBoxContainer
var _aircraft_row: HBoxContainer
var _compact := false


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	challenges = ChallengeCatalog.load_all()
	if viewer == "":
		viewer = Pilots.current_id()
	_build()
	boards = Leaderboard.load_all(_store())
	if challenge_id == "" and not challenges.is_empty():
		challenge_id = str(challenges[0].id)
	_pick_aircraft(aircraft)
	_fill()
	resized.connect(_on_resized)
	visibility_changed.connect(_when_shown)
	_on_resized()
	_focus_first.call_deferred()


func _store() -> PilotStore:
	return store if store != null else Pilots.store


## Read every pilot's scores again and redraw.
func refresh() -> void:
	boards = Leaderboard.load_all(_store())
	_fill()


func _when_shown() -> void:
	if is_visible_in_tree():
		refresh()
		_focus_first.call_deferred()


func _on_resized() -> void:
	if size.x < 10.0:  # not laid out yet
		return
	_root.vertical = size.x < NARROW_W
	_list.custom_minimum_size.x = 0.0 if _root.vertical else LIST_W
	var panel_w := size.x if _root.vertical else size.x - LIST_W - 28.0
	var c := panel_w < COMPACT_W
	if c != _compact:
		_compact = c
		_fill()


# ---- building ---------------------------------------------------------------------------------------

func _build() -> void:
	_root = BoxContainer.new()
	_root.size_flags_horizontal = SIZE_EXPAND_FILL
	_root.add_theme_constant_override("separation", 28)
	add_child(_root)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_root.add_child(_list)
	var group := ButtonGroup.new()
	for c in challenges:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 56)
		b.button_group = group
		PageStyles.card_item(b, 16.0, 8.0)
		b.set_meta("sub", _two_lines(b, str(c.title)))
		b.pressed.connect(select.bind(str(c.id)))
		_list.add_child(b)
		challenge_btns[str(c.id)] = b
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_panel.add_theme_stylebox_override("panel", ScenicTheme.glass(false, 16, 24.0))
	_root.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_panel.add_child(col)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 16)
	top.add_theme_constant_override("v_separation", 8)
	col.add_child(top)
	title_label = LeaderboardRows.label("", 22, ScenicTheme.TEXT, "semibold")
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.custom_minimum_size.x = 200.0
	top.add_child(title_label)
	_aircraft_row = HBoxContainer.new()
	_aircraft_row.add_theme_constant_override("separation", 8)
	top.add_child(_aircraft_row)
	var ids: Array = []
	for c in challenges:
		for a in ChallengeFit.candidates(c):
			if not a in ids:
				ids.append(a)
	ids.sort_custom(func(x, y): return int(x != AircraftDef.DEFAULT_ID) < int(y != AircraftDef.DEFAULT_ID))  # the Cessna first
	var ag := ButtonGroup.new()
	for a in ids:
		var b := _toggle("", ag)
		b.pressed.connect(select_aircraft.bind(str(a)))
		_aircraft_row.add_child(b)
		aircraft_btns[str(a)] = b
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 8)
	col.add_child(vrow)
	var vg := ButtonGroup.new()
	for v in [["best", "Best per pilot"], ["all", "Every attempt"]]:
		var b := _toggle(v[1], vg)
		b.pressed.connect(select_view.bind(v[0]))
		vrow.add_child(b)
		view_btns[v[0]] = b
	_head_slot = VBoxContainer.new()
	col.add_child(_head_slot)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	col.add_child(_rows_box)
	empty_label = LeaderboardRows.label("Nobody has flown this challenge in this aircraft yet. Be the first: your score goes straight to the top.", 15, ScenicTheme.DIM)
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.custom_minimum_size.x = 200.0
	col.add_child(empty_label)
	foot_label = LeaderboardRows.label("", 12, ScenicTheme.FAINT)
	foot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_label.custom_minimum_size.x = 200.0
	col.add_child(foot_label)


## A toggle of the panel (aircraft, view): a lit card when chosen.
func _toggle(text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.button_group = group
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	PageStyles.card_item(b, 16.0, 8.0)
	b.add_theme_color_override("font_disabled_color", ScenicTheme.FAINT)
	return b


## A challenge button: its title over a second line (the count), drawn as labels over the button (as LessonCard does).
func _two_lines(b: Button, title: String) -> Label:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16.0
	v.offset_right = -10.0
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := LeaderboardRows.label(title, 15, ScenicTheme.TEXT, "medium")
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var sub := LeaderboardRows.label("", 12, ScenicTheme.FAINT)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sub)
	return sub


# ---- choosing ---------------------------------------------------------------------------------------

func select(id: String) -> void:
	challenge_id = id
	_pick_aircraft(aircraft)
	_fill()


func select_aircraft(id: String) -> void:
	if aircraft_btns.has(id) and not aircraft_btns[id].disabled:
		aircraft = id
		_fill()


func select_view(v: String) -> void:
	view = "all" if v == "all" else "best"
	_fill()


func _offered() -> Array:
	return ChallengeFit.candidates(ChallengeCatalog.find(challenge_id)) if challenge_id != "" else []


## `want` if the challenge offers it, else the Free-flight aircraft if it does, else its first one.
func _pick_aircraft(want: String) -> void:
	var offered := _offered()
	var current := str(Session.setup.get("aircraft", AircraftDef.DEFAULT_ID))
	for a in [want, aircraft, current]:
		if a in offered:
			aircraft = a
			return
	aircraft = str(offered[0]) if not offered.is_empty() else AircraftDef.DEFAULT_ID


# ---- drawing ----------------------------------------------------------------------------------------

func _fill() -> void:
	if _rows_box == null:
		return
	var ch := ChallengeCatalog.find(challenge_id)
	title_label.text = str(ch.get("title", ""))
	var offered := _offered()
	for id in challenge_btns:
		var n := Leaderboard.count_scores(boards, id, ChallengeFit.candidates(ChallengeCatalog.find(id)))  # only the aircraft it is flown in
		var b: Button = challenge_btns[id]
		b.button_pressed = id == challenge_id
		(b.get_meta("sub") as Label).text = "No scores yet" if n == 0 else "%d score%s" % [n, "" if n == 1 else "s"]
	for id in aircraft_btns:
		var b: Button = aircraft_btns[id]
		var ok: bool = id in offered
		b.text = LogbookRows.aircraft_name(id) + ("" if ok else " (not offered)")
		b.disabled = not ok
		b.focus_mode = Control.FOCUS_ALL if ok else Control.FOCUS_NONE
		b.button_pressed = id == aircraft and ok
	for v in view_btns:
		view_btns[v].button_pressed = v == view
	_draw_rows()


func _draw_rows() -> void:
	for n in rows:
		_rows_box.remove_child(n)
		n.free()
	rows.clear()
	for n in _head_slot.get_children():
		_head_slot.remove_child(n)
		n.free()
	var all := view == "all"
	var data := Leaderboard.attempt_rows(boards, challenge_id, aircraft, viewer) if all else Leaderboard.best_rows(boards, challenge_id, aircraft, viewer)
	empty_label.visible = data.is_empty()
	_head_slot.visible = not data.is_empty()
	if not data.is_empty():
		_head_slot.add_child(LeaderboardRows.head("ATTEMPT" if all else "TRIES", _compact))
	for r in data:
		var extras: Array = []
		if not _compact:
			extras = [("#%d" % r.tries) if r.tries > 0 else "-", Leaderboard.short_date(str(r.date))] if all else [str(r.tries), Leaderboard.short_date(str(r.date))]
		var row := LeaderboardRows.row(r, "you" if r.you else "", extras, r.you)
		_rows_box.add_child(row)
		rows.append(row)
	var stars := "Stars: 3 from %d points, 2 from %d." % [ChallengeScore.STAR3, ChallengeScore.STAR2]
	foot_label.text = "Showing %s. %s" % ["the top attempts of every pilot" if all else "each pilot's best", stars]


## The focus starts on the chosen challenge.
func _focus_first() -> void:
	if is_visible_in_tree() and challenge_btns.has(challenge_id):
		(challenge_btns[challenge_id] as Button).grab_focus()
