extends Node
## Headless test runner (a scene, so autoloads such as Props exist):
##   godot --headless --audio-driver Dummy --path game res://tests/run_tests.tscn [-- --only=<prefix>] [--leaks]
## This one process is the reference run; tests/parallel/run_parallel.gd (tools/test_all.sh) spreads the same suites over
## several of these processes, using the job options: --suite=<substring>[,...], --file=<exact suite path>[,...],
## --test=<exact name>, --parts=k/n (a test declared test_x(part := 0, parts := 1) checks only its share k of n and
## prints "part k/n covered A of B <cases>, C of D <checked>"; run alone it gets 0/1, the whole set), --skip-parted
## (leave those tests to their own jobs), --list (print every suite and test, run nothing) and --mark (print
## SUITE <path> before a suite's lines, SUITE_END <path> <ms> after them).
## --props-misses turns Props strict mode on for the run and lists the paths that were read while unset (core/props.gd).
## --leaks lists the tests that leave orphan nodes or objects behind (they show up as "resources
## still in use at exit" and fail the e2e sweep's "no script errors" check). A test that adds objects
## is run a second time and only reported when it adds them again: the first run also pays for
## one-time loads and static caches (scenes, themes, noise, AircraftDef), which are no leak.
## A suite may define teardown(), called after every test (frees the nodes the test built).
## After the last test the runner frees its children (the suites that are nodes) and what the tests put on the root,
## then lists every node the run built that nothing will free (not in the tree, not queued for deletion) and fails the
## run on it (leak_check): such a node, with its meshes and materials, is reported as leaked at exit.
## The tests run one call after _ready: in _ready the window root is still adding the runner and refuses add_child,
## so code under test that puts a node on the root (BusyOverlay.cover, the restart prompt) would leave it orphaned.
## Each test_* method returns "" on success or a failure message (returning nothing, which is what a script error does, fails).
## Test suites: tests/test_core.gd (M2), tests/test_fdm_cards.gd (M3 POH test cards).

