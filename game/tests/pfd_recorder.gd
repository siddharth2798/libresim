extends PFD
## A PFD that notes what it draws (tests/test_law_display.gd): lines and texts with their colours.

var lines: Array = []
var texts: Array = []


func line(a: Vector2, b: Vector2, col := WHITE, w := 2.0) -> void:
	lines.append([a, b, col, w])
	super(a, b, col, w)


func txt(p: Vector2, s: String, fs: int, col := GREEN, align := -1) -> void:
	texts.append([s, col])
	super(p, s, fs, col, align)


func count(col: Color) -> int:
	return lines.filter(func(l: Array) -> bool: return l[2] == col).size()
