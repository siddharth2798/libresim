extends HBoxContainer
## Start screen: Credits (UI plan C, 4.4), a sheet (sheet_frame.gd) opened from the top bar's Credits link. The same
## text as the F12 overlay (credits_screen.gd load_text: CREDITS.md, the UI font notices, the Godot licence and its
## third-party parts), selectable, at body size, its Markdown drawn as headings, bold and code (MarkdownBbcode). It grows
## to its full height and the sheet scrolls it.

signal changed

const Credits := preload("res://ui/credits_screen.gd")

var text: RichTextLabel


func _ready() -> void:
	text = RichTextLabel.new()
	text.bbcode_enabled = true  # CREDITS.md's Markdown as headings, bold and code (MarkdownBbcode)
	text.add_theme_font_override("bold_font", ScenicTheme.font("semibold"))
	text.add_theme_font_override("normal_font", ScenicTheme.font("regular"))
	text.add_theme_font_override("mono_font", ScenicTheme.font("medium"))  # `code`: the body face, not a larger monospace
	text.add_theme_font_size_override("mono_font_size", ScenicTheme.SIZE_HINT + 1)
	text.fit_content = true
	text.scroll_active = false
	text.selection_enabled = true
	text.focus_mode = Control.FOCUS_NONE  # nothing to operate: Tab goes straight to Main menu
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.custom_minimum_size = Vector2(240, 0)
	text.add_theme_font_size_override("normal_font_size", ScenicTheme.SIZE_HINT + 1)
	text.add_theme_color_override("default_color", ScenicTheme.DIM)
	add_child(text)
	visibility_changed.connect(_fill)
	_fill()


## Read the texts the first time the sheet is shown (not when the start screen is built).
func _fill() -> void:
	if text.text.is_empty() and is_visible_in_tree():
		text.text = MarkdownBbcode.convert(Credits.load_text(""))
