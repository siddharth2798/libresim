extends Node
## The downloader of updates and scenery (core/update/update_download.gd, download_stream.gd, download_rate.gd) against a
## server on this computer (tests/download_server.gd): the numbers move while a file comes in, it is one connection, and it
## goes on after a stop, a flight, a lost connection and a silent server. Scratch folder only; nothing leaves the computer.

const DIR := "user://update_download_test"
const MB := 1024 * 1024
const LIMIT_MS := 15000

var _server: DownloadServer
var _dl: UpdateDownload
var _seen: Array[int] = []
var _end: Array[String] = []


func _begin(bytes := MB) -> void:
	teardown()
	DirAccess.make_dir_recursive_absolute(DIR)
	var body := PackedByteArray()
	body.resize(bytes)
	for i in range(0, bytes, 997):  # not all the same, so a piece in the wrong place is noticed
		body[i] = (i / 997) % 251
	_server = DownloadServer.new(body)


func teardown() -> void:
	if _dl != null:
		_dl.free()
		_dl = null
	if _server != null:
		_server.end()
		_server = null
	_seen.clear()
	_end.clear()
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


func _sha() -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(_server.body)
	return h.finish().hex_encode()


func _start(moved := false, sha := "") -> void:
	if _dl != null:
		_dl.free()
	_dl = UpdateDownload.new()
	_dl.progressed.connect(func(n): _seen.append(n))
	_dl.finished.connect(func(why): _end.append(why))
	add_child(_dl)
	_dl.start([{"name": "f.bin", "size": _server.body.size(), "sha256": sha if sha != "" else _sha(), "url": _server.url(moved)}], DIR)


## Frames until `what` is true (by default: the download has ended); false = it took too long. `fast`: times the clock.
func _run(what := Callable(), fast := 1.0) -> bool:
	var t0 := Time.get_ticks_msec()
	var last := t0
	while not (what.call() if what.is_valid() else not _end.is_empty()):
		var now := Time.get_ticks_msec()
		if now - t0 > LIMIT_MS:
			return false
		_dl._process(fast * (now - last) / 1000.0)
		last = now
		OS.delay_msec(4)
	return true


func _whole() -> bool:
	return FileAccess.get_file_as_bytes(DIR.path_join("f.bin")) == _server.body


func test_the_numbers_move_while_a_file_comes_in() -> String:
	_begin()
	_server.pace_ms = 60  # 16 steps: about a second
	_start()
	var fastest := [0.0]
	_dl.progressed.connect(func(_n): fastest[0] = maxf(fastest[0], _dl.rate.per_s()))
	if not _run() or _end != [""] or not _whole():
		return "it should arrive: %s" % [_end]
	var steps := {}
	for n in _seen:
		if n > 0 and n < _server.body.size():
			steps[n] = true
	if steps.size() < 5:
		return "progress should be told while the file comes in, not at its end: %s" % [_seen]
	for i in range(1, _seen.size()):
		if _seen[i] < _seen[i - 1]:
			return "progress went back: %s" % [_seen]
	if fastest[0] < 2e5 or fastest[0] > 4e6:  # about 1 MB/s
		return "speed %.0f bytes/s" % fastest[0]
	return "" if _server.asked.size() == 1 else "one file, one request: %s" % [_server.asked]


func test_a_redirect_is_followed() -> String:
	_begin()
	_start(true)
	return "" if _run() and _end == [""] and _whole() else "moved: %s" % [_end]


func test_a_stop_loses_nothing() -> String:
	_begin()
	_server.pace_ms = 40
	_start()
	if not _run(func(): return _seen[-1] > 200_000):
		return "nothing came in"
	_dl.stop()
	var have := UpdateDownload.size_of(DIR.path_join("f.bin.part"))
	if have < _seen[-1] or have == _server.body.size():
		return "on disk %d, shown %d" % [have, _seen[-1]]
	_start()
	if not _run() or _end != [""] or not _whole():
		return "it should go on: %s" % [_end]
	return "" if _server.asked.size() == 2 and _server.asked[1].begins_with("%d-" % have) else "it goes on at %d: %s" % [have, _server.asked]


func test_it_waits_during_a_flight_at_once() -> String:
	_begin()
	_server.pace_ms = 40
	var flying := [false]
	var held := []
	_start()
	_dl.hold = func(): return flying[0]
	_dl.held.connect(func(on): held.append(on))
	if not _run(func(): return _seen[-1] > 200_000):
		return "nothing came in"
	flying[0] = true
	if not _run(func(): return held == [true]):
		return "a flight began: wait"
	var have := UpdateDownload.size_of(DIR.path_join("f.bin.part"))
	OS.delay_msec(200)
	if have == _server.body.size() or UpdateDownload.size_of(DIR.path_join("f.bin.part")) != have:
		return "nothing may come in during a flight"
	flying[0] = false
	return "" if _run() and held == [true, false] and _end == [""] and _whole() else "after the flight it goes on: %s %s" % [held, _end]


func test_a_lost_connection_and_a_silent_server() -> String:
	_begin()
	_server.cut = 400_000
	_start()
	if not _run(Callable(), 10.0) or _end != [""] or not _whole():
		return "hung up in the middle: %s" % [_end]
	if _server.asked.size() != 2 or _server.asked[1].begins_with("0-"):
		return "it goes on where it stopped: %s" % [_server.asked]
	_begin()
	_server.silent = 1
	_start()
	_dl.stall_s = 0.3
	_dl._stream._stall = 0.3
	if not _run(Callable(), 10.0) or _end != [""] or not _whole():
		return "no answer: ask again, %s" % [_end]
	return "" if _server.asked.size() == 2 else "asked %s" % [_server.asked]


