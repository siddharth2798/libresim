extends Node
## ScenicTheme (ui/menu/scenic_theme.gd), UI plan C phase C0: the tokens equal docs/UI-PLAN-C.md (D1 lighter accent),
## text stays readable on the flat glass even with a white sky behind it, Fira Sans Condensed ships unmodified and
## loads with the symbols fallback, and MenuTheme shares the same font objects (each font is parsed once).

const CONDENSED_SHA256 := "5a9586bc549d557c415a6a3dc88658b1453d1df661edf811954ebd55776c01cd"  # third_party/fira-sans/README.md
const NIGHT := Color(0, 0, 0)
const SKY := Color(1, 1, 1)  # the worst case behind a panel: a bright, overexposed sky


func test_tokens_equal_the_plan() -> String:
	var want := {
		"ACCENT": [ScenicTheme.ACCENT, Color("7cc8ff")], "ACCENT_INK": [ScenicTheme.ACCENT_INK, Color("05121b")],
		"TEXT": [ScenicTheme.TEXT, Color("f3f6fa")], "DIM": [ScenicTheme.DIM, Color("c3ccd7")],
		"OK": [ScenicTheme.OK, Color("6fe3a0")], "WARN": [ScenicTheme.WARN, Color("ffb454")], "BAD": [ScenicTheme.BAD, Color("ff6b57")],
		"MAP_SEA": [ScenicTheme.MAP_SEA, Color("0a141d")], "MAP_LAND": [ScenicTheme.MAP_LAND, Color("141e1b")],
	}
	for k in want:
		if not want[k][0].is_equal_approx(want[k][1]):
			return "token %s is %s, the plan says %s" % [k, want[k][0].to_html(), want[k][1].to_html()]
	if ScenicTheme.ACCENT.is_equal_approx(MenuTheme.ACCENT):
		return "D1: the scenic accent must be the lighter blue, not today's #59BFFF"
	if absf(ScenicTheme.GLASS.a - 0.86) > 0.001 or ScenicTheme.GLASS_SOFT.a < 0.6:
		return "GLASS should be 86 %% opaque and GLASS_SOFT at least 60 %%"
	return ""


func test_ink_on_the_filled_accent_button() -> String:
	var r := ScenicTheme.contrast(ScenicTheme.ACCENT_INK, ScenicTheme.ACCENT)
	if r < 7.0:
		return "ink on the accent is %.2f:1, needs >= 7" % r
	if ScenicTheme.contrast(Color.WHITE, ScenicTheme.ACCENT) >= 4.5:
		return "sanity: white on the accent should fail (the reason for dark ink)"
	return ""


## Body text >= 7:1 and labels >= 4.5:1 on GLASS, whatever is behind the panel (plan 5).
func test_text_on_glass_over_night_and_bright_sky() -> String:
	for back in [NIGHT, SKY]:
		var panel := ScenicTheme.over(ScenicTheme.GLASS, back)
		for pair in [["TEXT", ScenicTheme.TEXT, 7.0], ["DIM", ScenicTheme.DIM, 7.0], ["FAINT", ScenicTheme.FAINT, 4.5], ["ACCENT", ScenicTheme.ACCENT, 4.5]]:
			var r := ScenicTheme.contrast(pair[1], panel)
			if r < pair[2]:
				return "%s on GLASS over %s is %.2f:1, needs >= %.1f" % [pair[0], back.to_html(false), r, pair[2]]
	return ""


## The small pills over the scene (data pill, notifications) keep TEXT at >= 4.5:1 even over a white sky.
func test_pill_text_over_bright_sky() -> String:
	var r := ScenicTheme.contrast(ScenicTheme.TEXT, ScenicTheme.over(ScenicTheme.GLASS_SOFT, SKY))
	return "" if r >= 4.5 else "TEXT on GLASS_SOFT over a white sky is %.2f:1" % r


func test_status_colours_read_on_glass() -> String:
	var panel := ScenicTheme.over(ScenicTheme.GLASS, SKY)
	for c in [ScenicTheme.OK, ScenicTheme.WARN, ScenicTheme.BAD]:
		if ScenicTheme.contrast(c, panel) < 3.0:
			return "status colour %s is below 3:1 on the glass" % c.to_html(false)
	return ""


func test_condensed_font_ships_unmodified() -> String:
	var path: String = ScenicTheme.FONT_PATHS["condensed"]
	if not FileAccess.file_exists(path):
		return "%s is missing" % path
	var sha := FileAccess.get_sha256(path)
	return "" if sha == CONDENSED_SHA256 else "%s differs from the Google Fonts download (sha256 %s)" % [path, sha]


func test_condensed_loads_with_the_symbols_fallback() -> String:
	var f := ScenicTheme.condensed() as FontFile
	if f == null:
		return "the condensed face did not load as a FontFile"
	if not f.get_font_name().begins_with("Fira Sans Condensed"):
		return "the condensed face is %s" % f.get_font_name()
	if f.font_weight != 600:
		return "the condensed face should be SemiBold (600), is %d" % f.font_weight
	if not f.fallbacks.has(ScenicTheme.symbols()):
		return "the condensed face does not fall back to the symbols font"
	if ScenicTheme.condensed() != f or ScenicTheme.font("condensed") != f:
		return "the condensed face is not cached"
	return ""


func test_menu_theme_shares_the_same_fonts() -> String:
	for w in ["regular", "medium", "semibold", "bold", "condensed"]:
		if MenuTheme.font(w) != ScenicTheme.font(w):
			return "MenuTheme and ScenicTheme load %s twice" % w
	if MenuTheme.symbols() != ScenicTheme.symbols():
		return "the symbols fallback is loaded twice"
	return ""


func test_glass_panels_are_flat() -> String:
	for soft in [false, true]:
		var s := ScenicTheme.glass(soft)
		if not s.draw_center or s.bg_color.a <= 0.5 or s.border_width_left != 1:
			return "glass(%s) should be a flat fill with a 1 px line" % soft
		if s.shadow_size != 0:
			return "glass panels draw no shadow (plan 6.2: cheap on every form)"
	var ring := ScenicTheme.focus_ring()
	if ring.draw_center or ring.border_width_top != 3 or not ring.border_color.is_equal_approx(ScenicTheme.ACCENT):
		return "the focus ring should be a 3 px accent outline"
	return ""


func test_over_and_contrast_maths() -> String:
	if not ScenicTheme.over(Color(1, 0, 0, 0.5), Color(0, 0, 1)).is_equal_approx(Color(0.5, 0, 0.5)):
		return "over() is not straight alpha blending"
	if absf(ScenicTheme.contrast(Color.BLACK, Color.WHITE) - 21.0) > 0.01:
		return "contrast(black, white) should be 21"
	return ""
