class_name G1000Afcs
extends RefCounted
## The GFC 700 on the G1000 NXi-style PFD (static helpers drawing on a Display, 800 x 600 design): the AFCS status box under
## the top bar in the Garmin layout (lateral armed white | lateral active green | AP YD | vertical active green with its
## reference | vertical armed white; a mode that just changed flashes for 10 s; AP flashes amber for 5 s after a disconnect,
## red until AP DISC after an abnormal one; CWS white instead of AP; an elevator mistrim shows as an amber arrow + ELE) and the
## selected references: the IAS reference box over the speed tape in FLC, the VS reference box and bug on the VSI in VS.
## Reads Props only: ap/{ap1, fd, yd, cws, mistrim, disconnect_warning, disconnect_red, sel_ias_kt, sel_vs_fpm},
## ap/fma/{lateral, lateral_armed, vertical, vertical_ref, vertical_armed, lat_flash, vert_flash} (systems/gfc700.gd).
## The A320 publishes ap/fma/* as several lines: only the first line is used (a box with no GFC 700 stays readable).

const BOX := Rect2(180, 41, 440, 22)
const COLS := [180.0, 250.0, 340.0, 460.0, 560.0, 620.0]  # lat armed | lat active | AP YD | vert active + ref | vert armed
const SPD_SEL := Rect2(118, 56, 78, 22)
const VS_SEL := Rect2(658, 72, 54, 20)


static func _blink() -> bool:
	return (Time.get_ticks_msec() / 250) % 2 == 0


static func _first(k: String) -> String:
	return str(Props.get_v(k, "")).get_slice("\n", 0)


## The AFCS status box.
static func bar(d: Display) -> void:
	d.fill(BOX, Color(0.05, 0.05, 0.06))
	d.frame(BOX, G1000Bars.EDGE, 1.0)
	for x in [COLS[1], COLS[2], COLS[3], COLS[4]]:
		d.line(Vector2(x, BOX.position.y), Vector2(x, BOX.end.y), G1000Bars.EDGE, 1.0)
	var cy := BOX.get_center().y
	var flash_l := Props.get_b("ap/fma/lat_flash") and _blink()
	var flash_v := Props.get_b("ap/fma/vert_flash") and _blink()
	d.txt(Vector2((COLS[0] + COLS[1]) * 0.5, cy), _first("ap/fma/lateral_armed"), 13, Display.WHITE, 0)
	if not flash_l:
		d.txt(Vector2((COLS[1] + COLS[2]) * 0.5, cy), _first("ap/fma/lateral"), 14, Display.GREEN, 0)
	_centre(d, cy)
	if not flash_v:
		var v := _first("ap/fma/vertical")
		var ref := str(Props.get_v("ap/fma/vertical_ref", ""))
		d.txt_fit(Vector2((COLS[3] + COLS[4]) * 0.5, cy), v + ("  " + ref if ref != "" else ""), 14, COLS[4] - COLS[3] - 4.0,
			Display.GREEN, 0, 9)
	d.txt_fit(Vector2((COLS[4] + COLS[5]) * 0.5, cy), str(Props.get_v("ap/fma/vertical_armed", "")), 13, COLS[5] - COLS[4] - 4.0,
		Display.WHITE, 0, 9)


static func _centre(d: Display, cy: float) -> void:
	var x := (COLS[2] + COLS[3]) * 0.5
	var mis := str(Props.get_v("ap/mistrim", ""))
	if mis != "":
		d.txt(Vector2(x - 34, cy), ("↑" if mis == "UP" else "↓") + "ELE" if d.font.has_char(0x2191) else mis + " ELE", 13, Display.AMBER, 0)
	if Props.get_b("ap/cws"):
		d.txt(Vector2(x, cy), "CWS", 14, Display.WHITE, 0)
	elif Props.get_b("ap/ap1"):
		d.txt(Vector2(x, cy), "AP", 14, Display.GREEN, 0)
	elif Props.get_b("ap/disconnect_warning"):
		if _blink():
			var red := Props.get_b("ap/disconnect_red")
			var r := Rect2(x - 16, BOX.position.y + 2, 32, BOX.size.y - 4)
			d.fill(r, Display.RED if red else Display.AMBER)
			d.txt(Vector2(x, cy), "AP", 14, Color.WHITE if red else Color.BLACK, 0)
	elif Props.get_b("ap/fd") and not Props.has("ap/yd"):
		d.txt(Vector2(x, cy), "FD", 14, Display.GREEN, 0)  # an autopilot without a yaw damper (the A320's FD on this box)
	if Props.get_b("ap/yd"):
		d.txt(Vector2(x + 34, cy), "YD", 14, Display.GREEN, 0)


## The selected references next to the tapes: IAS in FLC, VS in VS (cyan, as the G1000 shows them).
static func refs(d: Display, ias: float) -> void:
	var v := _first("ap/fma/vertical")
	if v == "FLC":
		d.fill(SPD_SEL, Color.BLACK)
		d.frame(SPD_SEL, Display.GREY, 1.0)
		var sel := Props.get_f("ap/sel_ias_kt")
		d.txt(Vector2(SPD_SEL.end.x - 6, SPD_SEL.get_center().y), "%dKT" % roundi(sel), 16, Display.CYAN, 1)
		var y := clampf(G1000Tapes.CY - (sel - ias) * G1000Tapes.PX_KT, G1000Tapes.SPD_R.position.y + 6, G1000Tapes.SPD_R.end.y - 6)
		d.fill(Rect2(G1000Tapes.SPD_R.end.x - 6, y - 7, 8, 14), Display.CYAN)
	elif v == "VS":
		d.fill(VS_SEL, Color.BLACK)
		d.frame(VS_SEL, Display.GREY, 1.0)
		var fpm := Props.get_f("ap/sel_vs_fpm")
		d.txt(Vector2(VS_SEL.end.x - 4, VS_SEL.get_center().y), "%d" % roundi(fpm), 14, Display.CYAN, 1)
		var r := G1000Tapes.VS_R
		var y := r.get_center().y - clampf(fpm / G1000Tapes.VS_FULL, -1.0, 1.0) * r.size.y * 0.5
		d.fill(Rect2(r.position.x - 2, y - 6, 7, 12), Display.CYAN)
