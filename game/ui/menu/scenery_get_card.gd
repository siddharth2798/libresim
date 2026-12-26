class_name SceneryGetCard
extends SceneryStep
## "Get the Kerala scenery?": one or more regions for something the player chose (an airport, a challenge, a saved flight).
## Asks with the size, then shows the download while it is open; it can be closed and goes on in the background. Closes by
## itself when the regions are in. SceneryGate opens it.

signal closed
signal all_in  # every region of it is installed

var wanted: Array = []
var continues := false  # something goes on when they are in (a saved flight): the button says so
var reason := ""
var back_text := "Back"


static func make(list: Array, why: String, back: String, what: SceneryInstall = null) -> SceneryGetCard:
	var c := SceneryGetCard.new(what)
	c.wanted = list.duplicate()
	c.reason = why
	c.back_text = back
	return c


func _ready() -> void:
	name = "SceneryGetCard"
	super()
	Motion.appear(self, false)


func regions() -> Array:
	return wanted


func view_now() -> String:
	var mine := wanted.any(func(r): return r in loader.queue)
	if _file_step and not loader.busy() and loader.state != "wrong":
		return "file"
	if loader.state == "wrong" or (mine and loader.state in ["failed", "full"]):
		return loader.state
	return "loading" if mine and loader.state != "idle" else "ask"


func _leave(v: VBoxContainer) -> void:
	add(v, "Later", false, func(): closed.emit(), true)


func _build() -> void:
	var lacking := SceneryStore.lacking(wanted)
	if lacking.is_empty():
		all_in.emit()
		return
	view = view_now()
	var v := begin()
	if shared_step(v):
		finish()
		return
	var names := SceneryRegions.labels(lacking)
	var later := lacking.filter(func(r): return not SceneryStore.out(str(r)))
	if not later.is_empty():  # no pack in this version (an add-on published after it): nothing to download
		head(v, "land", "The %s scenery is not out yet" % SceneryRegions.labels(later), reason)
		box(v, "It comes with a later version of libresim. The game offers the update when it is out.")
		add(v, back_text, true, func(): closed.emit(), true)
	elif view == "ask":
		var bytes := bytes_of(lacking)
		head(v, "land", "Get the %s scenery?" % names, reason)
		box(v, ask_text(lacking, bytes - loader.on_disk(lacking), SceneryStore.room_needed(lacking, 0, false), SceneryStore.room_left()))
		add(v, "Download and continue" if continues else "Download %s" % (names if lacking.size() == 1 else "all %d" % lacking.size()), true, func(): loader.get_regions(wanted))
		add(v, "I have the file" if lacking.size() == 1 else "I have the files", false, to_file.bind(true))
		add(v, back_text, false, func(): closed.emit(), true)
	else:
		head(v, "download", "Getting %s" % names, "Waiting while you fly." if loader.state == "held" else "")
		bar(v)
		_show_progress()
		add(v, "Keep going in the background", false, func(): closed.emit(), true)
		if loader.state == "paused":
			add(v, "Continue", false, loader.resume_queue)
		elif loader.state == "downloading":
			add(v, "Pause", false, loader.pause)
			add(v, "Cancel download", false, _cancel)
	finish()


static func ask_text(list: Array, to_get: int, on_disk: int, left: int) -> String:
	var out := ""
	if list.size() > 1:
		for r in list:
			out += "%s:  %s\n" % [SceneryRegions.label(str(r)), UpdateFeed.size_text(SceneryStore.download_bytes(str(r)))]
	else:
		out = "Covers:  %s\n" % str(SceneryRegions.region(str(list[0])).get("about", "")).trim_suffix(".")
	return out + "Download:  %s\nSpace on disk:  %s (you have %s free)\nFrom:  github.com, which sees your IP address" % [UpdateFeed.size_text(to_get),
		UpdateFeed.size_text(on_disk), UpdateFeed.size_text(left)]


func _cancel() -> void:
	for r in wanted.duplicate():
		loader.cancel(str(r))
	closed.emit()


func _show_progress() -> void:
	if view != "loading" or loader.queue.is_empty():
		return
	var r: String = loader.queue[0]
	var total := SceneryStore.download_bytes(r)
	if loader.state in ["checking", "unpacking"]:
		set_bar(loader.part(r), "Checked. Unpacking." if loader.state == "unpacking" else "Checking the download.", "%d %%" % int(100.0 * loader.part(r)))
		return
	var runs := loader.state == "downloading"
	var where := flow_text(loader.done, total, loader.speed) if runs else UpdateFeed.part_text(loader.done, total)
	set_bar(loader.part(r), where if r in wanted else "%s first: %s" % [SceneryRegions.label(r), where],
		left_text(total - loader.done, loader.speed) if runs else "")
