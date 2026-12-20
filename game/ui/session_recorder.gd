class_name SessionRecorder
extends Label
## Session recording: the whole flight, picture + sound, to
## <folder>/libresim_<date>_<time>.mkv (MJPEG + PCM, see core/mkv_writer.gd).
## Enabled on the start screen (Session.setup.record*); F8 starts / stops in flight.
## Frames are read back on the main thread and JPEG-encoded on worker threads; sound is
## tapped from the Master bus with an AudioEffectCapture. If ffmpeg is installed the
## file is converted to a much smaller MP4 when recording stops.
## Quitting waits for it (core/game_quit.gd): finish() stops and lets the frame read-backs still on the GPU come back, and
## while it records the window's close button / Cmd+Q go through GameQuit too (auto_accept_quit off).

var recording := false
var path := ""
var _mkv: MkvWriter
var _t0 := 0
var _next_frame := 0.0
var _size := Vector2i.ZERO
var _tasks: Array = []  # [{ms, key, task}] in capture order
var _results := {}  # task id -> PackedByteArray
var _mutex := Mutex.new()
var _cap: AudioEffectCapture
var _cap_idx := -1
var _samples := 0
var _key := 0
var _pending := 0  # frame read-backs asked of the GPU whose callback has not run yet
const FINISH_FRAMES := 30  # finish() gives the read-backs at most this many frames


func _ready() -> void:
	add_to_group(GameQuit.GROUP)
	add_theme_color_override("font_color", Color(1, 0.25, 0.2))
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 5)
	add_theme_font_size_override("font_size", 18)
	set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	grow_horizontal = GROW_DIRECTION_BEGIN
	offset_top = 8
	offset_right = -16
	mouse_filter = MOUSE_FILTER_IGNORE
	if Session.setup.get("record", false):
		start.call_deferred()


static func default_dir() -> String:
	var d := Paths.docs_dir().path_join("recordings")  # the game folder
	if DirAccess.make_dir_recursive_absolute(d) == OK and FileAccess.open(d.path_join(".w"), FileAccess.WRITE) != null:
		DirAccess.remove_absolute(d.path_join(".w"))
		return d
	return OS.get_user_data_dir().path_join("recordings")  # read-only install (AppImage, .app)


static var _ff_known := false
static var _ff_ok := false


## True when ffmpeg can run. Probed through Python: Godot runs commands in a shell, and a
## broken ffmpeg aborts, which makes that shell print "Abort trap" even with stderr discarded.
static func ffmpeg_available() -> bool:
	if not _ff_known:
		var out: Array = []
		var probe := "import subprocess,sys; r=subprocess.run(['ffmpeg','-version'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL); sys.exit(0 if r.returncode==0 else 1)"
		_ff_ok = OS.execute("python3", ["-c", probe], out, true) == 0
		_ff_known = true
	return _ff_ok


