class_name ScenicTheme
extends RefCounted
## The look of UI version C, "Scenic map" (docs/UI-PLAN-C.md section 3): tokens, type scale, spacing, radii, the
## fonts and the flat "glass" panels. Phase C0 only adds this module; screens move to it one by one from C1 on.
## It is also the one place the UI fonts are loaded (MenuTheme forwards here), so every font is parsed once (rule 7).
## Panels are flat fills, never a live blur (plan 6.2).

## Colour (plan 3.1, D1). FAINT and GLASS_SOFT are a little lighter / denser than the mock-up so that labels stay
## at least 4.5:1 and pill text at least 4.5:1 even with a white sky behind the panel (test_scenic_theme).
const ACCENT := Color("7cc8ff")
const ACCENT_INK := Color("05121b")
const TEXT := Color("f3f6fa")
const DIM := Color("c3ccd7")
const FAINT := Color("8f9bab")
const GLASS := Color(10.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, 0.86)
const GLASS_SOFT := Color(10.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, 0.65)
## Panels over the setup map: solid. At 86 % and even 96 % the map's white airport codes still showed through
## (C3 screenshot review), which read as clutter inside the panel.
const GLASS_MAP := Color(10.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, 1.0)
const LINE := Color(1, 1, 1, 0.14)
const MAP_SEA := Color("0a141d")
const MAP_LAND := Color("141e1b")
const OK := Color("6fe3a0")
const WARN := Color("ffb454")
const BAD := Color("ff6b57")

## Type scale in UI units at 100 % UI scale (plan 3.2).
const SIZE_MENU_HOME := 56
const SIZE_MENU_PAUSE := 44
const SIZE_BIG := 34  # airport code, big stat (30 to 38)
const SIZE_PANEL_TITLE := 22
const SIZE_SUBTITLE := 21
const SIZE_BODY := 16  # body, list rows, buttons (15 to 17)
const SIZE_HINT := 13
const SIZE_LABEL := 12  # upper case, +0.14 em tracking

## Spacing and radii (plan 3.3).
const SPACE := [4, 8, 12, 16, 24, 32, 56, 96]
const MARGIN_SCREEN := 96  # Home and Pause
const MARGIN_MAP := 32  # map setup
const RADIUS_ROW := 10
const RADIUS_CARD := 14
const RADIUS_PANEL := 20
const RADIUS_PILL := 999
const FOCUS_WIDTH := 3
const FADE_S := 0.15  # menu fades and slides (120 to 180 ms)
const ATTRIBUTION_BAND := 40  # UI units every menu layout keeps free at the bottom for the two-line credit (D3)

const FONT_PATHS := {
	"regular": "res://ui/fonts/FiraSans-Regular.ttf",
	"medium": "res://ui/fonts/FiraSans-Medium.ttf",
	"semibold": "res://ui/fonts/FiraSans-SemiBold.ttf",
	"bold": "res://ui/fonts/FiraSans-Bold.ttf",
	"condensed": "res://ui/fonts/FiraSansCondensed-SemiBold.ttf",
}
## Fira has no triangles, circles, stars, check marks or cog: every face falls back to this 12 KB DejaVu subset.
const SYMBOLS_PATH := "res://ui/fonts/LibresimSymbols.ttf"

static var _fonts := {}
static var _symbols: Font


## A UI face: "regular" | "medium" | "semibold" | "bold" | "condensed" (loaded once; unknown names give regular).
static func font(weight := "regular") -> Font:
	if not FONT_PATHS.has(weight):
		weight = "regular"
	if not _fonts.has(weight):
		var f := load(FONT_PATHS[weight]) as FontFile
		f.fallbacks = [symbols()]
		f.allow_system_fallback = true  # scripts beyond Latin (a call sign in CJK) still find a system font
		_fonts[weight] = f
	return _fonts[weight]


## Fira Sans Condensed SemiBold: large menu words, airport codes, big numbers.
static func condensed() -> Font:
	return font("condensed")


static func symbols() -> Font:
	if _symbols == null:
		_symbols = load(SYMBOLS_PATH) as Font
	return _symbols


static func use_font(c: Control, weight: String, size := 0) -> void:
	c.add_theme_font_override("font", font(weight))
	if size > 0:
		c.add_theme_font_size_override("font_size", size)


## A flat panel: GLASS (side panel, Fly bar, cards) or GLASS_SOFT (small pills over the scene).
static func glass(soft := false, radius := RADIUS_PANEL, margin := 16.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = GLASS_SOFT if soft else GLASS
	s.set_corner_radius_all(radius)
	s.border_color = LINE
	s.set_border_width_all(1)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.75
	s.content_margin_bottom = margin * 0.75
	s.anti_aliasing = true
	return s


## A panel over the setup map (GLASS_MAP fill).
static func map_panel(radius := 22, margin := 18.0) -> StyleBoxFlat:
	var s := glass(false, radius, margin)
	s.bg_color = GLASS_MAP
	return s


## The 3 px focus ring drawn just outside a control (accent; white on a filled accent button).
static func focus_ring(radius := RADIUS_ROW, ring := ACCENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = ring
	s.set_border_width_all(FOCUS_WIDTH)
	s.set_corner_radius_all(radius)
	s.set_expand_margin_all(2.0)
	return s


## A round pill button: the one filled action (accent, or `tone` such as WARN for "Fly anyway", with dark ink) or a
## quiet outlined one. Used by the Continue card, the Fly bar and the setup tabs' actions.
static func style_pill(b: Button, primary: bool, tone := ACCENT) -> void:
	var fill := tone if primary else Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("normal", _pill(fill, Color(0, 0, 0, 0) if primary else LINE))
	b.add_theme_stylebox_override("hover", _pill(tone.lerp(Color.WHITE, 0.25) if primary else Color(1, 1, 1, 0.16), Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("pressed", _pill(tone.lerp(Color.BLACK, 0.2) if primary else Color(ACCENT, 0.3), Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("disabled", _pill(Color(fill, 0.45), Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("focus", focus_ring(RADIUS_PILL, Color.WHITE if primary else ACCENT))
	b.add_theme_font_override("font", font("semibold" if primary else "medium"))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ACCENT_INK if primary else TEXT)


## Is this button styled as the filled pill (accent or another tone)?
static func is_filled(b: Button) -> bool:
	var s := b.get_theme_stylebox("normal") as StyleBoxFlat
	return s != null and s.bg_color.a > 0.9


static func _pill(col: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(RADIUS_PILL)
	s.content_margin_left = 20
	s.content_margin_right = 20
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


## WCAG 2.x relative luminance of an opaque colour.
static func luminance(c: Color) -> float:
	var ch := []
	for v in [c.r, c.g, c.b]:
		ch.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]


## WCAG contrast ratio of two opaque colours (1 to 21).
static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## A translucent colour laid over an opaque backdrop (straight alpha), as it reaches the eye.
static func over(top: Color, back: Color) -> Color:
	return Color(back.r + (top.r - back.r) * top.a, back.g + (top.g - back.g) * top.a, back.b + (top.b - back.b) * top.a, 1.0)
