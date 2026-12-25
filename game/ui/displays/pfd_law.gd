class_name PfdLaw
extends RefCounted
## The active flight control law on the PFD, from fcs/law_id (fdm/fbw_law.gd; no marks when it is not published).
## Normal law: green "=" at the protection limits, bank 67 deg on the roll scale and pitch +30 / -15 deg.
## Alternate and direct law: an amber X in the same places (no such protection any more).
## Direct law: USE MAN PITCH TRIM in amber under the FMA (no auto-trim: the wheel moves the stabilizer).
## Sources: docs/knowledge/aircraft/a320_fbw.md.

const BANK_DEG := 67.0
const PITCH_DEG := [30.0, -15.0]
const PITCH_X := 30.0  # px either side of the centre line
const TRIM_TEXT := "USE MAN PITCH TRIM"


## "" (no law published), "=" (protected) or "X" (protection lost).
static func mark() -> String:
	if not Props.has("fcs/law_id"):
		return ""
	return "=" if int(Props.get_v("fcs/law_id")) == FbwReversion.NORMAL else "X"


static func message() -> String:
	return TRIM_TEXT if int(Props.get_v("fcs/law_id", 0)) == FbwReversion.DIRECT else ""


## The marks at the bank and pitch limits; `c` = centre of the sphere, `r` = radius of the roll scale.
static func limits(d: Display, z: Rect2, c: Vector2, r: float, px_deg: float, pitch: float, roll: float) -> void:
	var m := mark()
	if m == "":
		return
	for s: float in [-1.0, 1.0]:
		var a := deg_to_rad(BANK_DEG) * s
		_mark(d, m, DispMath.polar(c, r - 5.0, a), a)
	for deg: float in PITCH_DEG:
		for s: float in [-1.0, 1.0]:
			var p := DispMath.sphere_point(Vector2(c.x + s * PITCH_X, c.y + (pitch - deg) * px_deg), c, roll)
			if z.grow(-10.0).has_point(p):
				_mark(d, m, p, -roll)


## One mark at `p`, turned by `a` rad: two short bars, or a cross.
static func _mark(d: Display, m: String, p: Vector2, a: float) -> void:
	var col := Display.GREEN if m == "=" else Display.AMBER
	var lines := [[Vector2(-7, -3), Vector2(7, -3)], [Vector2(-7, 3), Vector2(7, 3)]] if m == "=" \
		else [[Vector2(-6, -6), Vector2(6, 6)], [Vector2(-6, 6), Vector2(6, -6)]]
	for l: Array in lines:
		d.line(p + (l[0] as Vector2).rotated(a), p + (l[1] as Vector2).rotated(a), col, 3.0)


## The message across the second and third FMA columns, on their last line.
static func fma_message(d: Display) -> void:
	var s := message()
	if s != "":
		d.fill(Rect2(122, 44, 236, 14), Color.BLACK)
		d.txt(Vector2(240, 51), s, 15, Display.AMBER, 0)
