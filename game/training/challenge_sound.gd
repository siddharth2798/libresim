class_name ChallengeSound
extends RefCounted
## The chime of a finished challenge: a cymbal swell into a crash (4.8 s, training/sounds/challenge_complete.ogg, made by
## tools/sound/make_challenge_chime.py), played once when the result card appears with a score, on the UI bus (the player's UI volume
## and mute apply). A crash or a gear failure has no card with a score and no chime. The file is requested in the background when
## a challenge starts (preload_async), so nothing reads it when the flight ends; the player frees itself when the sound ends.

const PATH := "res://training/sounds/challenge_complete.ogg"
const BUS := "UI"
const NODE := "ChallengeChime"


static func preload_async() -> void:
	if ResourceLoader.exists(PATH):
		ResourceLoader.load_threaded_request(PATH)


static func stream() -> AudioStream:
	if not ResourceLoader.exists(PATH):
		return null
	if ResourceLoader.load_threaded_get_status(PATH) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return ResourceLoader.load_threaded_get(PATH) as AudioStream
	return load(PATH) as AudioStream


## Play the chime under `owner`; null when the file is missing. Playing again replaces the one still sounding.
static func play(owner: Node) -> AudioStreamPlayer:
	stop(owner)
	var s := stream()
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.name = NODE
	p.stream = s
	p.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"
	p.finished.connect(p.queue_free)
	owner.add_child(p)
	p.play()
	return p


## Cut the chime short (Try again while it is still sounding).
static func stop(owner: Node) -> void:
	var p := owner.get_node_or_null(NODE)
	if p != null:
		owner.remove_child(p)
		p.queue_free()
