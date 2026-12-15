class_name ControlHold
extends RefCounted
## Hold to tick off, in the controls lesson (training/control_lesson.gd): how long each direction of the control being taught has
## been held without a break, from the true elapsed time it is given (never a count of frames). Letting go clears that direction.
## Which directions are held is ControlHand.holding(). Pure, no nodes.

const HOLD_S := 2.0  # a direction is done when held this long

var _t := {}  # dir -> seconds held without a break


func reset() -> void:
	_t.clear()


## `down`: the directions held now; `dt`: seconds since the last step. Returns the directions that reached HOLD_S just now.
func step(down: Array, dt: float) -> Array:
	var out := []
	for d in _t.keys():
		if not d in down:
			_t.erase(d)
	for d in down:
		var was := float(_t.get(d, 0.0))
		_t[d] = was + dt
		if was < HOLD_S and float(_t[d]) >= HOLD_S:
			out.append(d)
	return out


## Seconds direction `d` has been held now, 0 when it is not.
func seconds(d: int) -> float:
	return float(_t.get(d, 0.0))
