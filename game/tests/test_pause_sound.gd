extends Node
## Sound options on the pause screen (ui/pause_menu.gd, core/audio_settings.gd): a changed slider or Mute is heard for a
## moment although the pause holds every game bus silent, and the sliders follow loudness. Split from test_pause_screen.gd.

const Pause := preload("res://ui/pause_menu.gd")


class StubFdm extends Node:
	var paused := false
	var replaying := false


class StubFlight extends Node:
	var fdm_node := StubFdm.new()
	var _apt := "VAJJ"
	var resets := 0

	func _reset() -> void:
		resets += 1


func _make() -> Control:
	var f := StubFlight.new()
	f.add_child(f.fdm_node)
	add_child(f)
	var p := Control.new()
	p.set_script(Pause)
	p.set("flight", f)
	f.add_child(p)
	return p


func teardown() -> void:
	AudioSettings.hold_game(false)


## Sound options while paused: a slider or Mute is heard at once for a moment (the hold used to swallow it, so a change
## sounded like nothing), then the hold returns; the slider is an audio taper (50 % = -12 dB; it used to be -6 dB).
func test_pause_sound_change_is_heard_then_held_again() -> String:
	AudioSettings.volume("Master")
	var saved := [AudioSettings._vol.duplicate(), AudioSettings._mute.duplicate()]
	for b in AudioSettings.BUSES:
		AudioSettings._vol[b] = 1.0
		AudioSettings._mute[b] = false
	var p := _make()
	p.open()
	var eng := AudioServer.get_bus_index("Engine")
	var env := AudioServer.get_bus_index("Environment")
	var err := ""
	AudioSettings.set_volume("Engine", 0.5)
	if AudioServer.is_bus_mute(eng) or AudioServer.is_bus_mute(env) == false:
		err = "the moved Engine slider should be heard on the pause screen, the other buses stay held"
	elif absf(AudioServer.get_bus_volume_db(eng) + 12.04) > 0.1:
		err = "50 %% should be -12 dB (audio taper), got %.2f dB" % AudioServer.get_bus_volume_db(eng)
	AudioSettings._preview["Engine"] = 0  # the preview time is over
	AudioSettings.apply()
	if err == "" and not AudioServer.is_bus_mute(eng):
		err = "after the preview the pause hold should silence the engine again"
	AudioSettings.set_muted("Master", false)
	if err == "" and (AudioServer.is_bus_mute(eng) or AudioServer.is_bus_mute(env)):
		err = "a Master change previews every game bus"
	AudioSettings.set_muted("Engine", true)
	if err == "" and not AudioServer.is_bus_mute(eng):
		err = "a muted bus stays muted in the preview"
	p.close()
	if err == "" and (not AudioServer.is_bus_mute(eng) or AudioServer.is_bus_mute(env)):
		err = "after resume: Engine muted as set, Environment playing"
	p.get_parent().free()
	AudioSettings._vol = saved[0]
	AudioSettings._mute = saved[1]
	AudioSettings.apply()
	return err
