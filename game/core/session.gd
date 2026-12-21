extends Node
## Autoload "Session": the flight setup chosen on the start screen (or the command line), handed to the flight scene.
## Saved to the pilot's last_flight.json (core/pilots.gd; user://pilots/<id>/) so the start screen reopens with the last choices.
## Command-line flight options (after "--") skip the start screen; see world/flight.gd.
## --livery=body=#c8101a,accent=#f2f2f2 (or c172:body=#c8101a,...) paints the aircraft's regions, see Livery.parse_cli.

const SAVE_FILE := "last_flight.json"  # in the current pilot's folder (Pilots.path)
const DEFAULT := {
	"airport": "VAJJ", "runway": "", "start": "runway",  # runway | stand | air
	"stand": "", "air_ft": 1500.0, "air_nm": 5.0, "air_kt": 90.0, "cold": false, "air_offset": {},  # air_offset: core/air_offset.gd ({} = on the extended centreline)
	"air_custom": false,  # false: air_ft / air_nm follow the aircraft (apply_air_defaults); true: the pilot, a lesson or --air* chose them
	"air_kt_given": false,  # true only for --air-kt and lesson speeds; otherwise air_kt is the aircraft's own
	"aircraft": "c172", "callsign": "",  # "" = untouched: the aircraft's own registration (core/callsign.gd), else what the pilot typed
	"fuel_gal": 17.0, "copilot_kg": 0.0, "rear_kg": 0.0, "baggage_kg": 0.0,  # per tank (total kg when payload.fuel_unit is "kg") / per station
	"cabin_kg": 0.0, "cargo_kg": 0.0,  # A320 stations
	"weather": "Fair", "time_h": 10.0, "time_rate": 1.0, "day_of_year": 45.0,
	"wind_dir_deg": 270.0, "wind_kt": 8.0, "gust_kt": 0.0, "turbulence": 0.15,
	"visibility_m": 20000.0, "cloud_cover": 0.3, "cloud_base_ft": 4500.0,
	"qnh_hpa": 1012.0, "temp_c": 30.0, "precip": 0.0, "icing": 0.0, "snow_line_ft": 0.0,  # 0 = the season's (world/snow_line.gd)
	"convection": 0.5, "storms": 0.0,  # thermals / microburst cells (0 in setups saved before the cloud physics)
	"live_weather": false, "live_update": false, "live_pack": {},  # opt-in real weather (world/live/); lessons force it off
	"failures": {},  # id -> [mode index (FailureCatalog.MODES), value]
	"random": {"enabled": false, "count": 1, "from_min": 2.0, "to_min": 30.0,
		"categories": ["Engine", "Fuel", "Electrical", "Vacuum & gyros", "Pitot-static", "Flight controls", "Avionics"]},
	"notify": true, "route": {},  # route: the Route step's plan (core/route_setup.gd), {} = none
	"livery": {},  # aircraft id -> {colors: {region key: "#rrggbb"}} (livery.gd); missing = factory paint
	"record": false, "record_dir": "", "record_height": 720, "record_fps": 30, "record_mp4": true,  # tell the pilot when a failure happens (off = find out yourself)
}
## Weather presets: name -> weather/* values (wind is separate). cloud_base_ft here and in `setup` is above the departure airport (LiveApply.push adds its elevation).
## precip: rain 0..1 (below 0.3 it comes and goes in showers; visibility_m is between showers).
## icing: supercooled water in cloud 0..1 (systems/icing.gd); ices only where the air is below +2 C.
const WEATHER := {
	"Clear": {"cloud_cover": 0.0, "cloud_base_ft": 6000.0, "visibility_m": 40000.0, "turbulence": 0.05, "precip": 0.0, "icing": 0.0, "convection": 0.2, "storms": 0.0},
	"Fair": {"cloud_cover": 0.3, "cloud_base_ft": 4500.0, "visibility_m": 20000.0, "turbulence": 0.15, "precip": 0.0, "icing": 0.0, "convection": 0.5, "storms": 0.0},
	"Scattered": {"cloud_cover": 0.5, "cloud_base_ft": 3000.0, "visibility_m": 15000.0, "turbulence": 0.2, "precip": 0.0, "icing": 0.2, "convection": 0.7, "storms": 0.0},
	"Broken": {"cloud_cover": 0.75, "cloud_base_ft": 2500.0, "visibility_m": 10000.0, "turbulence": 0.3, "precip": 0.12, "icing": 0.4, "convection": 0.6, "storms": 0.0},
	"Overcast": {"cloud_cover": 0.95, "cloud_base_ft": 1800.0, "visibility_m": 7000.0, "turbulence": 0.3, "precip": 0.3, "icing": 0.5, "convection": 0.1, "storms": 0.0},
	"Winter haze": {"cloud_cover": 0.05, "cloud_base_ft": 5000.0, "visibility_m": 3000.0, "turbulence": 0.05, "precip": 0.0, "icing": 0.2, "convection": 0.1, "storms": 0.0},
	"Monsoon": {"cloud_cover": 1.0, "cloud_base_ft": 1200.0, "visibility_m": 5000.0, "turbulence": 0.55, "precip": 0.9, "icing": 0.7, "convection": 0.5, "storms": 0.7},
}
const WEATHER_KEYS := ["wind_dir_deg", "wind_kt", "gust_kt", "turbulence", "visibility_m",
	"cloud_cover", "cloud_base_ft", "qnh_hpa", "temp_c", "time_h", "time_rate", "day_of_year", "precip", "icing", "convection", "storms", "snow_line_ft"]

