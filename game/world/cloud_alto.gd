class_name CloudAlto
extends RefCounted
## Mid-level altocumulus (docs/CLOUD-PLAN.md C5): a thin layer of small puffs around BASE_M, drawn in the sky shader
## (sky_clouds.gdshader, like the cirrus), as a thin mid layer looks nearly 2D anyway. Its amount is the weather setting
## weather/altocumulus when one is set (live weather, a save that has it), else derived from the low cloud: broken
## skies carry some mid cloud, overcast and clear skies none, rain thins it. A dome layer cannot be flown above, so it
## fades out as the camera climbs to it. Visual only: the physics has no mid layer.

const BASE_M := 4500.0  # m AMSL: the layer's height
const FADE_M := 700.0  # it fades out over the last FADE_M below it as the camera climbs
const DERIVED_MAX := 0.5


## Amount 0..1: the setting when there is one (>= 0), else derived from the low cover and the rain.
static func amount(setting: float, cover: float, precip: float) -> float:
	if setting >= 0.0:
		return clampf(setting, 0.0, 1.0)
	return DERIVED_MAX * smoothstep(0.35, 0.75, cover) * (1.0 - smoothstep(0.85, 1.0, cover)) * (1.0 - 0.5 * clampf(precip, 0.0, 1.0))


## What the camera at cam_alt_m sees of it (gone once the camera is at the layer).
static func visible(amt: float, cam_alt_m: float) -> float:
	return amt * (1.0 - smoothstep(BASE_M - FADE_M, BASE_M, cam_alt_m))


## For SkyTime: the amount seen from cam_alt_m now (the cover setting, not the day's cycle: mid cloud does not follow it).
static func now(cam_alt_m: float) -> float:
	var amt := amount(Props.get_f("weather/altocumulus", -1.0), Props.get_f("weather/cloud_cover"), Props.get_f("weather/precip"))
	return visible(amt, cam_alt_m)
