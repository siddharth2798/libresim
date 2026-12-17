class_name TargetGauge
extends Control
## One horizontal target gauge: the marker's position within [min, max], the tolerance band
## around the target in green, the marker green inside the band and amber outside. On the lesson card (training_hud.gd).

var g: Dictionary
var v := 0.0


func _init(def: Dictionary) -> void:
	g = def
	custom_minimum_size = Vector2(330, 38)


func _draw() -> void:
	var f := ThemeDB.fallback_font
	var lo := float(g.min)
	var hi := float(g.max)
	var w := size.x
	var x := func(val: float) -> float: return clampf((val - lo) / (hi - lo), 0.0, 1.0) * w
	draw_string(f, Vector2(0, 14), str(g.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.88, 0.92))
	var unit: String = g.get("unit", "")
	var txt := ("%.1f" % v if absf(float(g.max) - float(g.min)) <= 12.0 else "%.0f" % v) + (" " + unit if unit != "" else "")
	draw_string(f, Vector2(0, 14), txt, HORIZONTAL_ALIGNMENT_RIGHT, w, 14, Color(1, 1, 1))
	var y := 24.0
	draw_rect(Rect2(0, y, w, 8), Color(1, 1, 1, 0.12))
	var t := float(g.target)
	var tol := float(g.tol)
	draw_rect(Rect2(x.call(t - tol), y, x.call(t + tol) - x.call(t - tol), 8), Color(TrainingHud.GOOD, 0.45))
	draw_line(Vector2(x.call(t), y - 3), Vector2(x.call(t), y + 11), Color(1, 1, 1, 0.8), 2.0)
	var ok := absf(v - t) <= tol
	var col := TrainingHud.GOOD if ok else (TrainingHud.WARN if absf(v - t) <= tol * 2.5 else Color(1.0, 0.35, 0.3))
	var mx: float = x.call(v)
	draw_colored_polygon(PackedVector2Array([Vector2(mx, y + 9), Vector2(mx - 6, y + 20), Vector2(mx + 6, y + 20)]), col)
