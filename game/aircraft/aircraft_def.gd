class_name AircraftDef
extends RefCounted
## One aircraft = one folder res://aircraft/<id>/ with an aircraft.json. Everything that differs between aircraft
## is read from it; nothing else in the game names an aircraft. Sections (reader in brackets):
##   files    {key: path relative to the folder}, defaults in FILES (preview.jpg = start-screen picture)
##   model    exterior / interior glb, control-surface and propeller pivots (aircraft_model.gd)
##   cockpit  gauge spots in the glb, panel layout (panel.json), eye point (cockpit.gd)
##   lights   nav / beacon / strobe / lamp positions (aircraft_lights.gd)
##   audio    sound layers (aircraft_audio.gd, schema in common/audio_curves.gd), optional gpws
##   limits   vne_kias, vd_kias, vd_fail_k, vfe_kias [[max flap deg, kias], ...], vfe_by ("flap" | "slat_flap"),
##            flap_damage_k, g_pos, g_neg, vs0_kias, vs1_kias, vno_kias,
##            asi_min_kias, asi_max_kias; tach {max_rpm, green [lo, hi], red}; gauges {fuel_gal, oil_temp_f,
##            oil_press_psi, egt_f, fuel_flow_gph, suction_inhg, ammeter_a: {min, max, green [lo, hi], red (a value or a list)}}
##            (damage.gd, ASI arcs, lessons, ui/gauges/*.gd); max_crosswind_kt for the start-screen
##            readiness check (core/setup_checks.gd), absent = 15
##   damage   touchdown and gear thresholds, propeller hub positions (damage.gd)
##   touchdown  optional tyre smoke width per gear leg and the squeal sound {legs {<contact>: {width_m}}, squeal {file,
##            gain, pitch, unit_m}} (world/tyre_smoke.gd, world/tyre_squeal.gd)
##   systems  electrical / fuel / pitot_static numbers (systems/*.gd, keys in each header)
##   radio_type  how the pilot calls the aircraft on the radio (atc/atc_phraseology.gd)
##   atc      {profile: "ga" | "airline", wake: L | M | H | J; airline also telephony, flight_no,
##            callsign_style: "airline"} (atc/atc_profile.gd)
##   radios   {ils: 1 | 2}: the NAV radio of the ILS, which the auto-tune works (avionics/ils_autotune.gd), see ils_radio().
##            The one whose dial has the glide slope needle; an airliner needs 2 (its PFD, MCDU and autoflight look there first)
##   short_name  name on the start-screen chips (name is the full title)
##   cameras  chase / wing / tail / orbit view positions (ui/camera_rig.gd), see camera()
##   registration  tail number painted at flight start: {source: callsign | fixed, text, baked, texture,
##            targets: [{erase, text, align, color, italic, rotate, erase_axis, texture}]}
##            (common/registration_paint.gd). "baked" is the number the atlas already carries (never repainted).
##   livery   pilot-changeable paint: {atlases: [{id, texture}], regions: [{key, label, default [r,g,b],
##            masks: [{atlas, mask, luma}]}]} (common/livery.gd; tools/37_livery_masks.py makes the masks)
##   start    pitch_trim of a parked start; air {alt_ft, dist_nm, kias, gear "up"|"down", flaps (detent),
##            limits {alt_ft, dist_nm: [min, max]}}: the default "In the air" start (aircraft/air_start.gd)
##   fcs      {"law": "airbus_fbw"}: fly-by-wire control law (fdm/fbw_law.gd); absent = direct control
##   callouts optional {alive_kt, rotate_kt, v1_kt, low_kt, heights} for the training callouts (ui/callouts.gd)
##   ground   footprint, height, tow point, optional min_runway_m (shorter runways are flagged at the start
##            screen; 0 = no limit), for stands, taxi corridors, jetways (world/ops_*.gd, world/ground_params.gd)
##   pushback  straight_m, radius_m, speed_mps (world/pushback_path.gd)
##   ramp     optional ramp-crew service points and airframe keep-out (world/ramp_points.gd)
##   payload  fuel_kg_per_gal, cruise_gph, reserve_gal, fuel_slider {min, max, step, unit}, stations
##            [{key (Session.setup), label, max, step, masses [config point-mass names]}]
##            (ui/menu/aircraft_page.gd, weight_balance.gd)
##   failures optional {"disabled": [failure ids]} (systems/failure_catalog.gd)
##   icing    optional {protection: none | pitot_only | wing_and_engine, drag_k, clmax_k, power_loss_k, egt_k,
##            pitot_heat_prop, wing_anti_ice_prop, engine_anti_ice_prop, alt_air_auto_at, bleed_wing, bleed_engine,
##            rain_cl_k, rain_cd_k, rain_n1_k}; absent = the C172's numbers (systems/icing.gd)
##   exhausts optional {strength, list: [{pos [x, y, z], dir [x, y, z], radius, kind: jet | piston,
##            engine (1-based), length_m, spread}]}: heat shimmer, model frame (world/postfx/heat_shimmer.gd)
## breakers.json (optional): circuit breakers, their loads and faults (systems/circuit_breakers.gd).
## Flight-model numbers (aero, mass, gear, tanks, engines) are in config.json and aero.json.

const ROOT := "res://aircraft/"
const DEFAULT_ID := "c172"
const FILES := {
	"config": "config.json", "aero": "aero.json", "aero_extra": "aero_extra.json", "hull": "hull.json", "checklists": "checklists.json", "breakers": "breakers.json",
	"panel": "panel.json", "exterior": "models/exterior.glb", "interior": "models/interior.glb",
	"sounds": "sounds/", "preview": "preview.jpg", "planform": "models/planform.json",
}

static var left_out: Array = []  # tests only: ids to treat as not installed (call clear_cache after changing it)
static var _cache := {}
static var _previews := {}