var setup := {}
var save_path := ""  # tests redirect it; "" = the current pilot's last_flight.json (last_flight_path())
var interactive_override := -1
## Training: lesson id ("" = free flight) and assist level (full | light | off). A lesson rewrites `setup`; the
## free-flight setup is kept and restored when the menu opens again (end_lesson).
var training := ""
var mode := "lesson"  # what `training` names: "lesson" (lessons.json) or "challenge" (challenges.json)
var assist := "full"
var _lesson_backup := {}
var skip_menu := false  # flight options were given on the command line
## Test / capture options (command line only).
var shot := ""
var shot_time := 6.0
var view := ""
var clean := false  # hide all UI (for promo shots)


func _ready() -> void:
	GameQuit.guard(get_tree())
	LegacyMigrate.run()  # settings and saves from the free-sim days
	setup = DEFAULT.duplicate(true)
	_load()
	_parse_cmdline()
	Callsign.migrate_legacy()  # after the command line (interactive() needs it): moves a call sign typed in the old Options field into the setup


## Where the setup is kept: `save_path` when a test redirected it, else the current pilot's file.
func last_flight_path() -> String:
	return Pilots.resolve(save_path, SAVE_FILE)


## Another pilot is current (core/pilots.gd): their last setup replaces the one in memory. A command-line flight keeps its own.
func reload_for_pilot() -> void:
	if skip_menu:
		return
	setup = DEFAULT.duplicate(true)
	_load()


func _load() -> void:
	var path := last_flight_path()
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return
	for k in d:
		if setup.has(k) and (typeof(d[k]) == typeof(setup[k]) or (d[k] is float and setup[k] is int)):  # a damaged value keeps the default
			setup[k] = d[k]
	for k in ["convection", "storms"]:  # a setup saved before the cloud physics: no thermals, no storms
		if not d.has(k):
			setup[k] = 0.0
	if not d.has("air_custom"):
		legacy_air_custom(setup)
	if not d.has("air_kt_given"):  # saved before the flag: a speed counts as chosen only if it is not a leftover of another aircraft
		var def := AircraftDef.load_def(str(setup.aircraft))
		setup.air_kt_given = not AirStart.stale_kias(def, float(setup.air_kt))
	apply_air_defaults()
	setup.livery = Livery.repair_setup(setup.livery)  # a hand-edited or damaged entry never reaches the flight
	setup.route = RouteSetup.repair(setup.route)  # damaged waypoints are dropped


## Nautical miles as the start screen writes them: "5", "1.5".
static func nm_text(nm: float) -> String:
	return ("%.1f" % nm).trim_suffix(".0")


## A setup saved before `air_custom` existed: values other than the C172 defaults were chosen by the pilot.
static func legacy_air_custom(s: Dictionary) -> void:
	s.air_custom = not (is_equal_approx(float(s.air_ft), DEFAULT.air_ft) and is_equal_approx(float(s.air_nm), DEFAULT.air_nm)
		and is_equal_approx(float(s.air_kt), DEFAULT.air_kt))


