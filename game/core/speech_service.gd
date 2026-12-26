class_name SpeechService
extends RefCounted
## The one door to the OS text-to-speech, shared by the training callouts (ui/callouts.gd) and the ATC voice (atc/atc_voice.gd).
## Nothing runs at start-up: the engine's TTS is only touched after request() or speak(), used only when a voice option
## (`callouts_voice`, `atc_voice`) is on. The probe runs once and is cached:
##   Linux/BSD: libspeechd must exist, then a warm-up call starts the speech-dispatcher connection; about WARMUP_MS later the
##     English voices are listed. Until then speak() is silent (the first line or two may be dropped).
##   Windows / macOS / web: voices are listed at once.
## No voice found -> status NONE: speak() does nothing, options stay saved, one line is printed (once). See SpeechBackend.

enum Status { UNKNOWN, PENDING, READY, NONE }
enum Kind { CALLOUT, CONTROLLER, PILOT }

const WARMUP_MS := 600
const MISSING_NOTE := "No system text-to-speech voice found, so voice stays silent (the setting is kept). On Linux install speech-dispatcher with a voice such as espeak-ng (%s), then restart the game."
## How each family of distributions installs it, by the ID and ID_LIKE of /etc/os-release. Fedora has the espeak-ng voice in a package of its own.
const INSTALL := {"fedora": "sudo dnf install speech-dispatcher speech-dispatcher-espeak-ng", "arch": "sudo pacman -S speech-dispatcher espeak-ng",
	"debian": "sudo apt install speech-dispatcher espeak-ng"}

static var backend: SpeechBackend = null
static var _status := Status.UNKNOWN
static var _t0 := 0
static var _voices: Array = []
static var _logged := false
static var _hush := false  # pause screen: drop the line in progress and don't start another


## Forget the cached probe (tests). A fake backend can be passed in.
static func reset(fake: SpeechBackend = null) -> void:
	backend = fake
	_status = Status.UNKNOWN
	_t0 = 0
	_voices = []
	_logged = false
	_hush = false


static func _be() -> SpeechBackend:
	if backend == null:
		backend = SpeechBackend.new()
	return backend


## Start the one-time probe (does nothing if it already ran). Call it only when a voice option is on.
static func request() -> void:
	if _status != Status.UNKNOWN:
		return
	var be := _be()
	if not be.has_tts():
		_give_up("this build has no text-to-speech on this platform")
	elif not be.needs_warmup():
		_load()
	elif not be.lib_present():
		_give_up("libspeechd is not installed")
	else:
		be.touch()
		_t0 = be.now_ms()
		_status = Status.PENDING


## Probe state; finishes a pending probe once the warm-up time has passed. Never starts one.
static func status() -> Status:
	if _status == Status.PENDING and _be().now_ms() - _t0 >= WARMUP_MS:
		_be().touch()  # waits for the connection if it is still being made
		_load()
	return _status


static func available() -> bool:
	return status() == Status.READY


## One calm line for the Options page when voice cannot work ("" otherwise).
static func note() -> String:
	return missing_note(_be().os_release()) if status() == Status.NONE else ""


## The line with the command of this distribution, from the text of its /etc/os-release (Debian's where it is not known).
static func missing_note(os_release: String) -> String:
	for line in os_release.split("\n"):
		if line.begins_with("ID=") or line.begins_with("ID_LIKE="):
			for id in line.get_slice("=", 1).replace("\"", "").strip_edges().split(" ", false):
				if INSTALL.has(id):
					return MISSING_NOTE % INSTALL[id]
	return MISSING_NOTE % INSTALL.debian


## The system voice id for a kind of speaker: callouts and the controller use the first English
## voice, the pilot the second when there is one.
static func voice_for(kind: Kind) -> String:
	if _voices.is_empty():
		return ""
	return str(_voices[1]) if kind == Kind.PILOT and _voices.size() > 1 else str(_voices[0])


## The first installed voice whose id contains one of `prefer` (lower case, the best first), or "".
static func pick(prefer: Array) -> String:
	for want in prefer:
		for v in _voices:
			if str(v).to_lower().contains(str(want)):
				return str(v)
	return ""


## Say a line. Silent when no voice is ready (also during the first moments of the warm-up), and while hushed.
## tone: pitch; gain: loudness, 1.0 = the usual level (it never passes 100); prefer: voices to look for first (pick()).
static func speak(text: String, kind := Kind.CALLOUT, interrupt := false, rate := 1.05, tone := 1.0, gain := 1.0, prefer: Array = []) -> void:
	if text == "" or _hush:
		return
	request()
	if not available():
		return
	var pitch := 0.88 if kind == Kind.PILOT and _voices.size() < 2 else 1.0  # same voice: pilot a little lower
	var be := _be()
	be.volume = mini(roundi(AudioSettings.speech_volume(bus_for(kind)) * gain), 100)  # the OS voice bypasses the audio buses: follow the sliders here
	if be.volume <= 0:
		return  # muted or turned right down
	var voice := pick(prefer)
	be.say(text, voice if voice != "" else voice_for(kind), pitch * tone, rate, interrupt)


## The Sound options slider a kind of speaker follows: the controller and the pilot are the radio, callouts the cockpit.
static func bus_for(kind: Kind) -> String:
	return "Cockpit" if kind == Kind.CALLOUT else "Radio"


## The pause screen: stop a line already speaking, and ignore new ones until it lifts.
static func hush(on: bool) -> void:
	_hush = on
	if on and _status == Status.READY:
		_be().stop()


static func _load() -> void:
	_voices = _be().voices()
	if _voices.is_empty():
		_give_up("the system has no English voice")
	else:
		_status = Status.READY


static func _give_up(why: String) -> void:
	_status = Status.NONE
	if not _logged:
		_logged = true
		print("libresim: voice is on but there is no usable system text-to-speech (%s)." % why)
