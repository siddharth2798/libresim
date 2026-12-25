class_name GpwsPlayer
extends Node
## The voice and warning tones of the A320 cockpit (callout_feed.gd decides, this plays). AircraftAudio adds it when aircraft.json
## "audio.gpws" is true. Heard in the cockpit view only, on the Cockpit bus.
## A callout is, in this order: sounds/voice/<key>.wav when the aircraft has one; the system's own voice
## (core/speech_service.gd) with the "cockpit_voice" option on; a short tone (heights: gpws_alt.wav, warnings: gpws_sink.wav),
## so nothing is lost on a computer without a voice. docs/A320-CALLOUTS.md.

const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"
const TONES := {  # name: [file, gain, loop]
	"cricket": ["stall_horn_loop.wav", 0.5, true], "chord": ["gpws_chord_loop.wav", 0.4, true],
	"cavalry": ["gpws_ap.wav", 0.62, false], "click": ["gpws_click.wav", 0.6, false],
	"height": ["gpws_alt.wav", 0.5, false], "alert": ["gpws_sink.wav", 0.7, false],
}
const VOICE_GAIN := 0.8
const RATE := 1.15  # of the system voice
const PATIENT := ["h2500", "h2000", "h1000", "glideslope", "windshear_monitor"]  # these wait for a radio call to finish

var feed := CalloutFeed.new()
var _tick := TickRate.new(TICK_HZ)
var _dir := ""
var _players := {}
var _voice: AudioStreamPlayer
var _recorded := {}  # key -> AudioStream or null
var _replay := false


func setup(sounds_dir: String) -> void:
	_dir = sounds_dir if sounds_dir.ends_with("/") else sounds_dir + "/"
	for t in TONES:
		_players[t] = _player(_stream(_dir + str(TONES[t][0]), TONES[t][2]))
	_voice = _player(null)
	if system_voice():
		SpeechService.request()  # while the flight loads, not at the first callout
	feed.fields = FieldElev.fields()
	var flight := get_parent().get_parent() if get_parent() else null
	var terrain := flight.get_node_or_null("Terrain") if flight else null
	if terrain and terrain.has_method("height_at"):
		feed.height_fn = terrain.height_at


static func system_voice() -> bool:
	return bool(UserOptions.get_v("cockpit_voice"))


func _stream(path: String, loop: bool) -> AudioStream:
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if loop and s is AudioStreamWAV:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _player(s: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Cockpit"
	add_child(p)
	return p


func _physics_process(dt: float) -> void:
	var h := _tick.step(dt)
	if h <= 0.0 or _players.is_empty():
		return
	var replay := Props.get_b("replay/active")
	if replay != _replay:
		_replay = replay
		feed.reset()
	if Props.get_b("damage/crashed"):
		_silence()
		return
	var o := feed.step(h)
	if str(Props.get_v("view/mode", "Cockpit")) != "Cockpit":
		_silence()
		return
	_loop("cricket", o.cricket)
	_loop("chord", int(o.chord) != AltitudeAlert.OFF)
	if o.cavalry and not (_players.cavalry as AudioStreamPlayer).playing:
		_tone("cavalry")
	if o.click:
		_tone("click")
	if str(o.say) != "":
		_say(o.say)


func _say(key: String) -> void:
	if not _recorded.has(key):
		_recorded[key] = _stream(_dir + "voice/" + key + ".wav", false)
	if _recorded[key]:
		_voice.stream = _recorded[key]
		_voice.volume_db = linear_to_db(VOICE_GAIN)
		_voice.play()
	elif system_voice() and SpeechService.available():
		SpeechService.speak(VoiceArbiter.words(key), SpeechService.Kind.CALLOUT, not PATIENT.has(key), RATE)
	else:
		_tone("alert" if VoiceArbiter.ALERTS.has(key) and not key in ["minimum", "hundred_above", "retard"] else "height")


func _tone(t: String) -> void:
	var p: AudioStreamPlayer = _players[t]
	if p.stream:
		p.volume_db = linear_to_db(float(TONES[t][1]))
		p.play()


func _loop(t: String, on: bool) -> void:
	var p: AudioStreamPlayer = _players[t]
	if on and not p.playing:
		_tone(t)
	elif not on and p.playing:
		p.stop()


func _silence() -> void:
	for t in _players:
		(_players[t] as AudioStreamPlayer).stop()
	_voice.stop()
