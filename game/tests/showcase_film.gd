extends RefCounted
## Shoots a loader film (debug_showcase.gd --film=<s>, scenes in showcase_film_scenes.gd): the aircraft lives on (the FDM runs)
## while the camera drifts from `cam` / `aim` to `cam_end` / `aim_end` ([forward, right, up] m from the aircraft), one JPG per
## drawn frame. Run with --fixed-fps <film fps>: game time then advances exactly 1 / fps per saved frame.
## The camera is set just before each draw, in render space from the aircraft's own drawn pose. The rig's free camera keeps
## a Vector3 of world metres, which near Kochi (950 km from the origin) snaps to a 6 cm grid: the film stuttered.

const Aim := preload("res://tests/showcase_camera.gd")
const QUALITY := 0.88


## Shoot scene `d` of flight `f` into `dir`/NNN.jpg: `n` frames, at most `width` px wide.
static func shoot(host: Node, f: Node, d: Dictionary, n: int, dir: String, width: int) -> void:
	var credits := f.get_node_or_null("UI/Credits")
	if credits != null:
		credits.visible = false  # the loader draws the same attribution line over the film
	# An occluded window stops presenting, and the next frame grab then waits forever.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground()
	DirAccess.make_dir_recursive_absolute(dir)
	var cam: CameraRig = f.get_node("Camera")
	var fdm: FdmNode = f.get_node("Fdm")
	var now := d.duplicate()
	var ground := NAN
	if d.get("agl", false):  # one ground height for the whole move: sampled under a moving camera it would bob
		var p := fdm.position_enu()
		ground = (f.get_node("Terrain").cache as TerrainTileCache).height_at(p.x, p.y)
	var place := func() -> void:
		cam.global_transform = view(fdm.render_transform(), ground, now.cam, now.aim)
		cam.force_update_transform()
	fdm.paused = false
	RenderingServer.frame_pre_draw.connect(place)
	for i in range(-LEAD, n):
		var k := smoothstep(0.0, 1.0, clampf(float(i) / float(maxi(n - 1, 1)), 0.0, 1.0))
		now.cam = mix(d.cam, d.cam_end, k)
		now.aim = mix(d.aim, d.aim_end, k)
		await host.get_tree().process_frame
		Aim.aim(f, cam, now)  # the rig's own idea of the place, for the scripts that ask it (streaming, detail)
		await RenderingServer.frame_post_draw
		if i >= 0:
			_save(host.get_viewport().get_texture().get_image(), dir.path_join("%03d.jpg" % i), width)
	RenderingServer.frame_pre_draw.disconnect(place)
	print("FILM %d %s" % [n, dir])


const LEAD := 24  # frames run before the first one kept: the aircraft gets going, the temporal filters fill


## The camera for an aircraft drawn at `pose`: cam and aim in its heading frame, heights from `ground` (NAN: from the aircraft).
static func view(pose: Transform3D, ground: float, cam: Array, aim: Array) -> Transform3D:
	var nose := Vector3(-pose.basis.z.x, 0.0, -pose.basis.z.z).normalized()
	var right := nose.cross(Vector3.UP)
	var base := Vector3(pose.origin.x, pose.origin.y if is_nan(ground) else ground, pose.origin.z)
	var from := base + nose * float(cam[0]) + right * float(cam[1]) + Vector3.UP * float(cam[2])
	var to := base + nose * float(aim[0]) + right * float(aim[1]) + Vector3.UP * float(aim[2])
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from)


static func mix(a: Array, b: Array, k: float) -> Array:
	return [lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k)]


static func _save(img: Image, path: String, width: int) -> void:
	if img.get_width() > width:
		img.resize(width, int(img.get_height() * float(width) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, QUALITY)
