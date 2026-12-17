class_name SetupStepTab
extends Button
## One tab of the Free-flight setup's side panel as a numbered step (setup_panel.gd): a small round badge before the title
## with the step number, or a tick once the player has been past the step; the current step's badge is accent-filled.
## A problem with the step (SetupChecks) adds " ▲" after the title. Drawn here, no glyph needed for the tick.
##   set_step(num, cur, done, lvl)   mark() -> "1".."4" or "done" (what the badge shows)

const BADGE_GAP := 7.0
const PAD_L := 30.0  # room for the badge inside the button

var title := ""
var num := 1
var cur := false
var done := false
var lvl := "none"


func _init() -> void:
	toggle_mode = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_text = true
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	custom_minimum_size.y = 44.0
	_style()


func _style() -> void:
	var on := MenuTheme.box(Color(ScenicTheme.ACCENT, 0.16), ScenicTheme.RADIUS_ROW, ScenicTheme.ACCENT, 6.0)
	on.content_margin_left = PAD_L
	var off := MenuTheme.box(Color(1, 1, 1, 0.04), ScenicTheme.RADIUS_ROW, Color(0, 0, 0, 0), 6.0)
	off.content_margin_left = PAD_L
	var hover := off.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.09)
	add_theme_stylebox_override("normal", off)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", on)
	add_theme_stylebox_override("hover_pressed", on)
	add_theme_stylebox_override("focus", ScenicTheme.focus_ring())
	add_theme_font_override("font", ScenicTheme.font("medium"))
	add_theme_color_override("font_color", ScenicTheme.DIM)
	for k in ["font_pressed_color", "font_hover_pressed_color", "font_hover_color", "font_focus_color"]:
		add_theme_color_override(k, ScenicTheme.TEXT)


func set_step(n: int, is_cur: bool, is_done: bool, level: String) -> void:
	num = n
	cur = is_cur
	done = is_done
	lvl = level
	text = title + ("  ▲" if level in ["warn", "bad"] else "")
	tooltip_text = "Step %d: %s. %s" % [n, title, {"ok": "Ready.", "warn": "Something to look at.",
		"bad": "A problem: Fly will ask first."}.get(level, "Nothing chosen (optional).")]
	queue_redraw()


## What the badge shows: the step number, or "done" (a tick) for a step the player has been past.
func mark() -> String:
	return "done" if done and not cur else str(num)


func _draw() -> void:
	var font := get_theme_font("font")
	var fs := get_theme_font_size("font_size")
	var r := roundf(fs * 0.68)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var avail := size.x - PAD_L - 6.0
	var tx := PAD_L + maxf((avail - tw) * 0.5, 0.0)  # where the centred title starts
	var c := Vector2(maxf(tx - BADGE_GAP - r, r + 6.0), size.y * 0.5)
	var col := ScenicTheme.ACCENT if cur else (ScenicTheme.OK if done else Color(1, 1, 1, 0.16))
	draw_circle(c, r, col)
	var ink := ScenicTheme.ACCENT_INK if cur or done else ScenicTheme.TEXT
	if mark() == "done":
		draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, 0.0), c + Vector2(-r * 0.12, r * 0.35), c + Vector2(r * 0.5, -r * 0.35)]), ink, 2.0, true)
		return
	var bold := ScenicTheme.font("semibold")
	var s := str(num)
	var bs := int(fs * 0.8)
	var w := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, bs)
	draw_string(bold, c + Vector2(-w.x * 0.5, bold.get_ascent(bs) * 0.5 - 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, bs, ink)