func test_what_cannot_be_had_is_said() -> String:
	_begin(1000)
	_server.code = 404
	_start()
	if not _run() or not _end[0].contains("no longer"):
		return "404: %s" % [_end]
	_begin(1000)
	_server.code = 503
	_start()
	if not _run(Callable(), 100.0) or not _end[0].begins_with("No connection") or _server.asked.size() != UpdateDownload.TRIES:
		return "503 each time: %s after %d" % [_end, _server.asked.size()]
	_begin(1000)
	_start(false, "0".repeat(64))
	if not _run() or _end != [UpdateDownload.DAMAGED] or not DirAccess.get_files_at(DIR).is_empty():
		return "another SHA-256: %s %s" % [_end, DirAccess.get_files_at(DIR)]
	return ""


func test_addresses_and_replies() -> String:
	var at := DownloadStream.split("https://github.com/a/b?c=d")
	if at != {"tls": true, "host": "github.com", "port": 443, "path": "/a/b?c=d"} or DownloadStream.split("http://127.0.0.1:8080").port != 8080:
		return "split: %s" % at
	for c in [["https://a.b/x", "https://c.d/y", "https://c.d/y"], ["https://a.b/x", "/y", "https://a.b/y"], ["https://a.b/x", "http://a.b/y", ""],
			["https://a.b/x", "//evil/y", ""], ["https://a.b/x", "file:///etc/passwd", ""], ["https://a.b/x", "", ""]]:
		if DownloadStream.follow(c[0], c[1]) != c[2]:
			return "%s to %s: '%s'" % [c[0], c[1], DownloadStream.follow(c[0], c[1])]
	for c in [[206, 150, 100, true], [206, -1, 100, true], [206, 250, 100, false], [200, 250, 0, true], [200, 250, 100, false], [416, 0, 100, false]]:
		if DownloadStream.reply_ok(c[0], c[1], c[2], 250) != c[3]:
			return "reply %s" % [c]
	return ""


## An address that does not answer is given up after a few seconds: GitHub's file server has four, and one of them was dead
## from Mumbai on 2026-12-17, which cost 30 s (Godot's own limit) for every connection.
func test_a_dead_address_is_given_up_soon() -> String:
	var s := int(ProjectSettings.get_setting("network/limits/tcp/connect_timeout_seconds"))
	return "" if s >= 3 and s <= 8 else "%d s for one address" % s


func test_speed_follows_the_network() -> String:
	var r := DownloadRate.new()
	for t in range(0, 4000, 100):  # 4 s to connect
		r.add(50, t)
	if r.per_s() != 0.0:
		return "nothing yet: %s" % r.per_s()
	for i in range(1, 21):
		r.add(50 + i * 200_000, 4000 + i * 100)
	if absf(r.per_s() - 2e6) > 1e5:
		return "2 MB/s, the time to connect does not count: %s" % r.per_s()
	for i in range(1, 61):
		r.add(4_000_050 + i * 1_000_000, 6000 + i * 100)
	if absf(r.per_s() - 1e7) > 3e5:
		return "10 MB/s for the last 5 s: %s" % r.per_s()
	for i in range(1, 61):
		r.add(64_000_050, 12000 + i * 100)
	return "" if r.per_s() == 0.0 else "nothing for 5 s: %s" % r.per_s()


func test_the_scenery_cards_show_it() -> String:
	var fx := SceneryFixture.new("user://update_download_cards_test")
	var l := SceneryFixture.Loader.new()
	add_child(l)
	var cards: Array = [SceneryFirstCard.new(l), SceneryGetCard.make(["mumbai_pune"], "", "Back", l)]
	for c in cards:
		add_child(c)
	l.get_regions(["mumbai_pune"])
	var whole := []
	l.stepped.connect(func(): whole.append(int(100.0 * l.part("mumbai_pune"))))
	var why := ""
	for c in [[204_000_000, 0.0, "204 of 680 MB · Connecting…", ""], [204_900_000, 12.4e6, "205 of 680 MB · 12.4 MB/s", "less than a minute left"], [211_000_000, 2e6, "211 of 680 MB · 2.0 MB/s", "about 4 min left"]]:
		l.done = c[0]
		l.speed = c[1]
		l._tell()
		for card in cards:
			var text := "\n".join(card.find_children("*", "Label", true, false).map(func(x): return x.text))
			if not text.contains(c[2]) or (text.contains(" left") if c[3] == "" else not text.contains(c[3])):
				why = "%s should say %s and %s: %s" % [card.name, c[2], c[3], text]
	if why == "" and whole != [30, 31]:
		why = "the map and the airport list are drawn again once a percent: %s" % [whole]
	for n in cards + [l]:
		n.free()
	fx.end()
	return why


func test_speed_in_words() -> String:
	for c in [[12_400_000.0, "12.4 MB/s"], [999_900.0, "1.0 MB/s"], [640_000.0, "640 KB/s"], [300.0, ""]]:
		if UpdateFeed.speed_text(c[0]) != c[1]:
			return "%s: %s" % [c[0], UpdateFeed.speed_text(c[0])]
	for c in [[80_000_000, 1e6, "80 of 680 MB · 1.0 MB/s · about 10 min left"], [679_000_000, 1e6, "679 of 680 MB · 1.0 MB/s · less than a minute left"], [0, 0.0, "0 of 680 MB · Connecting…"]]:
		if StepCard.flow_line(c[0], 680_000_000, c[1]) != c[2]:
			return "%s: %s" % [c, StepCard.flow_line(c[0], 680_000_000, c[1])]
	return ""
