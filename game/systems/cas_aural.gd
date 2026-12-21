class_name CasAural
extends Node
## The G1000 crew-alert aural (Garmin 190-00748-00 pp. 57-58; docs/knowledge/aircraft/c208_systems.md): a new WARNING sounds a
## chime that repeats until the pilot acknowledges it (the WARNING softkey; here the MASTER WARN / CAUT key, master_warn,
## which pulses controls/ewd/master_ack); a new CAUTION sounds one tone; advisories are silent. An acknowledged warning that
## clears and comes back chimes again. The alerts are ui/gauges/g1000_alerts.gd's; silent while the avionics bus is off.
## Built by systems/aircraft_systems.gd when aircraft.json "systems.cas_aural" is true. Annunciator rate, 30 Hz.
## Publishes systems/cas/{warning_unacked (bool), chimes (int: tones started, for tests)}. Tones are made in memory once
## (no sound file), Cockpit bus.

const RATE := 22050
const WARN_NOTES := [[1250.0, 0.16], [0.0, 0.06], [1250.0, 0.16], [0.0, 0.42]]  # Hz (0 = rest), s; repeats
const CAUTION_NOTES := [[880.0, 0.12], [660.0, 0.3]]
const GAIN := 0.3
const TICK_HZ := 30.0  # docs/USAGE.md "Tick rates"

var _tick := TickRate.new(TICK_HZ)
var _alerts: Array = []
var _seen := {}  # text -> level on the last tick
var _acked := {}  # warnings acknowledged while they stay on
var _warn: AudioStreamPlayer
var _caution: AudioStreamPlayer
var _chimes := 0


func _ready() -> void:
	var bus_name := "Cockpit" if AudioServer.get_bus_index("Cockpit") >= 0 else "Master"
	_warn = AudioStreamPlayer.new()
	_warn.stream = tone(WARN_NOTES)
	_warn.bus = bus_name
	_warn.finished.connect(_again)
	add_child(_warn)
	_caution = AudioStreamPlayer.new()
	_caution.stream = tone(CAUTION_NOTES)
	_caution.bus = bus_name
	add_child(_caution)
	Props.set_v("systems/cas/warning_unacked", false)
	Props.set_v("systems/cas/chimes", 0)


func _physics_process(dt: float) -> void:
	if _tick.step(dt) > 0.0:
		update()


## One pass: new cautions chime once, unacknowledged warnings keep the warning chime going.
func update() -> void:
	var powered := not Props.has("systems/electrical/avionics_powered") or Props.get_b("systems/electrical/avionics_powered")
	if powered:
		G1000Alerts.collect(_alerts)
	else:
		_alerts.clear()
	var now := {}
	var new_caution := false
	for a in _alerts:
		now[a[0]] = int(a[1])
		if int(a[1]) == 1 and not _seen.has(a[0]):
			new_caution = true
	for k in _acked.keys():
		if not now.has(k):
			_acked.erase(k)
	if Props.get_b("controls/ewd/master_ack"):
		Props.set_v("controls/ewd/master_ack", false)
		for k in now:
			if now[k] == 2:
				_acked[k] = true
	var unacked := false
	for k in now:
		if now[k] == 2 and not _acked.has(k):
			unacked = true
	_seen = now
	if unacked and not _warn.playing:
		_warn.play()
		_chimes += 1
	elif not unacked and _warn.playing:
		_warn.stop()
	if new_caution and not unacked:
		_caution.play()
		_chimes += 1
	Props.set_v("systems/cas/warning_unacked", unacked)
	Props.set_v("systems/cas/chimes", _chimes)


func _again() -> void:
	if Props.get_b("systems/cas/warning_unacked"):
		_warn.play()


## 16-bit mono tone from [Hz, s] notes; a 0 Hz note is a rest. Short ramps keep it free of clicks.
static func tone(notes: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	for n in notes:
		var f := float(n[0])
		var d := float(n[1])
		for k in int(RATE * d):
			var t := float(k) / RATE
			var env := minf(1.0, minf(t / 0.01, (d - t) / 0.03))
			var s := 0.0 if f <= 0.0 else sin(TAU * f * t) * 0.8 + sin(TAU * f * 2.0 * t) * 0.2
			var v := int(clampf(s * env * GAIN, -1.0, 1.0) * 32767.0)
			data.append(v & 0xFF)
			data.append((v >> 8) & 0xFF)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
