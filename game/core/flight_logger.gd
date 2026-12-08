class_name FlightLogger
extends Node
## The flight log of a flight (docs/USAGE.md "Flight log"): a node of the flight scene that only reads. Every 30 Hz tick it polls
## the events (flight_log_events.gd, flight_log_training.gd), decides whether a sample is due (flight_log_sampler.gd: adaptive rate,
## change filter, heartbeat) and keeps the digest numbers (flight_log_stats.gd); the writer (flight_log.gd) buffers rows and events
## and writes them from a worker thread. Nothing runs at the 120 Hz of the flight model; nothing is written per frame.
## On by default for a player's flight; off with the Options switch (UserOptions flight_log) or --no-flightlog; --flightlog=<folder>
## logs there even headless (tests, probes); a test, probe, screenshot or headless run writes nothing otherwise (policy()).
## F5 / Try again start a new section (restart()); leaving the flight, quitting or closing the window ends the log (finish()).

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var enabled := false
var log := FlightLog.new()
var stats := FlightLogStats.new()
var sampler := FlightLogSampler.new()
var events := FlightLogEvents.new()
var training := FlightLogTraining.new()
var sections := 1
var folder := ""
var _tick := TickRate.new(TICK_HZ)
var _begun := false
var _done := false
var _t := 0.0  # logger time: flight time, not counting a pause or a replay
var _state := {"agl_ft": 0.0, "wow": true, "gs_kt": 0.0, "td_age": 1.0e9, "flare": false}
var _stat_dt := 0.0
var _n := 0
var _hdr := {}
var _result := {}
var _crash := ""
var _history: Array = []
var _capped := false
var _headless := DisplayServer.get_name() == "headless"
var _fdm: FdmNode


## Whether and where to log: {on, folder}. args = OS.get_cmdline_args() (the scene path included), env = FREESIM_NO_SAVE.
static func policy(args: PackedStringArray, headless: bool, env: String, option_on: bool, shot: String, clean: bool) -> Dictionary:
	var dir := ""
	for a in args:
		if a == "--no-flightlog":
			return {"on": false, "folder": ""}
		if a.begins_with("--flightlog="):
			dir = a.substr(12)
	if dir != "":
		return {"on": true, "folder": dir}
	if not option_on or headless or shot != "" or clean or (env != "" and env != "0"):
		return {"on": false, "folder": ""}
	for a in args:
		if a.begins_with("res://tests/") or a.begins_with("res://tests."):
			return {"on": false, "folder": ""}
	return {"on": true, "folder": FlightLog.DIR}


func _ready() -> void:
	add_to_group("flight_log")
	var pol := policy(OS.get_cmdline_args() + OS.get_cmdline_user_args(), _headless, OS.get_environment(SaveGuard.ENV), bool(UserOptions.get_v("flight_log")), Session.shot, Session.clean)
	enabled = pol.on
	folder = pol.folder
	set_physics_process(enabled)


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h > 0.0:
		update(h)


## One 30 Hz step of `h` seconds.
func update(h: float) -> void:
	if _done:
		return
	if not _begun and not _begin():
		set_physics_process(false)
		return
	if events.poll_pause(h):
		return
	events.poll_slow(h, _headless)
	_t += h
	_stat_dt += h
	events.poll(h, _t)
	_n += 1
	if _n % 3 == 0:  # steps, aborts and the result at 10 Hz
		training.poll()
	if sampler.too_soon(h):  # a sample is not due yet whatever the state: nothing more to read this tick
		log.tick(h)
		return
	_fill_state()
	if sampler.due(_state, h):
		sampler.read(_fdm, _t)
		stats.update(sampler, _t, _stat_dt)
		_stat_dt = 0.0
		if sampler.wants_row(_t, log.over_cap()):
			log.add_row(sampler.cur)
		if log.over_cap() and not _capped:
			_capped = true
			emit("truncated", {"bytes": log.bytes, "note": "rows stop here, heartbeat rows and events go on"})
	log.tick(h)


func _fill_state() -> void:
	_state.agl_ft = Units.m_to_ft(Props.get_f("fdm/agl_m"))
	_state.wow = Props.get_b("fdm/wow")
	_state.gs_kt = Units.mps_to_kt(Props.get_f("fdm/groundspeed_mps"))
	_state.td_age = events.td_age
	_state.flare = _state.agl_ft < FlightLogSampler.FLARE_FT and not _state.wow and Props.get_f("fdm/vs_mps") < 0.0


