extends RefCounted
## The suites that take longest (15 s and up in one process; about 85 % of all the test time) and the files that can change
## their result. A run before a commit (--changed, par_changed.gd) leaves a suite out when no changed file matches.
## A suite that is not here always runs, so a new one needs no entry until it is slow. "*" also crosses folders; a pattern
## with "!" takes files out again. When in doubt widen: a miss is only found by the full run before the merge.
## test_run_gate.gd fails when a suite, or a rig it uses, names a script that its patterns miss.

## What flies the aircraft: the flight model and everything that feeds it.
const FLOWN := ["game/project.godot", "game/core/*", "game/fdm/*", "game/systems/*", "game/avionics/*", "game/instruments/*",
	"game/input/*", "game/aircraft/*.gd", "game/world/turbulence.gd", "game/world/cloud_*", "game/world/terrain_*",
	"game/world/live/*", "game/world/height_grid.gd", "game/world/obstacle_*", "game/world/weather*", "game/world/thermal_*",
	"game/world/span_gust.gd", "game/world/sky_time.gd", "game/world/sky_site.gd"]
## In those folders, but only paint, pictures, sound and records: a flight without the flight scene never runs them.
const LOOKS := ["!game/aircraft/common/livery*", "!game/aircraft/common/paint_*", "!game/aircraft/common/registration_*",
	"!game/aircraft/common/finish_*", "!game/aircraft/common/material_finish*", "!game/aircraft/common/bc7_*",
	"!game/aircraft/common/reflection_*", "!game/aircraft/common/audio_*", "!game/aircraft/common/cabin_door_*",
	"!game/core/logbook*", "!game/core/leaderboard*", "!game/core/post_fx*", "!game/core/graphics_settings*",
	"!game/core/render*", "!game/core/screen_aa*", "!game/core/shader_*", "!game/core/speech_*", "!game/core/mkv_*",
	"!game/core/ui_scale*", "!game/core/app_version*", "!game/core/update/*", "!game/core/scenery/*"]
const SIM := FLOWN + LOOKS
## Modules only one aircraft has. Not autoflight_inputs.gd and adirs.gd: the Caravan's GPS and G1000 call them too.
const NOT_JET := ["!game/fdm/fbw_*", "!game/fdm/*airliner*", "!game/systems/airliner_*", "!game/systems/autoflight.gd",
	"!game/systems/autoflight_fma*", "!game/systems/autoflight_l*", "!game/systems/autoflight_preview*",
	"!game/systems/autoflight_s*", "!game/systems/autoflight_thrust*", "!game/systems/autoflight_vertical*",
	"!game/instruments/airliner_*"]
const NOT_CARAVAN := ["!game/fdm/*turboprop*", "!game/systems/gfc700*"]
const NOT_SKYHAWK := ["!game/fdm/engine_piston*"]

const C172 := SIM + NOT_JET + NOT_CARAVAN + ["game/aircraft/c172/*.json", "game/tests/fdm_harness.gd"]
const C208 := SIM + NOT_JET + NOT_SKYHAWK + ["game/aircraft/c208/*.json", "game/tests/c208_rig.gd", "game/tests/fdm_harness.gd"]
const A320 := SIM + NOT_CARAVAN + NOT_SKYHAWK + ["game/aircraft/a320/*.json", "game/tests/test_fbw_a320.gd", "game/tests/test_fdm_a320.gd"]
const LAND := A320 + ["game/tests/autoland_test_base.gd", "game/tests/af_ils_rig.gd", "game/tests/af_rig.gd",
	"game/tests/af_test_law.gd"]
const EVERY := SIM + ["game/aircraft/*.json", "game/tests/fdm_harness.gd"]
## Builds the real aircraft models, so their files and their paint count.
const MODEL := FLOWN + ["game/aircraft/*", "game/tests/fdm_harness.gd"]
## The whole flight scene is started, so a mistake in any of it shows.
const FLIGHT := FLOWN + ["game/aircraft/*", "game/world/*", "game/training/*", "game/atc/*", "game/ui/*",
	"game/tests/*", "!game/tests/test_*", "!game/tests/debug_*", "!game/tests/run_tests*", "!game/tests/needs_data*",
	"!game/tests/parallel/*", "!game/tests/showcase_*", "!game/tests/render_*"]

const SUITES := {
	"res://tests/test_flight_log_e2e.gd": FLIGHT,
	"res://tests/test_real_flight_start.gd": FLIGHT,
	"res://tests/test_first_lessons_flown.gd": MODEL + ["game/training/*", "game/ui/*", "game/tests/first_lesson_rig.gd",
		"game/tests/lesson_pilots_first.gd"],
	"res://tests/test_pushback_pavement.gd": EVERY + ["game/world/*", "game/tests/pushback_strip_check.gd"],
	"res://tests/test_c208_autopilot.gd": C208 + ["game/tests/c208_ap_rig.gd", "game/ui/displays/*", "game/ui/gauges/*"],
	"res://tests/test_c208_autopilot_nav.gd": C208 + ["game/tests/c208_ap_rig.gd"],
	"res://tests/test_c208_stalls.gd": C208,
	"res://tests/test_c208_performance.gd": C208,
	"res://tests/test_c208_cards_air.gd": C208,
	"res://tests/test_c208_cards_field.gd": C208,
	"res://tests/test_c208_failures.gd": C208,
	"res://tests/test_c208_handling.gd": C208,
	"res://tests/test_c208_engine.gd": C208,
	"res://tests/test_autoland_wind.gd": LAND,
	"res://tests/test_autoland_calm.gd": LAND,
	"res://tests/test_autoland_modes.gd": LAND,
	"res://tests/test_glide_slope_capture.gd": LAND,
	"res://tests/test_autothrust_loop.gd": LAND,
	"res://tests/test_a320_engine_out.gd": A320,
	"res://tests/test_fdm_a320_stall.gd": A320,
	"res://tests/test_fbw_a320.gd": A320,
	"res://tests/test_fdm_cards.gd": C172,
	"res://tests/test_fdm_handsoff.gd": EVERY,
	"res://tests/test_brakes_standstill.gd": EVERY + ["game/tests/test_fdm_a320.gd", "game/tests/c208_rig.gd"],
	"res://tests/test_tyre_contact.gd": MODEL,
	"res://tests/test_icing_effects.gd": EVERY + ["game/tests/test_icing.gd", "game/ui/icing_notices.gd", "game/ui/notifications.gd",
		"game/ui/menu/conditions_page.gd", "game/ui/menu/weather_choices.gd"],
	"res://tests/test_obstacles.gd": EVERY + ["game/world/*"],
	"res://tests/test_ground_contact.gd": EVERY + ["game/world/*"],
	"res://tests/test_weather_physics.gd": EVERY + ["game/world/*", "game/tests/test_cloud_weather.gd"],
}
