class_name TerrainSeason
extends RefCounted
## A gentle seasonal ground colour: the ground greens up in the monsoon and goes straw in the dry months. It uses the
## SAME year curve as the trees and the ground cover (TreeLook.dryness), so all three agree; there is no second curve.
## The terrain imagery (EOX Sentinel-2 cloudless 2024: the clearest pixel of the year, so in this region mostly the
## dry months Nov to Apr) is taken to show the look of IMAGERY_DAY (mid-February), where the shift is exactly zero.
## The shader global `season_shift` (-1 green .. 0 imagery .. +1 straw; project default 0 = the old look) is written
## only when it moved STEP. terrain_season.gdshaderinc applies it to vegetated land only (shared constants below).

const IMAGERY_DAY := 45.0  # day of year the imagery is taken to show (14 Feb, in the dry months)
const STEP := 0.01  # change of the amount that is written (a colour change of about 0.1 %)
## Largest share of the ground colour replaced by the season tone, per side (terrain_season.gdshaderinc twins these).
const MAX_MIX_STRAW := 0.12
const MAX_MIX_GREEN := 0.14
## Season tones: multiplied into the ground colour, then scaled back to the colour's own luminance (hue moves, brightness does not).
const STRAW := Vector3(1.22, 1.0, 0.62)
const GREEN := Vector3(0.80, 1.12, 0.66)
const LUMA := Vector3(0.299, 0.587, 0.114)
## How much of each WorldCover class (0..11) shows the season: tree cover (ground under the canopy), shrub, grass, crop.
const CLASS_VEG := [0.0, 0.5, 0.9, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var writes := 0  # times the global was written (tests)
var _pub := 2.0  # the value last written, 2 = none yet
var _day := -1.0
var _amount := 0.0


## -1 (lush, after the monsoon) .. 0 (the imagery's day) .. +1 (end of the dry season), from the shared dryness curve.
static func amount(day: float) -> float:
	var ref := TreeLook.dryness(IMAGERY_DAY)
	var d := TreeLook.dryness(day)
	if d >= ref:
		return (d - ref) / maxf(1.0 - ref, 1e-4)
	return (d - ref) / maxf(ref, 1e-4)


## The shader's colour change in script form (the test uses it for the bounds): `veg` is 0..1 vegetated land.
static func tint(col: Color, amt: float, veg: float) -> Color:
	var c := Vector3(col.r, col.g, col.b)
	var t := c * (STRAW if amt > 0.0 else GREEN)
	var target := t * (c.dot(LUMA) / maxf(t.dot(LUMA), 1e-4))
	var w := absf(amt) * (MAX_MIX_STRAW if amt > 0.0 else MAX_MIX_GREEN) * veg
	var o := c.lerp(target, w)
	return Color(o.x, o.y, o.z, col.a)


## Publishes the amount for day-of-year `day` when it moved STEP (or on the first call). Cheap when the day is unchanged.
func step(day: float) -> void:
	if day != _day:
		_day = day
		_amount = amount(day)
	if _pub > 1.5 or absf(_amount - _pub) >= STEP:
		_pub = _amount
		writes += 1
		RenderingServer.global_shader_parameter_set("season_shift", _amount)