## First tick: everything the flight set up is in place now. False when this run does not log (no room, no folder).
func _begin() -> bool:
	_begun = true
	_fdm = get_parent().get_node_or_null("Fdm") as FdmNode
	if not enabled or _fdm == null or not FlightLog.has_space(folder):
		return false
	var s: Dictionary = Session.setup
	var airports := get_parent().get_node_or_null("Airports") as AirportBuilder
	if airports != null and airports.data != null:
		sampler.find_runway(airports.data.runways, str(s.get("airport", "")), str(s.get("runway", "")))
	var lesson := TrainingLogic.current()
	var ref := float(ChallengeAircraft.refs(str(s.get("aircraft", AircraftDef.DEFAULT_ID))).get("vref", 0.0))
	_hdr = FlightLogHeader.build(_fdm, sampler.runway(), ref)
	var stem := FlightLog.stem_for(Time.get_datetime_dict_from_system(), str(_hdr.aircraft), Session.training)
	if not log.open(folder, stem, FlightLogSampler.csv_head()):
		return false
	FlightLog.rotate(folder, FlightLog.KEEP, FlightLog.MAX_BYTES, log.stem)
	log.write_text("header.json", JSON.stringify(_hdr, "", false))
	_new_stats(lesson, ref)
	events.setup(_fdm, sampler, emit)
	var ts := get_parent().get_node_or_null("Training") as TrainingSession
	training.setup(ts, emit)
	var n := get_tree().get_first_node_in_group("notifications")
	if n != null and n.has_signal("posted"):
		n.connect("posted", _on_posted)
	emit("start", {"cfg": events.baseline(), "section": sections})
	return true


func _new_stats(lesson: Dictionary, ref: float) -> void:
	stats = FlightLogStats.new()
	var lim: Dictionary = _hdr.limits
	var stop = lesson.get("stop_m", 0)
	stats.limits = {"hard_fpm": float(lim.hard_landing_fpm), "side_deg": float(lim.side_damage_deg), "ias_hi": FlightLogHeader.ias_limit(lesson, ref),
		"stop_m": float(stop) if (stop is float or stop is int) else 0.0}
	stats.t0 = _t
	stats.rw_length = float(sampler.runway().get("length", 0.0))


## Queue an event (type + fields); the writer formats it. Also feeds the digest numbers.
func emit(type: String, fields: Dictionary) -> void:
	var d := {"t": snappedf(_t, 0.1), "type": type}
	d.merge(fields)
	log.add_event(d)
	stats.on_event(type, fields, _t)
	if type == "result":
		_result = fields
	elif type == "crash":
		_crash = str(fields.get("reason", ""))


func _on_posted(title: String, detail: String, level: int, key: String) -> void:
	if _done or key.begins_with("dmg:") or key.begins_with("fail:"):
		return  # the damage and failure events say it
	emit("warning", {"level": level, "title": title, "detail": detail})


## F5 / Try again: a new section of the same log.
func restart() -> void:
	if not _begun or _done or not log.is_open():
		return
	_history.append("section %d: %s, %.0f s" % [sections, _outcome().get("kind", "ended"), _t - stats.t0])
	emit("restart", {"section": sections + 1})
	sections += 1
	_result = {}
	_crash = ""
	events.restart()
	training.restart()
	sampler.reset()
	_new_stats(TrainingLogic.current(), float(_hdr.get("challenge", {}).get("vref_kt", 0.0)))
	emit("start", {"cfg": events.baseline(), "section": sections})


func _outcome() -> Dictionary:
	return FlightLogDigest.outcome(_result, _crash, "")


## End the log: the digest, the last write, the gzip. `why`: left | quit | window closed. `wait`: the game is quitting.
func finish(why: String, wait := false) -> void:
	if _done or not _begun or not log.is_open():
		_done = true
		return
	_done = true
	if is_instance_valid(training.ts):
		training.poll()  # the result may have come after the last 10 Hz poll (a flight that ends in the same moment)
	emit("end", {"reason": why})
	var d := digest(why)
	var md := FlightLogDigest.markdown(d)
	log.write_text("summary.json", FlightLogDigest.json(d))
	log.write_text("summary.md", md)
	log.close(md, wait)
	_free_buffers()


## The digest of the flight so far (tests call it too).
func digest(why := "ended") -> Dictionary:
	var s: Dictionary = Session.setup
	var info := {"stem": log.stem, "date": str(_hdr.get("started", "")), "game": "%s %s" % [_hdr.game.name, _hdr.game.commit],
		"aircraft": _hdr.aircraft, "airport": _hdr.airport, "runway": _hdr.runway, "start": _hdr.start, "mode": _hdr.mode, "id": _hdr.id,
		"title": str(_hdr.get("challenge", {}).get("title", "")), "weather": weather_line(s), "duration_s": _t, "sections": sections,
		"vref_kt": _hdr.get("challenge", {}).get("vref_kt", 0)}
	if log.dropped_rows > 0:
		info.dropped_rows = log.dropped_rows
	info.outcome = FlightLogDigest.outcome(_result, _crash, why)
	return FlightLogDigest.build(info, stats, _history)


static func weather_line(s: Dictionary) -> String:
	return "wind %d/%d G%d kt, turbulence %.2f, %d C, QNH %d, visibility %d m, cloud %.1f at %d ft, %.1f h" % [s.get("wind_dir_deg", 0), s.get("wind_kt", 0),
		s.get("gust_kt", 0), s.get("turbulence", 0.0), s.get("temp_c", 0), s.get("qnh_hpa", 0), s.get("visibility_m", 0), s.get("cloud_cover", 0.0),
		s.get("cloud_base_ft", 0), s.get("time_h", 0.0)]


func _free_buffers() -> void:
	_hdr = {}
	_history = []
	_result = {}
	events = FlightLogEvents.new()
	training = FlightLogTraining.new()
	stats = FlightLogStats.new()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finish("window closed", true)


func _exit_tree() -> void:
	finish("left")
