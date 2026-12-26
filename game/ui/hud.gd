extends Control
## Flight data at the top centre, in one of three styles (UserOptions flight_data_style, UI plan C 4.6; H cycles them and
## the choice is kept): Pill (ui/data_pill.gd: IAS, altitude, heading, and vertical speed / height when they matter; the
## default), Strip (the full bar: IAS, GS, ALT, AGL near the ground, VS, HDG) or Off. Everything else (engine, fuel,
## switches) is on the instrument panel. F1 shows a key-help card (ui/control_help.gd: what the aircraft offers, keys as
## bound). Warnings, failures and damage messages are cards from ui/notifications.gd. The values update at 30 Hz
## (TickRate) and a label is rewritten only when its text changed. The first flight after the change says once that the
## data is now a pill (UserOptions seen_hud_tip).
## Where the bar or pill sits and how big it is: Options > Screen layout (ScreenLayout.hud(), re-read on ui/layout_rev).

const ITEMS := ["IAS", "GS", "ALT", "AGL", "VS", "HDG"]
const STYLES := ["Pill", "Strip", "Off"]
const TIP := "Flight data is now a small pill. Press H for the full strip or to hide it, F4 for the full lesson card."

var style := "Pill"
var pill: DataPill
var speed: SimRateButton  # 1x 2x 3x 5x, beside the data (ui/sim_rate_button.gd)
var _tick := TickRate.new(30.0)
var _bar: PanelContainer
var _vals := {}
var _cells := {}
var _help: PanelContainer
var _place: Dictionary = ScreenLayout.HUD_DEFAULT
var _rev := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_bar = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.06, 0.09, 0.62)
	s.set_corner_radius_all(10)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	_bar.add_theme_stylebox_override("panel", s)
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.add_to_group(MapStrip.CLEAR_GROUP)  # the N map's title row stays clear of it
	add_child(_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	_bar.add_child(hb)
	for k in ITEMS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -4)
		var cap := Label.new()
		cap.text = k
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 11)
		cap.add_theme_color_override("font_color", Color(0.6, 0.75, 0.9))
		cell.add_child(cap)
		var v := Label.new()
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.custom_minimum_size = Vector2(64, 0)
		v.add_theme_font_size_override("font_size", 19)
		cell.add_child(v)
		hb.add_child(cell)
		_vals[k] = v
		_cells[k] = cell
	pill = DataPill.new()
	pill.add_to_group(MapStrip.CLEAR_GROUP)
	add_child(pill)
	speed = SimRateButton.new()
	speed.add_to_group(MapStrip.CLEAR_GROUP)
	add_child(speed)
	_help = _help_card()
	set_style(str(UserOptions.get_v("flight_data_style")), false)
	_tip.call_deferred()


## Show the data as Pill, Strip or Off; `keep` saves it as the player's choice.
func set_style(s: String, keep := true) -> void:
	style = s if s in STYLES else "Pill"
	_bar.visible = style == "Strip"
	pill.visible = style == "Pill"
	_tick.due_now()
	if keep:
		UserOptions.set_v("flight_data_style", style)


## The one-time note, through the notifications stack, the first time a player flies after the change.
func _tip() -> void:
	if bool(UserOptions.get_v("seen_hud_tip")) or not is_inside_tree():
		return
	var n := get_tree().get_first_node_in_group("notifications") as Notifications
	if n != null:
		n.post("Flight data", TIP, Notifications.INFO, "hud_tip")
		UserOptions.set_v("seen_hud_tip", true)


func _help_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Notifications.card_style(Notifications.COLORS[0]))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 4)
	p.add_child(g)
	var rows := ControlHelp.rows(AircraftControls.current(), KeyBindings.load_from())
	for i in range(0, rows.size(), 2):  # two key / what pairs per line
		var line: Array = rows[i] + (rows[i + 1] if i + 1 < rows.size() else ["", ""])
		for j in 4:
			var l := Label.new()
			l.text = line[j]
			l.add_theme_font_size_override("font_size", 14)
			l.add_theme_color_override("font_color", Color(1, 0.85, 0.5) if j % 2 == 0 else Color(0.88, 0.9, 0.92))
			g.add_child(l)
	p.visible = false
	add_child(Notifications.centered(p, PRESET_FULL_RECT, 0))
	return p


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo:
		if e.keycode == KEY_H:
			set_style(STYLES[(STYLES.find(style) + 1) % STYLES.size()])
		elif e.keycode == KEY_F1:
			var want := not _help.visible
			_help.get_parent().queue_free()  # rebuilt each time: the aircraft and the key bindings may have changed
			_help = _help_card()
			_help.visible = want


func _process(dt: float) -> void:
	if _tick.step(SimRate.real(dt)) <= 0.0:
		return
	var rev := int(Props.get_v("ui/layout_rev", 0))
	if rev != _rev:
		_rev = rev
		_place = ScreenLayout.hud()
	var data: Control = null if style == "Off" else (pill if style == "Pill" else _bar)
	speed.update(data, _place, get_viewport_rect().size)
	if data == null:
		return
	var p := Props
	var agl := Units.m_to_ft(p.get_f("fdm/agl_m"))
	var ias := float(Units.shown_kt(Units.mps_to_kt(p.get_f("fdm/cas_mps"))))
	var alt := Altimetry.shown_ft()  # what the altimeter shows on the local QNH
	var vs := Units.mps_to_fpm(p.get_f("fdm/vs_mps"))
	var hdg := rad_to_deg(p.get_f("fdm/heading_rad")) + MagField.aircraft_offset()  # magnetic, as the compass
	if style == "Pill":
		pill.show_text(DataPill.text(ias, alt, hdg, vs, agl, p.get_b("fdm/wow")))
		place(pill, get_viewport_rect().size)
		return
	var put := CoachSubtitle.put_text  # rewrites a label only when its text changed
	put.call(_vals.IAS, "%d kt" % roundi(ias))
	put.call(_vals.GS, "%d kt" % roundi(Units.mps_to_kt(p.get_f("fdm/groundspeed_mps"))))
	put.call(_vals.ALT, "%d ft" % (roundi(alt / 10.0) * 10))
	put.call(_vals.AGL, "%d ft" % roundi(agl))
	_cells.AGL.visible = agl < 2500.0
	put.call(_vals.VS, "%+d" % (roundi(vs / 10.0) * 10) if absf(vs) >= 20.0 else "0")
	put.call(_vals.HDG, "%03d°" % (roundi(hdg + 360.0) % 360))
	place(_bar, get_viewport_rect().size)


## Put the bar or the pill where Options > Screen layout says (centre x, top y, scale).
func place(c: Control, vs: Vector2) -> void:
	var nat := c.get_combined_minimum_size()
	c.size = nat
	c.scale = Vector2.ONE * float(_place.scale)
	c.position = ScreenLayout.hud_rect(_place, nat, vs).position


## The bar (tests and the layout preview call this name).
func place_bar(vs: Vector2) -> void:
	place(_bar, vs)
