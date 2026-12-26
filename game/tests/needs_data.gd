extends RefCounted
## Tests that need the generated data (data/processed: runways, airports, navaids, terrain tiles, challenge runways).
## data/ is gitignored and takes hours and gigabytes to build, so a clean checkout (CI) does not have it. The loader
## films (game/ui/loader, a release asset that run.sh downloads) are the same kind of thing: test_loader_film.gd's film tests.
## With TEST_SKIP_DATA=1 in the environment run_tests.gd leaves these out of --list and of the run; nothing is
## skipped otherwise, so a local run (tools/test_all.sh) still covers everything.
## SUITES are left out whole (they print script errors that cannot be tied to one test, and the launcher fails
## the run on any SCRIPT ERROR); TESTS are single tests of suites that otherwise run without data.
## Found by running a clean checkout without data/ (docs/USAGE.md "Automated tests"). A new test that needs data
## fails in CI until it is added here; an entry whose suite or test no longer exists fails
## test_parallel_runner.gd.

static func active() -> bool:
	return OS.get_environment("TEST_SKIP_DATA") == "1"


static func skips_suite(path: String) -> bool:
	return active() and path in SUITES


static func skips(path: String, test: String) -> bool:
	return active() and (path in SUITES or test in (TESTS.get(path, []) as Array))


const SUITES := [
	"res://tests/test_aip_runway_data.gd",
	"res://tests/test_autoland_modes.gd",
	"res://tests/test_challenge_card.gd",
	"res://tests/test_challenge_fit.gd",
	"res://tests/test_challenge_logic.gd",
	"res://tests/test_challenge_picker.gd",
	"res://tests/test_challenge_strip.gd",
	"res://tests/test_challenges.gd",
	"res://tests/test_challenges_page.gd",
	"res://tests/test_glide_slope_capture.gd",
	"res://tests/test_leaderboard_page.gd",
	"res://tests/test_lesson_map_page.gd",
	"res://tests/test_lesson_pilots_a320.gd",
	"res://tests/test_map_tiles_shared.gd",
	"res://tests/test_pushback_pavement.gd",
]

