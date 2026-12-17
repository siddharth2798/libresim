class_name DownloadRate
extends RefCounted
## How fast a download goes: the bytes of the last few seconds, so the number is steady but follows the network. It falls to
## 0 when nothing comes in, and the time before the first byte does not count.

const WINDOW_MS := 5000
const MIN_MS := 700  # less than this says nothing yet

var _t: Array[int] = []
var _n: Array[int] = []


func reset() -> void:
	_t.clear()
	_n.clear()


## `bytes` are on disk now.
func add(bytes: int, ms := Time.get_ticks_msec()) -> void:
	if _n.size() == 1 and _n[0] == bytes:
		_t[0] = ms
		return
	_t.append(ms)
	_n.append(bytes)
	while _t.size() > 2 and _t[1] <= ms - WINDOW_MS:
		_t.pop_front()
		_n.pop_front()


## Bytes per second; 0 = nothing comes in, or not known yet.
func per_s() -> float:
	if _t.size() < 2 or _t[-1] - _t[0] < MIN_MS:
		return 0.0
	return 1000.0 * (_n[-1] - _n[0]) / (_t[-1] - _t[0])
