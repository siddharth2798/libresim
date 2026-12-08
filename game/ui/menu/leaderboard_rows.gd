class_name LeaderboardRows
extends RefCounted
## The pieces the leaderboard page (ui/menu/leaderboard_page.gd) and the challenge result card (training/challenge_card.gd) share:
## a pilot's coloured letter chip, amber stars, and one ranked row (rank, chip, name, stars, extra columns, score). Pure builders over
## ScenicTheme, no state. Rows come from Leaderboard.best_rows / attempt_rows.

const STAR_ON := Color("ffcc33")
const STAR_OFF := Color("4a5565")
const ROW_H := 48.0
const COL_W := 70.0  # a right-hand column (tries, date)
const STARS_W := 56.0
const SCORE_W := 48.0


## The pilot's colour square with their initial (the pilot chip of the pilot pages).
static func chip(name: String, color: String, side := 26.0) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(side, side)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = PilotStore.color_of(color)
	sb.set_corner_radius_all(7)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = name.left(1).to_upper()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", ScenicTheme.ACCENT_INK)
	ScenicTheme.use_font(l, "semibold", int(side * 0.54))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## "★★☆" as two labels in one row: lit stars amber, the rest dim.
static func stars(n: int, size := 13, width := 0.0) -> HBoxContainer:
	n = clampi(n, 0, 3)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.custom_minimum_size.x = width
	for pair in [["★".repeat(n), STAR_ON], ["★".repeat(3 - n), STAR_OFF]]:
		if pair[0] == "":
			continue
		var l := Label.new()
		l.text = pair[0]
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", pair[1])
		h.add_child(l)
	return h


static func label(text: String, size: int, col: Color, weight := "regular", width := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ScenicTheme.use_font(l, weight, size)
	l.add_theme_color_override("font_color", col)
	if width > 0.0:
		l.custom_minimum_size.x = width
	return l


## The column heads over the rows of the page (the same widths as row()); `compact` has no tries / date columns.
static func head(col3: String, compact: bool) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	h.add_child(label("RANK", 12, ScenicTheme.FAINT, "semibold", 28.0))
	h.add_child(Control.new())
	h.get_child(1).custom_minimum_size.x = 26.0
	var pilot := label("PILOT", 12, ScenicTheme.FAINT, "semibold")
	pilot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(pilot)
	h.add_child(label("STARS", 12, ScenicTheme.FAINT, "semibold", STARS_W))
	var cols := [] if compact else [col3, "DATE"]
	for c in cols:
		h.add_child(label(str(c), 12, ScenicTheme.FAINT, "semibold", COL_W, HORIZONTAL_ALIGNMENT_RIGHT))
	h.add_child(label("SCORE", 12, ScenicTheme.FAINT, "semibold", SCORE_W, HORIZONTAL_ALIGNMENT_RIGHT))
	return m


## One ranked row. `r`: a Leaderboard row; `tag`: a small word after the name ("you", "this run"); `extras`: texts of the
## columns before the score (tries / attempt, date), each COL_W wide; `lit`: the pilot's own row (accent fill and border).
static func row(r: Dictionary, tag := "", extras: Array = [], lit := false, rank_w := 28.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = ROW_H
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ScenicTheme.ACCENT, 0.16) if lit else Color(1, 1, 1, 0.05)
	sb.set_corner_radius_all(ScenicTheme.RADIUS_ROW)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	if lit:
		sb.border_color = Color(ScenicTheme.ACCENT, 0.6)
		sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(label(str(r.rank), 16, ScenicTheme.TEXT if lit else ScenicTheme.DIM, "semibold", rank_w))
	h.add_child(chip(str(r.name), str(r.color)))
	var who := HBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.custom_minimum_size.x = 60.0
	who.clip_contents = true
	who.add_theme_constant_override("separation", 8)
	var nm := label(str(r.name), 16, ScenicTheme.TEXT, "medium" if lit else "regular")
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# A clipped label's own minimum width is 0, so in a row it would shrink to nothing: ask for the text's width (names are at most 16 letters).
	nm.custom_minimum_size.x = minf(ceilf(nm.get_theme_font("font").get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 2.0, 150.0)
	who.add_child(nm)
	if tag != "":
		who.add_child(label(tag, 12, ScenicTheme.ACCENT))
	h.add_child(who)
	h.add_child(stars(int(r.stars), 13, STARS_W))
	for x in extras:
		h.add_child(label(str(x), 14, ScenicTheme.DIM, "regular", COL_W, HORIZONTAL_ALIGNMENT_RIGHT))
	h.add_child(label(str(r.score), 18, ScenicTheme.TEXT, "semibold", SCORE_W, HORIZONTAL_ALIGNMENT_RIGHT))
	return p
