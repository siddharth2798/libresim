class_name SeaState
extends RefCounted
## How rough the sea is, 0 (glass) .. 1 (storm sea), from the wind: the one number behind the wave slopes, ripples, foam
## and glint spread of the water in terrain.gdshader (global `sea_state`, published by WeatherFx). Pure maths, no state.
## The shader's sea_scale(lo, hi) is 1 at REF_STATE (the default 8 kt wind: the look the water always had), lo at a
## flat sea and hi at the roughest; its constants twin SEA_REF below (tests/test_sea_state.gd).

const REF_KT := 8.0  # the default wind (Session setup), where the water looks as it did before it followed the wind
const SCALE_KT := 14.0  # kt: 1 - 1/e of the way to a full sea
const GUST_SHARE := 0.3  # a gust over the mean wind roughens the sea by this share of the extra
const SLEW_S := 60.0  # s: a sea builds and eases over about a minute (state change per second = 1 / SLEW_S)
const REF_STATE := 0.43528 # state(REF_KT, 0); the shader's SEA_REF (test: equal to the computed value)
## The shader's scale pairs (lo at a glass sea, hi at the roughest; 1 at REF_STATE): terrain_water.gdshaderinc SEA_*.
const WAVE := Vector2(0.3, 1.9)  # main wave slope
const RIPPLE := Vector2(0.6, 1.5)  # fine ripple slope
const FOAM := Vector2(0.55, 1.6)  # open-water foam coverage
const GLINT := Vector2(0.6, 1.4)  # glint slope spread (sigma)


## The shader's sea_scale(): 1 at REF_STATE, lh.x at 0, lh.y at 1 (piecewise linear).
static func scale(st: float, lh: Vector2) -> float:
	if st < REF_STATE:
		return lerpf(lh.x, 1.0, st / REF_STATE)
	return lerpf(1.0, lh.y, (st - REF_STATE) / (1.0 - REF_STATE))


## Sea state 0..1 for the mean wind and the gust peak (both kt; gust 0 = none set).
static func state(wind_kt: float, gust_kt: float = 0.0) -> float:
	var w := maxf(wind_kt, 0.0)
	var eff := w + GUST_SHARE * maxf(gust_kt - w, 0.0)
	return 1.0 - exp(-eff / SCALE_KT)


## One step of the slew towards `target` over dt seconds; `cur` < 0 (no value yet) takes the target directly.
static func slew(cur: float, target: float, dt: float) -> float:
	if cur < 0.0:
		return target
	return move_toward(cur, target, dt / SLEW_S)