## The "In the air" numbers follow the chosen aircraft (aircraft/air_start.gd). Height and distance unless `air_custom`
## (then only clamped into the aircraft's limits); the speed unless `air_kt_given`. Keys in `keep` are left as they are.
func apply_air_defaults(keep: Array = []) -> void:
	var def := AircraftDef.load_def(str(setup.get("aircraft", AircraftDef.DEFAULT_ID)))
	if not bool(setup.get("air_kt_given", false)) and not "air_kt" in keep:
		setup.air_kt = AirStart.of(def).kias
	if not bool(setup.get("air_custom", false)):
		var vals := AirStart.setup_values(def)
		for k in ["air_ft", "air_nm"]:
			if not k in keep:
				setup[k] = vals[k]
		return
	var lim: Dictionary = AirStart.of(def).limits
	setup.air_ft = clampf(float(setup.air_ft), lim.alt_ft[0], lim.alt_ft[1])
	setup.air_nm = clampf(float(setup.air_nm), lim.dist_nm[0], lim.dist_nm[1])


## Start a lesson: remember the free-flight setup, then let `fn` overwrite it for the lesson.
func begin_lesson(id: String, lesson_setup: Dictionary, assist_level: String, kind := "lesson") -> void:
	mode = kind
	if _lesson_backup.is_empty():
		_lesson_backup = setup.duplicate(true)
	setup.erase("radios"); setup.air_offset = {}; setup.snow_line_ft = 0.0  # only the lesson's own radios, leg and snow, never a previous one's
	if lesson_setup.has("weather"):
		apply_weather_preset(lesson_setup.weather)
	for k in lesson_setup:
		setup[k] = lesson_setup[k]
	setup.air_custom = false  # what the lesson gives is the lesson's, the rest follows the aircraft
	setup.air_kt_given = false
	apply_air_defaults(lesson_setup.keys())
	setup.air_kt_given = lesson_setup.has("air_kt")
	setup.air_custom = ["air_ft", "air_nm", "air_kt"].any(func(k): return lesson_setup.has(k))
	setup.live_weather = false  # a lesson repeats: it never reads live weather
	setup.live_pack = {}
	setup.failures = (lesson_setup.get("failures", {}) as Dictionary).duplicate(true)  # only the lesson's own (the engine-failure lesson)
	setup.random = {"enabled": false, "count": 1, "from_min": 2.0, "to_min": 30.0, "categories": []}
	setup.record = false
	setup.route = {}  # a lesson flies its own exercise, not the planned route
	training = id
	assist = assist_level


func end_lesson() -> void:
	if not _lesson_backup.is_empty():
		setup = _lesson_backup
		_lesson_backup = {}
	training = ""
	mode = "lesson"


## Fuel and station loads of a (newly chosen) aircraft: its aircraft.json payload.defaults, else the game
## defaults of those keys (the C172 has no "defaults", so choosing it restores the plain start loading).
func apply_payload_defaults(def: AircraftDef) -> void:
	var d = def.section("payload").get("defaults", {})
	for k in ["fuel_gal", "copilot_kg", "rear_kg", "baggage_kg", "cabin_kg", "cargo_kg"]:
		setup[k] = float(d.get(k, DEFAULT[k])) if d is Dictionary else float(DEFAULT[k])


## May this run write the player's files? False for tests, probes, --shot / --clean and
## command-line flights (core/save_guard.gd). `interactive_override`: -1 decide, 0 never, 1 always (tests).
func interactive() -> bool:
	if interactive_override >= 0:
		return interactive_override == 1
	return SaveGuard.decide(OS.get_cmdline_args(), DisplayServer.get_name() == "headless",
		OS.get_environment(SaveGuard.ENV), shot, clean, skip_menu)


func save() -> void:
	if not interactive():
		return
	var f := FileAccess.open(last_flight_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(setup, "\t"))


func _parse_cmdline() -> void:
	_parse_args(OS.get_cmdline_user_args())


