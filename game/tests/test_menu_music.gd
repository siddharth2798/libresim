extends Node
## The music of the opening screens and the loading film (ui/menu_music.gd): one player that carries on from the menu into the
## loading, fades out as the flight begins and comes back when asked, a seamless loop on its own bus with its own slider.


func teardown() -> void:
	MenuMusic.in_tests = false
	var m := MenuMusic.current()
	if m != null:
		m.free()


func _start() -> MenuMusic:
	AudioSettings.ensure_buses()
	MenuMusic.in_tests = true
	MenuMusic.play_in(get_tree())
	return MenuMusic.current()


func test_one_player_from_the_menu_into_the_loading() -> String:
	var m := _start()
	if m == null:
		return "the start screen asks for the music and gets a player"
	MenuMusic.play_in(get_tree())
	if MenuMusic.current() != m:
		return "the loading veil asks again: the same player goes on, it does not start over"
	if m.process_mode != Node.PROCESS_MODE_ALWAYS or not m.autoplay or m.volume_db > -40.0:
		return "it plays through a paused tree and begins silent, to fade in"
	return ""


func test_it_fades_out_for_the_flight_and_can_come_back() -> String:
	var m := _start()
	if not m.is_inside_tree():
		get_tree().root.add_child(m)  # play_in adds it at the end of the frame, and a test has none
	m._fade.custom_step(10.0)
	if absf(m.volume_db) > 0.01:
		return "faded in to its own level: %.1f dB" % m.volume_db
	MenuMusic.fade_away()
	m._fade.custom_step(MenuMusic.FADE_OUT * 0.5)
	if m.volume_db > -1.0 or m.volume_db < MenuMusic.SILENT + 1.0 or MenuMusic.current() != m:
		return "half way through the fade-out it is quieter and still there: %.1f dB" % m.volume_db
	MenuMusic.play_in(get_tree())
	m._fade.custom_step(10.0)
	if MenuMusic.current() != m or absf(m.volume_db) > 0.01:
		return "asked for during the fade-out: the same player comes back up"
	MenuMusic.fade_away()
	m._fade.custom_step(10.0)
	return "" if MenuMusic.current() == null else "faded out: the player goes"


func test_a_quiet_loop_on_its_own_slider() -> String:
	var s := load(MenuMusic.PATH) as AudioStreamOggVorbis
	if s == null or not s.loop or absf(s.get_length() - 96.0) > 0.2:
		return "the music is a 96 s loop"
	if FileAccess.file_exists(MenuMusic.PATH) and FileAccess.get_file_as_bytes(MenuMusic.PATH).size() > 2500000:
		return "the file stays small"
	if not MenuMusic.BUS in AudioSettings.BUSES or MenuMusic.BUS in AudioSettings.GAME or not AudioSettings.LABELS.has(MenuMusic.BUS):
		return "its own slider in Options, Sound; the loading screen's hold on the game's sound leaves it playing"
	return ""
