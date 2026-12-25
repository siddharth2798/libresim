class_name AltitudeAlert
extends RefCounted
## The A320's altitude alert (C chord) against the FCU altitude. Pure. The chord sounds for 1.5 s on coming within 750 ft of the
## selected altitude in manual flight (an autopilot will capture it by itself), and without a break when the aircraft leaves the
## selected altitude by more than 200 ft after having reached it, or turns away by more than 750 ft after having come close; until the
## aircraft comes back, another altitude is selected or MASTER WARN is pressed. Silent on the ground, with the
## gear down (the approach) and on the glide slope. (FlyByWire A32NX flight warning computer, ATA 22 altitude alert.)

enum { OFF, SHORT, CONTINUOUS }

const NEAR_FT := 200.0
const FAR_FT := 750.0
const SHORT_S := 1.5

var _sel := NAN
var _reached := false
var _close := false
var _short := 0.0
var _silenced := false


## `inhibit` = on the ground, gear down, on the glide slope or landing; `cancel` = MASTER WARN pressed.
func step(alt: float, sel: float, ap: bool, inhibit: bool, cancel: bool, dt: float) -> int:
	if sel != _sel or inhibit or is_nan(alt):
		_sel = sel
		_reached = false
		_close = false
		_silenced = false
		_short = 0.0
		if inhibit or is_nan(alt):
			return OFF
	var d := absf(alt - sel)
	_short = maxf(_short - dt, 0.0)
	if d < NEAR_FT:
		_reached = true
		_close = true
		_silenced = false
		return SHORT if _short > 0.0 else OFF
	if d < FAR_FT:
		if not _close:
			_close = true
			_short = 0.0 if ap else SHORT_S
		_silenced = _silenced or cancel
		if _reached and not _silenced:
			return CONTINUOUS
		return SHORT if _short > 0.0 else OFF
	_silenced = _silenced or cancel
	return CONTINUOUS if _close and not _silenced else OFF
