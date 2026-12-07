class_name DataPill
extends PanelContainer
## The in-flight data pill (UI plan C, 4.6 and 4.10; the default flight data since C7): one short line in a soft glass
## pill at the top centre, "61 kt · 2,370 ft · 274°", plus the vertical speed while it is beyond ±VS_SHOW fpm and the
## height above the ground below AGL_SHOW ft. The full strip (ui/hud.gd) is one H press away. hud.gd places it where
## Options > Screen layout puts the bar and feeds it at 30 Hz; the label is rewritten only when its text changed.

const VS_SHOW := 300.0  # fpm
const AGL_SHOW := 1000.0  # ft
const FONT := 19

var label: Label


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = ScenicTheme.GLASS_SOFT
	s.set_corner_radius_all(999)
	s.content_margin_left = 18.0
	s.content_margin_right = 18.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 5.0
	add_theme_stylebox_override("panel", s)
	label = Label.new()
	label.add_theme_font_override("font", ScenicTheme.condensed())
	label.add_theme_font_size_override("font_size", FONT)
	label.add_theme_color_override("font_color", ScenicTheme.TEXT)
	add_child(label)


## The line for these values (IAS kt, altitude ft, heading deg, vertical speed fpm, height above ground ft). Pure.
static func text(ias_kt: float, alt_ft: float, hdg_deg: float, vs_fpm: float, agl_ft: float, on_ground: bool) -> String:
	var parts := PackedStringArray([
		"%d kt" % roundi(ias_kt),
		"%s ft" % AirportData.thousands(roundi(alt_ft / 10.0) * 10),
		"%03d°" % (roundi(hdg_deg + 360.0) % 360),
	])
	if absf(vs_fpm) > VS_SHOW:
		parts.append("%s%s fpm" % ["+" if vs_fpm > 0.0 else "−", AirportData.thousands(roundi(absf(vs_fpm) / 10.0) * 10)])
	if not on_ground and agl_ft < AGL_SHOW:
		parts.append("%d ft AGL" % (roundi(agl_ft / 10.0) * 10))
	return "  ·  ".join(parts)


## Show `t`; nothing is written when it is the text already shown.
func show_text(t: String) -> bool:
	if label.text == t:
		return false
	label.text = t
	return true
