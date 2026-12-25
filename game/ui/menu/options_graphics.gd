class_name OptionsGraphics
extends VBoxContainer
## The Graphics tab of the Options page: quality preset (Graphics autoload, same as F10), the renderer for
## the next start, edge smoothing (core/screen_aa.gd) and the post effect switches (ui/post_fx_toggles.gd). Presets Low / Medium run on the
## Mobile renderer, High and up on Forward+ (core/graphics_settings.gd); a preset on the other renderer
## shows "Restart libresim to apply".

signal changed

const PRESET_NOTES := {
	"low": "Mobile renderer. 70 % render scale, SMAA edge smoothing, no shadows, short scenery range. For integrated graphics.",
	"medium": "Mobile renderer. 85 % render scale, MSAA 2x + SMAA, shadows to 700 m, medium scenery range.",
	"high": "Forward+ renderer: ambient occlusion, more apron lights. Full resolution, MSAA 2x + SMAA, shadows to 1.8 km, long scenery range.",
	"ultra": "Forward+: ambient occlusion, screen-space reflections on water and wet runways, TAA. MSAA 4x, shadows to 4 km, denser trees and buildings, more cloud steps, 8K airliner paint.",
	"max": "Everything in Ultra plus indirect light (SSIL), 125 % supersampling, shadows to 6 km, 16 km buildings, the finest clouds. For a strong dedicated GPU.",
}
const RESTART_NOTE := "Restart libresim to apply: the next start uses the %s renderer."
const RENDERERS := {"Mobile": "mobile", "Forward+": "forward_plus"}
const EDGE_TIP := "Smooths jagged edges after the picture is drawn. Auto uses the preset's choice (SMAA: sharp, slightly slower than FXAA). Not used while TAA or FSR upscaling runs (Ultra, Max, or a render resolution below 100 % on Forward+): they already smooth edges."
const PAINT_ROWS := [
	["Aircraft textures", "aircraft_textures", "Airliner (A320): how sharp the paint is close up. High: engines, landing gear and gloss at 4K. 8K: also the whole fuselage, wings and tail. Auto: 8K on Ultra and Max, Standard below. 8K needs up to 340 MB more video memory than Standard. The Compatibility renderer always uses Standard."],
	["Surface detail", "aircraft_detail", "Airliner (A320): how much the gloss differs from panel to panel, and how clearly rivets show up close. Rivets need Medium or higher."],
	["Wear and dirt", "aircraft_wear", "Airliner (A320): streaks, exhaust soot, belly grime and worn leading edges. Needs Medium or higher."],
]

var restart_note: Label
var advice_note: Label  # the preset is designed for the other renderer (Graphics.renderer_note)
var _preset_note: Label
var _presets := {}  # preset -> Button
var _renderer: PresetRow


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(MenuTheme.heading("Graphics quality"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var g := ButtonGroup.new()
	for p in Graphics.ORDER:
		var bt := Button.new()
		bt.text = p.capitalize()
		bt.toggle_mode = true
		bt.button_group = g
		bt.custom_minimum_size = Vector2(0, 40)
		bt.size_flags_horizontal = SIZE_EXPAND_FILL
		ControlStyle.segment(bt, 12.0)  # UI plan C controls A: pills, the chosen preset filled with the accent
		bt.add_theme_stylebox_override("normal", ControlStyle.group_box())
		bt.add_theme_stylebox_override("focus", MenuTheme.focus_box(999))
		bt.button_pressed = p == Graphics.preset
		bt.pressed.connect(func():
			Graphics.set_preset(p)
			_preset_note.text = PRESET_NOTES.get(p, "")
			_refresh_restart()
			changed.emit())
		row.add_child(bt)
		_presets[p] = bt
	_preset_note = MenuTheme.note(PRESET_NOTES.get(Graphics.preset, ""))
	add_child(_preset_note)
	var res := ResolutionRow.new()
	res.changed.connect(func(): changed.emit())
	add_child(res)
	add_child(OptionRows.choice("Edge smoothing", "edge_smoothing", func(_x):
		Graphics.apply_to_scene(get_tree().current_scene)
		changed.emit(), EDGE_TIP))
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 14)
	add_child(rr)
	var rl := Label.new()
	rl.text = "Renderer, next start"
	rl.custom_minimum_size = Vector2(OptionRows.LABEL_W, 0)
	rl.add_theme_color_override("font_color", MenuTheme.DIM)
	rr.add_child(rl)
	_renderer = PresetRow.new().setup(RENDERERS.keys(), RENDERERS.size())
	_renderer.picked.connect(func(k: String):
		Graphics.set_renderer(RENDERERS[k], true)
		_refresh_restart()
		changed.emit())
	rr.add_child(_renderer)
	restart_note = MenuTheme.note("")
	restart_note.add_theme_color_override("font_color", MenuTheme.WARN)
	add_child(restart_note)
	advice_note = MenuTheme.note("")
	add_child(advice_note)
	_refresh_restart()
	add_child(MenuTheme.heading("Aircraft paint"))
	for r in PAINT_ROWS:
		add_child(OptionRows.choice(r[0], r[1], func(_x):
			FinishDetail.changed(get_tree())
			changed.emit(), r[2]))
	add_child(MenuTheme.heading("Post effects"))
	var fx := PostFxToggles.new()
	fx.cols = 2
	fx.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(fx)
	add_child(MenuTheme.note("Turn effects off on a weaker machine. Dimmed ones do not run on this preset (hover for why)."))


## "Restart to apply" while the renderer saved for the next start is not the running one; the renderer
## switches show the renderer the next start will use.
func _refresh_restart() -> void:
	var need := Graphics.restart_needed()
	var fp := Graphics.next_renderer() == "forward_plus"
	restart_note.text = RESTART_NOTE % ("Forward+" if fp else "Mobile") if need else ""
	restart_note.visible = need
	advice_note.text = Graphics.renderer_note(Graphics.preset, Graphics.next_renderer())
	advice_note.visible = advice_note.text != ""
	_renderer.select("Forward+" if fp else "Mobile")
