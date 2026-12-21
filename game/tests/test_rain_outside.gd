extends Node
## Rain seen from the outside views (world/rain_particles.gd, core/post_fx_look.gd, ui/camera_rig.gd). Split from
## test_weather_visuals.gd.


## In rain or murk no exhaust shimmer: it redrew the pre-fog screen copy over VfogComposite's fog, which painted bright
## puffs behind the engines in a monsoon (seen on High, 2026-12-21). A clear day keeps the full plume.
func test_no_exhaust_shimmer_puffs_in_rain() -> String:
	if not is_equal_approx(PostFxLook.exhaust_clear(0.0, 20000.0), 1.0):
		return "a dry, clear day keeps the exhaust shimmer: %.2f" % PostFxLook.exhaust_clear(0.0, 20000.0)
	for c in [[1.0, 20000.0], [0.4, 9000.0], [0.0, 2000.0], [1.0, 1500.0]]:
		if PostFxLook.exhaust_clear(c[0], c[1]) > 0.001:
			return "rain %.1f, visibility %d m: exhaust shimmer should be off, got %.2f" % [c[0], c[1], PostFxLook.exhaust_clear(c[0], c[1])]
	var src := FileAccess.get_file_as_string("res://world/postfx/heat_shimmer.gd")
	if not src.contains("exhaust_clear("):
		return "HeatShimmer.update_shimmer should scale each plume by PostFxLook.exhaust_clear"
	return ""


## A rain streak is held at a minimum pixel width and fades instead of thinning: at 7 mm it was half a pixel wide at
## 10 m and drew as rows of dots. The shader computes the pixel size from the projection and the viewport.
func test_rain_streaks_keep_a_minimum_pixel_width() -> String:
	var sh := (load("res://world/rain_streak.gdshader") as Shader).code
	for want in ["MIN_PX", "VIEWPORT_SIZE.y", "PROJECTION_MATRIX[1][1]", "max(width, MIN_PX * px_m)", "(width / w)"]:
		if not sh.contains(want):
			return "rain_streak.gdshader lost its minimum-pixel-width rule (%s)" % want
	var px_10m := 2.0 * 10.0 * tan(deg_to_rad(35.0)) / 720.0  # a 70 deg view, 720 px high
	if RainParticles.look(1.0, 70.0, true).width >= 1.5 * px_10m:
		return "the check is moot: outside streaks are already wider than 1.5 px at 10 m"
	return ""


## Outside views: rain is faint, thin, motion-stretched streaks with none at the lens, fewer than in the cockpit, and no
## raindrops painted over the screen unless the player opts in (they used to get the cockpit's 2 m, 55 % streaks from
## 1.2 m, and lens drops by default). Cockpit rain is unchanged. Values are written only when they change.
func test_outside_rain_is_faint_and_clear_of_the_lens() -> String:
	for rain in [0.2, 1.0]:
		for spd in [8.0, 35.0, 70.0]:
			var o := RainParticles.look(rain, spd, true)
			var c := RainParticles.look(rain, spd, false)
			if o.alpha > 0.21 or o.width > 0.008 or o.streak_len > 1.0 or o.near_fade < 3.5:
				return "outside rain %.1f at %d m/s too bold or too near: %s" % [rain, spd, o]
			if o.share >= c.share or o.alpha >= c.alpha * 0.5:
				return "outside rain should be sparser and fainter than the cockpit's: %s vs %s" % [o, c]
	var fast := RainParticles.look(1.0, 70.0, true)
	var slow := RainParticles.look(1.0, 8.0, true)
	if fast.streak_len <= slow.streak_len * 2.0:
		return "streaks should stretch with the speed past the camera: %s / %s" % [fast, slow]
	var ck := RainParticles.look(1.0, 70.0, false)
	if not is_equal_approx(ck.alpha, 0.55) or not is_equal_approx(ck.streak_len, 1.89) or not is_equal_approx(ck.near_fade, 2.2):
		return "cockpit rain should keep its look: %s" % ck
	if RainParticles.look(0.0, 50.0, true).share != 0.0:
		return "no rain, no streaks"
	if Graphics.PRESETS.low.rain * RainParticles.OUT_SHARE > 1000:
		return "Low should draw very light outside rain (rule 16): %d" % int(Graphics.PRESETS.low.rain * RainParticles.OUT_SHARE)
	if UserOptions.DEFAULTS.get("lens_drops", true) != false or UserOptions.DEFAULTS.has("lens_rain"):
		return "drops on an outside camera's lens are opt-in (a new key, so an old saved 'on' does not carry over)"
	if PostFxRules.flags_for("max", "forward_plus", UserOptions.DEFAULTS, false, 1.0).get("lens_drops", true):
		return "no lens drops with the default options"
	if PostFxLook.lens_rain(1, 1.0, true) > PostFxLook.LENS_MAX or PostFxLook.lens_rain(PostFxRules.VIEW_COCKPIT, 1.0, true) != 0.0:
		return "opted-in lens drops stay moderate, and never in the cockpit"
	var rig := CameraRig.new()  # rain moves past a camera that rides the aircraft; a tower / fly-by camera stands still
	var rides := []
	for m in [CameraRig.Mode.CHASE, CameraRig.Mode.TOWER, CameraRig.Mode.FLYBY, CameraRig.Mode.WING]:
		rig.mode = m
		rides.append(rig.rides_aircraft())
	rig.free()
	if rides != [true, false, false, true]:
		return "rain streaks follow the aircraft's speed only for cameras on the aircraft: %s" % [rides]
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.get_child(tree.root.get_child_count() - 1)  # the runner scene (root is busy while it starts)
	var rp := RainParticles.new()
	host.add_child(rp)
	var cam := Camera3D.new()
	host.add_child(cam)
	for i in 10:
		rp.update_rain(0.8, Vector3(0, -8, -60), Color(0.8, 0.8, 0.8), cam, true)
	var steady := rp.param_writes
	var mat := rp.draw_pass_1.surface_get_material(0) as ShaderMaterial
	var near := float(mat.get_shader_parameter("near_fade"))
	rp.update_rain(0.8, Vector3(0, -8, -60), Color(0.8, 0.8, 0.8), cam, false)
	var err := ""
	if steady > 6:
		err = "a steady rain should write its shader values once, not every frame (%d writes)" % steady
	elif near < 3.5 or float(mat.get_shader_parameter("near_fade")) != 2.2:
		err = "the view switch should reach the shader: outside %.1f m, cockpit %s m" % [near, mat.get_shader_parameter("near_fade")]
	rp.free()
	cam.free()
	return err
