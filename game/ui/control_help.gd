class_name ControlHelp
extends RefCounted
## The rows of the F1 key-help card (ui/hud.gd): the flight controls the aircraft offers
## (aircraft_controls.gd), with the keys as currently bound (core/key_bindings.gd), then the fixed hotkeys.
## A row is [keys text, what]; the card lays them out two per line.

## [group ("" = every aircraft), actions whose first key is shown, separator, what].
const FLIGHT := [
	["", ["pitch_down", "pitch_up", "roll_left", "roll_right"], " ", "pitch / roll"],
	["", ["yaw_left", "yaw_right"], " / ", "rudder"],
	["throttle", ["throttle_up", "throttle_down"], " / ", "throttle"],
	["thrust_levers", ["throttle_1_up", "throttle_1_down", "throttle_2_up", "throttle_2_down"], " ", "thrust lever 1 up dn · 2 up dn"],
	["thrust_levers", ["throttle_detent_up", "throttle_detent_down"], " / ", "thrust lever detents"],
	["reverse", ["reverse"], "", "thrust reverse (hold)"],
	["mixture", ["mixture_lean", "mixture_rich"], " / ", "mixture"],
	["trim", ["trim_down", "trim_up"], " / ", "trim"],
	["rudder_trim", ["rudder_trim_left", "rudder_trim_right"], " / ", "rudder trim"],
	["aileron_trim", ["aileron_trim_left", "aileron_trim_right"], " / ", "aileron trim"],
	["tiller", ["tiller_left", "tiller_right"], " / ", "tiller", "axis"],
	["tiller", ["pedal_disc"], "", "pedals disconnect (hold)"],
	["flaps", ["flaps_up", "flaps_down"], " / ", "flaps"],
	["speedbrake", ["speedbrake_in", "speedbrake_out"], " / ", "speedbrake in / out"],
	["speedbrake", ["spoilers_arm"], "", "ground spoilers arm"],
	["gear", ["gear_toggle"], "", "landing gear"],
	["brakes", ["brakes", "brake_left", "brake_right"], " · ", "brakes"],
	["parking_brake", ["parking_brake"], "", "parking brake"],
	["autobrake", ["autobrake_next"], "", "autobrake"],
	["magnetos", ["magnetos_next"], "", "magnetos"],
	["starter", ["starter"], "", "starter"],
	# turboprop (C208B): the switches have no default key; unbound they are listed with the J panel that sets them
	["prop_lever", ["prop_lever_up", "prop_lever_down"], " / ", "propeller lever (fully down: FEATHER)"],
	["condition", ["condition_up", "condition_down"], " / ", "condition lever CUTOFF · LOW IDLE · HIGH IDLE"],
	["turboprop_start", ["starter_motor", "ignition"], " · ", "starter MOTOR (hold) · ignition ON", "J: controls"],
	["turboprop_fuel", ["firewall_shutoff", "fuel_tank_left", "fuel_tank_right"], " ", "fuel firewall shutoff · tank valves L R", "J: controls"],
	["inertial_separator", ["inertial_separator"], "", "inertial separator BYPASS", "J: controls"],
	["breakers", ["breakers_in"], "", "push all circuit breakers in", "J: controls"],
	["cabin_heat", ["cabin_heat"], "", "cabin bleed heat", "J: controls"],
	["standby_alt", ["standby_alt"], "", "standby alternator", "J: controls"],
	["cas", ["master_warn"], "", "acknowledge warnings / cautions (silences the chime)"],
	["engine_master", ["engine_master_1", "engine_master_2"], " / ", "engine 1 / 2 master"],
	["engine_mode", ["engine_mode_next"], "", "engine mode"],
	["apu", ["apu_master", "apu_start"], " · ", "APU master · start"],
	["anti_ice", ["anti_ice_wing", "anti_ice_eng_1", "anti_ice_eng_2"], " · ", "anti-ice: wing · eng 1 · eng 2"],
	["elec", ["elec_bat1", "elec_bat2", "elec_gen1", "elec_gen2", "elec_apu_gen", "elec_ext_pwr"], " ", "BAT 1 BAT 2 GEN 1 GEN 2 APU GEN EXT PWR"],
	["hyd", ["hyd_green_edp", "hyd_yellow_edp", "hyd_blue_epump", "hyd_yellow_epump", "hyd_ptu"], " ", "hydraulic pumps: green, yellow, blue, yellow elec, PTU"],
	["fuel_pumps", ["fuel_pump_left", "fuel_pump_centre", "fuel_pump_right", "fuel_crossfeed"], " ", "fuel pumps L C R, crossfeed"],
	["bleed", ["bleed_eng1", "bleed_eng2", "bleed_apu", "pack1", "pack2"], " ", "bleed: eng 1, eng 2, APU, pack 1, pack 2"],
	["signs", ["seatbelt_signs", "no_smoking_signs"], " · ", "seat belt · no smoking signs"],
	["fcu", ["fcu_ap1", "fcu_ap2", "fcu_athr", "fcu_loc", "fcu_appr"], " ", "AP1 AP2 A/THR LOC APPR"],
	["fcu", ["fcu_ap_disc", "fcu_athr_disc"], " / ", "AP disconnect (sidestick button) / A/THR disconnect (levers)"],
	["fcu", ["fcu_spd_down", "fcu_spd_up"], " / ", "FCU speed"],
	["fcu", ["fcu_hdg_left", "fcu_hdg_right"], " / ", "FCU heading"],
	["fcu", ["fcu_alt_down", "fcu_alt_up"], " / ", "FCU altitude"],
	["fcu", ["fcu_vs_down", "fcu_vs_up"], " / ", "FCU vertical speed (preset)"],
	["fcu", ["fcu_vs_pull", "fcu_vs_push"], " / ", "V/S knob pull (fly it) / push (level off)"],
	["fcu", ["fcu_spd_pull", "fcu_spd_push"], " / ", "speed knob pull (selected) / push (managed)"],
	["fcu", ["fcu_hdg_pull", "fcu_hdg_push"], " / ", "heading knob pull (selected) / push (NAV)"],
	["fcu", ["fcu_alt_pull", "fcu_alt_push"], " / ", "altitude knob pull (open climb) / push (managed)"],
	["", ["mouse_yoke"], "", "mouse yoke"],
	["", ["master", "avionics"], " · ", "master · avionics"],
	["fuel_selector", ["fuel_selector"], "", "fuel selector"],
	["fuel_shutoff", ["fuel_shutoff"], "", "fuel shutoff"],
	["", ["beacon", "nav_lights", "strobes", "landing_light", "taxi_light"], " ", "beacon nav strobe land taxi"],
	["ext_lights", ["takeoff_light", "turnoff_lights", "wing_lights", "logo_lights"], " ", "take-off rwy turn-off wing logo lights"],
	["", ["pitot_heat"], "", "pitot heat"],
	# ground operations (ControlActions.GROUND)
	["", ["taxi_route", "pushback"], " · ", "taxi route · pushback"],
	["", ["jetway_toggle", "door_toggle", "ground_crew_toggle"], " · ", "jet bridge · door L1 · ground vehicles"],
	["doors", ["passenger_doors_all", "cargo_doors_all"], " · ", "all passenger doors · all cargo doors (each door: Controls page)"],
	["", ["time_slower", "time_faster", "time_normal"], " ", "fast time: slower · faster · back to 1×"],
	["", ["map_edit_route"], "", "edit route on the N map"],
]
const FIXED := [
	["C · 1–8", "views"], ["Tab", "panel layout"], ["N", "map"], ["`", "radio / ATC"],
	["F2", "checklists"], ["F9 · F10", "failures · settings"],
	["R · F8", "replay · record"], ["F11", "quick-save"], ["J", "controls"], ["H", "flight-data bar"],
	["Esc", "pause menu"], ["L · Shift+L", "panel lights + / −"], ["F1", "this help"],
	["Ctrl+click", "zoom on cockpit item"], ["wheel", "zoom to cursor (turns a cockpit knob under it)"], ["K", "training callouts on / off"],
	["drag · wheel", "outside views: orbit · distance (double-click or V resets)"],
	["Backspace", "dismiss taxi message"],
]


static func rows(ctl: AircraftControls, table: Dictionary) -> Array:
	var out := []
	for r in FLIGHT:
		if r[0] != "" and not ctl.has_group(r[0]):
			continue
		var parts := []
		for a in r[1]:
			var slots: Array = table.get(a, [])
			if not slots.is_empty():
				parts.append(KeyBindings.describe(slots[0]))
		if parts.is_empty():
			if r.size() > 4:  # a control with no key yet (the tiller): the joystick axis is the binding
				out.append([str(r[4]), r[3]])
			continue
		out.append([str(r[2]).join(parts), r[3]])
	return out + FIXED
