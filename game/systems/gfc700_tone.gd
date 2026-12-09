class_name Gfc700Tone
extends AudioStreamPlayer
## The autopilot disconnect tone: a falling two-note chime made in memory once (no sound file; 16-bit mono, 22,050 Hz).
## A normal disconnect plays it once (about 1.5 s); an abnormal one loops it until the pilot presses AP DISC (Gfc700 stops it).
## Cockpit bus (core/audio_settings.gd).

const RATE := 22050
const NOTES := [[988.0, 0.22], [784.0, 0.22], [988.0, 0.22], [784.0, 0.5]]  # Hz, s
const GAIN := 0.35

var _looping := false


func _ready() -> void:
	bus = "Cockpit" if AudioServer.get_bus_index("Cockpit") >= 0 else "Master"
	stream = make_stream()
	finished.connect(_again)


static func make_stream() -> AudioStreamWAV:
	var data := PackedByteArray()
	for n in NOTES:
		var count := int(RATE * float(n[1]))
		for k in count:
			var t := float(k) / RATE
			var env := minf(1.0, minf(t / 0.01, (float(n[1]) - t) / 0.04))  # no clicks
			var s := sin(TAU * float(n[0]) * t) * 0.8 + sin(TAU * float(n[0]) * 2.0 * t) * 0.2
			var v := int(clampf(s * env * GAIN, -1.0, 1.0) * 32767.0)
			data.append(v & 0xFF)
			data.append((v >> 8) & 0xFF)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func chime(abnormal := false) -> void:
	_looping = abnormal
	if stream == null:
		stream = make_stream()
	play()


func stop_loop() -> void:
	if _looping:
		_looping = false
		stop()


func _again() -> void:
	if _looping:
		play()
