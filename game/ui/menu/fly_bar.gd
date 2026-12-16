extends PanelContainer
## The Free-flight setup's Fly bar (UI plan C, 4.2), bottom left over the map: the setup as one sentence (FlySentence),
## whose underlined parts jump to the tab that changes them (link), and Fly. Fly is never disabled: accent "Fly" when
## ready, amber "Fly anyway" when SetupChecks finds a problem (the start screen then asks); outlined in that tone until
## the setup's last step, filled there (set_primary). When the departure's scenery is not installed it reads "Get Kerala"
## with a download arrow, then how far the download is (the start screen opens the card: SceneryGate).

signal link(tab: String)
signal fly

const HEIGHT := 96.0  # UI units: room for two lines of the sentence beside the Fly button

var sentence: RichTextLabel
var fly_btn: Button
var primary := false  # filled (the setup's last step) or outlined (set_primary)
var _bad := false
var _lacks := ""  # the departure's missing region


func _ready() -> void:
	Scenery.progressed.connect(func():
		if _lacks != "":
			fly_btn.text = "↓  " + RegionMark.button_text(_lacks))


func _init() -> void:
	add_theme_stylebox_override("panel", ScenicTheme.map_panel())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	sentence = RichTextLabel.new()
	sentence.bbcode_enabled = true
	sentence.fit_content = false  # the bar has a fixed height (HEIGHT); a wrapped label measured before it has a width is far too tall
	sentence.scroll_active = false
	sentence.custom_minimum_size = Vector2(240, 0)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.size_flags_horizontal = SIZE_EXPAND_FILL
	sentence.size_flags_vertical = SIZE_EXPAND_FILL
	sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sentence.focus_mode = Control.FOCUS_NONE  # the parts are also reachable as the tabs themselves
	sentence.add_theme_font_override("normal_font", ScenicTheme.font("regular"))
	sentence.add_theme_font_override("bold_font", ScenicTheme.font("medium"))
	sentence.add_theme_color_override("default_color", ScenicTheme.DIM)
	sentence.meta_clicked.connect(func(m): link.emit(str(m)))
	row.add_child(sentence)
	fly_btn = Button.new()
	fly_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fly_btn.size_flags_vertical = SIZE_SHRINK_CENTER
	fly_btn.pressed.connect(func(): fly.emit())
	row.add_child(fly_btn)
	set_scale_k(1.0)


## Show this setup and its SetupChecks list.
func refresh(setup: Dictionary, list: Array) -> void:
	sentence.text = FlySentence.bbcode(setup)
	_bad = SetupChecks.worst(list) == "bad"
	fly_btn.text = "Fly anyway  ▶" if _bad else "Fly  ▶"
	fly_btn.tooltip_text = ("Fly anyway: %s (Ctrl+Enter asks first)" % "; ".join(SetupChecks.reasons(list))) if _bad \
		else "Start flying with this setup (Ctrl+Enter)"
	_lacks = RegionMark.lacks(str(setup.get("airport", "")))
	if _lacks != "":
		_bad = false
		fly_btn.text = "↓  " + RegionMark.button_text(_lacks)
		fly_btn.tooltip_text = RegionMark.tip(_lacks)
	_style()


## Filled on the setup's last step, outlined before it (the panel's Next is the filled button there; Fly still works).
func set_primary(on: bool) -> void:
	primary = on
	_style()


func _style() -> void:
	var tone := ScenicTheme.WARN if _bad else ScenicTheme.ACCENT
	ScenicTheme.style_pill(fly_btn, primary, tone)
	if primary:
		return
	var sb := (fly_btn.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.bg_color = Color(tone, 0.0)
	sb.border_color = tone
	sb.set_border_width_all(2)
	fly_btn.add_theme_stylebox_override("normal", sb)
	for k in ["font_color", "font_focus_color"]:
		fly_btn.add_theme_color_override(k, tone)


func set_scale_k(k: float) -> void:
	for f in ["normal_font_size", "bold_font_size"]:
		sentence.add_theme_font_size_override(f, int(17 * k))
	fly_btn.add_theme_font_size_override("font_size", int(19 * k))
	fly_btn.custom_minimum_size = Vector2(150 * k, 56 * k)
