extends RefCounted
## The A320 E/WD shows REV in each N1 dial while that engine's reverser is out: amber in transit, green deployed, nothing stowed
## (ui/displays/ewd.gd). The engine instruments pass the FDM's reverser position on (instruments/airliner_engines.gd). Before:
## no REV anywhere, so the player could not see the reversers deploy.

const KEEP := ["engine/count", "engines/1/reverser", "engines/2/reverser", "instruments/engines/count",
	"instruments/engines/1/reverser", "instruments/engines/2/reverser"]

var _saved := {}
var _nodes: Array = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	for k in _saved:
		if _saved[k] == null:
			Props._p.erase(k)
		else:
			Props.set_v(k, _saved[k])
	_saved.clear()


func test_rev_colour_by_reverser_position() -> String:
	var got := [EWD.rev_colour(0.0), EWD.rev_colour(0.5), EWD.rev_colour(1.0)]
	var want := [Color.TRANSPARENT, Display.AMBER, Display.GREEN]
	return "" if got == want else "REV colour stowed / in transit / deployed: %s, want %s" % [got, want]


func test_engine_instruments_pass_the_reverser_on() -> String:
	for k in KEEP:
		_saved[k] = Props.get_v(k) if Props.has(k) else null
	Props.set_v("engine/count", 2)
	Props.set_v("engines/1/reverser", 1.0)
	Props.set_v("engines/2/reverser", 0.4)
	var e := AirlinerEngines.new()
	_nodes.append(e)
	e.publish(1.0 / 30.0)
	var r1 := Props.get_f("instruments/engines/1/reverser")
	var r2 := Props.get_f("instruments/engines/2/reverser")
	return "" if r1 == 1.0 and r2 == 0.4 else "instruments/engines/<n>/reverser %.2f, %.2f (want 1.0, 0.4)" % [r1, r2]
