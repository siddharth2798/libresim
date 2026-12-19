class_name WeatherFx
extends Node
## Rain, wet surfaces, lightning and its thunder (thunder.gd). Created by SkyTime.
## Reads weather/precip (0..1 setting), weather/cloud_cover, weather/cloud_base_ft.
## Publishes environment/precip (rain rate at the camera, for the visuals and sounds: under the thick parts of the
## cloud field, drifting with it, none above the cloud tops; the physics uses environment/ac_precip, the same field
## (local_rate) worked out by Weather at the aircraft),
## environment/wetness (lags the rain), environment/lightning (0..1 flash), and the
## global shader params precip, wetness, rain_airspeed (windshield drops, wet terrain), and the sea state of the wind
## (environment/sea_state and the global `sea_state`, world/sea_state.gd): it builds and eases over about a minute and is
## written only when it moved a step (about half a level of the wave scales), never every frame. It also publishes the
## global `season_shift` (world/terrain_season.gd: the ground greens in the monsoon, goes straw when dry, same curve as the trees)
## and the global `snow_line` (world/snow_line.gd: lying snow on high ground, the season's line or weather/snow_line_ft).

const CLOUD_THICK := 900.0  # m, as volumetric_clouds.gdshader
const WET_UP := 1.0 / 90.0  # wetness per second while it rains hard
const DRY := 1.0 / 900.0  # drying per second
const SEA_STEP := 0.004  # sea state change that is written (a shader scale moves under 0.01 per step)

var rain_max := 6000  # particles at full rain, set by the graphics preset
var sea_writes := 0  # times the sea state was written (tests)
var _sea := -1.0  # slewed sea state, -1 = not yet taken
var _sea_pub := -1.0  # the value last written
var season := TerrainSeason.new()  # the ground's seasonal colour (global season_shift), written only on change
var snow := SnowLine.new()  # lying snow on high ground (global snow_line), written only on change
var _rain: RainParticles
var _wet := -1.0
var _flash := 0.0
var _next_strike := 10.0
var _strike_t := -1.0
var _bolt := Vector3.ZERO  # where the current strike is (CloudBolt.place, C6)
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_rain = RainParticles.new()
	_rain.name = "Rain"
	_rain.max_count = rain_max
	add_child(_rain)
	add_child(Thunder.new())


func set_rain_max(n: int) -> void:
	rain_max = n
	if _rain:
		_rain.set_max(n)