func _parse_args(args: PackedStringArray) -> void:
	var cmd := {}
	for a in args:
		var kv := a.trim_prefix("--").split("=", true, 1)
		cmd[kv[0]] = kv[1] if kv.size() > 1 else ""
	if cmd.keys().all(func(k): return k in ["quality", "menu", "flightlog", "no-flightlog", "gust-seed", "renderer-matched"]):  # the flight log switches start no flight (core/flight_logger.gd), nor does RendererRestart.MATCHED_ARG
		return  # no flight options: start screen with the last setup
	# a command-line flight starts from the defaults, not from the last saved setup
	setup = DEFAULT.duplicate(true)
	var livery_cli := ""
	var air_given := []  # --air / --air-nm / --air-kt the pilot gave a value for
	skip_menu = not cmd.has("menu")
	for k in cmd:
		var v: String = cmd[k]
		match k:
			"airport": setup.airport = v.to_upper()
			"runway": setup.runway = v
			"air":  # --air[=ft]: no number = the aircraft's own height
				setup.start = "air"
				if v != "":
					setup.air_ft = float(v)
					air_given.append("air_ft")
			"air-nm":  # distance out on final for --air
				setup.air_nm = float(v)
				air_given.append("air_nm")
			"air-kt":  # airspeed (KIAS) at the start of --air
				setup.air_kt = float(v)
				air_given.append("air_kt")
			"stand":
				setup.start = "stand"
				setup.stand = v
			"cold": setup.cold = true
			"aircraft":  # --aircraft=a320 (unknown id: c172); its payload defaults apply
				setup.aircraft = v.to_lower()
				apply_payload_defaults(AircraftDef.load_def(setup.aircraft))
			"livery": livery_cli = v  # --livery=body=#c8101a,accent=#f2f2f2 (Livery.parse_cli)
			"callsign": setup.callsign = v.to_upper()  # --callsign=VT-ABC (radio call sign and tail number)
			"tod": setup.time_h = float(v)
			"day": setup.day_of_year = float(v)  # day of the year (moon phase, sun times)
			"vis": setup.visibility_m = float(v)
			"rain": setup.precip = clampf(float(v), 0.0, 1.0)  # --rain=0..1
			"icing": setup.icing = clampf(float(v), 0.0, 1.0)  # --icing=0..1 (supercooled water in cloud)
			"wind": _wind(v)
			"clouds": _clouds(v)
			"weather":
				for n in WEATHER:  # case-insensitive: "winter haze", "MONSOON"
					if n.to_lower() == v.to_lower().replace("_", " "):
						apply_weather_preset(n)
			"fail":  # --fail=engine,vacuum_pump (at start) or engine@5 (after 5 min)
				for f in v.split(","):
					var p := f.split("@")
					setup.failures[p[0]] = [2, float(p[1])] if p.size() > 1 else [1, 0.0]
			"random-failures": setup.random.enabled = true
			"shot": shot = v
			"time": shot_time = float(v) + 6.0
			"view": view = v
			"clean": clean = true
			"record": setup.record = true
			"live-weather": setup.live_weather = true  # ignored when --lesson follows (begin_lesson clears it)
	if livery_cli != "":
		setup.livery = Livery.repair_setup(Livery.parse_cli(livery_cli, str(setup.aircraft)))
	apply_air_defaults(air_given)  # what was not given: the aircraft's own height, distance and speed
	setup.air_custom = not air_given.is_empty()
	setup.air_kt_given = "air_kt" in air_given
	if TrainingCli.apply(cmd):  # --lesson=landing[,light] / --challenge=xwind_pune (training/training_cli.gd)
		skip_menu = true


func _wind(v: String) -> void:  # "270/15" or "270/15G25"
	var p := v.split("/")
	setup.wind_dir_deg = float(p[0])
	var sp := p[1].split("G")
	setup.wind_kt = float(sp[0])
	setup.gust_kt = float(sp[1]) if sp.size() > 1 else 0.0


func _clouds(v: String) -> void:  # "0.5@3500" = cover@base_ft (above the departure airport)
	var p := v.split("@")
	setup.cloud_cover = float(p[0])
	if p.size() > 1:
		setup.cloud_base_ft = float(p[1])


func apply_weather_preset(name: String) -> void:
	if not WEATHER.has(name):
		return
	setup.weather = name
	for k in WEATHER[name]:
		setup[k] = WEATHER[name][k]


## Push the chosen environment into Props (called by the flight scene before it builds)
## and clear leftovers from a previous flight in this session.
func apply_to_props() -> void:
	LiveApply.push(setup)  # preset rules, or the live pack when the switch is on and this is not a lesson
	FailureCatalog.clear_all()
	for k in ["ops/stand", "ops/taxi_route"]:
		Props.set_v(k, "")
	RouteSetup.clear()  # GPS route, route waypoints, MCDU INIT route of the last flight; flight.gd _reset applies the new one


## One-line summary for the start screen.
func summary() -> String:
	return SessionSummary.of(setup)
