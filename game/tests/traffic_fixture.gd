extends Node
## Shared by test_traffic.gd and test_traffic_node.gd: a made-up airfield (no data/ needed) and aircraft on it.

const H := 1.0 / 30.0
const RWY := {"airport": "TEST", "length": 1500.0, "width": 30.0, "ends": [
	{"ident": "09", "x": 1000.0, "y": 2000.0, "heading_true": 90.0}, {"ident": "27", "x": 2500.0, "y": 2000.0, "heading_true": 270.0}]}
## A parallel taxiway 120 m south of the runway, connectors at both ends and at x = 700, a stand road to the apron.
const OPS := {"stands": [{"ref": "GA1", "x": 1400.0, "y": 1780.0, "heading_deg": 180.0, "jetbridge": false},
		{"ref": "GA2", "x": 1450.0, "y": 1780.0, "heading_deg": 180.0, "jetbridge": false}],
	"taxi": {"nodes": {"a": [1020.0, 2000.0], "b": [1020.0, 1880.0], "c": [1700.0, 1880.0], "d": [1700.0, 2000.0], "e": [2480.0, 1880.0],
		"f": [2480.0, 2000.0], "s": [1400.0, 1880.0], "t": [1400.0, 1800.0], "u": [1450.0, 1880.0], "v": [1450.0, 1800.0]},
		"edges": [["a", "b", "A", "", "taxiway"], ["b", "s", "P", "", "taxiway"], ["s", "u", "P", "", "taxiway"], ["u", "c", "P", "", "taxiway"],
			["c", "d", "B", "", "taxiway"], ["c", "e", "P", "", "taxiway"], ["e", "f", "C", "", "taxiway"], ["s", "t", "", "", "taxilane"],
			["u", "v", "", "", "taxilane"], ["a", "d", "", "", "runway"], ["d", "f", "", "", "runway"]]}, "holds": []}


func _field() -> TrafficField:
	var f := TrafficField.new()
	f.path = CircuitPath.new(1500.0)
	f.ident = "09"
	f.half_w = 15.0
	return f


func _lines() -> Array:
	return TrafficPlan.ground_lines(OPS, RWY, RWY.ends[0], [])


func _parked(f: TrafficField, i: int, timer: float) -> TrafficAgent:
	var l: Dictionary = _lines()[i]
	var a := TrafficAgent.new()
	a.id = f.agents.size() + 1
	a.out = l.out
	a.enter = l.enter
	a.back = l.back
	a.stand_th = l.th
	a.x = a.out[0].x
	a.y = a.out[0].y
	a.timer = timer
	f.agents.append(a)
	return a


func _flying(f: TrafficField, s: float) -> TrafficAgent:
	var a := TrafficAgent.new()
	a.id = f.agents.size() + 1
	a.phase = "circuit"
	a.s = s
	a.v = 40.0
	a.laps = 99
	a.up = minf(CircuitPath.HEIGHT, f.path.approach_height(s, 0.0))
	f.path.at(s)
	a.x = f.path.x
	a.y = f.path.y
	f.agents.append(a)
	return a

