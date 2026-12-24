class_name MenuMusic
extends AudioStreamPlayer
## The quiet music of the opening screens and the loading film (ui/sounds/menu_music.ogg, a seamless 96 s loop made by
## tools/sound/make_menu_music.py), on its own bus "Music" (Options, Sound). One player on the window root, so it plays on through
## the scene change from the menu to the flight: the start screen, the scenery screen and the loading veil call play_in(), and
## the flight calls fade_away() as the film lifts, when the engine and the wind come up under its fade. A missing file is silent.
## Asking again while it plays changes nothing; asking during the fade-out brings it back up from where it is.

const PATH := "res://ui/sounds/menu_music.ogg"
const BUS := "Music"
const NODE := "MenuMusic"
const FADE_IN := 3.0  # s
const FADE_OUT := 2.5
const SILENT := -50.0  # dB

static var in_tests := false  # a headless run has nobody listening: no player, unless a test wants one

static var _one: MenuMusic  # the player, also in the moment before it is in the tree

var _fade: Tween


static func current() -> MenuMusic:
	return _one if is_instance_valid(_one) and not _one.is_queued_for_deletion() else null


static func play_in(tree: SceneTree) -> void:
	if tree == null or (DisplayServer.get_name() == "headless" and not in_tests) or not ResourceLoader.exists(PATH):
		return
	var m := current()
	if m == null:
		m = MenuMusic.new()
		_one = m
		m.name = NODE
		m.stream = load(PATH) as AudioStream
		m.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"
		m.volume_db = SILENT
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.autoplay = true
		m.ready.connect(m._to.bind(0.0, FADE_IN))
		_enter.call_deferred(tree)  # the root may still be setting up its children and refuse one now
	elif m.is_inside_tree():
		m._to(0.0, FADE_IN)


static func _enter(tree: SceneTree) -> void:
	var m := current()
	if m != null and m.get_parent() == null:
		tree.root.add_child(m)


## Fade out and go.
static func fade_away() -> void:
	var m := current()
	if m != null and m.is_inside_tree():
		m._to(SILENT, FADE_OUT)
		m._fade.tween_callback(m.queue_free)


func _to(db: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# even to the ear: gain moves in a curve, so the start of the fade-in and the end of the fade-out are not cut off
	_fade.tween_property(self, "volume_db", db, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if db > volume_db else Tween.EASE_IN)
