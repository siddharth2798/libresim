class_name ResultCard
extends RefCounted
## The shared look of the result cards (UI plan C, 4.6): the lesson result and "not completed" card and the challenge
## report (training/training_hud.gd, challenge_hud.gd) and the crash card (ui/crash_screen.gd). One centred glass card
## with a line of the outcome's colour along the top (ConfirmCard.card_style), the headline and the score or stars in
## condensed type, and a row of buttons of which exactly one is filled (Next lesson when there is one, else Try again;
## Restart on the crash card); the others are quiet pills. Pure builders, no state.

const HEADLINE := 30
const SCORE := 56


## The card's panel style in the outcome's colour.
static func style(accent: Color) -> StyleBoxFlat:
	var s := ConfirmCard.card_style()
	s.border_color = accent
	s.border_width_top = 4
	s.content_margin_left = 30.0
	s.content_margin_right = 30.0
	s.content_margin_top = 22.0
	s.content_margin_bottom = 22.0
	return s


## A centred line in condensed type (the headline, or the score at SCORE).
static func headline(text: String, size := HEADLINE, col := ScenicTheme.TEXT) -> Label:
	var t := Label.new()
	t.text = text
	t.add_theme_font_override("font", ScenicTheme.condensed())
	t.add_theme_font_size_override("font_size", size)
	t.add_theme_color_override("font_color", col)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return t


## A centred row of buttons added to `parent`: items are [text, callable]; the one at `primary` is filled, the rest quiet.
static func buttons(parent: Control, items: Array, primary: int) -> Array[Button]:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)
	var out: Array[Button] = []
	for i in items.size():
		var b := Button.new()
		b.text = str(items[i][0])
		b.custom_minimum_size = Vector2(130, 44)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", ScenicTheme.SIZE_BODY)
		ScenicTheme.style_pill(b, i == primary, ScenicTheme.ACCENT)
		b.pressed.connect(items[i][1])
		hb.add_child(b)
		out.append(b)
	return out