var id := ""
var dir := ""  # "res://aircraft/<id>" (no trailing slash)
var data := {}  # aircraft.json content
var _config := {}


## The aircraft with this id (cached). An unknown id gives the default aircraft, so a save made with
## an aircraft that is no longer installed still starts.
static func load_def(aircraft_id: String) -> AircraftDef:
	if _cache.has(aircraft_id):
		return _cache[aircraft_id]
	var d := ROOT + aircraft_id
	if not installed(aircraft_id):
		if aircraft_id == DEFAULT_ID:
			push_error("AircraftDef: no %s/aircraft.json" % d)
			return null
		push_warning("AircraftDef: unknown aircraft '%s', using %s" % [aircraft_id, DEFAULT_ID])
		_cache[aircraft_id] = load_def(DEFAULT_ID)  # asked for many times a frame in flight: say it once
		return _cache[aircraft_id]
	var j = JSON.parse_string(FileAccess.get_file_as_string(d + "/aircraft.json"))
	var def := make(aircraft_id, j if j is Dictionary else {}, d)
	_cache[aircraft_id] = def
	return def


## The aircraft chosen on the start screen (Session.setup.aircraft).
static func current() -> AircraftDef:
	return load_def(str(Session.setup.get("aircraft", DEFAULT_ID)))


## An aircraft built in code (tests, tools): data = aircraft.json content, config = flight-model
## config (empty: read config.json from `folder`). Not cached.
static func make(aircraft_id: String, aircraft_data: Dictionary, folder: String, config := {}) -> AircraftDef:
	var def := AircraftDef.new()
	def.id = aircraft_id
	def.data = aircraft_data
	def.dir = folder
	def._config = config
	return def


## Ids of every installed aircraft (a folder with an aircraft.json), sorted.
static func list_ids() -> Array:
	var d := DirAccess.open(ROOT)
	var out := Array(d.get_directories()).filter(installed) if d else []
	out.sort()
	return out


## Is this aircraft in this copy of the game? A release may leave one out (export_presets.cfg exclude_filter); its lessons,
## challenge entries and loading films are then not offered.
static func installed(aircraft_id: String) -> bool:
	return not aircraft_id in left_out and FileAccess.file_exists(ROOT + aircraft_id + "/aircraft.json")


static func clear_cache() -> void:
	_cache.clear()
	_previews.clear()


## Full path of a file of this aircraft: the "files" entry of aircraft.json, else the default name.
func path(key: String) -> String:
	var rel: String = str(data.get("files", {}).get(key, FILES.get(key, key)))
	return dir + "/" + rel


func has_file(key: String) -> bool:
	var p := path(key)
	return ResourceLoader.exists(p) or FileAccess.file_exists(p)


## JSON file of this aircraft as a Dictionary ({} when missing or not an object).
func json(key: String) -> Dictionary:
	var p := path(key)
	if not FileAccess.file_exists(p):
		return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(p))
	return j if j is Dictionary else {}


## The start-screen picture (preview.jpg, tests/render_aircraft_previews.gd), null if the aircraft has none.
func preview() -> Texture2D:
	if _previews.has(dir):
		return _previews[dir]
	var p := path("preview")
	var tex: Texture2D = null
	if ResourceLoader.exists(p):
		tex = load(p) as Texture2D
	elif FileAccess.file_exists(p):  # not imported yet (fresh checkout)
		var img := Image.load_from_file(p)
		tex = ImageTexture.create_from_image(img) if img != null else null
	_previews[dir] = tex
	return tex


## The flight-model config (config.json), read once.
func config() -> Dictionary:
	if _config.is_empty():
		_config = json("config")
	return _config


## A section of aircraft.json ({} if the aircraft does not define it).
func section(name: String) -> Dictionary:
	var s = data.get(name, {})
	return s if s is Dictionary else {}


## The default airborne start of this aircraft (AirStart.of): {alt_ft, dist_nm, kias, gear, flaps, limits}.
func air_start() -> Dictionary:
	return AirStart.of(self)


## A section merged over defaults, so an aircraft only spells out what differs.
func section_or(name: String, defaults: Dictionary) -> Dictionary:
	var out := defaults.duplicate(true)
	out.merge(section(name), true)
	return out


## Camera positions, render frame about the CG (x right, y up, z aft): "chase" [back_m, up_m, (follow_rate_per_s)],
## "wing" [x, y, z, (yaw_deg, pitch_deg)], "tail" [x, y, z], "orbit_m" [distance]. aircraft.json "cameras" wins,
## else the C172's values scaled by wingspan.
func camera(view: String) -> Array:
	var own = section("cameras").get(view, null)
	if own is Array:
		return own
	var base := {"chase": [16.0, 4.0], "wing": [-5.6, 0.9, 1.6], "tail": [0.0, 2.4, 6.8], "orbit_m": [18.0]}
	var k: float = float(config().get("metrics", {}).get("wingspan_m", 10.91184)) / 10.91184
	var out := []
	for v in base[view if view != "orbit" else "orbit_m"]:
		out.append(v * k)
	return out


## The NAV radio (1 or 2) an ILS is tuned on: aircraft.json "radios" {"ils"}, NAV1 when the aircraft does not say.
func ils_radio() -> int:
	return clampi(int(section("radios").get("ils", 1)), 1, 2)


func display_name() -> String:
	return str(data.get("name", id))


## "piston" or "turbine": the type of engine 1.
func engine_type() -> String:
	var c := config()
	var e: Dictionary = c.engines[0] if c.has("engines") else c.get("engine", {})
	return str(e.get("type", "piston"))


func engine_count() -> int:
	var c := config()
	return (c.engines as Array).size() if c.has("engines") else 1