const SUITES := ["res://tests/test_core.gd", "res://tests/test_sim_rate.gd", "res://tests/test_sim_rate_button.gd", "res://tests/test_sim_rate_descent.gd", "res://tests/test_fdm_cards.gd", "res://tests/test_flight.gd", "res://tests/test_instruments.gd", "res://tests/test_systems.gd", "res://tests/test_landing.gd", "res://tests/test_damage_limits.gd", "res://tests/test_nav.gd", "res://tests/test_mag_field.gd", "res://tests/test_failures.gd", "res://tests/test_input.gd", "res://tests/test_weight_balance.gd", "res://tests/test_situation.gd", "res://tests/test_replay.gd", "res://tests/test_replay_generic.gd", "res://tests/test_situation_systems.gd", "res://tests/test_terrain_regions.gd", "res://tests/test_airport_lights.gd", "res://tests/test_approach_lights.gd", "res://tests/test_weather_visuals.gd", "res://tests/test_cloud_weather.gd", "res://tests/test_cloud_storms.gd", "res://tests/test_aircraft_lights.gd", "res://tests/test_aircraft_light_placement.gd", "res://tests/test_aircraft_exterior_render.gd", "res://tests/test_touchdown_fx.gd", "res://tests/test_callouts.gd", "res://tests/test_training.gd", "res://tests/test_menu.gd", "res://tests/test_menu_order.gd", "res://tests/test_aircraft_previews.gd", "res://tests/test_atc.gd", "res://tests/test_atc_flow.gd", "res://tests/test_atc_rules.gd", "res://tests/test_atc_session.gd", "res://tests/test_atc_assist.gd", "res://tests/test_atc_radio_ui.gd", "res://tests/test_atc_airline.gd", "res://tests/test_atc_field.gd", "res://tests/test_atc_emergency.gd", "res://tests/test_atc_trouble.gd", "res://tests/test_traffic.gd", "res://tests/test_traffic_node.gd", "res://tests/test_atc_traffic.gd", "res://tests/test_obstacles.gd", "res://tests/test_speech.gd", "res://tests/test_speech_note.gd", "res://tests/test_engine_start.gd", "res://tests/test_engine_power.gd", "res://tests/test_altimetry.gd","res://tests/test_fdm_handsoff.gd", "res://tests/test_airport_ops_stands.gd", "res://tests/test_attribution.gd", "res://tests/test_apron_flat.gd", "res://tests/test_ui_scale.gd", "res://tests/test_graphics_presets.gd", "res://tests/test_worldcover.gd", "res://tests/test_pause_screen.gd", "res://tests/test_pause_sound.gd", "res://tests/test_rain_outside.gd","res://tests/test_atmosphere.gd", "res://tests/test_auto_exposure.gd", "res://tests/test_dawn_light.gd","res://tests/test_trees_buildings.gd", "res://tests/test_tree_look.gd", "res://tests/test_tree_clear.gd","res://tests/test_ground_cover.gd", "res://tests/test_map.gd", "res://tests/test_mini_map.gd", "res://tests/test_screen_layout.gd", "res://tests/test_panel_layouts.gd", "res://tests/test_text_over_panels.gd", "res://tests/test_taxi_banner.gd", "res://tests/test_checklist_window.gd", "res://tests/test_reflection_policy.gd", "res://tests/test_vehicles.gd", "res://tests/test_roads.gd", "res://tests/test_generic_aircraft.gd", "res://tests/test_registration.gd", "res://tests/test_ground_ops_aircraft.gd", "res://tests/test_pushback_pavement.gd", "res://tests/test_controls_data.gd", "res://tests/test_flight_restart.gd", "res://tests/test_fdm_a320.gd", "res://tests/test_a320_surfaces.gd", "res://tests/test_aileron_model.gd", "res://tests/test_fdm_a320_engine.gd", "res://tests/test_fdm_a320_stall.gd", "res://tests/test_fbw_a320.gd", "res://tests/test_fbw_a320_systems.gd", "res://tests/test_air_data_failures.gd", "res://tests/test_law_display.gd", "res://tests/test_displays.gd", "res://tests/test_audio_layers.gd", "res://tests/test_audio_aircraft.gd", "res://tests/test_audio_space.gd", "res://tests/test_world_sound.gd", "res://tests/test_airliner_cues.gd", "res://tests/test_ground_shadow.gd", "res://tests/test_game_quit.gd", "res://tests/test_gpws.gd", "res://tests/test_windshear.gd", "res://tests/test_callout_feed.gd", "res://tests/test_flight_plan.gd", "res://tests/test_autoflight.gd", "res://tests/test_airliner_systems.gd", "res://tests/test_airliner_rat.gd", "res://tests/test_airliner_fuel.gd", "res://tests/test_a320_integration.gd", "res://tests/test_cockpit_levers.gd", "res://tests/test_cockpit_pick.gd", "res://tests/test_camera_look.gd", "res://tests/test_cockpit_tip.gd", "res://tests/test_cockpit_controls_audit.gd", "res://tests/test_a320_overhead.gd", "res://tests/test_cockpit_precision.gd", "res://tests/test_a320_fcu_controls.gd", "res://tests/test_fcu_lamps.gd", "res://tests/test_fcu_windows.gd", "res://tests/test_checklists.gd", "res://tests/test_renderer_restart.gd", "res://tests/test_icing.gd", "res://tests/test_icing_protection.gd", "res://tests/test_icing_effects.gd", "res://tests/test_asi_calibration.gd", "res://tests/test_air_start_defaults.gd", "res://tests/test_jetway_dock.gd", "res://tests/test_jetway_terminal.gd", "res://tests/test_session_save_guard.gd", "res://tests/test_cloud_lighting.gd", "res://tests/test_cloud_temporal.gd", "res://tests/test_post_fx.gd", "res://tests/test_volumetric_fog.gd", "res://tests/test_ground_contact.gd", "res://tests/test_tyre_contact.gd", "res://tests/test_gear_slope.gd","res://tests/test_c172_exterior_parts.gd", "res://tests/test_exterior_normals.gd", "res://tests/test_ramp_service.gd", "res://tests/test_apron_lights.gd", "res://tests/test_apron_night.gd", "res://tests/test_horizon.gd", "res://tests/test_flyby_placement.gd", "res://tests/test_a320_engine_out.gd", "res://tests/test_terrain_detail.gd", "res://tests/test_terrain_one_ground.gd","res://tests/test_livery.gd", "res://tests/test_livery_struts.gd", "res://tests/test_paint_pipeline.gd", "res://tests/test_livery_session.gd", "res://tests/test_livery_builder.gd", "res://tests/test_livery_a320.gd", "res://tests/test_livery_mockup.gd", "res://tests/test_menu_theme.gd", "res://tests/test_scenic_theme.gd","res://tests/test_setup_checks.gd", "res://tests/test_fly_confirm.gd", "res://tests/test_wind_dial.gd", "res://tests/test_day_strip.gd", "res://tests/test_home_shortcuts.gd", "res://tests/test_home_screen.gd", "res://tests/test_setup_map.gd", "res://tests/test_fly_sentence.gd", "res://tests/test_scenic_flow.gd", "res://tests/test_map_tiles_shared.gd","res://tests/test_callsign.gd", "res://tests/test_airport_search.gd", "res://tests/test_stand_names.gd", "res://tests/test_airport_map.gd", "res://tests/test_menu_tabs.gd", "res://tests/test_segmented_switch.gd", "res://tests/test_failures_page.gd", "res://tests/test_recording_page.gd", "res://tests/test_training_page.gd", "res://tests/test_lesson_map_page.gd", "res://tests/test_sheet_frame.gd", "res://tests/test_result_card.gd", "res://tests/test_coaching.gd", "res://tests/test_controls_lesson.gd", "res://tests/test_controls_lesson_flow.gd", "res://tests/test_welcome.gd", "res://tests/test_pilot_flown.gd", "res://tests/test_first_lessons.gd", "res://tests/test_first_lessons_flown.gd","res://tests/test_loader_briefing.gd", "res://tests/test_control_style.gd","res://tests/test_saves_page.gd", "res://tests/test_font_glyphs.gd", "res://tests/test_controls_filter.gd", "res://tests/test_focus_order.gd", "res://tests/test_real_flight_start.gd", "res://tests/test_flow_reasons.gd", "res://tests/test_stand_display.gd", "res://tests/test_input_captain_pack.gd", "res://tests/test_input_captain_a320.gd", "res://tests/test_input_captain_switches.gd", "res://tests/test_captain_check.gd", "res://tests/test_captain_detect.gd", "res://tests/test_captain_offer.gd", "res://tests/test_captain_map.gd", "res://tests/test_captain_assign.gd", "res://tests/test_captain_map_panel.gd","res://tests/test_graphics_override.gd", "res://tests/test_material_finish.gd", "res://tests/test_fan_blur.gd", "res://tests/test_prop_disc.gd", "res://tests/test_c208_exterior.gd", "res://tests/test_c208_cockpit_look.gd", "res://tests/test_c208_handling.gd", "res://tests/test_control_tower.gd", "res://tests/test_live_map.gd", "res://tests/test_live_fetch.gd", "res://tests/test_live_weather_notice.gd", "res://tests/test_loader_film.gd", "res://tests/test_ramp_keys.gd", "res://tests/test_doors.gd", "res://tests/test_a320_model_fit.gd", "res://tests/test_a320_exterior_detail.gd", "res://tests/test_a320_finish_detail.gd", "res://tests/test_a320_textures.gd", "res://tests/test_live_physics.gd", "res://tests/test_live_field.gd","res://tests/test_weather_physics.gd", "res://tests/test_weather_hold.gd", "res://tests/test_weather_levels.gd", "res://tests/test_terrain_flow.gd", "res://tests/test_route_edit.gd", "res://tests/test_route_page.gd", "res://tests/test_route_builder.gd", "res://tests/test_route_setup.gd", "res://tests/test_runway_markings.gd", "res://tests/test_aip_runways.gd", "res://tests/test_aip_runway_data.gd", "res://tests/test_aip_lights.gd","res://tests/test_runway_shader.gd", "res://tests/test_touchdown_marks.gd", "res://tests/test_runways_nearby.gd", "res://tests/test_route_checks.gd", "res://tests/test_route_plans.gd", "res://tests/test_route_live.gd", "res://tests/test_route_live_ui.gd", "res://tests/test_screen_aa.gd", "res://tests/test_shader_baker.gd", "res://tests/test_hlod.gd", "res://tests/test_occlusion.gd", "res://tests/test_ground_fx.gd", "res://tests/test_perf_settings.gd", "res://tests/test_load_time.gd", "res://tests/test_terrain_helper_maps.gd", "res://tests/test_parallel_runner.gd", "res://tests/test_run_gate.gd", "res://tests/test_sky_params.gd", "res://tests/test_compat_renderer.gd", "res://tests/test_showcase_scenes.gd", "res://tests/test_map_edit_key.gd", "res://tests/test_pfd_ils.gd", "res://tests/test_pfd_speed_target.gd", "res://tests/test_ewd_rev.gd", "res://tests/test_route_live_plans.gd", "res://tests/test_fcu_vs_preset.gd", "res://tests/test_fcu_truth_table.gd", "res://tests/test_autothrust.gd", "res://tests/test_autothrust_flight.gd", "res://tests/test_autothrust_loop.gd", "res://tests/test_fcu_panel.gd", "res://tests/test_fcu_panel_twin.gd", "res://tests/test_tick_rate.gd", "res://tests/test_tick_systems.gd", "res://tests/test_tick_instruments.gd", "res://tests/test_ils_pick.gd", "res://tests/test_ils_autotune.gd", "res://tests/test_ils_radio.gd", "res://tests/test_ap_controls.gd", "res://tests/test_cockpit_wheel.gd", "res://tests/test_ils_real.gd", "res://tests/test_cloud_notices.gd", "res://tests/test_cockpit_cloud.gd", "res://tests/test_glide_slope_capture.gd", "res://tests/test_autoland_calm.gd", "res://tests/test_autoland_wind.gd", "res://tests/test_autoland_modes.gd", "res://tests/test_autoland_logic.gd", "res://tests/test_a320_efis_mcdu.gd", "res://tests/test_procedures.gd", "res://tests/test_aero_extra.gd", "res://tests/test_fdm_edges.gd", "res://tests/test_brakes_standstill.gd","res://tests/test_sky_site.gd", "res://tests/test_sea_state.gd", "res://tests/test_terrain_season.gd", "res://tests/test_cloud_shape.gd", "res://tests/test_cloud_march.gd", "res://tests/test_cloud_slab.gd", "res://tests/test_cloud_tower.gd", "res://tests/test_cloud_cycle.gd", "res://tests/test_cloud_far.gd", "res://tests/test_cloud_bolt.gd","res://tests/test_challenges.gd", "res://tests/test_challenges_page.gd", "res://tests/test_challenge_strip.gd", "res://tests/test_challenge_fit.gd", "res://tests/test_challenge_picker.gd", "res://tests/test_challenge_golden.gd", "res://tests/test_challenge_resolve.gd", "res://tests/test_lesson_pilots_a320.gd", "res://tests/test_a320_challenge_drafts.gd", "res://tests/test_side_load.gd", "res://tests/test_building_detail.gd", "res://tests/test_challenge_logic.gd", "res://tests/test_building_look.gd", "res://tests/test_c172_cockpit_fixes.gd", "res://tests/test_c172_cockpit_levers.gd", "res://tests/test_pilot_store.gd", "res://tests/test_pilots_page.gd", "res://tests/test_pilot_sheet.gd", "res://tests/test_flight_log.gd", "res://tests/test_flight_log_e2e.gd", "res://tests/test_logbook.gd", "res://tests/test_logbook_rules.gd", "res://tests/test_logbook_page.gd", "res://tests/test_logbook_links.gd", "res://tests/test_leaderboard.gd", "res://tests/test_challenge_scores.gd", "res://tests/test_challenge_card.gd", "res://tests/test_leaderboard_page.gd", "res://tests/test_challenge_weather.gd", "res://tests/test_challenge_gust.gd", "res://tests/test_c208_panel.gd", "res://tests/test_c208_engine.gd", "res://tests/test_c208_performance.gd", "res://tests/test_c208_cards_air.gd", "res://tests/test_c208_cards_field.gd", "res://tests/test_c208_failures.gd","res://tests/test_c208_autopilot.gd", "res://tests/test_c208_autopilot_nav.gd", "res://tests/test_c208_integration.gd", "res://tests/test_c208_cockpit.gd", "res://tests/test_c208_cockpit_g1000.gd", "res://tests/test_c208_stalls.gd", "res://tests/test_c208_ground_turn.gd","res://tests/test_props_paths.gd", "res://tests/test_prop_writers.gd", "res://tests/test_services.gd", "res://tests/test_fdm_a320_touchdown.gd", "res://tests/test_prop_windmill.gd", "res://tests/test_ground_effect.gd", "res://tests/test_updates.gd", "res://tests/test_update_download.gd", "res://tests/test_update_connect.gd", "res://tests/test_update_ui.gd", "res://tests/test_scenery.gd", "res://tests/test_scenery_ui.gd", "res://tests/test_scenery_later.gd", "res://tests/test_leh.gd","res://tests/test_left_out_aircraft.gd", "res://tests/test_first_load.gd", "res://tests/test_security.gd", "res://tests/test_livery_art.gd", "res://tests/test_registration_ink.gd", "res://tests/test_controls_lesson_panel.gd", "res://tests/test_menu_music.gd", "res://tests/test_ga_exterior_detail.gd", "res://tests/test_c208_audit2.gd", "res://tests/test_c172_audit2.gd", "res://tests/test_c172_stance.gd", "res://tests/test_c172_panel.gd", "res://tests/test_c208_controls.gd", "res://tests/test_c172_breakers.gd", "res://tests/test_livery_uv.gd", "res://tests/test_c172_breaker_ratings.gd", "res://tests/test_replay_breakers.gd", "res://tests/test_airport_walls.gd"]


