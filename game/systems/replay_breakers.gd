class_name ReplayBreakers
extends RefCounted
## The circuit breakers in a replay (systems/replay.gd), kept beside the frames: the frame layout stays as it was, and an entry
## is added only when a breaker moved. An entry = recording clock + one int, bit i set = breaker i of breakers.json is in.
## Playback writes the breakers and the feeds they switch (systems/circuit_breakers.gd), which nothing else publishes while the
## electrical system is held. A recording without entries (made before this existed) and an aircraft without breakers change nothing.

var _paths: Array[String] = []  # controls/electrical/breakers/<id>
var _feeds: Array = []  # per breaker: the feed properties it switches
var _t := PackedFloat64Array()
var _mask := PackedInt64Array()


func _init(def: AircraftDef = null) -> void:
	for b in CircuitBreakers.data(def).get("breakers", []) if def else []:
		_paths.append(CircuitBreakers.PATH + str(b.id))
		_feeds.append(b.get("feeds", []).map(func(c): return CircuitBreakers.FEED + str(c)))


func size() -> int:
	return _t.size()


func clear() -> void:
	_t.clear()
	_mask.clear()


## The breakers as they are now (-1: the aircraft has none).
func now() -> int:
	if _paths.is_empty():
		return -1
	var m := 0
	for i in _paths.size():
		if Props.get_f(_paths[i], 1.0) > 0.5:
			m |= 1 << i
	return m


## Record at `t`, after the frame of that time; `oldest` = the buffer's first frame, entries that ended before it go.
func record(t: float, oldest: float) -> void:
	var m := now()
	if m < 0:
		return
	if _mask.is_empty() or _mask[-1] != m:
		_t.append(t)
		_mask.append(m)
	while _t.size() > 1 and _t[1] <= oldest:
		_t.remove_at(0)
		_mask.remove_at(0)


## Drop what is later than `t` (take control from a past point).
func truncate_after(t: float) -> void:
	while not _t.is_empty() and _t[-1] > t:
		_t.remove_at(_t.size() - 1)
		_mask.remove_at(_mask.size() - 1)


## The breakers as recorded at `t`: the last entry up to it, -1 when there is none.
func at(t: float) -> int:
	var i := _t.bsearch(t, false) - 1
	return _mask[i] if i >= 0 else -1


## Set the breakers and their feeds to `m`, a value of now() or at(); -1 leaves them alone.
func apply(m: int) -> void:
	if m < 0:
		return
	for i in _paths.size():
		var shut := (m >> i) & 1 == 1
		Props.set_v(_paths[i], 1 if shut else 0)
		for f in _feeds[i]:
			Props.set_v(f, shut)
