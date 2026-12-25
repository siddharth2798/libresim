class_name AudioSettings
extends RefCounted
## Audio buses and their volumes. Buses are created at runtime if missing (no
## default_bus_layout.tres needed), all routed to Master. Volumes (linear 0..1) and
## mute flags persist in user://audio.cfg. Call AudioSettings.apply() once at startup.
##   Engine      engine run/idle/crank, start/cut
##   Environment wind, rain, tyres, rumble, touchdown squeal
##   Cockpit     gyro, avionics fan, stall horn, flap motor, trim, switch clicks
##   Radio       ATC / radio voice (future)
##   UI          the challenge chime, menu sounds (future)
##   Music       the opening screens and the loading film (ui/menu_music.gd)

## Sliders are an audio taper: the bus gain is the slider squared (50 % is -12 dB, 25 % -24 dB, 10 % -40 dB). A plain
## linear gain made 25 % only -12 dB, so turning the engine down hardly changed it.
## On the pause screen the game buses are held silent; moving a slider or Mute there lets that bus (Master: all of
## them) play for PREVIEW_S so the change can be heard against the running engine, then the hold returns.
## The OS text-to-speech bypasses the buses: speech_volume() gives it Master x Radio (ATC) or Master x Cockpit (callouts).

const CFG := "user://audio.cfg"
const BUSES := ["Master", "Engine", "Environment", "Cockpit", "Radio", "UI", "Music"]
const GAME := ["Engine", "Environment", "Cockpit", "Radio"]  # silenced while the pause screen is open; UI is not
const LABELS := {"Master": "Master", "Engine": "Engine", "Environment": "Wind & environment",
	"Cockpit": "Cockpit (clicks, horn, callouts)", "Radio": "Radio / ATC voice", "UI": "Menus", "Music": "Music (menus, loading)"}
const PREVIEW_S := 2.5
const SPEECH_FULL := 70  # OS speech volume (0..100) at 100 % Master and bus

static var _vol := {}
static var _mute := {}
static var _loaded := false
static var _held := false  # pause screen: game buses stay quiet without writing audio.cfg
static var _preview := {}  # bus -> Time.get_ticks_msec() until which the hold lets it play (a change on the pause screen)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	var ok := cf.load(CFG) == OK
	for b in BUSES:
		_vol[b] = clampf(float(cf.get_value("volume", b, 1.0)) if ok else 1.0, 0.0, 1.0)
		_mute[b] = bool(cf.get_value("mute", b, false)) if ok else false


## Create any missing bus (sending to Master).
static func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")


## Create buses and push the saved volumes / mutes to the AudioServer.
static func apply() -> void:
	_load()
	ensure_buses()
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_volume_db(i, bus_db(_vol[b]))
		AudioServer.set_bus_mute(i, _mute[b] or _vol[b] <= 0.0 or held(b))


## Bus gain in dB for a slider value 0..1 (the taper above).
static func bus_db(v: float) -> float:
	return linear_to_db(maxf(gain(v), 0.00001))


static func gain(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v * v


## Is this bus silenced by the pause hold right now (false while a change on the pause screen is being previewed)?
static func held(bus: String) -> bool:
	if not _held or not bus in GAME:
		return false
	var now := Time.get_ticks_msec()
	return now >= int(_preview.get(bus, 0)) and now >= int(_preview.get("Master", 0))


## The effective gain 0..1 of a bus: its slider and Master's, 0 when either is muted or the pause hold is on.
static func effective(bus: String) -> float:
	_load()
	for b in ["Master", bus]:
		if _mute.get(b, false) or held(b):
			return 0.0
	return gain(_vol.get("Master", 1.0)) * (gain(_vol.get(bus, 1.0)) if bus != "Master" else 1.0)


## OS text-to-speech volume (0..100) for a line on this bus: "Radio" for ATC, "Cockpit" for the training callouts.
static func speech_volume(bus: String) -> int:
	return roundi(SPEECH_FULL * effective(bus))


static func volume(bus: String) -> float:
	_load()
	return _vol.get(bus, 1.0)


static func muted(bus: String) -> bool:
	_load()
	return _mute.get(bus, false)


static func set_volume(bus: String, v: float) -> void:
	_load()
	_vol[bus] = clampf(v, 0.0, 1.0)
	_start_preview(bus)
	apply()
	save()


## Quiet the flight (engine, wind, cockpit, radio) while the pause screen is up. Not saved.
## A volume change on that screen applies at once: it is heard for PREVIEW_S, then for good when the flight resumes.
static func hold_game(on: bool) -> void:
	_load()
	_held = on
	_preview.clear()
	apply()
	SpeechService.hush(on)


static func set_muted(bus: String, m: bool) -> void:
	_load()
	_mute[bus] = m
	_start_preview(bus)
	apply()
	save()


## While held, let `bus` play for PREVIEW_S and put the hold back afterwards (a timer that runs while paused too).
static func _start_preview(bus: String) -> void:
	if not _held or not (bus in GAME or bus == "Master"):
		return
	_preview[bus] = Time.get_ticks_msec() + int(PREVIEW_S * 1000.0)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(PREVIEW_S + 0.05, true).timeout.connect(func(): apply())


static func save() -> void:
	if not Session.interactive():
		return
	var cf := ConfigFile.new()
	for b in BUSES:
		cf.set_value("volume", b, _vol[b])
		cf.set_value("mute", b, _mute[b])
	cf.save(CFG)