const _NeedsData := preload("res://tests/needs_data.gd")  # TEST_SKIP_DATA=1 leaves out the tests that need data/


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Session.setup = Session.DEFAULT.duplicate(true)  # not the user's last flight (user://last_flight.json): the suites expect the default C172
	var orphans0 := _orphans()
	var root0 := get_tree().root.get_children()
	var only := ""
	var suite_filter := ""
	var files := ""
	var exact := ""
	var parts := []
	var leaks := false
	var flags := OS.get_cmdline_user_args()
	for a in flags:
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--suite="):  # only the suite files whose name contains this
			suite_filter = a.substr(8)
		if a.begins_with("--file="):  # only these suite files (exact paths)
			files = a.substr(7)
		if a.begins_with("--test="):  # only the test of this exact name
			exact = a.substr(7)
		if a.begins_with("--parts="):  # k/n: the share of a parted test
			parts = Array(a.substr(8).split("/")).map(func(x): return int(x))
		leaks = leaks or a == "--leaks"
	if "--list" in flags:
		_list(suite_filter, files)
		return
	Props.strict = "--props-misses" in flags  # counts the reads of unset paths; listed at the end (information, no failure)
	var fails := 0
	var total := 0
	for path in SUITES:
		if not ResourceLoader.exists(path) or (suite_filter != "" and not _matches(path, suite_filter)) \
				or (files != "" and not path in files.split(",")) or _NeedsData.skips_suite(path):
			continue
		var t_suite := Time.get_ticks_msec()
		if "--mark" in flags:  # the launcher attributes the lines that follow to this suite, and times it
			print("SUITE %s" % path)
		var suite = load(path).new()
		if suite is Node:
			add_child(suite)
		for m in suite.get_method_list():
			var name: String = m.name
			if not name.begins_with("test_") or not name.begins_with("test_" + only) or (exact != "" and name != exact) \
					or _NeedsData.skips(path, name):
				continue
			var parted: bool = m.args.size() == 2
			if parted and "--skip-parted" in flags:
				continue
			total += 1
			var t := Time.get_ticks_msec()
			var d := _measure(suite, name, parts if parted and parts.size() == 2 else [])
			var err: String = d.err
			var ms := Time.get_ticks_msec() - t
			if leaks and (d.nodes > 0.0 or d.objs > 0.0):
				d = _measure(suite, name, parts if parted and parts.size() == 2 else [])  # second run: only what is added again is a leak
				if d.nodes > 0.0 or d.objs > 0.0:
					print("  LEAK  %s: +%d orphan nodes, +%d objects" % [name, d.nodes, d.objs])
			if err.is_empty():
				print("  PASS  %s  (%d ms)" % [name, ms])
			else:
				fails += 1
				print("  FAIL  %s: %s" % [name, err])
		if "--mark" in flags:
			print("SUITE_END %s %d" % [path, Time.get_ticks_msec() - t_suite])
	# What the exit frees anyway: the runner's children (the suites that are nodes, and what tests hung on the current
	# scene, which is this runner) and what the tests put on the window root. Their _exit_tree cleanup runs
	# (VolumetricFog frees its composite), so only nodes nothing will ever free are left.
	for n in get_children() + get_tree().root.get_children().filter(func(c): return not c in root0):
		if is_instance_valid(n):
			n.free()
	var left := _orphans().filter(func(id): return not id in orphans0)
	total += 1
	if left.is_empty():
		print("  PASS  leak_check: every node the tests built was freed")
	else:
		fails += 1
		print("  FAIL  leak_check: %d node trees built by the tests were never freed (leaked at exit; find the test with -- --leaks): %s"
			% [left.size(), ", ".join(left.slice(0, 12).map(_describe))])
	if Props.strict:
		var misses: Dictionary = Props.take_misses()
		Props.strict = false
		var worst := misses.keys()
		worst.sort_custom(func(a, b): return misses[a] > misses[b])
		print("  PROPS  %d paths were read while unset (tests that run one module alone leave many unset; a typo shows up here too):" % misses.size())
		for p in worst.slice(0, 80):
			print("    %6d  %s" % [misses[p], p])
	print("%d/%d passed" % [total - fails, total])
	get_tree().quit(1 if fails > 0 else 0)


