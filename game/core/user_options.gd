class_name UserOptions
extends RefCounted
## General user preferences in user://options.cfg (start-screen Options page).
## Units are only stored for now; instruments and HUD still show ft / kt / inHg.

const CFG := "user://options.cfg"
const DEFAULTS := {
	"alt_unit": "ft",  # ft | m
	"speed_unit": "kt",  # kt | km/h
	"pressure_unit": "inHg",  # inHg | hPa
	"hud_at_start": true,  # before UI plan C: the bar at start; only read to carry "off" over to flight_data_style
	"flight_data_style": "Pill",  # in flight: Pill (ui/data_pill.gd) | Strip (the full bar, ui/hud.gd) | Off; H cycles them
	"coaching_style": "Subtitles",  # lessons: Subtitles (one line, step dots, side cues) | Card (the full lesson card); F4 shows the card
	"reduce_motion": false,  # menus: no fades or slides (ui/motion.gd)
	"seen_hud_tip": false,  # the one-time note that the flight data is now a pill
	"ui_scale": "Auto",  # Auto | 100% | 125% | 150% | 200% (core/ui_scale.gd)
	"keyboard_mode": "spring",  # spring: yoke keys re-centre on release | sticky: stay put (FlightGear)
	"control_smoothing": "light",  # low-pass on pilot inputs before the FDM (fdm_node.gd)
	"auto_coordination": false,  # rudder follows aileron (for keyboard / no-pedal pilots)
	"callouts": false,  # optional training callouts (ui/callouts.gd), K toggles in flight
	"callouts_voice": false,  # say them with the OS text-to-speech voice, if the system has one
	"cockpit_voice": true,  # the A320's own callouts (heights, RETARD, TERRAIN ...) in the system voice; off = tones (common/gpws_player.gd)
	"start_mode": "flight",  # last start-screen choice: flight | training (focused next time)
	"callsign": "VT-FSM",  # radio call sign (atc/atc_speech.gd validates it; Session.setup.callsign overrides)
	"radio_assist": true,  # radio assist: calls tune COM1 by themselves and the next call is suggested (atc/atc_assist.gd)
	"ai_traffic": true,  # light aircraft in the circuit of the airport you are at (world/traffic/circuit_traffic.gd): 1 on Low .. 4 on Ultra
	"ils_autotune": false,  # tune the ILS radio to the ILS being flown on aircraft without an FMGC (the A320 always does; avionics/ils_autotune.gd)
	"checklist_x": -1.0,  # checklist window (ui/checklist_window.gd): position as fractions of the free screen space,
	"checklist_y": -1.0,  # -1 = never moved: docked right-centre, clear of the instrument panel
	"checklist_w": 0.0,  # size in UI units, 0 = default
	"checklist_h": 0.0,
	"checklist_opacity": 0.9,  # background opacity (text stays opaque)
	"checklist_collapsed": false,
	"atc_voice": false,  # say ATC transmissions with the OS text-to-speech voice (atc/atc_voice.gd)
	# post effects (core/post_fx.gd; each also needs a high enough preset / the right renderer: core/post_fx_rules.gd)
	"bloom": true,  # Environment glow (never on Low)
	"motion_blur": true,  # High+, Forward+ only
	"sun_shafts": true,  # Medium+
	"sharpen": true,  # High+, only with TAA or a render scale != 1
	"color_grading": true,  # time-of-day / weather grade, all presets
	"heat_shimmer": true,  # High+
	"lens_drops": false,  # Medium+, outside views only: raindrops on the camera lens. Opt-in (was "lens_rain", on: too distracting)
	"lens_effects": false,  # vignette + chromatic aberration + film grain
	"depth_of_field": false,  # replay and free camera only
	"captain_pack": "",  # offer of the Thrustmaster Captain Pack profile (core/captain_detect.gd): "" ask | "applied" | "declined"
	"volumetric_fog": true,  # High+, Forward+ only: shafts, rain curtains, mist (world/volumetric_fog.gd)
	"edge_smoothing": "Auto",  # screen-space AA when neither TAA nor FSR2 runs (core/screen_aa.gd); Auto = the preset's (SMAA)
	"aircraft_textures": "Auto",  # airliner paint: size of the pictures; Auto = the preset's (aircraft/common/paint_hd.gd)
	"aircraft_detail": "Normal",  # airliner paint: gloss differences and rivets (aircraft/common/finish_detail.gd)
	"aircraft_wear": "Light",  # airliner paint: dirt, soot and worn edges
	"internet": "",  # "Let libresim use the internet?" (core/internet.gd): "" not asked yet | "on" | "off"
	"update_check": true,  # with internet on: look for a new version once a day (core/update/updates.gd)
	"flight_log": true,  # write a compact log of each flight to user://flightlogs (core/flight_logger.gd); --no-flightlog turns it off for a run
}
const CHOICES := {
	"alt_unit": ["ft", "m"],
	"speed_unit": ["kt", "km/h"],
	"pressure_unit": ["inHg", "hPa"],
	"keyboard_mode": ["spring", "sticky"],
	"control_smoothing": ["off", "light", "strong"],
	"ui_scale": ["Auto", "100%", "125%", "150%", "200%"],
	"edge_smoothing": ["Auto", "SMAA", "FXAA", "Off"],
	"aircraft_textures": ["Auto", "Standard", "High", "8K"],
	"aircraft_detail": ["Off", "Subtle", "Normal", "Strong"],
	"aircraft_wear": ["Clean", "Light", "Used", "Heavy"],
	"flight_data_style": ["Pill", "Strip", "Off"],
	"coaching_style": ["Subtitles", "Card"],
}

static var _v := {}


static func get_v(key: String) -> Variant:
	if _v.is_empty():
		var cf := ConfigFile.new()
		_v = read(cf if cf.load(CFG) == OK else null)
	return _v.get(key, DEFAULTS.get(key))


## The options in a loaded options.cfg (null = none saved): a key the file does not have (a file from an older
## version) gets its default.
static func read(cf: ConfigFile) -> Dictionary:
	var out := DEFAULTS.duplicate()
	if cf:
		for k in DEFAULTS:
			out[k] = cf.get_value("options", k, DEFAULTS[k])
		# UI plan C: a player who had turned the bar off at start keeps no flight data (a choice is never overridden)
		if not cf.has_section_key("options", "flight_data_style") and cf.get_value("options", "hud_at_start", true) == false:
			out.flight_data_style = "Off"
	return out


static func set_v(key: String, value: Variant) -> void:
	get_v(key)
	_v[key] = value
	if not Session.interactive():  # kept in memory for this run only
		return
	var cf := ConfigFile.new()
	for k in _v:
		cf.set_value("options", k, _v[k])
	cf.save(CFG)