func start() -> void:
	if recording:
		return
	var dir: String = Session.setup.get("record_dir", "")
	dir = dir if dir != "" else default_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	path = dir.path_join("libresim_%s.mkv" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"))
	var vs := Vector2(get_viewport().get_texture().get_size())  # real pixels (the visible rect is in UI units)
	var h := int(Session.setup.get("record_height", 720))
	_size = Vector2i(vs) if h <= 0 or h >= int(vs.y) else Vector2i(int(vs.x * h / vs.y) & ~1, h)
	_mkv = MkvWriter.new()
	if not _mkv.open(path, _size.x, _size.y, AudioServer.get_mix_rate()):
		text = "recording failed: cannot write %s" % dir
		return
	_cap = AudioEffectCapture.new()
	_cap.buffer_length = 0.5
	AudioServer.add_bus_effect(0, _cap)
	_cap_idx = AudioServer.get_bus_effect_count(0) - 1
	_t0 = Time.get_ticks_msec()
	_next_frame = 0.0
	_samples = 0
	recording = true
	if is_inside_tree():
		get_tree().auto_accept_quit = false  # the close button / Cmd+Q: GameQuit (_notification)


func stop() -> void:
	if not recording:
		return
	recording = false
	_drain(true)
	_mkv.close()
	AudioServer.remove_bus_effect(0, _cap_idx)
	if is_inside_tree():
		get_tree().auto_accept_quit = true
	var want_mp4: bool = Session.setup.get("record_mp4", true)
	var can_mp4 := want_mp4 and ffmpeg_available()
	text = saved_text(path, want_mp4, can_mp4)
	if can_mp4:
		OS.create_process("/bin/sh", convert_args(path, path.get_basename() + ".mp4"))


## Arguments of /bin/sh for the MKV-to-MP4 conversion (pure, tested). The paths go in as the script's $1 and $2, never
## into its text: a folder name with a quote in it cannot end the string and run as a command.
static func convert_args(mkv: String, mp4: String) -> PackedStringArray:
	var script := "ffmpeg -nostdin -loglevel error -y -i \"$1\" -c:v libx264 -preset veryfast -crf 22 -pix_fmt yuv420p -c:a aac -b:a 160k \"$2\" && rm -f -- \"$1\""
	return PackedStringArray(["-c", script, "libresim-mp4", mkv, mp4])


## The line shown when a recording stops (pure). MP4 wanted but ffmpeg missing or broken: say the file stays MKV and why
## (before: "saved …mkv" only, and the player waited for an MP4 that never came).
static func saved_text(mkv: String, want_mp4: bool, can_mp4: bool) -> String:
	if can_mp4:
		return "saved %s (converting to MP4…)" % (mkv.get_basename() + ".mp4")
	if want_mp4:
		return "saved %s (kept as MKV: ffmpeg is missing or does not run, so no MP4)" % mkv
	return "saved %s" % mkv


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.keycode == KEY_F8:
		if recording:
			stop()
		else:
			start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and recording:
		GameQuit.quit(get_tree())  # finish, then quit (auto_accept_quit is off while recording)
	elif what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		stop()


## Stop recording and wait (at most FINISH_FRAMES frames) for the frame read-backs still on the GPU: GameQuit.quit.
func finish() -> void:
	stop()
	var frames := 0
	while should_wait(pending(), frames) and is_inside_tree():
		await get_tree().process_frame
		frames += 1


## Keep waiting with `pending` read-backs out after `frames` frames of waiting? (pure)
static func should_wait(pending_n: int, frames: int) -> bool:
	return pending_n > 0 and frames < FINISH_FRAMES


func pending() -> int:
	_mutex.lock()
	var n := _pending
	_mutex.unlock()
	return n


func _process(_dt: float) -> void:
	if not recording:
		return
	var ms := Time.get_ticks_msec() - _t0
	var fps := float(Session.setup.get("record_fps", 30))
	if ms >= _next_frame:  # real-time frame pacing; a slow frame just repeats less often
		_next_frame = maxf(_next_frame + 1000.0 / fps, ms - 1000.0 / fps)
		_capture(ms)
	_audio()
	_drain(false)
	var s := ms / 1000
	text = "● REC %d:%02d  %.0f MB  (F8 stop)" % [s / 60, s % 60, _mkv.bytes_written / 1.0e6]


## Grab the frame without stalling the GPU: async read-back of the viewport texture
## (RenderingDevice), then resize + JPEG-encode on a worker thread.
func _capture(ms: int) -> void:
	var entry := {"ms": ms, "key": _key, "task": -1}
	_key += 1
	_tasks.append(entry)
	var rd := RenderingServer.get_rendering_device()
	var tex := RenderingServer.texture_get_rd_texture(get_viewport().get_texture().get_rid()) if rd else RID()
	var fmt := rd.texture_get_format(tex) if tex.is_valid() else null
	var rgba8: bool = fmt != null and fmt.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]
	if not rgba8:  # e.g. Compatibility renderer: synchronous fallback
		_encode(entry, get_viewport().get_texture().get_image())
		return
	var w: int = fmt.width
	var h: int = fmt.height
	_mutex.lock()
	_pending += 1
	_mutex.unlock()
	rd.texture_get_data_async(tex, 0, func(data: PackedByteArray):
		_mutex.lock()
		_pending -= 1
		_mutex.unlock()
		if recording:
			_encode(entry, Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)))


func _encode(entry: Dictionary, img: Image) -> void:
	var sz := _size
	var key: int = entry.key
	entry.task = WorkerThreadPool.add_task(func():
		if img.get_size() != sz:
			img.resize(sz.x, sz.y, Image.INTERPOLATE_BILINEAR)
		img.convert(Image.FORMAT_RGB8)
		var jpg := img.save_jpg_to_buffer(0.72)
		_mutex.lock()
		_results[key] = jpg
		_mutex.unlock())


## Write finished frames in capture order (at stop: frames still on the GPU are dropped).
func _drain(all: bool) -> void:
	while not _tasks.is_empty():
		var t: Dictionary = _tasks[0]
		if t.task < 0:
			if not all:
				return
			_tasks.pop_front()
			continue
		if not WorkerThreadPool.is_task_completed(t.task) and not all:
			return
		WorkerThreadPool.wait_for_task_completion(t.task)
		_tasks.pop_front()
		_mutex.lock()
		var jpg: PackedByteArray = _results.get(t.key, PackedByteArray())
		_results.erase(t.key)
		_mutex.unlock()
		if not jpg.is_empty():
			_mkv.add(1, t.ms, jpg)


func _audio() -> void:
	var n := _cap.get_frames_available()
	if n <= 0:
		return
	var buf := _cap.get_buffer(n)
	var pcm := PackedByteArray()
	pcm.resize(n * 4)
	for i in n:
		var v: Vector2 = buf[i]
		pcm.encode_s16(i * 4, int(clampf(v.x, -1.0, 1.0) * 32767.0))
		pcm.encode_s16(i * 4 + 2, int(clampf(v.y, -1.0, 1.0) * 32767.0))
	_mkv.add(2, int(_samples * 1000.0 / AudioServer.get_mix_rate()), pcm)
	_samples += n