## --list: "LIST <suite path> <test> <argument count>" for every test of every suite (or of the suites --suite /
## --file pick), then "LIST_END <tests>". A suite that does not load is listed as "LIST <path> - -1", so the launcher
## reports it instead of skipping it.
func _list(suite_filter: String, files: String) -> void:
	var n := 0
	for path in SUITES:
		if (suite_filter != "" and not _matches(path, suite_filter)) or (files != "" and not path in files.split(",")) \
				or _NeedsData.skips_suite(path):
			continue
		var scr = load(path) if ResourceLoader.exists(path) else null
		if not scr is Script:
			print("LIST %s - -1" % path)
			continue
		for m in (scr as Script).get_script_method_list():
			if str(m.name).begins_with("test_") and not _NeedsData.skips(path, str(m.name)):
				n += 1
				print("LIST %s %s %d" % [path, m.name, m.args.size()])
	print("LIST_END %d" % n)
	get_tree().quit(0)


## Ids of the nodes outside the tree that nothing will free: not queued for deletion, and the top of their branch
## (a leaked node's children are not listed again).
static func _orphans() -> Array:
	var out := []
	for id in Node.get_orphan_node_ids():
		var n := instance_from_id(id) as Node
		if n != null and not n.is_inside_tree() and n.get_parent() == null and not n.is_queued_for_deletion():
			out.append(id)
	return out


static func _describe(id: int) -> String:
	var n := instance_from_id(id) as Node
	if n == null:
		return "(freed)"
	var scr: Script = n.get_script()
	return "%s '%s'%s" % [n.get_class(), n.name, (" (%s)" % scr.resource_path) if scr != null else ""]


func _matches(path: String, filter: String) -> bool:
	for f in filter.split(","):
		if f != "" and path.contains(f):
			return true
	return false


## Runs one test (then the suite's teardown); returns its message and the orphan nodes / objects it added.
## part: [k, n] for a parted test run as one share; empty = call it plainly (a parted test then checks everything).
func _measure(suite: Object, name: String, part := []) -> Dictionary:
	var orphans0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var objs0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var r = suite.callv(name, part)
	var err: String = "aborted: a script error ended the test (see SCRIPT ERROR above) or it returned nothing" if r == null else str(r)
	if suite.has_method("teardown"):
		suite.teardown()
	return {"err": err, "nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans0,
		"objs": Performance.get_monitor(Performance.OBJECT_COUNT) - objs0}
