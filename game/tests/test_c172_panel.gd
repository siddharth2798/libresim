extends Node
## The C172S steam panel is laid out as in Fig 7-2 of its Information Manual (docs/knowledge/aircraft/c172_handling.md):
## engine dials two by two left of the airspeed indicator with the clock above, tachometer below the vertical speed
## indicator; and the printed circuit breakers are buttons.

const EngineStrip := preload("res://ui/gauges/engine_strip.gd")
const Compass := preload("res://ui/gauges/compass_gauge.gd")
const Clock := preload("res://ui/gauges/clock_gauge.gd")
const Tip := preload("res://ui/cockpit_tip_breakers.gd")
const BRK := "controls/electrical/breakers/"


func _spots() -> Dictionary:
	return AircraftDef.load_def("c172").section("cockpit").spots


## Right of the pilot = +y in the model frame. Before: tachometer below the airspeed indicator, engine gauges in front of
## the right seat, no clock.
func test_engine_gauges_and_tachometer_stand_where_the_manual_draws_them() -> String:
	var s := _spots()
	var y := func(k: String) -> float: return float(s[k].pos[1])
	var z := func(k: String) -> float: return float(s[k].pos[2])
	if absf(y.call("tach") - y.call("vsi")) > 0.02 or z.call("tach") > z.call("vsi") - 0.08:
		return "the tachometer is not below the vertical speed indicator (y %.3f, z %.3f)" % [y.call("tach"), z.call("tach")]
	var right_edge: float = y.call("strip") + float(s.strip.size) * 0.5
	if right_edge > y.call("asi") - 0.04 + 0.005:
		return "the engine gauges are not left of the airspeed indicator (right edge y %.3f)" % right_edge
	if z.call("clock") < z.call("strip") + 0.05 or absf(y.call("clock") - y.call("strip")) > 0.02:
		return "the clock is not above the engine gauges"
	return ""


## No two faces on the 3D panel overlap (each quad drawn from its panel item).
func test_no_two_panel_faces_overlap() -> String:
	var s := _spots()
	var def := AircraftDef.load_def("c172")
	var px := InstrumentPanel.rects_of(InstrumentPanel.normalize(def.json("panel")))
	var boxes := {}
	for k in s:
		var w: float = s[k].size
		var h: float = w * px[k].size.y / px[k].size.x
		boxes[k] = Rect2(float(s[k].pos[1]) - w * 0.5, float(s[k].pos[2]) - h * 0.5, w, h).grow(-0.001)
	for a in boxes:
		for b in boxes:
			if a < b and (boxes[a] as Rect2).intersects(boxes[b]):
				return "%s and %s overlap on the panel" % [a, b]
	return ""


## The round faces sit on the holes cut for them in the panel (centres measured on the interior glb: rows at z 0.101,
## -0.003 and -0.107). Before: every face 2.8 cm above its hole, a dark crescent under each.
func test_round_faces_are_centred_on_the_panel_holes() -> String:
	var s := _spots()
	var cols := {-0.3116: ["asi", "tc"], -0.2214: ["ai", "hi"], -0.1325: ["alt", "vsi", "tach"], -0.042: ["vor1", "vor2", "adf"]}
	for y in cols:
		for i in (cols[y] as Array).size():
			var k: String = cols[y][i]
			var off := Vector2(float(s[k].pos[1]) - y, float(s[k].pos[2]) - [0.1014, -0.0031, -0.1073][i])
			if off.length() > 0.002:
				return "%s is %.1f mm off its hole" % [k, off.length() * 1000.0]
	return ""


func test_two_in_one_dials_read_upwards_on_both_sides() -> String:
	var l := {"min": 0.0, "max": 100.0}
	for side in [-1.0, 1.0]:
		var lo := Gauge.dir(EngineStrip.angle(0.0, l, side))
		var hi := Gauge.dir(EngineStrip.angle(100.0, l, side))
		if lo.y <= hi.y or signf(lo.x) != side or signf(hi.x) != side:
			return "side %.0f: low end %s, high end %s" % [side, lo, hi]
	var g: Dictionary = AircraftDef.load_def("c172").section("limits").gauges
	for d in EngineStrip.DIALS:
		for h in [d[1], d[2]]:
			if not g.has(h[2]):
				return "no scale for %s" % h[2]
	return ""


## Heading 030 stands left of the lubber line on heading 360 (the pilot reads the near side of the card).
func test_compass_card_runs_backwards_and_wraps() -> String:
	if Compass.place(30.0, 0.0) >= 0.0 or Compass.place(330.0, 0.0) <= 0.0 or absf(Compass.place(350.0, 350.0)) > 1e-6:
		return "030 at %.2f, 330 at %.2f" % [Compass.place(30.0, 0.0), Compass.place(330.0, 0.0)]
	return "" if absf(Compass.place(10.0, 350.0) + 0.5) < 1e-6 else "010 on heading 350 at %.2f" % Compass.place(10.0, 350.0)


func test_clock_reads_time_and_temperature() -> String:
	var keep := {}
	for p in ["fdm/alt_m", "environment/delta_t"]:
		keep[p] = Props.get_v(p, null)
	Props.set_v("fdm/alt_m", 1000.0)
	Props.set_v("environment/delta_t", 10.0)
	var got := [Clock.time_text(6.75), Clock.time_text(23.999), Clock.time_text(24.0), Clock.upper_text(0), Clock.upper_text(1)]
	for p in keep:
		if keep[p] == null:
			Props._p.erase(p)
		else:
			Props.set_v(p, keep[p])
	var want := ["06:45", "23:59", "00:00", "18 °C", "65 °F"]
	want[3] = "%.0f °C" % 18.5
	return "" if got == want else "%s, want %s" % [got, want]


## Every printed breaker is a button: a click pulls it out, another pushes it in, it moves, and its note names it.
func test_every_breaker_clicks_out_and_in() -> String:
	var levers: Dictionary = AircraftDef.load_def("c172").section("cockpit").levers
	var glb: Node3D = (load("res://aircraft/c172/models/interior.glb") as PackedScene).instantiate()
	add_child(glb)
	var lv := CockpitLevers.new()
	glb.add_child(lv)
	lv.build(glb, levers)
	var n := 0
	var err := ""
	for it in lv._items:
		var id := str((it.node as Node).name).trim_prefix("pivot_")
		if not id.begins_with("brk_"):
			continue
		n += 1
		var path := BRK + id.trim_prefix("brk_")
		var had: Variant = Props.get_v(path, null)
		Props.set_v(path, 1)
		CockpitPick.commit(it)
		var out := Props.get_f(path)
		var stands := CockpitLevers.target(it)
		CockpitPick.commit(it)
		var back := Props.get_f(path)
		if had == null:
			Props._p.erase(path)
		else:
			Props.set_v(path, had)
		if out != 0.0 or back != 1.0 or stands < 0.004 or CockpitLevers.target(it) < 0.0:
			err = "%s: a click gives %.0f, the next %.0f, stands %.4f m out" % [id, out, back, stands]
		elif not Tip.NAMES.has(id.trim_prefix("brk_")) or not path.begins_with(Tip.PATH):
			err = "%s has no hover note" % id
	glb.free()
	if err != "":
		return err
	return "" if n == 16 else "%d breakers, 16 are printed" % n
