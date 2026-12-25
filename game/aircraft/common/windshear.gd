class_name Windshear
extends RefCounted
## Windshear warnings of the A320. Pure: no Props, no nodes.
## Reactive (flight augmentation computers): WINDSHEAR three times and red on the PFD for at least 15 s, from 3 s after lift-off to
## 1,300 ft and from 1,300 ft down to 50 ft on the approach, with CONF 1 or more (Airbus, quoted in docs/A320-CALLOUTS.md).
## Predictive (weather radar): looks at the storm cells ahead below 1,500 ft.
## Both use the F-factor, the share of the aircraft's weight in thrust that the air takes away: the headwind lost over the last (or
## next) kilometre plus the downdraught. The Airbus trigger is not published; F_WARN is libresim's own choice, above what the
## gusts and turbulence of an ordinary windy day reach and below what a microburst does.

enum { CLEAR, CAUTION, WARNING }

const G := 9.81
const SPAN_M := 1000.0
const PIECE_M := 100.0
const F_WARN := 0.13
const TAU := 2.0  # s: the wind is smoothed so that turbulence does not count
const HOLD_S := 15.0
const TOP_FT := 1300.0
const BOTTOM_FT := 50.0
const LIFTOFF_S := 3.0
const NM := 1852.0
const AHEAD_NM := 3.0
const NEAR_NM := 1.5  # on the approach the warning needs the shear this close

var factor := 0.0  # F over the last kilometre
var _wind := Vector3(NAN, 0.0, 0.0)
var _hist: Array[Vector2] = []  # headwind, downdraught, one per PIECE_M flown
var _way := 0.0
var _hold := 0.0
var _air_s := INF


## F-factor of losing `loss` m/s of headwind over `span` m with a mean downdraught `down`, at `v` m/s.
static func f_factor(loss: float, span: float, down: float, v: float) -> float:
	return loss * v / (span * G) + down / v


## True while the reactive warning is on. wind = NED m/s the air moves, track rad, gs m/s, conf = flap lever.
func step(ra: float, wow: bool, takeoff: bool, conf: int, wind: Vector3, track: float, gs: float, dt: float) -> bool:
	_wind = wind if is_nan(_wind.x) else _wind.lerp(wind, 1.0 - exp(-dt / TAU))
	_air_s = 0.0 if wow else _air_s + dt
	_hold = maxf(_hold - dt, 0.0)
	if wow or gs < 40.0:
		_hist.clear()
		_hold = 0.0
		return false
	_way += gs * dt
	if _way >= PIECE_M or _hist.is_empty():
		_way = 0.0
		_hist.append(Vector2(-(_wind.x * cos(track) + _wind.y * sin(track)), _wind.z))
		if _hist.size() > int(SPAN_M / PIECE_M) + 1:
			_hist.pop_front()
		var down := 0.0
		for h in _hist:
			down += h.y
		factor = f_factor(_hist[0].x - _hist[-1].x, SPAN_M, down / (SPAN_M / PIECE_M + 1.0), gs)
	var armed := conf >= 1 and ra < TOP_FT and (_air_s > LIFTOFF_S if takeoff else ra > BOTTOM_FT)
	if armed and factor > F_WARN:
		_hold = HOLD_S
	return _hold > 0.0


## The radar's look along the track: `air` func(p: Vector2) -> Vector3 gives the NED wind of the storm cells there.
static func ahead(p: Vector2, track: float, gs: float, takeoff: bool, air: Callable) -> int:
	var dir := Vector2(sin(track), cos(track))
	var v := maxf(gs, 70.0)
	var prev := Vector3(NAN, 0.0, 0.0)
	var d := 0.0
	while d <= AHEAD_NM * NM:
		var w: Vector3 = air.call(p + dir * d)
		if not is_nan(prev.x):
			var loss := (w.x - prev.x) * cos(track) + (w.y - prev.y) * sin(track)  # tailwind gained
			if f_factor(loss, SPAN_M, (w.z + prev.z) * 0.5, v) > F_WARN:
				return WARNING if takeoff or d - SPAN_M <= NEAR_NM * NM else CAUTION
		prev = w
		d += SPAN_M
	return CLEAR
