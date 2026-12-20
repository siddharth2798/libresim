extends Node
## An address that does not answer must not stop an update (core/update/host_connect.gd, feed_fetch.gd, download_stream.gd).
## GitHub's file server has four addresses and one of them did not answer from Mumbai on 2026-12-20; Godot connects to the
## first address only, so the check said "No connection to GitHub." and downloads failed again and again. Here a name
## leads to two addresses, the first of them dead, and the server on this computer is the second. Nothing leaves the computer.

const DIR := "user://update_connect_test"
const MB := 1024 * 1024
const NAME := "files.invalid"  # no such name: only the test's address list can lead to the server
const DEAD := "0:0:0:0:0:0:0:1"  # ::1 (Godot refuses an address shorter than 4 characters)

var _server: DownloadServer
var _keep := Callable()


func _begin() -> void:
	teardown()
	DirAccess.make_dir_recursive_absolute(DIR)
	var body := PackedByteArray()
	body.resize(300000)
	for i in range(0, body.size(), 997):
		body[i] = (i / 997) % 251
	_server = DownloadServer.new(body)
	_keep = HostConnect.resolver
	HostConnect.resolver = func(_host): return [DEAD, "127.0.0.1"]  # nothing listens on the IPv6 loopback; the server is on 127.0.0.1
	HostConnect.forget()


func teardown() -> void:
	HostConnect.resolver = _keep
	_keep = Callable()
	HostConnect.forget()
	if _server != null:
		_server.end()
		_server = null
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))


func _url(path: String) -> String:
	return "http://%s:%d/%s" % [NAME, _server.port, path]


func test_the_address_that_worked_is_tried_first() -> String:
	if HostConnect.order(["a", "b", "c"], "c") != ["c", "a", "b"] or HostConnect.order(["a", "b"], "z") != ["a", "b"] \
			or HostConnect.order(["a", "b"], "") != ["a", "b"] or not HostConnect.order([], "a").is_empty():
		return "order: %s %s" % [HostConnect.order(["a", "b", "c"], "c"), HostConnect.order(["a", "b"], "z")]
	var tls := {"tls": true, "host": "x.example", "port": 443}
	var plain := {"tls": false, "host": "x.example", "port": 8080}
	if HostConnect.host_header(tls) != "Host: x.example" or HostConnect.host_header(plain) != "Host: x.example:8080" \
			or HostConnect.host_header({"tls": false, "host": "x.example", "port": 80}) != "Host: x.example":
		return "the Host header: %s, %s" % [HostConnect.host_header(tls), HostConnect.host_header(plain)]
	return ""


func test_a_download_gets_through_a_dead_first_address() -> String:
	_begin()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(_server.body)
	var path := DIR.path_join("f.bin")
	var s := DownloadStream.new({"url": _url("file"), "size": _server.body.size(), "sha256": h.finish().hex_encode()}, path, 0, 5.0)
	s.start()
	var t0 := Time.get_ticks_msec()
	while s.running() and Time.get_ticks_msec() - t0 < 15000:
		OS.delay_msec(5)
	if s.running():
		s.stop()
		return "the download is still waiting for the dead address after 15 s"
	var why := s.result()
	if why != "" or FileAccess.get_file_as_bytes(path) != _server.body:
		return "'%s' (%d bytes)" % [why, FileAccess.get_file_as_bytes(path).size()]
	if not _server.hosts.all(func(x): return x == "%s:%d" % [NAME, _server.port]):
		return "the server is asked for its own name, not an address: %s" % [_server.hosts]
	return "" if HostConnect._good.get(NAME) == "127.0.0.1" else "the address that answered is kept: %s" % [HostConnect._good]


func test_the_check_gets_through_a_dead_first_address() -> String:
	_begin()
	_server.reply = "the release list"
	var out := FeedFetch.get_text(_url("moved"), 10.0, 1000)  # GitHub sends the check on, too
	if out.result != HTTPRequest.RESULT_SUCCESS or out.code != 200 or out.body != "the release list":
		return "after a redirect: %s" % [out]
	_server.code = 404
	out = FeedFetch.get_text(_url("file"), 10.0, 1000)
	if out.result != HTTPRequest.RESULT_SUCCESS or out.code != 404:
		return "no release yet is an answer, not a failure: %s" % [out]
	out = FeedFetch.get_text(_url("file"), 10.0, 5)
	return "" if out.result == HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED else "a list too large: %s" % [out]


func test_when_no_address_answers_it_is_said_soon() -> String:
	_begin()
	var why := {}
	var t0 := Time.get_ticks_msec()
	var http := HostConnect.get_reply_at([DEAD, DEAD], DownloadStream.split(_url("file")), [], Callable(), 5.0, 5.0, why)
	if http != null or Time.get_ticks_msec() - t0 > 4000:
		return "dead addresses: %s after %d ms" % [http, Time.get_ticks_msec() - t0]
	var future := Time.get_ticks_msec() - 1
	for c in [[HTTPClient.STATUS_CANT_RESOLVE, HTTPRequest.RESULT_CANT_RESOLVE], [HTTPClient.STATUS_TLS_HANDSHAKE_ERROR, HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR],
			[HTTPClient.STATUS_CANT_CONNECT, HTTPRequest.RESULT_CANT_CONNECT]]:
		if FeedFetch._connect_result(c[0], Time.get_ticks_msec() + 5000) != c[1]:
			return "status %d should read as result %d" % c
	return "" if FeedFetch._connect_result(HTTPClient.STATUS_CANT_CONNECT, future) == HTTPRequest.RESULT_TIMEOUT else "out of time reads as a timeout"