## Rain rate at ENU p (east, north, up AMSL) from the setting and the cloud field (WeatherVisuals.rain_rate): none
## above the drawn layer, fading out over its upper 40 %.
static func local_rate(precip: float, p: Vector3, base_m: float, cover: float, drift: Vector2) -> float:
	var r := WeatherVisuals.rain_rate(precip, Vector2(p.x, p.y), cover, drift)
	return r * (1.0 - smoothstep(base_m + CLOUD_THICK * 0.6, base_m + CLOUD_THICK, p.z))


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cam_w := FloatingOrigin.to_world(cam.global_position) if cam else Vector3(0, 0, 500)
	var base_m := CloudCycle.base_now_m()  # the day's effective cloud (C4)
	var precip := Props.get_f("weather/precip")
	var rain := local_rate(precip, cam_w, base_m, CloudCycle.cover_now(), Props.get_v("environment/cloud_drift", Vector2.ZERO))
	rain = minf(rain * (1.0 + 0.6 * Props.get_f("environment/storm_intensity")), 1.0)  # heavier under a storm cell
	Props.set_v("environment/precip", rain)
	# wet ground lags the rain: starts wet if the weather was set rainy
	if _wet < 0.0:
		_wet = WeatherVisuals.wetness_target(precip)
	var target := WeatherVisuals.wetness_target(rain)
	_wet = move_toward(_wet, target, dt * (WET_UP * (0.3 + rain) if target > _wet else DRY))
	Props.set_v("environment/wetness", _wet)
	var ias := Props.get_f("fdm/cas_mps")  # the model publishes cas_mps (there never was an ias_mps)
	RenderingServer.global_shader_parameter_set("precip", rain)
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	RenderingServer.global_shader_parameter_set("rain_airspeed", ias)
	_lightning(dt, precip, CloudCycle.cover_now(), cam_w)
	_sea_step(dt)
	season.step(Props.get_f("weather/day_of_year", TerrainSeason.IMAGERY_DAY))
	snow.step(Props.get_f("weather/day_of_year", TerrainSeason.IMAGERY_DAY), Props.get_f("weather/snow_line_ft"))
	if cam == null:
		return
	# rain velocity relative to the camera, render frame (x east, y up, z south)
	var w: Vector3 = Props.get_v("environment/wind_ned", Vector3.ZERO)
	var v := Vector3.ZERO
	if cam is CameraRig and (cam as CameraRig).mode != CameraRig.Mode.FREE and (cam as CameraRig).aircraft:
		v = (cam as CameraRig).aircraft.fdm_node.fdm.velocity_ned()
	var rel_ned := Vector3(w.x - v.x, w.y - v.y, RainParticles.FALL * lerpf(0.75, 1.0, rain) - v.z)
	var rel := Vector3(rel_ned.y, -rel_ned.z, -rel_ned.x)
	var amb := Color(0.85, 0.87, 0.9) * clampf(Props.get_f("environment/light_level", 1.0) * 1.2, 0.05, 1.2)
	_rain.update_rain(rain, rel, amb, cam)
	var cockpit := cam is CameraRig and (cam as CameraRig).mode == CameraRig.Mode.COCKPIT
	(_rain.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("near_fade", 2.2 if cockpit else 1.2)


## The sea follows the wind (mean and gust setting): slewed so a wind change builds the sea over about a minute, written
## to the shader only when it moved SEA_STEP (or arrived), so a steady wind costs nothing after the first frame.
func _sea_step(dt: float) -> void:
	var target := SeaState.state(Props.get_f("weather/wind_kt"), Props.get_f("weather/gust_kt"))
	_sea = SeaState.slew(_sea, target, dt)
	if _sea_pub < 0.0 or absf(_sea - _sea_pub) >= SEA_STEP or (_sea == target and _sea != _sea_pub):
		_sea_pub = _sea
		sea_writes += 1
		Props.set_v("environment/sea_state", _sea)
		RenderingServer.global_shader_parameter_set("sea_state", _sea)


## Monsoon thunderstorms: occasional double/triple flickers lighting the cloud and the scene.
## Strikes 12..45 s apart in heavy rain under a full deck, each placed by CloudBolt (C6): publishes the scene-wide
## flash scaled by its distance (environment/lightning), the strike itself for the cloud shader
## (environment/lightning_bolt: position, raw flash) and its distance for the thunder (environment/lightning_dist_m).
func _lightning(dt: float, precip: float, cover: float, cam_w: Vector3) -> void:
	_flash = maxf(_flash - dt * 9.0, 0.0)
	if precip < 0.6 or cover < 0.9:
		Props.set_v("environment/lightning", 0.0)
		Props.set_v("environment/lightning_bolt", Vector4.ZERO)
		return
	_next_strike -= dt
	if _next_strike <= 0.0:
		_next_strike = _rng.randf_range(12.0, 45.0)
		_strike_t = 0.0
		var c := CloudPhysics.conditions()
		var cells := CloudTower.cells(Vector2(cam_w.x, cam_w.y), Props.get_f("environment/storm_clock_s"), c.wind_en, float(c.storms))
		_bolt = CloudBolt.place(cam_w, cells, float(c.base_m), _rng)
	if _strike_t >= 0.0:
		_strike_t += dt
		for k in [0.0, 0.12, 0.3]:  # return strokes
			if _strike_t - dt < k and _strike_t >= k:
				_flash = _rng.randf_range(0.5, 1.0)
		if _strike_t > 0.4:
			_strike_t = -1.0
	var dist := cam_w.distance_to(_bolt)
	Props.set_v("environment/lightning", _flash * CloudBolt.reach(dist))
	Props.set_v("environment/lightning_bolt", Vector4(_bolt.x, _bolt.y, _bolt.z, _flash))
	Props.set_v("environment/lightning_dist_m", dist)
