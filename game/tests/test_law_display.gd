extends RefCounted
## The active flight control law on the PFD (ui/displays/pfd_law.gd): green "=" at the limits in normal law, amber X in
## alternate and direct law, USE MAN PITCH TRIM in direct law only. Recorded from what the PFD draws.

const Rec := preload("res://tests/pfd_recorder.gd")
var _saved := {}


class NdText extends ND:
	var texts: Array = []

	func txt(p: Vector2, s: String, fs: int, col := GREEN, align := -1) -> void:
		texts.append(s)
		super(p, s, fs, col, align)


func _begin() -> void:
	_saved = Props.dump("")


func _end() -> void:
	Props._p.clear()
	Props.restore(_saved)


## [marks in green, marks in amber, trim message shown] of the PFD with law `id` (-1 = not published).
func _draw(id: int) -> Array:
	DisplayFixtures.set_state("cruise")
	Props.erase("fcs/law_id")
	if id >= 0:
		Props.set_v("fcs/law_id", id)
	var d: Rec = Rec.new()
	d.dry_paint()
	var out := [d.count(Display.GREEN), d.count(Display.AMBER), d.texts.has([PfdLaw.TRIM_TEXT, Display.AMBER])]
	d.free()
	return out


func test_pfd_shows_the_active_law() -> String:
	_begin()
	var none := _draw(-1)
	var got := []
	for id in 3:
		var x := _draw(id)
		got.append([x[0] - none[0], x[1] - none[1], x[2]])
	_end()
	# at 2.5 deg pitch the window shows 22 deg either way: the bank marks and the -15 pitch marks, two lines each
	var want := [[8, 0, false], [0, 8, false], [0, 8, true]]
	return "" if got == want and not none[2] else "green / amber lines, trim message per law: %s, want %s" % [got, want]


func test_nd_has_no_tas_or_wind_without_air_data() -> String:
	_begin()
	DisplayFixtures.set_state("cruise")
	var seen := []
	for ok: bool in [true, false]:
		Props.set_v("instruments/pfd/valid", ok)
		var n := NdText.new()
		n.dry_paint()
		seen.append([n.texts.has("455"), n.texts.has("280/38"), n.texts.has("---"), n.texts.has("---/--")])
		n.free()
	_end()
	return "" if seen == [[true, true, false, false], [false, false, true, true]] else "TAS, wind, dashes: %s" % [seen]


func test_pfd_flags_replace_the_scales_without_air_data() -> String:
	_begin()
	DisplayFixtures.set_state("cruise")
	Props.set_v("instruments/pfd/valid", false)
	for k in ["ias_kt", "alt_ft", "vs_fpm", "mach", "trend_kt"]:
		Props.set_v("instruments/pfd/" + k, 0.0)
	var d: Rec = Rec.new()
	d.dry_paint()
	var texts: Array = d.texts.map(func(t: Array) -> String: return t[0])
	d.free()
	_end()
	var flags: bool = texts.has("SPD") and texts.has("ALT") and texts.has("VS")
	return "" if flags and not texts.has("40") else "flags %s, texts %s" % [flags, texts]
