class_name SnowLine
extends RefCounted
## Lying snow on high ground: the height above which the terrain shader whitens the ground (terrain_snow.gdshaderinc).
## One rule everywhere, no region checks: the seasonal snow line of the western Himalaya (Ladakh), lowest in February
## (about 3,500 m, when the ridges around Leh are white and the 3,250 m valley floor is bare and dusty) and highest
## in August (about 5,600 m, when only the glaciers and the highest peaks hold snow). Nothing in the Mumbai-Pune region or
## the coast corridor reaches 2,000 m, so the rule never shows there. weather/snow_line_ft > 0 (a challenge, the
## command line) replaces the season's value.
## The shader global `snow_line` (metres above sea level; project default 100000 = none) is written only when the line
## moved STEP_M (rule 10), from WeatherFx at 30 Hz like season_shift.

const LOW_M := 3500.0  # the line in mid-February
const HIGH_M := 5600.0  # the line in mid-August
const LOW_DAY := 45.0  # day of the year of the lowest line
const STEP_M := 10.0  # a change smaller than this is not written (the patchy band is SNOW_FADE_M wide)
const NONE_M := 100000.0  # project default: no snow anywhere
## Twins of terrain_snow.gdshaderinc (tests/test_snow_line.gd reads the shader and checks them).
const SNOW_FADE_M := 300.0  # half width of the patchy band around the line
const SNOW_ALBEDO := Vector3(0.80, 0.82, 0.86)

var writes := 0  # times the global was written (tests)
var _pub := -1.0  # the value last written, -1 = none yet


## The season's snow line (m above sea level) on day of the year `day`.
static func season_m(day: float) -> float:
	var a := TAU * (day - LOW_DAY) / 365.0
	return (LOW_M + HIGH_M) * 0.5 - (HIGH_M - LOW_M) * 0.5 * cos(a)


## The snow line in force: a set line (feet, > 0) wins over the season's.
static func line_m(day: float, set_ft: float) -> float:
	return set_ft * 0.3048 if set_ft > 0.0 else season_m(day)


## Share of snow cover the shader gives flat, open ground at height `alt_m` before its patchiness noise (tests, docs).
static func cover(alt_m: float, line: float) -> float:
	return smoothstep(line - SNOW_FADE_M, line + SNOW_FADE_M, alt_m)


## Publishes the line for this day and setting when it moved STEP_M (or on the first call).
func step(day: float, set_ft: float) -> void:
	var m := line_m(day, set_ft)
	if _pub < 0.0 or absf(m - _pub) >= STEP_M:
		_pub = m
		writes += 1
		RenderingServer.global_shader_parameter_set("snow_line", m)