class_name ChallengeCardParts
extends RefCounted
## Small builders of the challenge result card (training/challenge_card.gd): a scored part as a line and a bar, the last-attempts
## bar chart, a button of the card's three looks. Pure builders over ScenicTheme, no state.

const CHART_H := 56.0  # tallest bar (a score of 1000), UI units
const BAR_W := 32.0


## "Distance from the bar" on the left, "4.2 m · 92 %" on the right, a thin bar filled to `frac`.
static func bar_row(label: String, right: String, frac: float, col: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := LeaderboardRows.label(label, 14, ScenicTheme.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100.0
	h.add_child(l)
	h.add_child(LeaderboardRows.label(right, 14, ScenicTheme.DIM))
	v.add_child(track(frac, col))
	return v


static func track(frac: float, col: Color) -> ProgressBar:
	var t := ProgressBar.new()
	t.show_percentage = false
	t.min_value = 0.0
	t.max_value = 1.0
	t.value = clampf(frac, 0.0, 1.0)
	t.custom_minimum_size = Vector2(0, 6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	t.add_theme_stylebox_override("background", bg)
	t.add_theme_stylebox_override("fill", fg)
	return t


## The colour of a scored part's bar: the accent, amber when weak, coral when nothing was scored.
static func bar_colour(frac: float) -> Color:
	return ScenicTheme.ACCENT if frac >= 0.5 else (ScenicTheme.WARN if frac > 0.0 else ScenicTheme.BAD)


## The last attempts as bars, oldest first, the newest (the last) lit: each a number over a bar as high as the score.
static func chart(scores: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	for i in scores.size():
		var last := i == scores.size() - 1
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.alignment = BoxContainer.ALIGNMENT_END
		col.custom_minimum_size = Vector2(48, CHART_H + 22.0)
		col.add_child(LeaderboardRows.label(str(scores[i]), 12, ScenicTheme.ACCENT if last else ScenicTheme.DIM, "semibold" if last else "regular", 0.0, HORIZONTAL_ALIGNMENT_CENTER))
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(BAR_W, maxf(CHART_H * float(scores[i]) / 1000.0, 4.0))
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var sb := StyleBoxFlat.new()
		sb.bg_color = ScenicTheme.ACCENT if last else Color(ScenicTheme.ACCENT, 0.35)
		sb.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("panel", sb)
		col.add_child(bar)
		h.add_child(col)
	return h


## A card button: "primary" (filled), "outline" (accent outline), "quiet" (the plain outlined pill).
static func button(text: String, kind: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY - 1)
	ScenicTheme.style_pill(b, kind == "primary", ScenicTheme.ACCENT)
	if kind == "outline":
		var sb := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.border_color = Color(ScenicTheme.ACCENT, 0.5)
		b.add_theme_stylebox_override("normal", sb)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, ScenicTheme.ACCENT)
	return b