const TESTS := {
	"res://tests/test_a320_challenge_drafts.gd": ["test_air_start_and_weather_are_explicit_and_inside_the_aircraft_limits", "test_an_aircraft_without_a_variant_gets_its_own_defaults_not_the_cessnas_payload", "test_begin_keeps_the_a320_variants_own_payload_air_start_and_weather", "test_grades_use_the_a320_bands_and_the_sims_side_load_limit", "test_hand_flown_and_stable_approach_rules_are_there", "test_the_a320_fits_each_runway_and_the_weights_are_landing_weights", "test_the_a320_variants_resolve_without_errors", "test_the_cards_vapp_is_the_speed_the_sim_shows_for_that_weight", "test_the_fit_credits_the_variants_weight_and_its_measured_distance_but_not_for_the_book_rule", "test_the_light_aamby_strip_keeps_a_stop_line_and_a_margin_inside_the_runway", "test_the_running_challenge_is_the_one_resolved_for_the_aircraft_flying_it"],
	"res://tests/test_airport_ops_stands.gd": ["test_stand_lines_stop_at_the_terminal_end", "test_voci_gates_at_the_bridges", "test_voci_remote_bays_fit_an_airliner", "test_voci_stand_refs_and_links", "test_voci_stands_have_taxi_routes"],
	"res://tests/test_autoland_calm.gd": ["test_autoland_vabb_27_calm", "test_autoland_vapo_28_calm"],
	"res://tests/test_autoland_wind.gd": ["test_autoland_vabb_27_crosswind_from_the_right", "test_autoland_vabb_27_head_wind_and_moderate_turbulence", "test_autoland_vapo_28_crosswind_from_the_left"],
	"res://tests/test_c208_autopilot_nav.gd": ["test_apr_captures_loc_and_gs_and_tracks_to_200_ft", "test_nav_intercepts_and_tracks_a_gps_leg", "test_nav_intercepts_and_tracks_a_vor_radial"],
	"res://tests/test_challenge_golden.gd": ["test_resolved_challenges_match_the_frozen_copy"],
	"res://tests/test_challenge_gust.gd": ["test_the_shipped_challenges_state_their_seeds"],
	"res://tests/test_challenge_resolve.gd": ["test_a_target_density_altitude_round_trips", "test_card_numbers_are_the_sims_numbers", "test_per_aircraft_variants_patch_the_challenge", "test_shared_rules_and_grades_are_expanded_with_overrides", "test_speeds_and_lengths_scale_to_the_aircraft", "test_the_catalog_loads_clean_and_once", "test_the_validator_rejects_each_class_of_bad_input", "test_wind_direction_comes_from_the_runway_heading"],
	"res://tests/test_challenge_scores.gd": ["test_a_completed_challenge_is_recorded_and_its_card_shows_the_pilot", "test_a_crashed_or_not_completed_flight_is_never_recorded", "test_a_go_around_clears_the_faults_and_the_next_approach_is_scored_alone", "test_a_landing_with_a_broken_rule_is_scored_lower_and_recorded", "test_every_challenge_ends_when_the_aircraft_stops_on_the_ground"],
	"res://tests/test_challenge_weather.gd": ["test_the_training_session_seeds_a_challenge_and_leaves_a_lesson_random"],
	"res://tests/test_core.gd": ["test_terrain_heights"],
	"res://tests/test_flight.gd": ["test_m4_takeoff_juhu"],
	"res://tests/test_flight_log.gd": ["test_the_header_has_the_resolved_challenge_and_no_paths"],
	"res://tests/test_flight_plan.gd": ["test_fms_profile_commands_descent"],
	"res://tests/test_focus_order.gd": ["test_every_free_flight_tab_has_a_complete_ring_in_tabs_page_fly_order"],
	"res://tests/test_ils_autotune.gd": ["test_every_ils_runway_gives_valid_loc_and_gs_after_the_auto_tune", "test_node_leaves_the_radio_alone_without_an_ils", "test_node_lineup_without_a_plan_and_armed_trigger", "test_node_manual_tune_wins", "test_node_no_retune_during_capture", "test_node_off_for_the_c172_unless_the_option_is_on", "test_node_runs_on_physics_ticks_at_4_hz", "test_node_tunes_the_arrival_ils", "test_node_uses_the_mcdu_plan_without_a_route", "test_node_waits_for_the_air", "test_radnav_page_entries_and_auto"],
	"res://tests/test_airport_walls.gd": ["test_builds_near_airports_only_and_frees_them", "test_far_airports_are_cut_on_the_worker", "test_real_walls_keep_clear_of_runways"],
	"res://tests/test_ils_pick.gd": ["test_lineup_limits", "test_lineup_without_a_route_picks_the_runway_ahead", "test_records_without_geometry_are_skipped", "test_route_arrival_runway_gives_its_ils", "test_route_waits_for_100_nm_or_the_descent"],
	"res://tests/test_ils_radio.gd": ["test_c172_auto_tune_moves_the_glide_slope_needle", "test_c172_is_not_retuned_while_nav1_receives_the_ils", "test_c172_manual_tune_is_seen_on_nav1_only", "test_each_aircraft_tunes_its_ils_radio_only"],
	"res://tests/test_leaderboard.gd": ["test_scores_in_an_aircraft_the_challenge_dropped_are_ignored_not_deleted"],
	"res://tests/test_live_field.gd": ["test_preset_cloud_bases_are_above_the_departure_field"],
	"res://tests/test_loader_film.gd":["test_credit_line_waits_for_a_wide_veil", "test_every_clip_is_shot", "test_loader_film_decodes_a_frame", "test_loader_film_decodes_the_next_frame_on_a_worker", "test_scenic_loader_names_the_place"],  # the loader films: a release asset run.sh downloads, not in git
	"res://tests/test_menu_order.gd": ["test_airport_page_refreshes_its_lists_for_a_new_aircraft"],
	"res://tests/test_nav.gd": ["test_nav_ils_on_path", "test_nav_no_glide_slope_past_the_antenna", "test_nav_terrain_blocks_vor", "test_nav_vor_radial_and_cdi_sense"],
	"res://tests/test_route_edit.gd": ["test_route_rail_and_chip_texts", "test_route_warnings_in_the_setup_checks"],
	"res://tests/test_route_page.gd": ["test_airport_page_follows_a_departure_set_by_a_plan", "test_route_page_auto_direct_sets_destination_without_waypoints", "test_route_page_click_adds_named_point_and_empty_map_adds_free_waypoint", "test_route_page_plans_save_load_and_a_new_departure", "test_route_page_pln_export_then_import", "test_route_page_remove_insert_on_leg_and_drag", "test_route_page_shows_the_profile_and_the_fuel_line", "test_route_page_start_on_leg_only_for_air_starts", "test_route_page_typed_route_and_altitude"],
	"res://tests/test_scenery.gd": ["test_every_airport_is_in_the_region_a_player_expects", "test_lessons_start_in_the_starter_region", "test_route_of_a_setup_starts_with_the_departure"],
	"res://tests/test_scenery_ui.gd": ["test_a_challenge_says_what_it_needs_and_keeps_the_setup", "test_a_command_line_start_without_its_scenery_opens_the_menu", "test_a_route_over_missing_land_is_asked_once", "test_fly_becomes_get_and_the_flight_waits", "test_symbol_says_size_then_how_far"],
	"res://tests/test_scenic_flow.gd": ["test_map_picks_change_the_setup_like_the_panel", "test_route_is_edited_from_where_on_the_map"],
	"res://tests/test_setup_map.gd": ["test_click_picks_an_airport_and_a_drag_only_pans", "test_close_zoom_picks_stands_and_runway_ends", "test_draws_headless_without_errors", "test_enter_picks_under_the_centre_cross_and_keys_zoom", "test_frames_the_selected_airport", "test_hover_names_the_airport"],
	"res://tests/test_sky_site.gd": ["test_noon_sun_at_an_equinox_differs_by_the_latitude_gap", "test_sunrise_at_kochi_is_earlier_than_at_mumbai_in_february", "test_the_airport_sites_are_where_the_airports_are", "test_the_moon_follows_the_site", "test_the_start_screen_presets_use_the_chosen_airport"],
	"res://tests/test_systems.gd": ["test_sys_wind_and_ridge_lift"],
	"res://tests/test_terrain_helper_maps.gd": ["test_cpu_copies_only_where_lookups_read", "test_helper_map_bytes_per_tile", "test_shore_distance_error_is_small", "test_shrunk_classes_are_never_blended", "test_trees_and_ground_cover_read_the_same_classes"],
	"res://tests/test_terrain_one_ground.gd": ["test_height_uses_the_drawn_tile_where_level_0_is_missing", "test_trees_stand_on_the_flight_model_ground"],
	"res://tests/test_tree_clear.gd": ["test_no_tree_beside_the_mumbai_runways"],
}
